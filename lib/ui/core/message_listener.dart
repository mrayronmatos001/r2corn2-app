import 'package:flutter/widgets.dart';

/// Quando o ViewModel deixa uma mensagem de erro/aviso, entrega ao [onMessage]
/// (que mostra o aviso do app) e depois chama [onShown] para limpar.
class MessageListener extends StatelessWidget {
  const MessageListener({
    super.key,
    required this.message,
    required this.onMessage,
    required this.onShown,
    required this.child,
  });

  final String? message;
  final ValueChanged<String> onMessage;
  final VoidCallback onShown;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final text = message;
    if (text != null) {
      // addPostFrameCallback: espera terminar de desenhar a tela antes de avisar.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!context.mounted) return;
        onMessage(text);
        onShown();
      });
    }
    return child;
  }
}
