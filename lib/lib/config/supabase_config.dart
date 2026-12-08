/// Dados de conexão com o projeto Supabase.
///
/// A chave "publishable" (antiga "anon") é feita para ficar no app: quem
/// protege os dados são as políticas de acesso (RLS) da tabela.
/// NUNCA coloque aqui a chave `service_role` (ela ignora o RLS).
class SupabaseConfig {
  static const url = 'https://yrazmozctpbuvpkhwsar.supabase.co';
  static const publishableKey = 'sb_publishable_fGiCidEiiIKCpdCOKlqpyQ_KSp2ck5D';

  /// Nome da tabela e id da linha da unidade 001.
  static const table = 'estufa';
  static const rowId = 1;

  /// Se seu amigo criar as colunas em snake_case (ex.: `angulo_janela`),
  /// troque para `true`: a conversão é feita em um só lugar.
  static const snakeCase = false;
}
