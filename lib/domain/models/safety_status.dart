/// Situação das proteções de segurança, calculada pelo modo automático.
class SafetyStatus {
  const SafetyStatus({
    this.soilSensorFault = false,
    this.tempSensorFault = false,
    this.hourlyCapReached = false,
    this.pumpSecondsLastHour = 0,
    this.reservoirLow = false,
    this.thermalEmergency = false,
    this.nightModeAuto = false,
    this.pauseSecondsLeft = 0,
  });

  /// 3 regas seguidas sem o solo subir 5 pontos: a bomba fica bloqueada.
  final bool soilSensorFault;

  /// 3 tentativas seguidas com cooler ligado e janela aberta sem a temperatura cair.
  final bool tempSensorFault;

  /// A bomba já ficou 180 s ligada na última hora.
  final bool hourlyCapReached;
  final int pumpSecondsLastHour;

  /// Reservatório abaixo de 25 %.
  final bool reservoirLow;

  /// Temperatura passou de 35 °C no modo econômico.
  final bool thermalEmergency;

  /// O modo econômico foi ligado sozinho pela falta de luz.
  final bool nightModeAuto;

  /// Segundos que faltam para a bomba poder regar de novo.
  final int pauseSecondsLeft;

  @override
  bool operator ==(Object other) {
    return other is SafetyStatus &&
        other.soilSensorFault == soilSensorFault &&
        other.tempSensorFault == tempSensorFault &&
        other.hourlyCapReached == hourlyCapReached &&
        other.pumpSecondsLastHour == pumpSecondsLastHour &&
        other.reservoirLow == reservoirLow &&
        other.thermalEmergency == thermalEmergency &&
        other.nightModeAuto == nightModeAuto &&
        other.pauseSecondsLeft == pauseSecondsLeft;
  }

  @override
  int get hashCode => Object.hash(
        soilSensorFault,
        tempSensorFault,
        hourlyCapReached,
        pumpSecondsLastHour,
        reservoirLow,
        thermalEmergency,
        nightModeAuto,
        pauseSecondsLeft,
      );
}
