import 'package:flutter/material.dart';

import 'app_theme.dart';
import 'glass.dart';

/// Quantas folhas/janelas estão abertas por cima da cena 3D. Quando é maior que
/// zero, a cena pausa o desenho (ninguém a vê direito) e poupa bateria e GPU.
final ValueNotifier<int> sceneBusy = ValueNotifier<int>(0);

/// Abre uma folha que sobe de baixo (estilo mobile), com fundo escurecido.
/// É o equivalente dos modais `#dbm`, `#tstm` e `#pnew` da web.
Future<T?> showAppSheet<T>(BuildContext context, {required WidgetBuilder builder, bool pauseScene = true}) {
  if (pauseScene) sceneBusy.value++;
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    barrierColor: const Color(0x8C000000),
    builder: (context) => Padding(
      // Sobe junto com o teclado.
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: builder(context),
    ),
  ).whenComplete(() {
    if (pauseScene) sceneBusy.value--;
  });
}

/// Moldura da folha: cantos de cima redondos, vidro escuro e borda fina.
class SheetFrame extends StatelessWidget {
  const SheetFrame({super.key, required this.child, this.maxHeightFactor = .9});
  final Widget child;
  final double maxHeightFactor;

  @override
  Widget build(BuildContext context) {
    final h = MediaQuery.of(context).size.height * maxHeightFactor;
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: h),
      child: Container(
        decoration: const BoxDecoration(
          color: AppColors.sheet,
          borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
          border: Border(top: BorderSide(color: AppColors.line), left: BorderSide(color: AppColors.line), right: BorderSide(color: AppColors.line)),
        ),
        // O padding de baixo é a barra de navegação do Android: sem ele os botões
        // do fim da folha ficam escondidos por baixo dela.
        child: ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
          // O fundo da folha já é liso e escuro: desfocar vidros aqui só custa desempenho.
          child: GlassScope.off(child: Padding(padding: EdgeInsets.only(bottom: MediaQuery.of(context).padding.bottom), child: child)),
        ),
      ),
    );
  }
}

/// Cabeçalho com título, subtítulo e o botão redondo de fechar (44 px, bom para o dedo).
class SheetHeader extends StatelessWidget {
  const SheetHeader({super.key, required this.title, this.subtitle, this.subtitleWidget});
  final String title;
  final String? subtitle;
  final Widget? subtitleWidget;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 14, 12, 12),
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.line))),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Semantics(header: true, child: Text(title, style: AppText.sans(17, w: FontWeight.w600))),
            if (subtitleWidget != null) subtitleWidget!,
            if (subtitle != null) Text(subtitle!, style: AppText.sans(13, color: AppColors.muted)),
          ]),
        ),
        Semantics(
          button: true,
          label: 'Fechar',
          excludeSemantics: true,
          onTap: () => Navigator.of(context).pop(),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => Navigator.of(context).pop(),
            child: SizedBox(
              width: 48,
              height: 48,
              child: Center(
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: const BoxDecoration(color: Color(0x14FFFFFF), shape: BoxShape.circle),
                  alignment: Alignment.center,
                  child: Text('×', style: AppText.sans(24, height: 1)),
                ),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}
