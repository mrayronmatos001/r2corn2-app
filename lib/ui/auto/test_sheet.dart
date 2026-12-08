import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../domain/models/sensor_reading.dart';
import '../../domain/models/test_scenario.dart';
import '../core/app_icon.dart';
import '../core/app_theme.dart';
import '../core/sheet.dart';
import '../core/glass.dart';
import '../core/widgets.dart';
import '../shell/shell_view_model.dart';

/// Folha "Modo de testes" (o `#tstm` da web): congela as leituras nos valores
/// que você escolher para ver o modo automático reagir.
Future<void> showTestSheet(BuildContext context, ShellViewModel shell) {
  return showAppSheet<void>(
    context,
    pauseScene: false, // no teste dá para ver a cena reagir atrás da folha
    builder: (_) => SheetFrame(child: _TestSheet(shell: shell)),
  );
}

/// Um slider do teste: chave usada no ViewModel, ícone, título, faixa e formato.
class _Spec {
  const _Spec(this.key, this.icon, this.title, this.min, this.max, this.divisions, this.left, this.right, this.fmt);
  final String key;
  final String icon;
  final String title;
  final double min;
  final double max;
  final int divisions;
  final String left;
  final String right;
  final String Function(double) fmt;

  double read(SensorReading r) => switch (key) {
        'temp' => r.temperature,
        'hum' => r.humidity,
        'soil' => r.soilMoisture,
        'light' => r.light,
        _ => r.waterLevel,
      };
}

String _pct(double v) => '${v.round()} %';

final _specs = <_Spec>[
  _Spec('temp', 'temp', 'Temperatura do ar', 15, 45, 60, '15 °C', '45 °C', (v) => '${v.toStringAsFixed(1).replaceAll('.', ',')} °C'),
  _Spec('hum', 'drop', 'Umidade do ar', 0, 100, 100, '0 %', '100 %', _pct),
  _Spec('soil', 'leaf', 'Umidade do solo', 0, 100, 100, '0 %', '100 %', _pct),
  _Spec('light', 'sun', 'Luminosidade', 0, 100, 100, '0 %', '100 %', _pct),
  _Spec('level', 'waves', 'Nível de água', 0, 100, 100, '0 %', '100 %', _pct),
];

/// Texto amigável de cada escrita (o `evText` da web). `null` = não mostrar.
String? _eventText(String key, Object v) {
  switch (key) {
    case 'bomba':
      return 'Bomba ${v == true ? 'ligada' : 'desligada'}';
    case 'cooler':
      return 'Cooler ${v == true ? 'ligado' : 'desligado'}';
    case 'anguloJanela':
      return 'Janela em $v°';
    case 'modoOperacao':
      return 'Modo ${v == 'automatico' ? 'automático' : 'manual'}';
    case 'falhaSensorSolo':
      return v == true ? 'Possível falha no sensor de solo' : 'Bomba liberada depois da falha';
    case 'irrigacaoRapida':
      return v == true ? 'Irrigação rápida iniciada' : 'Irrigação rápida terminada';
    case 'ventilacaoMaxima':
      return 'Ventilação máxima ${v == true ? 'ligada' : 'desligada'}';
    case 'modoEconomico':
      return 'Modo econômico ${v == true ? 'ligado' : 'desligado'}';
  }
  return null;
}

String _two(int v) => v.toString().padLeft(2, '0');

class _TestSheet extends StatefulWidget {
  const _TestSheet({required this.shell});
  final ShellViewModel shell;

  @override
  State<_TestSheet> createState() => _TestSheetState();
}

class _TestSheetState extends State<_TestSheet> {
  // Um ValueNotifier por slider: ao arrastar, só aquele slider é redesenhado
  // (antes a folha inteira, com o vidro borrado, era refeita a cada pixel).
  late final Map<String, ValueNotifier<double>> _vals = {
    for (final sp in _specs) sp.key: ValueNotifier<double>(sp.read(widget.shell.reading).clamp(sp.min, sp.max).toDouble()),
  };
  final Map<String, double> _pending = {};
  bool _infoOpen = false;
  String? _active; // último cenário aplicado (fica destacado até mexer num slider)
  Timer? _flush;

  @override
  void dispose() {
    _flush?.cancel();
    _sendPending();
    for (final n in _vals.values) {
      n.dispose();
    }
    super.dispose();
  }

  /// Manda ao simulador no máximo ~20 vezes por segundo (cada envio faz o app
  /// inteiro e a cena 3D se atualizarem), mas sempre o último valor.
  void _send(String key, double v) {
    _pending[key] = v;
    _flush ??= Timer(const Duration(milliseconds: 50), () {
      _flush = null;
      _sendPending();
    });
  }

  void _sendPending() {
    final items = Map<String, double>.of(_pending);
    _pending.clear();
    items.forEach(widget.shell.setTestValue);
  }

  void _syncFromReading() {
    final r = widget.shell.reading;
    for (final sp in _specs) {
      _vals[sp.key]!.value = sp.read(r).clamp(sp.min, sp.max).toDouble();
    }
  }

  @override
  Widget build(BuildContext context) {
    final shell = widget.shell;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      const SheetHeader(title: 'Modo de testes'),
      // Cenários rápidos: fixos no topo (não rolam) e grandes, fáceis de tocar.
      Padding(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 0),
        child: _ScenarioGrid(active: _active, onPick: _scenario),
      ),
      Flexible(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
          child: ListenableBuilder(
            listenable: shell,
            builder: (context, _) {
              final on = shell.testActive;
              return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                GRow(
                  icon: 'flask',
                  title: 'Leituras manuais',
                  sub: on ? 'Ligado' : 'Desligado',
                  on: on,
                  onSwitch: () => _toggle(!on),
                  onTap: () => _toggle(!on),
                ),
                // Em vez de um parágrafo fixo, um "i" que mostra a explicação ao toque.
                _InfoRow(
                  open: _infoOpen,
                  onTap: () => setState(() => _infoOpen = !_infoOpen),
                ),
                AnimatedOpacity(
                  duration: const Duration(milliseconds: 200),
                  opacity: on ? 1 : .55,
                  child: IgnorePointer(
                    ignoring: !on,
                    child: Glass(
                      child: Column(children: [
                        for (var i = 0; i < _specs.length; i++) ...[
                          if (i > 0) Container(height: 1, color: AppColors.line),
                          _slider(_specs[i]),
                        ],
                      ]),
                    ),
                  ),
                ),
                const SectionLabel('O que o app fez'),
                _eventList(shell),
              ]);
            },
          ),
        ),
      ),
    ]);
  }

  void _toggle(bool on) {
    widget.shell.setTestActive(on);
    if (on) _syncFromReading();
  }

  Widget _slider(_Spec sp) {
    return ValueListenableBuilder<double>(
      valueListenable: _vals[sp.key]!,
      builder: (context, v, _) => LimitBlock(
        icon: sp.icon,
        title: sp.title,
        valueText: sp.fmt(v),
        value: v,
        min: sp.min,
        max: sp.max,
        divisions: sp.divisions,
        leftLabel: sp.left,
        rightLabel: sp.right,
        onChanged: (x) {
          _vals[sp.key]!.value = x; // o slider responde na hora
          if (_active != null) setState(() => _active = null);
          _send(sp.key, x); // e o simulador recebe sem sobrecarregar
        },
        onChangeEnd: (x) {
          _vals[sp.key]!.value = x;
          _flush?.cancel();
          _flush = null;
          _pending[sp.key] = x;
          _sendPending();
        },
      ),
    );
  }

  void _scenario(TestScenario sc) {
    widget.shell.applyScenario(sc);
    _syncFromReading();
    setState(() => _active = sc.name);
  }

  Widget _eventList(ShellViewModel shell) {
    final rows = <Widget>[];
    for (final e in shell.events) {
      final text = _eventText(e.key, e.value);
      if (text == null) continue;
      final t = e.time;
      rows.add(Container(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
        decoration: BoxDecoration(border: rows.isEmpty ? null : const Border(top: BorderSide(color: AppColors.line))),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${_two(t.hour)}:${_two(t.minute)}:${_two(t.second)}', style: AppText.mono(12, color: const Color(0xFF6F6F78))),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: AppText.mono(12, w: FontWeight.w500))),
        ]),
      ));
      if (rows.length == 8) break;
    }
    if (rows.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
        child: Text('Nada ainda. Mude uma leitura ou use um cenário.', style: AppText.mono(12, color: AppColors.muted)),
      );
    }
    return Column(children: rows);
  }
}

/// Ícone de cada cenário rápido.
const _scenarioIcons = {
  'Calor': 'temp',
  'Solo seco': 'leaf',
  'Sensor do solo travado': 'warn',
  'Sensor de temperatura travado': 'warn',
  'Reservatório baixo': 'waves',
  'Escuro': 'sun',
  'Tudo normal': 'check',
};

/// Grade 2 x N de botões grandes (altura mínima 56; o texto quebra em vez de virar "...") com o nome e uma dica do que o cenário faz.
class _ScenarioGrid extends StatelessWidget {
  const _ScenarioGrid({required this.active, required this.onPick});
  final String? active;
  final ValueChanged<TestScenario> onPick;

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text('CENÁRIOS RÁPIDOS', style: AppText.mono(11, w: FontWeight.w500, color: AppColors.muted, spacing: 1.1)),
      ),
      for (var i = 0; i < testScenarios.length; i += 2)
        Padding(
          padding: EdgeInsets.only(bottom: i + 2 < testScenarios.length ? 8 : 0),
          child: IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(child: _ScenarioButton(sc: testScenarios[i], selected: active == testScenarios[i].name, onTap: () => onPick(testScenarios[i]))),
            // Se sobrar um cenário sozinho na última linha, ele ocupa a linha toda.
            if (i + 1 < testScenarios.length) ...[
              const SizedBox(width: 8),
              Expanded(child: _ScenarioButton(sc: testScenarios[i + 1], selected: active == testScenarios[i + 1].name, onTap: () => onPick(testScenarios[i + 1]))),
            ],
          ])),
        ),
    ]);
  }
}

class _ScenarioButton extends StatelessWidget {
  const _ScenarioButton({required this.sc, required this.selected, required this.onTap});
  final TestScenario sc;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final warn = sc.soilStuck || sc.tempStuck;
    final tone = selected ? AppColors.blue2 : (warn ? AppColors.warn : Colors.white);
    return Semantics(
      button: true,
      selected: selected,
      label: '${sc.name}. ${sc.hint}',
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: PressScale(
          child: Container(
            constraints: const BoxConstraints(minHeight: 56),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: selected ? const Color(0x612C6FE0) : AppColors.rowGlass,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: selected ? AppColors.blue2 : const Color(0x1AFFFFFF)),
            ),
            child: Row(children: [
              AppIcon(_scenarioIcons[sc.name] ?? 'flask', size: 20, color: tone),
              const SizedBox(width: 10),
              Expanded(
                child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(sc.name, style: AppText.sans(13.5, w: FontWeight.w600, height: 1.15)),
                  if (sc.hint.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(sc.hint, style: AppText.sans(11.5, color: AppColors.muted, height: 1.1)),
                  ],
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Linha "Valores das leituras" com o círculo "i": ao tocar, abre a explicação do modo de testes.
class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.open, required this.onTap});
  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Expanded(child: Text('VALORES DAS LEITURAS', style: AppText.mono(11, w: FontWeight.w500, color: AppColors.muted, spacing: 1.1))),
        Semantics(
          button: true,
          expanded: open,
          label: 'Como funciona o modo de testes',
          excludeSemantics: true,
          onTap: onTap,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              HapticFeedback.selectionClick();
              onTap();
            },
            child: SizedBox(
              width: 44,
              height: 44,
              child: Center(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: open ? AppColors.blue : Colors.transparent,
                    border: Border.all(color: open ? AppColors.blue2 : const Color(0x66FFFFFF), width: 1.5),
                  ),
                  alignment: Alignment.center,
                  child: Text('i', style: AppText.sans(14, w: FontWeight.w700, height: 1)),
                ),
              ),
            ),
          ),
        ),
      ]),
      AnimatedSize(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        alignment: Alignment.topCenter,
        child: open
            ? const Notice(
                inline: true,
                icon: 'info',
                title: 'Como funciona',
                text: 'Ligado, as leituras partem dos valores abaixo e deixam de variar sozinhas. '
                    'Os atuadores continuam agindo: o cooler esfria, a bomba molha. '
                    'Os cenários rápidos, no topo, já ligam o teste e ajustam os valores por você.',
              )
            : const SizedBox(width: double.infinity),
      ),
    ]);
  }
}
