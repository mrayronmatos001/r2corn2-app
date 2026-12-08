/// Perfil de cultivo: o conjunto de limites que o modo automático usa.
///
/// Os valores dos perfis prontos são estimativas de partida e devem ser
/// ajustados à planta e ao caixote.
class CropProfile {
  const CropProfile({
    required this.name,
    required this.soilMin,
    required this.tempMax,
    required this.pumpMaxSeconds,
    required this.pumpPauseSeconds,
    required this.nightLight,
    this.isCustom = false,
  });

  final String name;

  /// Umidade mínima do solo (%). Abaixo disso a bomba liga.
  /// Campo no banco: limiteUmidadeSoloMin.
  final double soilMin;

  /// Temperatura máxima (°C). Acima disso o cooler liga.
  /// Campo no banco: limiteTemperaturaMax.
  final double tempMax;

  /// Duração máxima de cada rega (s). Campo: tempoMaximoRegaSeg.
  final double pumpMaxSeconds;

  /// Pausa entre regas (s). Campo: pausaEntreRegasSeg.
  final double pumpPauseSeconds;

  /// Luz (%) abaixo da qual o modo noturno liga. Campo: limiteLuminosidadeNoturno.
  final double nightLight;

  /// `true` para perfis criados pelo usuário (podem ser excluídos).
  final bool isCustom;

  static const corn = CropProfile(
    name: 'Milho',
    soilMin: 55,
    tempMax: 32,
    pumpMaxSeconds: 15,
    pumpPauseSeconds: 75,
    nightLight: 15,
  );

  static const vegetables = CropProfile(
    name: 'Hortaliças',
    soilMin: 60,
    tempMax: 30,
    pumpMaxSeconds: 10,
    pumpPauseSeconds: 60,
    nightLight: 15,
  );

  static const presets = [corn, vegetables];

  CropProfile copyWith({
    String? name,
    double? soilMin,
    double? tempMax,
    double? pumpMaxSeconds,
    double? pumpPauseSeconds,
    double? nightLight,
    bool? isCustom,
  }) {
    return CropProfile(
      name: name ?? this.name,
      soilMin: soilMin ?? this.soilMin,
      tempMax: tempMax ?? this.tempMax,
      pumpMaxSeconds: pumpMaxSeconds ?? this.pumpMaxSeconds,
      pumpPauseSeconds: pumpPauseSeconds ?? this.pumpPauseSeconds,
      nightLight: nightLight ?? this.nightLight,
      isCustom: isCustom ?? this.isCustom,
    );
  }

  /// Para guardar no aparelho (perfis criados pelo usuário).
  Map<String, Object> toJson() => {
        'name': name,
        'soilMin': soilMin,
        'tempMax': tempMax,
        'pumpMaxSeconds': pumpMaxSeconds,
        'pumpPauseSeconds': pumpPauseSeconds,
        'nightLight': nightLight,
      };

  /// Lê um perfil guardado. Devolve `null` se o registro estiver incompleto.
  static CropProfile? fromJson(Object? json) {
    if (json is! Map) return null;
    final name = json['name'];
    final nums = [
      json['soilMin'],
      json['tempMax'],
      json['pumpMaxSeconds'],
      json['pumpPauseSeconds'],
      json['nightLight'],
    ];
    if (name is! String || name.trim().isEmpty || nums.any((n) => n is! num)) return null;
    return CropProfile(
      name: name,
      soilMin: (nums[0] as num).toDouble(),
      tempMax: (nums[1] as num).toDouble(),
      pumpMaxSeconds: (nums[2] as num).toDouble(),
      pumpPauseSeconds: (nums[3] as num).toDouble(),
      nightLight: (nums[4] as num).toDouble(),
      isCustom: true,
    );
  }
}
