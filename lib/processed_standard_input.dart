import 'dart:convert';

/// Data read from the invocation's standard input.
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
  dynamic get json => jsonDecode(utf8Text);
}
