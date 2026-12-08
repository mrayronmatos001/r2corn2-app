import 'package:flutter/material.dart';

import '../core/app_icon.dart';
import '../core/app_theme.dart';
import '../core/sheet.dart';
import 'shell_view_model.dart';

/// Pílula "Missões n/6" do alto da tela (o `#misBtn` da web).
class MissionsPill extends StatelessWidget {
  const MissionsPill({super.key, required this.shell, required this.onTap});
  final ShellViewModel shell;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Missões ${shell.missionsDone} de ${missionList.length}',
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          alignment: Alignment.center,
          padding: const EdgeInsets.fromLTRB(10, 7, 13, 7),
          decoration: BoxDecoration(
            color: const Color(0x99101014),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: AppColors.line),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const AppIcon('cube', size: 16, color: AppColors.blue2),
            const SizedBox(width: 8),
            Text('Missões ${shell.missionsDone}/${missionList.length}', style: AppText.sans(13, w: FontWeight.w500)),
          ]),
        ),
      ),
    );
  }
}

/// Janela das missões do primeiro acesso. Devolve a aba escolhida (ou `null`).
Future<AppTab?> showMissionsDialog(BuildContext context, ShellViewModel shell) {
  sceneBusy.value++;
  return showDialog<AppTab>(
    context: context,
    barrierColor: const Color(0x8C000000),
    builder: (context) => Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(16),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: _MissionsCard(shell: shell),
      ),
    ),
  ).whenComplete(() => sceneBusy.value--);
}

class _MissionsCard extends StatelessWidget {
  const _MissionsCard({required this.shell});
  final ShellViewModel shell;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: shell,
      builder: (context, _) {
        final n = shell.missionsDone;
        final all = shell.allMissionsDone;
        return Container(
          decoration: BoxDecoration(
            color: const Color(0xEB121216),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: AppColors.line),
          ),
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(all ? 'Tudo certo' : 'Conheça a estufa', style: AppText.sans(18, w: FontWeight.w600)),
              const SizedBox(height: 4),
              Text(all ? 'Você já passou por tudo no app.' : 'Complete as missões para aprender o app.',
                  style: AppText.sans(13.5, color: AppColors.muted)),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(2),
                child: Container(
                  height: 4,
                  color: const Color(0x1AFFFFFF),
                  alignment: Alignment.centerLeft,
                  child: TweenAnimationBuilder<double>(
                    tween: Tween<double>(end: n / missionList.length),
                    duration: const Duration(milliseconds: 400),
                    builder: (context, v, _) => FractionallySizedBox(
                      widthFactor: v.clamp(0.0, 1.0),
                      child: Container(color: AppColors.blue2),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              for (final m in missionList) _MissionRow(mission: m, done: shell.isMissionDone(m.id)),
              const SizedBox(height: 14),
              Row(children: [
                if (!all) ...[
                  Expanded(child: _FootButton(label: 'Depois', onTap: () => Navigator.of(context).pop())),
                  const SizedBox(width: 10),
                ],
                Expanded(child: _FootButton(label: all ? 'Concluir' : 'Continuar', onTap: () => Navigator.of(context).pop())),
              ]),
            ]),
          ),
        );
      },
    );
  }
}

class _MissionRow extends StatelessWidget {
  const _MissionRow({required this.mission, required this.done});
  final Mission mission;
  final bool done;

  @override
  Widget build(BuildContext context) {
    // A bolinha marcada é só visual: o leitor de tela diz "concluída" ou "pendente".
    return Semantics(
      button: true,
      label: '${mission.title}. ${mission.hint}. ${done ? 'Concluída' : 'Pendente'}',
      excludeSemantics: true,
      onTap: () => Navigator.of(context).pop(mission.goTo),
      child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => Navigator.of(context).pop(mission.goTo),
      child: Container(
        constraints: const BoxConstraints(minHeight: 56),
        padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 2),
        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.line))),
        child: Row(children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: done ? AppColors.blue : Colors.transparent,
              border: Border.all(color: done ? AppColors.blue : const Color(0x47FFFFFF), width: 1.5),
            ),
            child: Center(child: done ? const AppIcon('check', size: 16, color: Colors.white) : null),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                mission.title,
                style: AppText.sans(14.5, w: FontWeight.w500, color: done ? AppColors.muted : Colors.white, height: 1.3)
                    .copyWith(decoration: done ? TextDecoration.lineThrough : null, decorationColor: const Color(0x4DFFFFFF)),
              ),
              const SizedBox(height: 2),
              Text(mission.hint, style: AppText.sans(13, color: AppColors.muted, height: 1.35)),
            ]),
          ),
        ]),
      ),
      ),
    );
  }
}

class _FootButton extends StatelessWidget {
  const _FootButton({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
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
            color: const Color(0x1AFFFFFF),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0x1FFFFFFF)),
          ),
          child: Text(label, style: AppText.sans(14, w: FontWeight.w500)),
        ),
      ),
    );
  }
}
