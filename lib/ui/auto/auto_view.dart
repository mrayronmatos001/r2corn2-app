import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../domain/models/control_state.dart';
import '../../domain/models/crop_profile.dart';
import '../shell/morph.dart';
import '../core/app_icon.dart';
import '../core/app_theme.dart';
import '../core/glass.dart';
import '../core/message_listener.dart';
import '../core/sheet.dart';
import '../core/widgets.dart';
import '../dashboard/dashboard_view_model.dart';
import '../shell/shell_view_model.dart';
import 'auto_view_model.dart';
import 'test_sheet.dart';

const _profileIcons = {'Milho': 'corn', 'Hortaliças': 'sprout'};

/// Aba "Auto": modo, perfil de cultivo, limites e regras de segurança.
class AutoView extends StatelessWidget {
  const AutoView({super.key});

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<AutoViewModel>();
    final shell = context.watch<ShellViewModel>();
    final manual = vm.mode == OperationMode.manual;
    final current = vm.current;
    // Só reconstrói quando o aviso temporário aparece ou some (e não a cada leitura).
    final noTransient = context.select<DashboardViewModel, bool>((d) => d.transientAlert == null);

    return MessageListener(
      message: vm.message,
      onMessage: (m) => shell.toast(m, kind: NoticeKind.warn),
      onShown: vm.clearMessage,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Seg(
          index: manual ? 0 : 1,
          labels: const ['Manual', 'Automático'],
          onChanged: (i) => vm.setMode.execute(i == 0 ? OperationMode.manual : OperationMode.automatic),
        ),
        // Aviso temporário primeiro; o permanente só aparece depois que ele some.
        if (shell.soilFault && noTransient)
          Notice(
            inline: true,
            kind: NoticeKind.warn,
            title: 'Possível falha no sensor de solo',
            text: 'A bomba regou várias vezes e o solo não subiu. Ela fica bloqueada no automático até você verificar ou trocar o sensor. '
                'No modo Manual ainda dá para regar à mão.',
            buttonLabel: 'Sensor verificado',
            onButton: shell.confirmSoilSensor,
          ),
        if (shell.tempFault && noTransient)
          Notice(
            inline: true,
            kind: NoticeKind.warn,
            title: 'Possível falha no sensor de temperatura',
            text: 'O cooler ligou, a janela abriu e a temperatura não caiu em 3 tentativas. Confira o sensor DHT22.',
            buttonLabel: 'Sensor verificado',
            onButton: shell.confirmTempSensor,
          ),
        if (manual)
          const Notice(
            inline: true,
            icon: 'cpu',
            title: 'Modo manual ligado',
            text: 'Os limites ficam salvos, mas só valem no modo Automático.',
          ),
        const SectionLabel('Perfil de cultivo', top: 4),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final p in vm.profiles)
            GChip(
              label: p.name,
              selected: p.name == current.name,
              leading: AppIcon(_profileIcons[p.name] ?? 'leaf', size: 18, color: p.name == current.name ? AppColors.blue2 : Colors.white),
              onTap: () {
                vm.selectProfile.execute(p.name);
                shell.show(NoticeData(title: 'Perfil ${p.name} aplicado', text: _profileSummary(p), kind: NoticeKind.ok, icon: 'sprout'));
              },
            ),
          GChip(
            label: 'Criar',
            leading: const AppIcon('plus', size: 18),
            onTap: () => _openNewProfile(context, vm, shell),
          ),
        ]),
        if (current.isCustom)
          Semantics(
            button: true,
            label: 'Excluir perfil ${current.name}',
            excludeSemantics: true,
            onTap: () {
              vm.deleteProfile.execute(current.name);
              shell.show(NoticeData(title: 'Perfil excluído', text: '“${current.name}” foi removido. Os limites atuais continuam.'));
            },
            child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              vm.deleteProfile.execute(current.name);
              shell.show(NoticeData(title: 'Perfil excluído', text: '“${current.name}” foi removido. Os limites atuais continuam.'));
            },
            child: Padding(
              padding: const EdgeInsets.fromLTRB(2, 14, 2, 14),
              child: Text('Excluir perfil “${current.name}”',
                  style: AppText.sans(13, w: FontWeight.w500, color: AppColors.muted).copyWith(decoration: TextDecoration.underline)),
            ),
            ),
          ),
        const SectionLabel('Limites'),
        Glass(
          child: Column(children: [
            for (var i = 0; i < limitSpecs.length; i++) ...[
              if (i > 0) Container(height: 1, color: AppColors.line),
              _LimitRow(spec: limitSpecs[i], value: limitSpecs[i].read(current), onChanged: (v) => vm.changeLimit(limitSpecs[i], v)),
            ],
          ]),
        ),
        _RulesPanel(rules: vm.rules),
        // Só aparece no modo desenvolvedor (7 toques em "R2-CORN2") ou com o teste ligado.
        if (shell.devMode || shell.testActive) ...[
          const SectionLabel('Modo de testes'),
          GRow(
            icon: 'flask',
            title: 'Simular leituras',
            sub: shell.testActive ? 'Ativo. As leituras ficam nos valores que você definir.' : 'Mude temperatura, solo e água e veja o automático reagir.',
            on: shell.testActive,
            onTap: () => showTestSheet(context, shell),
            trailing: const Padding(padding: EdgeInsets.only(left: 2), child: AppIcon('chev', size: 18, color: AppColors.muted)),
          ),
        ],
        const FootText('Sem internet, o Arduino mantém os últimos limites salvos.', top: 12),
      ]),
    );
  }

  static String _profileSummary(CropProfile p) =>
      'Solo mínimo ${p.soilMin.round()} % · Temperatura máxima ${p.tempMax.toStringAsFixed(1).replaceAll('.', ',')} °C · '
      'Rega máxima ${p.pumpMaxSeconds.round()} s · Pausa ${p.pumpPauseSeconds.round()} s · Luz noturna ${p.nightLight.round()} %';

  Future<void> _openNewProfile(BuildContext context, AutoViewModel vm, ShellViewModel shell) async {
    final created = await showAppSheet<CropProfile>(
      context,
      builder: (_) => _NewProfileSheet(base: vm.current, validate: vm.createProfile),
    );
    if (created != null) {
      shell.show(NoticeData(title: 'Perfil “${created.name}” criado', text: _profileSummary(created), kind: NoticeKind.ok, icon: 'leaf'));
    }
  }
}

/// Um limite ajustável. Guarda o valor enquanto o dedo arrasta e só grava no fim.
class _LimitRow extends StatefulWidget {
  const _LimitRow({required this.spec, required this.value, required this.onChanged});
  final LimitSpec spec;
  final double value;
  final ValueChanged<double> onChanged;

  @override
  State<_LimitRow> createState() => _LimitRowState();
}

class _LimitRowState extends State<_LimitRow> {
  double? _drag;

  @override
  Widget build(BuildContext context) {
    final v = _drag ?? widget.value;
    final spec = widget.spec;
    return LimitBlock(
      icon: spec.icon,
      title: spec.title,
      valueText: spec.format(v),
      value: v,
      min: spec.min,
      max: spec.max,
      divisions: spec.divisions,
      leftLabel: spec.leftLabel,
      rightLabel: spec.rightLabel,
      onChanged: (x) {
        setState(() => _drag = x);
        widget.onChanged(x);
      },
      // Mantém o valor arrastado por um instante: o valor salvo só chega depois, e
      // soltar o dedo não pode fazer a bolinha pular para trás e voltar.
      onChangeEnd: (_) => Future<void>.delayed(const Duration(milliseconds: 700), () {
        if (mounted) setState(() => _drag = null);
      }),
    );
  }
}

/// "Regras de segurança": começa fechada e abre ao toque (`details.rulesd` na web).
/// O estado aberto/fechado fica guardado aqui, então sobrevive quando a aba
/// é redesenhada (por exemplo, ao mexer num limite).
class _RulesPanel extends StatefulWidget {
  const _RulesPanel({required this.rules});
  final List<RuleInfo> rules;

  @override
  State<_RulesPanel> createState() => _RulesPanelState();
}

class _RulesPanelState extends State<_RulesPanel> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Glass(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Semantics(
            button: true,
            expanded: _open,
            label: 'Regras de segurança. Toque para ver como a estufa protege a bomba e as plantas',
            excludeSemantics: true,
            onTap: () => setState(() => _open = !_open),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => setState(() => _open = !_open),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Regras de segurança', style: AppText.sans(15, w: FontWeight.w600)),
                      const SizedBox(height: 1),
                      Text('Toque para ver como a estufa protege a bomba e as plantas', style: AppText.sans(13, color: AppColors.muted)),
                    ]),
                  ),
                  const SizedBox(width: 8),
                  AnimatedRotation(
                    turns: _open ? .5 : 0,
                    duration: const Duration(milliseconds: 200),
                    child: const Icon(Icons.keyboard_arrow_down_rounded, color: AppColors.muted, size: 24),
                  ),
                ]),
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 250),
            curve: Curves.ease,
            alignment: Alignment.topCenter,
            child: _open
                ? Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: ViewEnter(
                      child: Column(children: [
                        for (var i = 0; i < widget.rules.length; i++) _RuleLine(widget.rules[i], last: i == widget.rules.length - 1),
                      ]),
                    ),
                  )
                : const SizedBox(width: double.infinity),
          ),
        ]),
      ),
    );
  }
}

/// Uma regra de segurança (`.rl`): ícone azul, título e detalhe, com linha embaixo.
class _RuleLine extends StatelessWidget {
  const _RuleLine(this.rule, {this.last = false});
  final RuleInfo rule;

  /// A última regra da lista não tem linha embaixo (`.rl:last-child`).
  final bool last;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 2),
      decoration: BoxDecoration(border: last ? null : const Border(bottom: BorderSide(color: AppColors.line))),
      child: Row(children: [
        AppIcon(rule.icon, size: 18, color: AppColors.blue2),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(rule.title, style: AppText.sans(14, w: FontWeight.w500, height: 1.3)),
            const SizedBox(height: 2),
            Text(rule.detail, style: AppText.sans(13, color: AppColors.muted)),
          ]),
        ),
      ]),
    );
  }
}

/// Folha "Novo perfil de cultivo".
class _NewProfileSheet extends StatefulWidget {
  const _NewProfileSheet({required this.base, required this.validate});
  final CropProfile base;
  final String? Function(CropProfile profile) validate;

  @override
  State<_NewProfileSheet> createState() => _NewProfileSheetState();
}

class _NewProfileSheetState extends State<_NewProfileSheet> {
  final _name = TextEditingController();
  late CropProfile _draft = widget.base.copyWith(isCustom: true);
  String _error = '';

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _save() {
    final name = _name.text.replaceAll(RegExp(r'\s+'), ' ').trim();
    String bad = '';
    if (name.isEmpty) {
      bad = 'Escreva um nome para o perfil.';
    } else if (RegExp(r'[^\p{L}\p{N} \-]', unicode: true).hasMatch(name)) {
      bad = 'Use só letras, números, espaço e hífen.';
    } else if (name.toLowerCase() == 'criar') {
      bad = 'Já existe um perfil com esse nome.';
    }
    if (bad.isEmpty) {
      final profile = _draft.copyWith(name: name, isCustom: true);
      final err = widget.validate(profile);
      if (err == null) {
        Navigator.of(context).pop(profile);
        return;
      }
      bad = err;
    }
    setState(() => _error = bad);
  }

  @override
  Widget build(BuildContext context) {
    return SheetFrame(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Novo perfil de cultivo', style: AppText.sans(18, w: FontWeight.w600)),
          const SizedBox(height: 4),
          Text('Dê um nome e ajuste os limites para essa cultura. Depois é só tocar no perfil para aplicar.',
              style: AppText.sans(13.5, color: AppColors.muted)),
          const SizedBox(height: 10),
          Text('Nome da cultura', style: AppText.sans(12.5, color: AppColors.muted)),
          const SizedBox(height: 6),
          TextField(
            controller: _name,
            maxLength: 14,
            autofocus: true,
            textCapitalization: TextCapitalization.words,
            onChanged: (_) => setState(() => _error = ''),
            onSubmitted: (_) => _save(),
            style: AppText.sans(15, w: FontWeight.w500, color: Colors.white),
            cursorColor: AppColors.blue2,
            decoration: InputDecoration(
              counterText: '',
              hintText: 'Ex.: Morango',
              hintStyle: AppText.sans(15, w: FontWeight.w500, color: AppColors.muted),
              filled: true,
              fillColor: const Color(0x0FFFFFFF),
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.line)),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.line)),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.blue2)),
            ),
          ),
          const SizedBox(height: 10),
          Container(
            decoration: BoxDecoration(
              color: const Color(0x0AFFFFFF),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0x1AFFFFFF)),
            ),
            child: Column(children: [
              for (var i = 0; i < limitSpecs.length; i++) ...[
                if (i > 0) Container(height: 1, color: AppColors.line),
                Builder(builder: (_) {
                  final spec = limitSpecs[i];
                  final v = spec.read(_draft);
                  return LimitBlock(
                    icon: spec.icon,
                    title: spec.title,
                    valueText: spec.format(v),
                    value: v,
                    min: spec.min,
                    max: spec.max,
                    divisions: spec.divisions,
                    leftLabel: spec.leftLabel,
                    rightLabel: spec.rightLabel,
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                    onChanged: (x) => setState(() => _draft = spec.write(_draft, x)),
                  );
                }),
              ],
            ]),
          ),
          SizedBox(
            height: 26,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(2, 8, 2, 0),
              child: Text(_error, style: AppText.sans(12.5, color: AppColors.warn)),
            ),
          ),
          const SizedBox(height: 4),
          Row(children: [
            _SheetButton(label: 'Cancelar', onTap: () => Navigator.of(context).pop()),
            const SizedBox(width: 10),
            _SheetButton(label: 'Salvar perfil', primary: true, onTap: _save),
          ]),
        ]),
      ),
    );
  }
}

class _SheetButton extends StatelessWidget {
  const _SheetButton({required this.label, required this.onTap, this.primary = false});
  final String label;
  final VoidCallback onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        onTap: onTap,
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            height: 48,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: primary ? AppColors.blue : AppColors.glass2,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: primary ? Colors.transparent : const Color(0x1FFFFFFF)),
            ),
            child: Text(label, style: AppText.sans(14, w: FontWeight.w500, color: primary ? Colors.white : AppColors.text)),
          ),
        ),
      ),
    );
  }
}
