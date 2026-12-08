import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../data/repositories/greenhouse_repository.dart';
import '../../domain/models/control_state.dart';
import '../../utils/command.dart';
import '../../utils/result.dart';

/// ViewModel da aba Controles: comandos manuais de bomba, cooler e janela.
class ControlsViewModel extends ChangeNotifier {
  ControlsViewModel({required GreenhouseRepository greenhouse})
      : _greenhouse = greenhouse {
    _state = greenhouse.state;

    setPump = Command1<void, bool>((on) => _report(_greenhouse.setPump(on)));
    setFan = Command1<void, bool>((on) => _report(_greenhouse.setFan(on)));
    setWindow = Command1<void, double>((angle) => _report(_greenhouse.setWindowAngle(angle)));
    setMaxVentilation =
        Command1<void, bool>((on) => _report(_greenhouse.setMaxVentilation(on)));
    setEco = Command1<void, bool>((on) => _report(_greenhouse.setEco(on)));
    quickIrrigation = Command0<void>(() => _report(_greenhouse.startQuickIrrigation()));
    takeControl =
        Command0<void>(() => _report(_greenhouse.setMode(OperationMode.manual)));

    _sub = greenhouse.stateStream.listen((s) {
      _state = s;
      notifyListeners();
    });
  }

  final GreenhouseRepository _greenhouse;
  late final StreamSubscription<ControlState> _sub;
  late ControlState _state;

  String? message;

  late final Command1<void, bool> setPump;
  late final Command1<void, bool> setFan;
  late final Command1<void, double> setWindow;
  late final Command1<void, bool> setMaxVentilation;
  late final Command1<void, bool> setEco;
  late final Command0<void> quickIrrigation;
  late final Command0<void> takeControl;

  ControlState get state => _state;

  /// Bomba, cooler e janela só podem ser mexidos no modo manual
  /// e fora da ventilação máxima.
  bool get actuatorsEnabled => !_state.isAutomatic && !_state.maxVentilation;

  Future<Result<void>> _report(Future<Result<void>> future) async {
    final result = await future;
    if (result is Failure<void>) {
      message = result.error.toString();
      notifyListeners();
    }
    return result;
  }

  void clearMessage() => message = null;

  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }
}
