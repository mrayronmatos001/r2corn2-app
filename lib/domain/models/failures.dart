/// Erros esperados do domínio (viram `Failure` dentro de um `Result`).
class ReservoirLowException implements Exception {
  const ReservoirLowException();

  String get message => 'Reservatório quase vazio. Bomba bloqueada.';

  @override
  String toString() => message;
}

class WriteFailedException implements Exception {
  const WriteFailedException(this.message);
  final String message;

  @override
  String toString() => message;
}
