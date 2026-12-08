import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../core/sheet.dart';
import 'shell_view_model.dart';

/// Folha "Dados no Supabase": a linha da tabela `estufa` e as últimas escritas do app.
Future<void> showSupabaseSheet(BuildContext context, ShellViewModel shell) {
  return showAppSheet<void>(
    context,
    builder: (_) => SheetFrame(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        SheetHeader(
          title: 'Dados no Supabase',
          subtitleWidget: Text.rich(
            TextSpan(style: AppText.sans(13, color: AppColors.muted), children: [
              const TextSpan(text: 'Linha da tabela '),
              TextSpan(text: 'estufa', style: AppText.sans(13, w: FontWeight.w700, color: AppColors.muted)),
              const TextSpan(text: ' que o app lê e escreve.'),
            ]),
          ),
        ),
        Flexible(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(18, 8, 18, 18),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              ValueListenableBuilder<bool>(
                valueListenable: shell.connection,
                builder: (context, online, _) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(color: online ? AppColors.blue : AppColors.warn, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 8),
                    Text(online ? 'Conectado' : 'Sem conexão', style: AppText.sans(13, color: AppColors.muted)),
                  ]),
                ),
              ),
              SelectableText(shell.supabaseJson, style: AppText.mono(12, color: const Color(0xFFD8D8DC)).copyWith(height: 1.5)),
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text('ÚLTIMAS ESCRITAS DO APP', style: AppText.mono(11, w: FontWeight.w500, color: AppColors.muted, spacing: 1.1)),
              ),
              if (shell.writes.isEmpty)
                Padding(padding: const EdgeInsets.only(top: 6), child: Text('Nenhuma escrita ainda.', style: AppText.mono(12, color: AppColors.muted)))
              else
                for (final w in shell.writes)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Text('${_hhmmss(w.time)}  ${w.key} → ${_json(w.value)}', style: AppText.mono(12, color: AppColors.muted)),
                  ),
            ]),
          ),
        ),
      ]),
    ),
  );
}

String _two(int v) => v.toString().padLeft(2, '0');
String _hhmmss(DateTime t) => '${_two(t.hour)}:${_two(t.minute)}:${_two(t.second)}';
String _json(Object v) => v is String ? '"$v"' : '$v';
