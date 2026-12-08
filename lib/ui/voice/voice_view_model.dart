import 'package:flutter/foundation.dart';

import '../../data/services/speech_service.dart';
import '../../domain/use_cases/voice_command_use_case.dart';
import '../../utils/command.dart';
import '../../utils/result.dart';

/// O que pode dar errado ao usar o microfone.
enum MicIssue { unavailable, blocked, notUnderstood }

/// ViewModel da aba Voz: recebe uma frase (digitada nos atalhos ou falada no
/// microfone), executa e guarda o histórico.
class VoiceViewModel extends ChangeNotifier {
  VoiceViewModel({required VoiceCommandUseCase voice, required SpeechService speech})
      : _voice = voice,
        _speech = speech {
    run = Command1<VoiceResult, String>((text) async {
      final result = await _voice.execute(text);
      _history.insert(0, (text: text, result: result));
      if (_history.length > 5) _history.removeLast();
      notifyListeners();
      return Ok(result);
    });
  }

  final VoiceCommandUseCase _voice;
  final SpeechService _speech;
  final List<({String text, VoiceResult result})> _history = [];

  late final Command1<VoiceResult, String> run;

  List<({String text, VoiceResult result})> get history => List.unmodifiable(_history);

  Map<String, List<String>> get examples => VoiceCommandUseCase.examples;

  // ----- microfone -----
  static const _idle = 'Toque no microfone e fale um comando.';

  bool listening = false;
  String status = _idle;

  /// Liga o microfone. Se já estava ouvindo, para.
  /// [onHeard] recebe a frase; [onIssue] recebe o problema, se houver.
  Future<void> listen({required void Function(String text) onHeard, required void Function(MicIssue issue) onIssue}) async {
    if (listening) {
      await _speech.stop();
      return;
    }
    var gotText = false;
    var reportedIssue = false;
    void finish() {
      if (!listening) return;
      listening = false;
      status = _idle;
      notifyListeners();
    }

    void issue(MicIssue i) {
      if (reportedIssue) return;
      reportedIssue = true;
      status = switch (i) {
        MicIssue.blocked => 'Sem permissão do microfone. Libere nas configurações do app ou use os atalhos abaixo.',
        MicIssue.unavailable => 'Não foi possível usar o microfone aqui. Use os atalhos abaixo.',
        MicIssue.notUnderstood => 'Não entendi. Tente de novo.',
      };
      listening = false;
      notifyListeners();
      onIssue(i);
    }

    listening = true;
    status = 'Ouvindo...';
    notifyListeners();
    final ok = await _speech.start(
      isComplete: _voice.understands,
      onFinal: (text) {
        gotText = true;
        finish();
        onHeard(text);
      },
      onError: (code) {
        if (gotText) return;
        issue(code == 'error_permission' ? MicIssue.blocked : MicIssue.notUnderstood);
      },
      onDone: () {
        // Parou de ouvir sem frase e sem erro (silêncio): trata como "não entendi".
        if (!gotText && !reportedIssue && listening) {
          issue(MicIssue.notUnderstood);
        } else {
          finish();
        }
      },
    );
    if (ok == SpeechStart.noPermission) issue(MicIssue.blocked);
    if (ok == SpeechStart.unavailable) issue(MicIssue.unavailable);
  }
}
