import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/app_icon.dart';
import '../core/app_theme.dart';
import '../core/glass.dart';
import '../core/widgets.dart';
import '../shell/shell_view_model.dart';
import 'part_data.dart';
import 'part_models.dart';

/// Aba "Peças": lista de peças por grupo e cartão de detalhe da peça escolhida.
class PartsView extends StatelessWidget {
  const PartsView({super.key, required this.shell});
  final ShellViewModel shell;

  @override
  Widget build(BuildContext context) {
    final selected = shell.selectedPart;
    final info = selected == null ? null : partInfos[selected];
    // A descrição vem ANTES da lista: ao escolher uma peça, o texto aparece logo
    // no alto do painel e a lista com as outras peças fica embaixo.
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Glass(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: SizedBox(
          width: double.infinity,
          child: info == null ? const _EmptyDetail() : _Detail(info: info, shell: shell),
        ),
      ),
      const SizedBox(height: 14),
      for (final group in partGroups)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(group.$1.toUpperCase(),
                  style: AppText.mono(11, w: FontWeight.w500, color: AppColors.muted, spacing: 1.1).copyWith(
                    shadows: const [Shadow(color: Colors.black, blurRadius: 10), Shadow(color: Color(0xD9000000), blurRadius: 3)],
                  )),
            ),
            Wrap(spacing: 6, runSpacing: 6, children: [for (final id in group.$2) _PartChip(id: id, selected: id == selected, shell: shell)]),
          ]),
        ),
    ]);
  }
}

class _PartChip extends StatelessWidget {
  const _PartChip({required this.id, required this.selected, required this.shell});
  final String id;
  final bool selected;
  final ShellViewModel shell;

  @override
  Widget build(BuildContext context) {
    final info = partInfos[id]!;
    final color = Color(categoryColors[info.category]!);
    final icon = partIcons[id];
    return Semantics(
      button: true,
      selected: selected,
      label: info.chipName,
      excludeSemantics: true,
      onTap: () => shell.selectPart(id),
      child: GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        shell.selectPart(id);
      },
      child: PressScale(
        child: Glass(
        radius: 999,
        color: selected ? const Color(0x612C6FE0) : AppColors.rowGlass,
        borderColor: selected ? AppColors.blue2 : const Color(0x1AFFFFFF),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (icon != null)
              Padding(
                padding: const EdgeInsets.only(left: 0),
                child: AppIcon(icon, size: 16, color: selected ? AppColors.blue2 : color),
              )
            else
              Container(width: 7, height: 7, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
            const SizedBox(width: 6),
            Text(info.chipName, style: AppText.sans(13)),
          ]),
        ),
      )),
      ),
    );
  }
}

class _EmptyDetail extends StatelessWidget {
  const _EmptyDetail();

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const SizedBox(height: 8),
      Text('Escolha uma peça', style: AppText.sans(18, w: FontWeight.w600)),
      const SizedBox(height: 6),
      Text(
        'Toque em qualquer peça no modelo 3D ou na lista acima. A porta abre ao toque, e o cooler e a bomba também respondem.',
        style: AppText.sans(15, color: const Color(0xFFD6D6DA), height: 1.45),
      ),
    ]);
  }
}

class _Detail extends StatelessWidget {
  const _Detail({required this.info, required this.shell});
  final PartInfo info;
  final ShellViewModel shell;

  @override
  Widget build(BuildContext context) {
    final live = shell.live;
    final color = Color(categoryColors[info.category]!);
    final actions = info.actions?.call(live) ?? const [];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(999), border: Border.all(color: color)),
        child: Text(partCategories[info.category]!.toUpperCase(), style: AppText.mono(11, w: FontWeight.w500, color: color, spacing: .66)),
      ),
      const SizedBox(height: 8),
      Text(info.name, style: AppText.sans(18, w: FontWeight.w600)),
      const SizedBox(height: 6),
      Text(info.description, style: AppText.sans(15, color: const Color(0xFFD6D6DA), height: 1.45)),
      const SizedBox(height: 12),
      // Fatos em duas colunas (rótulo cinza, valor claro), como o <dl> da web.
      Table(
        columnWidths: const {0: IntrinsicColumnWidth(), 1: FlexColumnWidth()},
        defaultVerticalAlignment: TableCellVerticalAlignment.top,
        children: [
          for (final f in info.facts(live))
            TableRow(children: [
              Padding(
                padding: const EdgeInsets.only(right: 14, bottom: 6),
                child: Text(f.$1, style: AppText.sans(13.5, color: AppColors.muted, height: 1.4)),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(f.$2, style: AppText.sans(13.5, height: 1.4)),
              ),
            ]),
        ],
      ),
      if (actions.isNotEmpty) ...[
        const SizedBox(height: 6),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final a in actions)
            Semantics(
              button: true,
              label: a.$2,
              excludeSemantics: true,
              onTap: () => shell.toggle(a.$1),
              child: GestureDetector(
              onTap: () => shell.toggle(a.$1),
              child: Container(
                constraints: const BoxConstraints(minHeight: 48),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                alignment: Alignment.center,
                decoration: BoxDecoration(color: AppColors.blue, borderRadius: BorderRadius.circular(12)),
                child: Text(a.$2, style: AppText.sans(14, w: FontWeight.w600, color: Colors.white)),
              ),
              ),
            ),
        ]),
      ],
    ]);
  }
}
