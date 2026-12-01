/// Typed result spine for recoverable operations across services, repositories,
/// and ViewModels.
sealed class Result<T, F extends Failure> {
  const Result();
}

/// Successful outcome carrying [value].
final class Ok<T, F extends Failure> extends Result<T, F> {
  const Ok(this.value);

  final T value;
}

/// Failed outcome carrying a typed [failure].
final class Err<T, F extends Failure> extends Result<T, F> {
  const Err(this.failure);

  final F failure;
}

/// Base class for typed, string-free domain and boundary failures.
abstract class Failure {
  const Failure();

  String get code;
}

extension ResultX<T, F extends Failure> on Result<T, F> {
  R fold<R>(R Function(T value) onOk, R Function(F failure) onErr) =>
      switch (this) {
        Ok(:final value) => onOk(value),
        Err(:final failure) => onErr(failure),
      };

  Result<R, F> map<R>(R Function(T value) transform) => switch (this) {
        Ok(:final value) => Ok(transform(value)),
        Err(:final failure) => Err(failure),
      };
}
