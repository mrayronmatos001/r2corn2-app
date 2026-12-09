/// Dados de conexão com o projeto Supabase.
///
/// A chave "publishable" (antiga "anon") é feita para ficar no app: quem
/// protege os dados são as políticas de acesso (RLS) da tabela.
/// NUNCA coloque aqui a chave `service_role` (ela ignora o RLS).
class SupabaseConfig {
  /// Os valores NÃO ficam no código: entram na hora de rodar/compilar, lidos do
  /// arquivo `env.json` (que está no .gitignore e não vai para o GitHub).
  /// Veja `env.example.json`.
  static const url = String.fromEnvironment('SUPABASE_URL');
  static const publishableKey = String.fromEnvironment('SUPABASE_KEY');

  /// Falso quando o app foi aberto sem o `env.json` (usa a simulação local).
  static bool get configured => url.isNotEmpty && publishableKey.isNotEmpty;

  /// Nome da tabela (uma linha só, da unidade 001). O `id` da linha é um
  /// uuid e o app o descobre sozinho na primeira leitura.
  static const table = 'estufa';

  /// Se seu amigo criar as colunas em snake_case (ex.: `angulo_janela`),
  /// troque para `true`: a conversão é feita em um só lugar.
  static const snakeCase = false;

  /// Nome real da coluna no banco a partir do nome em camelCase usado no app.
  static String column(String camel) {
    if (!snakeCase) return camel;
    return camel.replaceAllMapped(RegExp(r'[A-Z]'), (m) => '_${m[0]!.toLowerCase()}');
  }
}
