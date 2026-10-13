/// An unrecoverable error in a Mamba command-definition invariant.
class MambaRegistryError extends ArgumentError {
  new([super.message]);
  new value(super.value, [super.name, super.message]) : super.value();
  @override
  String toString() => 'MambaRegistryError: ${super.toString()}';
}

/// A recoverable failure rendered to the user with a nonzero process status.
///
/// Throw this from command behavior or hooks to reject an invocation. Returning
/// an error string instead is successful output. Other caught exceptions are
/// normalized to this type with status 1; Dart errors are not caught.
class MambaException implements Exception {
  /// Creates a failure whose [exitCode] must be between 1 and 255, inclusive.
  ///
  /// Throws [ArgumentError] for an out-of-range status.
  new(this.message, {this.exitCode = 1}) {
    if (exitCode < 1 || exitCode > 255) {
      throw ArgumentError.value(
        exitCode,
        'exitCode',
        'must be between 1 and 255',
      );
    }
  }

  /// The user-facing diagnostic delivered to stderr by production execution.
  final String message;

  /// The nonzero status used for this failure, between 1 and 255 inclusive.
  final int exitCode;

  @override
  String toString() => message;
}

/// A recoverable failure producing or writing an integration artifact.
class MambaIntegrationException extends MambaException {
  new(super.message, {super.exitCode});
}
