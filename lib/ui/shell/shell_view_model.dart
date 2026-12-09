import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../config/supabase_config.dart';
import '../../data/repositories/greenhouse_repository.dart';
import '../../data/repositories/profile_repository.dart';
import '../../data/services/local_storage.dart';
import '../../domain/use_cases/automation_use_case.dart';
import '../../domain/models/control_state.dart';
import '../../domain/models/sensor_reading.dart';
import '../../domain/models/test_scenario.dart';
import '../../utils/result.dart';
import '../core/widgets.dart';
import '../parts/part_models.dart';

enum AppTab { dash, manual, auto, voice, parts }

/// Aviso que aparece no alto da tela (o `#ntf` da web).
class NoticeData {
  const NoticeData({required this.title, this.text, this.kind = NoticeKind.info, this.icon, this.meta, this.opensMissions = false});
  final String title;
  final String? text;
  final NoticeKind kind;
  final String? icon;

  /// Texto pequeno à direita (nas missões, o "2/6").
  final String? meta;

  /// Tocar no aviso abre a janela de missões (aviso de "Missão concluída").
  final bool opensMissions;
}

/// Uma missão do primeiro acesso (as seis da web, mais "modo de testes" e "segurar Voz").
class Mission {
  const Mission(this.id, this.icon, this.title, this.hint, this.goTo);
  final String id;
  final String icon;
  final String title;
  final String hint;

  /// Aba para onde o toque na missão leva.
  final AppTab goTo;
}

const missionList = <Mission>[
  Mission('door', 'door', 'Abra a porta', 'Com o modo Manual ligado, toque na porta ou use a aba Controles.', AppTab.manual),
  Mission('fan', 'fan', 'Ligue o cooler', 'Com o modo Manual ligado, ligue o cooler na aba Controles e veja o ar circular.', AppTab.manual),
  Mission('quick', 'pump', 'Faça uma rega rápida', 'Em Controles, toque em Regar, na Irrigação rápida.', AppTab.manual),
  Mission('auto', 'sliders', 'Assuma o controle', 'Na aba Controles, toque em Assumir controle. O app abre no Automático.', AppTab.manual),
  Mission('voice', 'mic', 'Dê um comando de voz', 'Na aba Voz, toque no microfone ou num comando.', AppTab.voice),
  Mission('hold', 'mic', 'Segure Voz para falar', 'Em qualquer aba, segure o dedo sobre o ícone Voz até ele crescer e fale, sem sair da tela.', AppTab.dash),
  Mission('test', 'flask', 'Use o modo de testes', 'Toque 7 vezes no título do app para liberar o modo desenvolvedor, depois em Automático ligue Simular leituras.', AppTab.auto),
  Mission('part', 'cube', 'Conheça uma peça', 'Na aba Peças, toque numa peça para ver os detalhes.', AppTab.parts),
];

/// ViewModel da "casca" do app: aba atual, painel expandido, botões da cena 3D,
/// peça selecionada, avisos e a conversa com a página 3D (WebView).
///
/// A página 3D só desenha. Quem manda no estado (bomba, cooler, janela...) é o
/// [GreenhouseRepository]; este ViewModel só repassa o estado para a cena e traduz
/// toques na cena em comandos para o repositório.
class ShellViewModel extends ChangeNotifier {
  ShellViewModel({
    required GreenhouseRepository greenhouse,
    required ProfileRepository profiles,
    required AutomationUseCase automation,
    required LocalStorage storage,
  })  : _greenhouse = greenhouse,
        _profiles = profiles,
        _automation = automation,
        _storage = storage {
    _lastLogged = greenhouse.state;
    devMode = storage.devMode;
    _missions.addAll(storage.readMissions());
    _lastFault = automation.safety.soilSensorFault;
    _subs = [
      greenhouse.stateStream.listen((s) {
        _logWrites(s);
        _pushState();
        checkMissions();
      }),
      greenhouse.testStream.listen((_) => notifyListeners()),
      automation.safetyStream.listen((_) => notifyListeners()),
      automation.safetyStream.listen((st) {
        if (st.soilSensorFault != _lastFault) {
          _lastFault = st.soilSensorFault;
          _addWrite('falhaSensorSolo', st.soilSensorFault);
          notifyListeners();
        }
      }),
      greenhouse.readings.listen((r) {
        final lvl = r.waterLevel.round();
        if (lvl != _lastLevel) _pushState();
      }),
    ];
  }

  final GreenhouseRepository _greenhouse;
  final ProfileRepository _profiles;
  final AutomationUseCase _automation;
  final LocalStorage _storage;
  late final List<StreamSubscription<Object?>> _subs;
  bool _lastFault = false;

  AppTab tab = AppTab.dash;
  bool expanded = false;
  // Padrão ao abrir: raio-X (olho) e fios ligados; o modelo começa parado.
  bool xray = true;
  bool wires = true;
  bool spin = false;
  bool lidOpen = false;
  String? selectedPart;
  NoticeData? notice;
  Timer? _noticeTimer;

  // ---- ponte com a cena ----
  final _scripts = StreamController<String>.broadcast();

  /// Comandos em JavaScript que a View da cena executa dentro do WebView.
  Stream<String> get scripts => _scripts.stream;
  bool _sceneReady = false;
  int _lastLevel = -1;
  double _panelH = 0;

  bool get isDash => tab == AppTab.dash;
  PartLive get live {
    final s = _greenhouse.state;
    return PartLive(door: s.windowAngle > 10, lid: lidOpen, fan: s.fanOn, pump: s.pumpOn, angle: s.windowAngle);
  }

  // ---------- modo desenvolvedor (7 toques no título) ----------
  bool devMode = false;
  int _titleTaps = 0;
  DateTime _lastTitleTap = DateTime.fromMillisecondsSinceEpoch(0);

  /// Toque no título "R2-CORN2". 7 toques seguidos (até 1,5 s entre eles) ligam
  /// ou desligam o modo desenvolvedor, que mostra o modo de testes na aba Auto.
  void tapTitle() {
    final now = DateTime.now();
    _titleTaps = now.difference(_lastTitleTap).inMilliseconds > 1500 ? 1 : _titleTaps + 1;
    _lastTitleTap = now;
    if (_titleTaps >= 7) {
      _titleTaps = 0;
      devMode = !devMode;
      _storage.setDevMode(devMode);
      if (!devMode && testActive) setTestActive(false);
      notifyListeners();
      toast(
        devMode ? 'Modo desenvolvedor ativado. O modo de testes está em Automático.' : 'Modo desenvolvedor desativado.',
        kind: devMode ? NoticeKind.ok : NoticeKind.info,
      );
    } else if (_titleTaps >= 4) {
      toast('Faltam ${7 - _titleTaps} toques para o modo desenvolvedor.');
    }
  }

  // ---------- modo de testes ----------
  ValueListenable<bool> get connection => _greenhouse.connection;
  bool get testActive => _greenhouse.testActive;
  bool get soilStuck => _greenhouse.soilStuck;
  bool get soilFault => _automation.safety.soilSensorFault;
  bool get tempFault => _automation.safety.tempSensorFault;

  void confirmTempSensor() {
    _automation.releaseTempSensor();
    notifyListeners();
  }

  /// "Sensor verificado": a pessoa conferiu ou trocou a sonda de solo.
  void confirmSoilSensor() {
    _automation.releasePump();
    notifyListeners();
  }

  /// Sobe a cada peça escolhida: a tela usa isso para rolar o painel até a descrição.
  int partFocusTick = 0;
  SensorReading get reading => _greenhouse.latestReading;
  Stream<SensorReading> get readings => _greenhouse.readings;

  void setTestActive(bool on) {
    _greenhouse.setTestActive(on);
    if (on) mission('test');
    notifyListeners();
  }

  void setTestValue(String key, double v) {
    mission('test');
    _greenhouse.setTestValues(TestValues(
      temperature: key == 'temp' ? v : null,
      humidity: key == 'hum' ? v : null,
      soil: key == 'soil' ? v : null,
      light: key == 'light' ? v : null,
      level: key == 'level' ? v : null,
    ));
  }

  void applyScenario(TestScenario sc) {
    mission('test');
    if (sc.reset) {
      _automation.releasePump();
      _automation.releaseTempSensor();
    }
    _greenhouse.applyScenario(sc);
    notifyListeners();
  }

  // ---------- missões ----------
  final Map<String, bool> _missions = {};

  int get missionsDone => missionList.where((m) => _missions[m.id] == true).length;
  bool isMissionDone(String id) => _missions[id] == true;
  bool get allMissionsDone => missionsDone == missionList.length;

  /// A bolinha "Missões n/6" some quando tudo foi feito e a pessoa já viu o fim.
  bool get missionsPillVisible => !(allMissionsDone && _missions['_seenAll'] == true);
  bool get welcomePending => _missions['_welcomed'] != true;

  /// Chamado quando a janela de missões fecha.
  void closeMissions() {
    _missions['_welcomed'] = true;
    if (allMissionsDone) _missions['_seenAll'] = true;
    _storage.saveMissions(_missions);
    notifyListeners();
  }

  /// Marca uma missão como feita (só na primeira vez) e avisa.
  void mission(String id) {
    if (_missions[id] == true) return;
    final m = missionList.where((x) => x.id == id).firstOrNull;
    if (m == null) return;
    _missions[id] = true;
    _storage.saveMissions(_missions);
    show(
      NoticeData(
        title: allMissionsDone ? 'Missões completas' : 'Missão concluída',
        text: '${m.title} · toque para ver as missões',
        kind: NoticeKind.ok,
        meta: '$missionsDone/${missionList.length}',
        opensMissions: true,
      ),
      duration: const Duration(milliseconds: 3800),
    );
  }

  /// Confere as missões que dependem do estado (porta, cooler, rega, modo, peça).
  void checkMissions() {
    final s = _greenhouse.state;
    if (s.windowAngle >= 90) mission('door');
    if (s.fanOn) mission('fan');
    if (s.quickIrrigation) mission('quick');
    if (!s.isAutomatic) mission('auto');
    if (selectedPart != null) mission('part');
  }

  // ---------- navegação ----------
  void setTab(AppTab next) {
    if (next == tab) return;
    tab = next;
    if (next == AppTab.dash) {
      // Tocar em Painel faz o mesmo que o botão "Vista inicial".
      expanded = false;
      selectedPart = null;
      _js('goHome()');
    }
    notifyListeners();
    _pushLayout();
  }

  void toggleExpanded() {
    expanded = !expanded;
    notifyListeners();
  }

  void setExpanded(bool value) {
    if (expanded == value) return;
    expanded = value;
    notifyListeners();
  }

  // ---------- botões laterais da cena ----------
  void toggleXray() {
    xray = !xray;
    _js('setXray($xray)');
    notifyListeners();
  }

  void toggleWires() {
    wires = !wires;
    _js('setWires($wires)');
    notifyListeners();
  }

  void toggleSpin() {
    spin = !spin;
    _js('setSpin($spin)');
    notifyListeners();
  }

  /// Pausa ou retoma o desenho da cena 3D (pausada enquanto uma folha cobre a tela).
  void setScenePaused(bool paused) => _js('setPaused($paused)');

  void goHome() {
    selectedPart = null;
    _js('goHome()');
    notifyListeners();
  }

  // ---------- peças ----------
  /// Escolhe uma peça (lista, linha de controle...). A câmera voa até ela.
  void selectPart(String? id, {bool openTab = false}) {
    selectedPart = id;
    if (id != null) partFocusTick++;
    if (id != null && _inner.contains(id)) lidOpen = true;
    _js('selectPart(${jsonEncode(id)}, true)');
    if (id != null && openTab) tab = AppTab.parts;
    checkMissions();
    notifyListeners();
    _pushState();
    _pushLayout();
  }

  static const _inner = ['mcu', 'rele', 'lm2596', 'modsolo', 'protoboard', 'baterias'];

  /// Ações dos botões da peça e toques na cena: 'door', 'fan', 'pump', 'lid'.
  Future<void> toggle(String key) async {
    if (key == 'lid') {
      lidOpen = !lidOpen;
      notifyListeners();
      _pushState();
      return;
    }
    final s = _greenhouse.state;
    if (s.isAutomatic) {
      toast('Modo automático ativo. Mude para manual para comandar.');
      return;
    }
    if (s.maxVentilation && (key == 'fan' || key == 'door')) {
      toast('Ventilação máxima ativa. Desligue-a para comandar.');
      return;
    }
    final Result<void> result = switch (key) {
      'door' => await _greenhouse.setWindowAngle(s.windowAngle > 10 ? 0 : 180),
      'fan' => await _greenhouse.setFan(!s.fanOn),
      'pump' => await _greenhouse.setPump(!s.pumpOn),
      _ => const Ok<void>(null),
    };
    if (result is Failure<void>) toast(result.error.toString(), kind: NoticeKind.warn);
  }

  // ---------- dados no Supabase ----------
  late ControlState _lastLogged;
  final List<({DateTime time, String key, Object value})> _writes = [];

  /// Últimas escritas que o app fez na linha da tabela (mais nova primeiro).
  List<({DateTime time, String key, Object value})> get writes => List.unmodifiable(_writes.take(8));

  /// Até 40 eventos, usados pelo "O que o app fez" do modo de testes.
  List<({DateTime time, String key, Object value})> get events => List.unmodifiable(_writes);

  int _writeSeq = 0;

  void _addWrite(String k, Object v) {
    _writeSeq++;
    _writes.insert(0, (time: DateTime.now(), key: k, value: v));
    if (_writes.length > 40) _writes.removeLast();
  }

  void _logWrites(ControlState s) {
    final old = _lastLogged;
    final before = _writeSeq;
    void add(String k, Object v) => _addWrite(k, v);

    if (s.mode != old.mode) add('modoOperacao', s.isAutomatic ? 'automatico' : 'manual');
    if (s.pumpOn != old.pumpOn) add('bomba', s.pumpOn);
    if (s.fanOn != old.fanOn) add('cooler', s.fanOn);
    if (s.windowAngle.round() != old.windowAngle.round()) add('anguloJanela', s.windowAngle.round());
    if (s.quickIrrigation != old.quickIrrigation) add('irrigacaoRapida', s.quickIrrigation);
    if (s.maxVentilation != old.maxVentilation) add('ventilacaoMaxima', s.maxVentilation);
    if (s.ecoMode != old.ecoMode) add('modoEconomico', s.ecoMode);
    _lastLogged = s;
    if (before != _writeSeq) notifyListeners();
  }

  /// A linha da tabela `estufa` como o app a lê e escreve (mesmos nomes de campos da web).
  /// Colunas da linha da tabela `estufa` (nome real da coluna -> valor).
  Map<String, Object> get supabaseRow {
    final s = _greenhouse.state;
    final r = _greenhouse.latestReading;
    final p = _profiles.current;
    final doc = <String, Object>{
      'modoOperacao': s.isAutomatic ? 'automatico' : 'manual',
      'bomba': s.pumpOn,
      'cooler': s.fanOn,
      'anguloJanela': s.windowAngle.round(),
      'irrigacaoRapida': s.quickIrrigation,
      'ventilacaoMaxima': s.maxVentilation,
      'modoEconomico': s.ecoMode,
      'limiteUmidadeSoloMin': p.soilMin.round(),
      'limiteTemperaturaMax': p.tempMax,
      'tempoMaximoRegaSeg': p.pumpMaxSeconds.round(),
      'pausaEntreRegasSeg': p.pumpPauseSeconds.round(),
      'limiteLuminosidadeNoturno': p.nightLight.round(),
      'falhaSensorSolo': _automation.safety.soilSensorFault,
      'falhaSensorTemp': _automation.safety.tempSensorFault,
      'temperaturaAtual': double.parse(r.temperature.toStringAsFixed(1)),
      'umidadeArAtual': r.humidity.round(),
      'umidadeSoloAtual': r.soilMoisture.round(),
      'luminosidadeAtual': r.light.round(),
      'reservatorioBaixo': r.waterLevel < AutomationUseCase.reservoirWarn,
      'nivelReservatorio': r.waterLevel.round(),
      'nivelBateria': r.batteryLevel?.round() ?? 'null',
    };
    return {for (final e in doc.entries) SupabaseConfig.column(e.key): e.value};
  }

  // ---------- avisos ----------
  /// Mostra um aviso. Como na web, "Título. Texto" vira título + texto.
  void toast(String message, {NoticeKind kind = NoticeKind.info}) {
    final i = message.indexOf('. ');
    if (i > 0 && i < message.length - 2) {
      show(NoticeData(title: message.substring(0, i), text: message.substring(i + 2), kind: kind));
    } else {
      show(NoticeData(title: message.replaceAll(RegExp(r'\.$'), ''), kind: kind));
    }
  }

  void show(NoticeData data, {Duration duration = const Duration(milliseconds: 2800)}) {
    notice = data;
    _noticeTimer?.cancel();
    _noticeTimer = Timer(duration, () {
      notice = null;
      notifyListeners();
    });
    notifyListeners();
  }

  // ---------- mensagens vindas da cena ----------
  void onSceneMessage(String raw) {
    final Map<String, dynamic> m;
    try {
      m = jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      return;
    }
    switch (m['type']) {
      case 'error':
        debugPrint('Cena 3D: erro de JavaScript: ${m['msg']}');
      case 'ready':
        if (m['webgl'] == false) {
          toast('3D indisponível. Este aparelho ou emulador não liga o WebGL. Os controles continuam funcionando.', kind: NoticeKind.warn);
        }
        _sceneReady = true;
        _js('setXray($xray); setWires($wires); setSpin($spin)');
        _pushState();
        _pushLayout(force: true);
      case 'tap':
        final id = m['id'] as String?;
        if (id == 'porta') {
          toggle('door');
        } else if (id == 'cooler') {
          toggle('fan');
        } else if (id == 'bomba' || id == 'cano') {
          toggle('pump');
        } else if (id == 'caixa' && m['lid'] == true) {
          toggle('lid');
        }
      case 'select':
        final id = m['id'] as String?;
        selectedPart = id;
        if (id != null && _inner.contains(id)) lidOpen = true;
        // Tocar numa peça no modelo leva para a aba Peças (como na web).
        if (id != null && m['fromCanvas'] == true) {
          tab = AppTab.parts;
          _pushLayout();
        }
        checkMissions();
        notifyListeners();
        _pushState();
      case 'lid':
        lidOpen = m['open'] == true;
        notifyListeners();
        _pushState();
    }
  }

  /// A View avisa a altura do painel para a cena deslocar o enquadramento.
  void setPanelHeight(double h) {
    if ((h - _panelH).abs() < 2) return;
    _panelH = h;
    _pushLayout();
  }

  // ---------- enviar para a cena ----------
  void _pushState() {
    if (!_sceneReady) return;
    final ControlState s = _greenhouse.state;
    final SensorReading r = _greenhouse.latestReading;
    _lastLevel = r.waterLevel.round();
    _js('applyState(${jsonEncode({
          'angle': s.windowAngle,
          'fan': s.fanOn,
          'pump': s.pumpOn,
          'lid': lidOpen,
          'eco': s.ecoMode,
          'lvl': r.waterLevel,
        })})');
  }

  void _pushLayout({bool force = false}) {
    if (!_sceneReady && !force) return;
    _js('setLayout(${jsonEncode({'dash': isDash, 'panelH': _panelH, 'parts': tab == AppTab.parts})})');
  }

  void _js(String code) {
    if (!_scripts.isClosed) _scripts.add(code);
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    _noticeTimer?.cancel();
    _scripts.close();
    super.dispose();
  }
}
