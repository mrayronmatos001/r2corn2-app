import 'dart:async';

import 'package:estufa_r2_corn2/data/repositories/greenhouse_repository.dart';
import 'package:estufa_r2_corn2/data/repositories/profile_repository.dart';
import 'package:estufa_r2_corn2/data/services/greenhouse_service.dart';
import 'package:estufa_r2_corn2/domain/models/control_state.dart';
import 'package:estufa_r2_corn2/domain/models/crop_profile.dart';
import 'package:estufa_r2_corn2/domain/models/sensor_reading.dart';
import 'package:estufa_r2_corn2/domain/use_cases/automation_use_case.dart';
import 'package:flutter_test/flutter_test.dart';

/// Serviço falso para os testes: não tem relógio nem sensores de verdade.
/// Isso só é possível porque o app depende da classe abstrata
/// GreenhouseService (e não de uma implementação concreta).
class FakeGreenhouseService extends GreenhouseService {
  final _controller = StreamController<SensorReading>.broadcast();

  @override
  Stream<SensorReading> get readings => _controller.stream;

  @override
  SensorReading get currentReading => _reading(soil: 62);

  @override
  Future<void> writeState(ControlState state) async {}

  @override
  Future<void> writeLimits(CropProfile limits) async {}

  @override
  void dispose() => _controller.close();
}

SensorReading _reading({
  double temp = 25,
  double soil = 62,
  double light = 70,
  double water = 90,
}) {
  return SensorReading(
    temperature: temp,
    humidity: 70,
    soilMoisture: soil,
    light: light,
    waterLevel: water,
  );
}

void main() {
  late GreenhouseRepository greenhouse;
  late ProfileRepository profiles;
  late AutomationUseCase useCase;

  setUp(() {
    final service = FakeGreenhouseService();
    greenhouse = GreenhouseRepository(service: service);
    profiles = ProfileRepository(service: service);
    useCase = AutomationUseCase(greenhouse: greenhouse, profiles: profiles);
  });

  test('liga a bomba quando o solo está abaixo do limite', () {
    useCase.tick(_reading(soil: 40)); // limite do Milho: 55 %
    expect(greenhouse.state.pumpOn, isTrue);
  });

  test('desliga a bomba quando o solo passa do limite com histerese', () {
    useCase.tick(_reading(soil: 40));
    expect(greenhouse.state.pumpOn, isTrue);
    useCase.tick(_reading(soil: 61)); // 55 + 5 = 60
    expect(greenhouse.state.pumpOn, isFalse);
  });

  test('bloqueia a bomba depois de 3 regas sem o solo subir', () {
    profiles.updateLimits(
      profiles.current.copyWith(pumpMaxSeconds: 5, pumpPauseSeconds: 5),
    );
    for (var i = 0; i < 100; i++) {
      useCase.tick(_reading(soil: 40)); // o solo nunca sobe
    }
    expect(useCase.safety.soilSensorFault, isTrue);
    expect(greenhouse.state.pumpOn, isFalse);

    useCase.releasePump();
    expect(useCase.safety.soilSensorFault, isFalse);
  });

  test('cooler liga acima do limite e respeita o tempo mínimo de 20 s', () {
    useCase.tick(_reading(temp: 33)); // limite do Milho: 32 °C
    expect(greenhouse.state.fanOn, isTrue);
    expect(greenhouse.state.windowOpen, isTrue);

    useCase.tick(_reading(temp: 20)); // frio, mas ainda não passaram 20 s
    expect(greenhouse.state.fanOn, isTrue);

    for (var i = 0; i < 25; i++) {
      useCase.tick(_reading(temp: 20));
    }
    expect(greenhouse.state.fanOn, isFalse);
    expect(greenhouse.state.windowOpen, isFalse);
  });

  test('no modo manual o automático não mexe em nada', () async {
    await greenhouse.setMode(OperationMode.manual);
    useCase.tick(_reading(soil: 10, temp: 38));
    expect(greenhouse.state.pumpOn, isFalse);
    expect(greenhouse.state.fanOn, isFalse);
  });

  test('liga o modo econômico quando falta luz', () {
    useCase.tick(_reading(light: 5)); // limite noturno: 15 %
    expect(greenhouse.state.ecoMode, isTrue);
    expect(useCase.safety.nightModeAuto, isTrue);
  });
}
