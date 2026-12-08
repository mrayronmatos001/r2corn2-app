import '../../data/repositories/greenhouse_repository.dart';
import '../models/control_state.dart';
import '../../utils/result.dart';

/// Resultado de um comando (por voz ou digitado).
class VoiceResult {
  const VoiceResult({required this.ok, required this.message, this.label});

  final bool ok;
  final String message;

  /// Nome do comando reconhecido (ex.: "Ligar bomba"). Nulo se não reconheceu.
  final String? label;
}

class _VoiceCommand {
  const _VoiceCommand({
    required this.label,
    required this.pattern,
    required this.run,
    this.blockedInAuto,
  });

  final String label;
  final RegExp pattern;
  final Future<Result<void>> Function() run;

  /// Diz se o comando é bloqueado no modo automático para o estado atual.
  final bool Function(ControlState state)? blockedInAuto;
}

/// Interpreta frases como "ligar bomba" e chama o repositório.
///
/// Aceita texto digitado ou falado. O reconhecedor de voz erra a conjugação
/// ("liga a bomba", "ligue a bomba"), então os padrões procuram o verbo e o
/// objeto em qualquer lugar da frase, em vez de exigir a frase exata.
class VoiceCommandUseCase {
  VoiceCommandUseCase({required GreenhouseRepository greenhouse})
      : _greenhouse = greenhouse {
    // A ORDEM IMPORTA: o primeiro padrão que combinar com a frase vence.
    // Por isso "desligar bomba" vem antes de "ligar bomba".
    _commands = [
      _VoiceCommand(
        label: 'Desligar bomba',
        pattern: RegExp(r'\b(desligar|desliga|desligue|parar|para|pare|apagar|apaga|apague)\b.*\b(bomba|bonba|agua)\b'),
        blockedInAuto: (_) => true,
        run: () => _greenhouse.setPump(false),
      ),
      _VoiceCommand(
        label: 'Ligar bomba',
        pattern: RegExp(r'\b(ligar|liga|ligue|ativar|ativa|ative|acionar|aciona|acione)\b.*\b(bomba|bonba)\b'),
        blockedInAuto: (_) => true,
        run: () => _greenhouse.setPump(true),
      ),
      _VoiceCommand(
        label: 'Desativar ventilação',
        pattern: RegExp(r'\b(desativar|desativa|desative|desligar|desliga|desligue|parar|para|pare|apagar|apaga|apague)\b.*\b(ventilacao|cooler|culer|kuler|ventilador|ventoinha)\b'),
        blockedInAuto: (s) => !s.maxVentilation,
        run: () async {
          await _greenhouse.setMaxVentilation(false);
          return _greenhouse.setFan(false);
        },
      ),
      _VoiceCommand(
        label: 'Ativar ventilação',
        pattern: RegExp(r'\b(ativar|ativa|ative|ligar|liga|ligue)\b.*\bventilacao\b'),
        run: () => _greenhouse.setMaxVentilation(true),
      ),
      _VoiceCommand(
        label: 'Ligar cooler',
        pattern: RegExp(r'\b(ligar|liga|ligue|ativar|ativa|ative)\b.*\b(cooler|culer|kuler|ventilador|ventoinha)\b'),
        blockedInAuto: (_) => true,
        run: () => _greenhouse.setFan(true),
      ),
      _VoiceCommand(
        label: 'Abrir janela',
        pattern: RegExp(r'\b(abrir|abre|abra)\b.*\b(janela|porta|portinha)\b'),
        blockedInAuto: (_) => true,
        run: () => _greenhouse.setWindowAngle(180),
      ),
      _VoiceCommand(
        label: 'Fechar janela',
        pattern: RegExp(r'\b(fechar|fecha|feche)\b.*\b(janela|porta|portinha)\b'),
        blockedInAuto: (_) => true,
        run: () => _greenhouse.setWindowAngle(0),
      ),
      _VoiceCommand(
        label: 'Modo automático',
        pattern: RegExp(r'\b(modo )?(automatico|automatica|auto)\b'),
        run: () => _greenhouse.setMode(OperationMode.automatic),
      ),
      _VoiceCommand(
        label: 'Modo manual',
        pattern: RegExp(r'\b(modo )?manual\b'),
        run: () => _greenhouse.setMode(OperationMode.manual),
      ),
      _VoiceCommand(
        label: 'Irrigação rápida',
        pattern: RegExp(r'\b(irrigacao|irrigar|irriga|irrigue|regar|rega|regue)\b'),
        run: () => _greenhouse.startQuickIrrigation(),
      ),
      _VoiceCommand(
        label: 'Sair do modo econômico',
        pattern: RegExp(r'\b(desativar|desativa|desative|sair|saia|desligar|desliga|desligue|tirar|tira|tire)\b.*\b(economico|economia|noturno)\b'),
        run: () => _greenhouse.setEco(false),
      ),
      _VoiceCommand(
        label: 'Modo econômico',
        pattern: RegExp(r'\b(economico|economia|noturno)\b'),
        run: () => _greenhouse.setEco(true),
      ),
    ];
  }

  final GreenhouseRepository _greenhouse;
  late final List<_VoiceCommand> _commands;

  /// Frases de exemplo, agrupadas, para a tela mostrar como botões.
  static const Map<String, List<String>> examples = {
    'Bomba': ['Ligar bomba', 'Desligar bomba', 'Irrigação rápida'],
    'Ventilação': ['Ligar cooler', 'Ativar ventilação', 'Desativar ventilação'],
    'Janela': ['Abrir janela', 'Fechar janela'],
    'Modo': [
      'Modo automático',
      'Modo manual',
      'Modo econômico',
      'Sair do modo econômico',
    ],
  };

  /// Diz se a frase já forma algum comando conhecido (sem executar nada).
  /// O microfone usa isso para saber se pode parar de ouvir ou se deve esperar
  /// o resto da frase.
  bool understands(String text) {
    final normalized = _normalize(text);
    return _commands.any((c) => c.pattern.hasMatch(normalized));
  }

  Future<VoiceResult> execute(String text) async {
    final normalized = _normalize(text);
    for (final command in _commands) {
      if (!command.pattern.hasMatch(normalized)) continue;

      final state = _greenhouse.state;
      final blocked = state.isAutomatic && (command.blockedInAuto?.call(state) ?? false);
      if (blocked) {
        return const VoiceResult(
          ok: false,
          message: 'O modo automático está ativo. Diga "modo manual" primeiro.',
        );
      }

      final result = await command.run();
      return switch (result) {
        Ok() => VoiceResult(ok: true, label: command.label, message: 'Comando executado.'),
        Failure(:final error) => VoiceResult(ok: false, message: error.toString()),
      };
    }
    return VoiceResult(
      ok: false,
      message: 'Não reconheci "$text". Veja os comandos disponíveis.',
    );
  }

  /// Minúsculas, sem acentos e sem pontuação, para facilitar a comparação.
  static String _normalize(String text) {
    const from = 'áàâãäéèêëíìîïóòôõöúùûüç';
    const to = 'aaaaaeeeeiiiiooooouuuuc';
    final buffer = StringBuffer();
    for (final char in text.toLowerCase().split('')) {
      final index = from.indexOf(char);
      buffer.write(index >= 0 ? to[index] : char);
    }
    return buffer
        .toString()
        .replaceAll(RegExp(r'[^a-z0-9 ]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }
}
