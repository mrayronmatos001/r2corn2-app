import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// Resultado de tentar ligar o microfone.
enum SpeechStart { ok, noPermission, unavailable }

/// Embrulha o reconhecimento de voz do Android (pacote `speech_to_text`).
///
/// É o microfone de verdade: o equivalente ao `SpeechRecognition` do navegador
/// que o protótipo web usa. Este Service só ouve e devolve o texto; quem
/// interpreta o comando ("ligar bomba") é o `VoiceCommandUseCase`.
///
/// O reconhecedor do Android corta a escuta com ~1,5 s de silêncio, o que obriga
/// a falar de uma vez só. Para o usuário poder falar no ritmo normal (e fazer
/// pausas), este Service **religa a escuta sozinho** quando ela termina com uma
/// frase ainda incompleta, e junta os pedaços numa frase só.
class SpeechService {
  final SpeechToText _stt = SpeechToText();
  bool _ready = false;
  String? _lastError;
  String? _localeId;

  void Function(String code)? _onError;
  VoidCallback? _onDone;
  void Function(String text)? _onFinal;
  bool Function(String text)? _isComplete;

  String _prefix = ''; // o que já foi ouvido nas escutas anteriores desta frase
  String _lastWords = ''; // frase inteira até agora (prefixo + escuta atual)
  bool _delivered = false; // a frase desta escuta já foi entregue?
  bool _stopRequested = false; // o usuário tocou para parar
  bool _restarting = false;
  int _restarts = 0;
  Timer? _settle; // espera curta para ver se a frase parou de crescer
  DateTime _startedAt = DateTime.now();

  static const _maxTotal = Duration(seconds: 25); // tempo máximo por frase
  static const _maxWaitFirstWord = Duration(seconds: 9); // espera pela 1ª palavra
  static const _maxRestarts = 6;

  bool get isListening => _stt.isListening;

  /// Começa a ouvir. Devolve [SpeechStart.noPermission] se a permissão do
  /// microfone foi negada (ou não está no AndroidManifest) e
  /// [SpeechStart.unavailable] se o aparelho não tem reconhecimento de voz.
  ///
  /// * [onFinal]: chamado uma vez, com a frase completa;
  /// * [onError]: chamado com o código do erro (`error_no_match`, `error_permission`...);
  /// * [onDone]: chamado quando terminou de ouvir (com ou sem frase);
  /// * [isComplete]: diz se um texto já forma um comando válido. Se sim, a frase é
  ///   entregue na hora; se não, o microfone continua ouvindo.
  Future<SpeechStart> start({
    required void Function(String text) onFinal,
    required void Function(String code) onError,
    required VoidCallback onDone,
    bool Function(String text)? isComplete,
  }) async {
    _onError = onError;
    _onDone = onDone;
    _onFinal = onFinal;
    _isComplete = isComplete;
    _prefix = '';
    _lastWords = '';
    _delivered = false;
    _stopRequested = false;
    _restarting = false;
    _restarts = 0;
    _settle?.cancel();
    _startedAt = DateTime.now();
    if (!_ready) {
      try {
        _ready = await _stt.initialize(
          onError: (e) {
            _lastError = e.errorMsg;
            debugPrint('Microfone: erro ${e.errorMsg}');
            // "sem resultado" / "tempo esgotado" não são erros de verdade: o 'done'
            // que vem logo depois decide se religa ou entrega.
            if (e.errorMsg == 'error_no_match' || e.errorMsg == 'error_speech_timeout') return;
            _onError?.call(e.errorMsg);
          },
          onStatus: _onStatus,
        );
      } catch (_) {
        _ready = false;
      }
    }
    if (!_ready) {
      var allowed = true;
      try {
        allowed = await _stt.hasPermission;
      } catch (_) {}
      debugPrint('Microfone: initialize falhou (permissão: $allowed, último erro: $_lastError)');
      return allowed ? SpeechStart.unavailable : SpeechStart.noPermission;
    }
    _localeId ??= await _pickLocale();
    await _listen();
    return SpeechStart.ok;
  }

  Future<void> _listen() async {
    await _stt.listen(
      localeId: _localeId,
      listenFor: const Duration(seconds: 25),
      pauseFor: const Duration(seconds: 3),
      partialResults: true, // recebe a frase aos poucos
      listenMode: ListenMode.dictation, // modo que tolera pausas e frases mais longas
      onResult: (r) {
        final words = r.recognizedWords.trim();
        if (words.isNotEmpty) _lastWords = '$_prefix $words'.trim();
        debugPrint('Microfone ouviu: "$_lastWords" (final: ${r.finalResult})');
        // A frase já é um comando? Não espera o silêncio do Android (que demora):
        // se ela parou de crescer por 700 ms, entrega e para de ouvir.
        _settle?.cancel();
        if (r.finalResult) {
          if (_lastWords.isNotEmpty && (_isComplete?.call(_lastWords) ?? false)) _deliver();
        } else if (_lastWords.isNotEmpty && (_isComplete?.call(_lastWords) ?? false)) {
          _settle = Timer(const Duration(milliseconds: 700), () {
            _deliver();
            _stopRequested = true; // não religar
            unawaited(_stt.stop());
          });
        }
      },
    );
  }

  void _onStatus(String status) {
    debugPrint('Microfone: status $status');
    if (status != 'done' || _restarting) return;
    unawaited(_handleDone());
  }

  /// O reconhecedor parou. Decide: entrega a frase, ou religa para ouvir o resto.
  Future<void> _handleDone() async {
    _settle?.cancel();
    if (_delivered) {
      _onDone?.call();
      return;
    }
    final complete = _lastWords.isNotEmpty && (_isComplete?.call(_lastWords) ?? false);
    final elapsed = DateTime.now().difference(_startedAt);
    final waitingFirstWord = _lastWords.isEmpty && elapsed < _maxWaitFirstWord;
    final canRestart = !_stopRequested && !complete && _restarts < _maxRestarts && elapsed < _maxTotal && (_lastWords.isNotEmpty || waitingFirstWord);
    if (canRestart) {
      _restarting = true;
      _restarts++;
      _prefix = _lastWords;
      await Future<void>.delayed(const Duration(milliseconds: 150));
      try {
        if (!_stopRequested) {
          await _listen();
          _restarting = false;
          return;
        }
      } catch (e) {
        debugPrint('Microfone: não consegui religar ($e)');
      }
      _restarting = false;
    }
    _deliver();
    _onDone?.call();
  }

  /// Entrega a frase ouvida uma única vez por escuta.
  void _deliver() {
    if (_delivered || _lastWords.isEmpty) return;
    _delivered = true;
    _onFinal?.call(_lastWords);
  }

  /// Escolhe o idioma português do Brasil entre os que o aparelho oferece.
  /// O código muda de aparelho para aparelho ("pt_BR" ou "pt-BR"); se escrevermos
  /// errado o Android cai no idioma do sistema e entende muito mal.
  Future<String?> _pickLocale() async {
    try {
      final all = await _stt.locales();
      debugPrint('Microfone: idiomas = ${all.map((l) => l.localeId).join(', ')}');
      for (final l in all) {
        if (l.localeId.toLowerCase().replaceAll('-', '_') == 'pt_br') return l.localeId;
      }
      for (final l in all) {
        if (l.localeId.toLowerCase().startsWith('pt')) return l.localeId;
      }
    } catch (_) {}
    return 'pt_BR';
  }

  /// Toque para parar: entrega o que já foi ouvido.
  Future<void> stop() async {
    _stopRequested = true;
    _settle?.cancel();
    await _stt.stop();
  }
}
