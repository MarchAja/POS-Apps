import 'failures.dart';

/// Tipe `Result<T>` untuk menggantikan exception sebagai jalur error.
///
/// Pemakaian:
/// ```
/// final result = await repo.save(product);
/// switch (result) {
///   case Ok(value: final p): // sukses, gunakan p
///   case Err(failure: final f): // tampilkan f.message
/// }
/// ```
sealed class Result<T> {
  const Result();

  bool get isOk => this is Ok<T>;
  bool get isErr => this is Err<T>;

  /// Ambil value atau lempar default kalau gagal. Hanya gunakan saat
  /// sudah yakin Ok (pakai pattern match untuk handling rapi).
  T? get valueOrNull => switch (this) {
        Ok(value: final v) => v,
        Err() => null,
      };

  Failure? get failureOrNull => switch (this) {
        Ok() => null,
        Err(failure: final f) => f,
      };

  /// Map nilai sukses tanpa mengubah error.
  Result<R> map<R>(R Function(T value) mapper) => switch (this) {
        Ok(value: final v) => Ok(mapper(v)),
        Err(failure: final f) => Err(f),
      };
}

class Ok<T> extends Result<T> {
  final T value;
  const Ok(this.value);
}

class Err<T> extends Result<T> {
  final Failure failure;
  const Err(this.failure);
}
