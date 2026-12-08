/// Modo de operação da estufa.
enum OperationMode { manual, automatic }

/// Estado dos atuadores e dos modos (o que a estufa está fazendo agora).
///
/// Corresponde aos campos `modoOperacao`, `bomba`, `cooler`, `anguloJanela`,
/// `irrigacaoRapida`, `ventilacaoMaxima` e `modoEconomico` da linha da
/// tabela `estufa` no Supabase.
class ControlState {
  const ControlState({
    this.mode = OperationMode.automatic,
    this.pumpOn = false,
    this.fanOn = false,
    this.windowAngle = 0,
    this.quickIrrigation = false,
    this.maxVentilation = false,
    this.ecoMode = false,
  });

  final OperationMode mode;
  final bool pumpOn;
  final bool fanOn;

  /// Ângulo do servo da janela, de 0 (fechada) a 180 (aberta).
  final double windowAngle;

  final bool quickIrrigation;
  final bool maxVentilation;

  /// Modo econômico (noturno).
  final bool ecoMode;

  bool get isAutomatic => mode == OperationMode.automatic;

  /// A janela conta como "aberta" a partir de 90°.
  bool get windowOpen => windowAngle >= 90;

  ControlState copyWith({
    OperationMode? mode,
    bool? pumpOn,
    bool? fanOn,
    double? windowAngle,
    bool? quickIrrigation,
    bool? maxVentilation,
    bool? ecoMode,
  }) {
    return ControlState(
      mode: mode ?? this.mode,
      pumpOn: pumpOn ?? this.pumpOn,
      fanOn: fanOn ?? this.fanOn,
      windowAngle: windowAngle ?? this.windowAngle,
      quickIrrigation: quickIrrigation ?? this.quickIrrigation,
      maxVentilation: maxVentilation ?? this.maxVentilation,
      ecoMode: ecoMode ?? this.ecoMode,
    );
  }

  // Igualdade por valor: dois estados com os mesmos campos são "iguais".
  // O caso de uso usa isso para só avisar o repositório quando algo mudou.
  @override
  bool operator ==(Object other) {
    return other is ControlState &&
        other.mode == mode &&
        other.pumpOn == pumpOn &&
        other.fanOn == fanOn &&
        other.windowAngle == windowAngle &&
        other.quickIrrigation == quickIrrigation &&
        other.maxVentilation == maxVentilation &&
        other.ecoMode == ecoMode;
  }

  @override
  int get hashCode => Object.hash(
        mode,
        pumpOn,
        fanOn,
        windowAngle,
        quickIrrigation,
        maxVentilation,
        ecoMode,
      );
}
