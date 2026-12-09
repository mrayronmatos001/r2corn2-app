import 'package:flutter/material.dart';

import '../../config/supabase_config.dart';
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
              _RowTable(row: shell.supabaseRow),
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
                    child: Text('${_hhmmss(w.time)}  ${SupabaseConfig.column(w.key)} → ${_json(w.value)}', style: AppText.mono(12, color: AppColors.muted)),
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

/// Tabela "COLUNA | VALOR" com a linha lida do Supabase.
class _RowTable extends StatelessWidget {
  const _RowTable({required this.row});
  final Map<String, Object> row;

  @override
  Widget build(BuildContext context) {
    final head = AppText.mono(11, w: FontWeight.w500, color: AppColors.muted, spacing: 1.1);
    final name = AppText.mono(12, color: AppColors.muted);
    final value = AppText.mono(12, w: FontWeight.w500, color: const Color(0xFFD8D8DC));
    const line = BorderSide(color: Color(0x1FFFFFFF));
    TableRow r(Widget a, Widget b, {bool header = false}) => TableRow(
          decoration: const BoxDecoration(border: Border(bottom: line)),
          children: [
            Padding(padding: EdgeInsets.fromLTRB(0, header ? 0 : 6, 12, 6), child: a),
            Padding(padding: EdgeInsets.only(top: header ? 0 : 6, bottom: 6), child: b),
          ],
        );
    return SelectionArea(
      child: Table(
        columnWidths: const {0: IntrinsicColumnWidth(), 1: FlexColumnWidth()},
        defaultVerticalAlignment: TableCellVerticalAlignment.middle,
        children: [
          r(Text('COLUNA', style: head), Text('VALOR', style: head), header: true),
          for (final e in row.entries) r(Text(e.key, style: name), Text(_json(e.value), style: value)),
        ],
      ),
    );
  }
}
