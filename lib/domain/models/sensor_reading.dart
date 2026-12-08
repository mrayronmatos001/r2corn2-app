/// Uma leitura dos sensores da estufa.
///
/// Origem dos dados: o Arduino Mega lê os sensores e grava no Supabase.
/// Neste app a leitura vem de [GreenhouseService].
/// A classe é imutável (todos os campos `final`): para mudar um valor,
/// cria-se outro objeto com [copyWith].
class SensorReading {
  const SensorReading({
    required this.temperature,
    required this.humidity,
    required this.soilMoisture,
    required this.light,
    required this.waterLevel,
  });

  /// Temperatura do ar, em °C (sensor DHT22).
  final double temperature;

  /// Umidade do ar, em % (sensor DHT22).
  final double humidity;

  /// Umidade do solo, em % (sonda no solo).
  final double soilMoisture;

  /// Luminosidade, em % (LDR).
  final double light;

  /// Nível de água do reservatório, em %.
  final double waterLevel;

  SensorReading copyWith({
    double? temperature,
    double? humidity,
    double? soilMoisture,
    double? light,
    double? waterLevel,
  }) {
    return SensorReading(
      temperature: temperature ?? this.temperature,
      humidity: humidity ?? this.humidity,
      soilMoisture: soilMoisture ?? this.soilMoisture,
      light: light ?? this.light,
      waterLevel: waterLevel ?? this.waterLevel,
    );
  }
}
