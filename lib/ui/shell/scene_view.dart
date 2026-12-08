import 'dart:async';

import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import 'shell_view_model.dart';

/// Palco 3D: um WebView com a cena Three.js (assets/scene/scene.html).
///
/// O WebView só desenha e envia toques (canal `Bridge`). Os comandos vão pelo
/// [ShellViewModel.scripts] e são executados aqui com `runJavaScript`.
class SceneView extends StatefulWidget {
  const SceneView({super.key, required this.viewModel});
  final ShellViewModel viewModel;

  @override
  State<SceneView> createState() => _SceneViewState();
}

class _SceneViewState extends State<SceneView> {
  late final WebViewController _controller;
  StreamSubscription<String>? _sub;
  final List<String> _pending = [];
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.black)
      ..addJavaScriptChannel('Bridge', onMessageReceived: (m) => widget.viewModel.onSceneMessage(m.message))
      ..setNavigationDelegate(NavigationDelegate(onPageFinished: (_) {
        _loaded = true;
        for (final code in _pending) {
          _controller.runJavaScript(code);
        }
        _pending.clear();
      }))
      ..loadFlutterAsset('assets/scene/scene.html');
    _sub = widget.viewModel.scripts.listen((code) {
      if (_loaded) {
        _controller.runJavaScript(code);
      } else {
        _pending.add(code);
      }
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: RadialGradient(center: Alignment(0, -.24), radius: 1.0, colors: [Color(0xFF14161B), Colors.black], stops: [0, .72]),
      ),
      // A cena 3D é só imagem: o leitor de tela lê uma descrição e segue para os controles.
      child: Semantics(
        image: true,
        label: 'Cena 3D da mini estufa. Use as abas na parte de baixo para ver os dados e controlar.',
        excludeSemantics: true,
        child: WebViewWidget(controller: _controller),
      ),
    );
  }
}
