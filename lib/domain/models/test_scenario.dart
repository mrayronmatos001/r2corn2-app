/// Valores que o modo de testes pode mudar nas leituras. O que for `null`
/// continua como está.
class TestValues {
  const TestValues({this.temperature, this.humidity, this.soil, this.light, this.level});

  final double? temperature;
  final double? humidity;
  final double? soil;
  final double? light;
  final double? level;
}

/// Um cenário pronto do modo de testes (os botões "Calor", "Solo seco"...).
class TestScenario {
  const TestScenario(this.name, this.values, {this.soilStuck = false, this.tempStuck = false, this.reset = false, this.hint = ''});

  final String name;

  /// Frase curta que diz o que o cenário faz (aparece no botão).
  final String hint;
  final TestValues values;

  /// A bomba liga, mas o solo "não sobe" (simula a sonda do solo travada).
  final bool soilStuck;

  /// O sensor de temperatura "trava": o cooler liga, mas a leitura não cai.
  final bool tempStuck;

  /// Também limpa a falha do sensor de solo e a pausa entre regas.
  final bool reset;
}

/// Mesmos cenários e valores do protótipo web.
const testScenarios = <TestScenario>[
  TestScenario('Calor', TestValues(temperature: 36), hint: 'Temperatura 36 °C'),
  TestScenario('Solo seco', TestValues(soil: 30), hint: 'Solo em 30 %'),
  TestScenario('Sensor do solo travado', TestValues(soil: 30), soilStuck: true, hint: 'A rega não surte efeito'),
  TestScenario('Sensor de temperatura travado', TestValues(temperature: 36), tempStuck: true, hint: 'O cooler não esfria'),
  TestScenario('Reservatório baixo', TestValues(level: 12), hint: 'Água em 12 %'),
  TestScenario('Escuro', TestValues(light: 4), hint: 'Luz em 4 %'),
  TestScenario('Tudo normal', TestValues(temperature: 28.4, humidity: 71, soil: 46, light: 68, level: 92), reset: true, hint: 'Volta ao normal e limpa as falhas'),
];
