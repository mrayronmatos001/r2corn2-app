import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/glass.dart';
import '../core/message_listener.dart';
import '../core/widgets.dart';
import '../shell/shell_view_model.dart';
import 'controls_view_model.dart';

/// Aba "Controles": atuadores, janela, funções especiais e visualização 3D.
class ControlsView extends StatelessWidget {
  const ControlsView({super.key});

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<ControlsViewModel>();
    final shell = context.watch<ShellViewModel>();
    final s = vm.state;
    final auto = s.isAutomatic;
    final vlock = auto || s.maxVentilation;
    final angle = s.windowAngle.round();

    return MessageListener(
      message: vm.message,
      onMessage: (m) => shell.toast(m, kind: NoticeKind.warn),
      onShown: vm.clearMessage,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (auto)
          Notice(
            inline: true,
            icon: 'cpu',
            title: 'Automático ligado',
            text: 'O Arduino cuida de bomba, cooler e janela. Para mexer você mesmo, assuma o controle.',
            buttonLabel: 'Assumir controle',
            onButton: vm.takeControl.execute,
          ),
        const SectionLabel('Atuadores', top: 4),
        GRow(
          icon: 'pump',
          title: 'Bomba de água',
          sub: s.pumpOn ? 'Ligada' : 'Desligada',
          on: s.pumpOn,
          disabled: auto,
          onSelect: () => shell.selectPart('bomba'),
          onSwitch: () => vm.setPump.execute(!s.pumpOn),
        ),
        GRow(
          icon: 'fan',
          title: 'Cooler',
          sub: s.fanOn ? 'Ligado' : 'Desligado',
          on: s.fanOn,
          disabled: vlock,
          onSelect: () => shell.selectPart('cooler'),
          onSwitch: () => vm.setFan.execute(!s.fanOn),
        ),
        _WindowCard(angle: angle, locked: vlock, vm: vm),
        const SectionLabel('Funções especiais'),
        GRow(
          icon: 'drop',
          title: 'Irrigação rápida',
          sub: s.quickIrrigation ? 'Regando agora, para sozinha' : 'Rega por 6 s e desliga sozinha',
          on: s.quickIrrigation,
          actionLabel: 'Regar',
          onSelect: () => shell.selectPart('bomba'),
          onAction: s.quickIrrigation ? () => vm.setPump.execute(false) : vm.quickIrrigation.execute,
        ),
        GRow(
          icon: 'wind',
          title: 'Ventilação máxima',
          sub: s.maxVentilation ? 'Cooler ligado e janela a 180°' : 'Cooler ligado e janela toda aberta',
          on: s.maxVentilation,
          onSelect: () => shell.selectPart('cooler'),
          onSwitch: () => vm.setMaxVentilation.execute(!s.maxVentilation),
        ),
        GRow(
          icon: 'moon',
          title: 'Modo econômico / noturno',
          sub: s.ecoMode ? 'Ativo: janela fechada, envio a cada 30 s' : 'Janela fechada e menos envios',
          on: s.ecoMode,
          onSwitch: () => vm.setEco.execute(!s.ecoMode),
        ),
        const SectionLabel('Visualização 3D'),
        GRow(
          icon: 'box',
          title: 'Tampa do circuito',
          sub: shell.lidOpen ? 'Aberta' : 'Fechada',
          on: shell.lidOpen,
          onSelect: () => shell.selectPart('caixa'),
          onSwitch: () => shell.toggle('lid'),
        ),
      ]),
    );
  }
}

/// Cartão da janela: ângulo, slider de 0 a 180 e atalhos Fechar / Meia / Abrir.
class _WindowCard extends StatefulWidget {
  const _WindowCard({required this.angle, required this.locked, required this.vm});
  final int angle;
  final bool locked;
  final ControlsViewModel vm;

  @override
  State<_WindowCard> createState() => _WindowCardState();
}

class _WindowCardState extends State<_WindowCard> {
  double? _drag;

  @override
  Widget build(BuildContext context) {
    final value = _drag ?? widget.angle.toDouble();
    final locked = widget.locked;
    return Opacity(
      opacity: locked ? .5 : 1,
      child: Glass(
        child: LimitBlock(
          icon: 'door',
          title: 'Janela',
          valueText: '${value.round()}°',
          value: value,
          min: 0,
          max: 180,
          divisions: 180,
          leftLabel: 'Fechada',
          rightLabel: 'Aberta',
          enabled: !locked,
          onChanged: (v) {
            setState(() => _drag = v);
            widget.vm.setWindow.execute(v);
          },
          onChangeEnd: (_) => setState(() => _drag = null),
        ).wrapWith(
          footer: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
            child: Row(children: [
              GlassButton(label: 'Fechar', onTap: locked ? null : () => widget.vm.setWindow.execute(0)),
              const SizedBox(width: 8),
              GlassButton(label: 'Meia', onTap: locked ? null : () => widget.vm.setWindow.execute(90)),
              const SizedBox(width: 8),
              GlassButton(label: 'Abrir', onTap: locked ? null : () => widget.vm.setWindow.execute(180)),
            ]),
          ),
        ),
      ),
    );
  }
}

extension on Widget {
  /// Empilha um rodapé embaixo do widget (usado para colocar os botões sob o slider).
  Widget wrapWith({required Widget footer}) => Column(mainAxisSize: MainAxisSize.min, children: [this, footer]);
}
