/// Tipe kegagalan terstruktur.
///
/// Dipakai sebagai gantinya melempar `Exception` mentah dari layer data,
/// supaya UI bisa render pesan error yang sesuai.
sealed class Failure {
  final String message;
  final Object? cause;
  final StackTrace? stack;

  const Failure(this.message, {this.cause, this.stack});

  @override
  String toString() => '$runtimeType($message)';
}

class DatabaseFailure extends Failure {
  const DatabaseFailure(super.message, {super.cause, super.stack});
}

class ValidationFailure extends Failure {
  const ValidationFailure(super.message, {super.cause, super.stack});
}

class NotFoundFailure extends Failure {
  const NotFoundFailure(super.message, {super.cause, super.stack});
}

class PermissionFailure extends Failure {
  const PermissionFailure(super.message, {super.cause, super.stack});
}

class PrinterFailure extends Failure {
  const PrinterFailure(super.message, {super.cause, super.stack});
}

class UnknownFailure extends Failure {
  const UnknownFailure(super.message, {super.cause, super.stack});
}
