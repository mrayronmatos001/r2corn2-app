import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/app_icon.dart';
import '../core/app_theme.dart';
import '../core/glass.dart';
import '../core/widgets.dart';
import '../shell/shell_view_model.dart';
import 'voice_view_model.dart';

const _groupIcons = {'Bomba': 'pump', 'Ventilação': 'fan', 'Janela': 'door', 'Modo': 'sliders'};

/// Executa uma frase (dos atalhos ou falada) e mostra o aviso, como o
/// `handleVoice` da web. Também cumpre a missão "Dê um comando de voz".
Future<void> runVoiceCommand(VoiceViewModel vm, ShellViewModel shell, String text) async {
  shell.mission('voice');
  await vm.run.execute(text);
  if (vm.history.isEmpty) return;
  final r = vm.history.first.result;
  if (r.ok) {
    shell.show(NoticeData(
      title: r.label ?? 'Comando executado',
      text: 'Você disse “${text.toLowerCase()}”. Comando executado.',
      kind: NoticeKind.ok,
    ));
  } else {
    shell.show(NoticeData(title: 'Comando não executado', text: r.message, kind: NoticeKind.warn));
  }
}

/// Liga o microfone de verdade. Usado pelo botão redondo e por segurar a aba Voz.
Future<void> startMic(BuildContext context) async {
  final vm = context.read<VoiceViewModel>();
  final shell = context.read<ShellViewModel>();
  if (!vm.listening) {
    shell.show(
      const NoticeData(kind: NoticeKind.ok, icon: 'mic', title: 'Ouvindo', text: 'Fale um comando.'),
      duration: const Duration(seconds: 9),
    );
  }
  await vm.listen(
    onHeard: (text) => runVoiceCommand(vm, shell, text),
    onIssue: (issue) {
      switch (issue) {
        case MicIssue.blocked:
          shell.show(
            const NoticeData(kind: NoticeKind.warn, title: 'Sem permissão do microfone', text: 'Libere em Configurações do Android > Apps > R2CORN2 > Permissões.'),
            duration: const Duration(milliseconds: 4200),
          );
        case MicIssue.unavailable:
          shell.show(
            const NoticeData(kind: NoticeKind.warn, title: 'Reconhecimento de voz indisponível', text: 'Este aparelho não tem o serviço de voz do Google ativo. Use os atalhos na aba Voz.'),
            duration: const Duration(milliseconds: 4200),
          );
        case MicIssue.notUnderstood:
          shell.show(
            const NoticeData(kind: NoticeKind.warn, title: 'Não entendi', text: 'Tente falar de novo.'),
            duration: const Duration(milliseconds: 3000),
          );
      }
    },
  );
}

/// Topo fixo da aba Voz: o botão redondo do microfone e a frase de ajuda.
class VoiceTop extends StatelessWidget {
  const VoiceTop({super.key, required this.shell});
  final ShellViewModel shell;

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<VoiceViewModel>();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const SizedBox(height: 8),
        _MicButton(live: vm.listening, onTap: () => startMic(context)),
        const SizedBox(height: 18),
        // `liveRegion`: o leitor de tela anuncia "Ouvindo...", o que entendeu etc.
        Semantics(
          liveRegion: true,
          child: Text(vm.status, textAlign: TextAlign.center, style: AppText.sans(13, color: const Color(0xFFC9C9D0), height: 1.45)),
        ),
        const SizedBox(height: 2),
      ]),
    );
  }
}

/// Botão redondo do microfone. Enquanto ouve, o anel azul pulsa (`.mic.live`).
class _MicButton extends StatefulWidget {
  const _MicButton({required this.live, required this.onTap});
  final bool live;
  final VoidCallback onTap;

  @override
  State<_MicButton> createState() => _MicButtonState();
}

class _MicButtonState extends State<_MicButton> with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200));

  @override
  void didUpdateWidget(covariant _MicButton old) {
    super.didUpdateWidget(old);
    if (widget.live && !_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    } else if (!widget.live && _pulse.isAnimating) {
      _pulse.animateTo(0, duration: const Duration(milliseconds: 200));
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: widget.live ? 'Ouvindo. Fale um comando' : 'Falar um comando',
      excludeSemantics: true,
      onTap: widget.onTap,
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedBuilder(
          animation: _pulse,
          builder: (context, child) => Container(
            width: 92,
            height: 92,
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              boxShadow: [BoxShadow(color: const Color(0x472C6FE0), spreadRadius: 8 + 8 * _pulse.value)],
            ),
            child: child,
          ),
          child: const Center(child: AppIcon('mic', size: 40, color: Colors.black)),
        ),
      ),
    );
  }
}

/// Corpo da aba Voz: lista "Comandos disponíveis" que abre e fecha.
class VoiceView extends StatefulWidget {
  const VoiceView({super.key});

  @override
  State<VoiceView> createState() => _VoiceViewState();
}

class _VoiceViewState extends State<VoiceView> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<VoiceViewModel>();
    final shell = context.read<ShellViewModel>();
    return Glass(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Semantics(
          button: true,
          expanded: _open,
          label: 'Comandos disponíveis',
          excludeSemantics: true,
          onTap: () {
            setState(() => _open = !_open);
            shell.setExpanded(_open);
          },
          child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            setState(() => _open = !_open);
            shell.setExpanded(_open);
          },
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Row(children: [
              const IconBox(icon: 'mic', size: 34, iconSize: 18),
              const SizedBox(width: 12),
              Expanded(child: Text('Comandos disponíveis', style: AppText.sans(15, w: FontWeight.w500))),
              AnimatedRotation(
                turns: _open ? .5 : 0,
                duration: const Duration(milliseconds: 200),
                child: const Icon(Icons.keyboard_arrow_down_rounded, color: AppColors.muted, size: 24),
              ),
            ]),
          ),
          ),
        ),
        if (_open)
          for (final entry in vm.examples.entries) ...[
            SectionLabel(entry.key),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final name in entry.value)
                GChip(
                  label: name,
                  leading: AppIcon(_groupIcons[entry.key] ?? 'leaf', size: 16),
                  onTap: () => runVoiceCommand(vm, shell, name),
                ),
            ]),
          ],
      ]),
    );
  }
}
