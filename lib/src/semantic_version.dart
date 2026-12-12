import 'package:mamba/errors.dart';

/// Whether [value] is a complete Semantic Version 2.0.0 spelling.
bool _isSemanticVersion(String value) {
  final match = _semanticVersion.firstMatch(value);
  return match != null && match.end == value.length;
}

/// Returns [value] when it is a Semantic Version 2.0.0 spelling.
///
/// Throws [MambaRegistryError] using Mamba's shared version diagnostic when it
/// is not. This helper is internal even though the error type is public.
String requireSemanticVersion(String value) {
  if (_isSemanticVersion(value)) return value;
  throw MambaRegistryError('version must be a Semantic Version 2.0.0 value');
}

final RegExp _semanticVersion = RegExp(
  r'^(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)'
  r'(?:-((?:0|[1-9]\d*|\d*[A-Za-z-][0-9A-Za-z-]*)'
  r'(?:\.(?:0|[1-9]\d*|\d*[A-Za-z-][0-9A-Za-z-]*))*))?'
  r'(?:\+([0-9A-Za-z-]+(?:\.[0-9A-Za-z-]+)*))?$',
);
