import 'dart:convert';

/// Data buffered to EOF from the invocation's pipe or regular-file stdin.
///
/// An empty redirected stream produces a value with empty [bytes], not `null`.
/// Ignored interactive stdin or omitted fake input is represented by `null` at
/// the hook boundary. The executor controls the accepted buffered byte limit;
/// this value itself does not impose a size policy.
///
/// [bytes] contains the buffered raw input, not a live stream. Decoding is lazy
/// and performed on each getter access. Use [bytes] directly for binary or
/// non-UTF-8 input; text and JSON decoding assume UTF-8.
final class ProcessedStandardInput {
  /// Retains [bytes] without copying; callers must not mutate it while in use.
  const new(this.bytes);

  /// The buffered raw bytes, retained with the supplied list's mutability.
  final List<int> bytes;

  /// The UTF-8 text, equivalent to [utf8Text].
  ///
  /// Throws [FormatException] for invalid UTF-8.
  String get text => utf8Text;

  /// The bytes decoded as UTF-8, rejecting malformed sequences.
  ///
  /// Throws [FormatException] for invalid UTF-8.
  String get utf8Text => utf8.decode(bytes);

  /// The UTF-8 text decoded as an unvalidated JSON value.
  ///
  /// May return a map, list, scalar, or `null`. Validate the shape before using
  /// it as application data. Throws [FormatException] for invalid UTF-8 or JSON.
  Object? get json => jsonDecode(utf8Text);
}
