/// Resultado de uma operação que pode dar certo ou errado.
///
/// Em vez de lançar exceções por toda parte, os métodos dos repositórios
/// devolvem um [Result]. Quem chamou decide o que fazer com cada caso.
/// (O guia de arquitetura do Flutter recomenda esse padrão.)
sealed class Result<T> {
  const Result();
}

/// Deu certo. O dado fica em [value].
final class Ok<T> extends Result<T> {
  const Ok(this.value);
  final T value;
}

/// Deu errado. O motivo fica em [error].
final class Failure<T> extends Result<T> {
  const Failure(this.error);
  final Exception error;
}
