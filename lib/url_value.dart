/// A host-bearing URL retaining its exact input spelling and parsed components.
///
/// Construct through [UrlValue.parse]. Reading `original` is an explicit
/// raw-data access: it may contain passwords or query secrets. [toString]
/// deliberately redacts the entire value; it is not a URL serialization API.
final class const UrlValue._(final String original, final Uri uri) {
  /// Parses a URL without repairing malformed text or contacting its host.
  ///
  /// Requires `scheme://host`, an ASCII DNS-style name or IP literal, and an
  /// optional decimal port in 0–65535. Localhost and other single-label names
  /// are allowed. International hosts must use punycode; Unicode is accepted
  /// in other components. User-info, queries and fragments are supported.
  /// Scoped IPv6 and IPvFuture literals are not supported.
  ///
  /// Throws [FormatException] without retaining the rejected input as its
  /// source or including any part of it in the message.
  factory parse(String text) {
    try {
      for (final rune in text.runes) {
        if (rune <= 0x20 ||
            (rune >= 0x7f && rune <= 0x9f) ||
            (rune >= 0xd800 && rune <= 0xdfff) ||
            String.fromCharCode(rune).trim().isEmpty) {
          throw const FormatException();
        }
      }
      final parts = _structure.firstMatch(text);
      if (parts == null) throw const FormatException();
      var authority = parts[2]!;
      final at = authority.indexOf('@');
      if (at >= 0) {
        if (at != authority.lastIndexOf('@')) throw const FormatException();
        _component(authority.substring(0, at), _userInfoCharacters);
        authority = authority.substring(at + 1);
      }
      _authority(authority);
      _component(parts[3]!, _pathCharacters);
      _component(parts[4] ?? '', _queryCharacters);
      _component(parts[5] ?? '', _queryCharacters);
      return UrlValue._(text, Uri.parse(text));
    } on FormatException {
      throw const FormatException(
        'Invalid URL: expected a well-formed explicit scheme, host and optional port.',
      );
    }
  }

  static final _structure = RegExp(
    r'^([A-Za-z][A-Za-z0-9+.-]*)://([^/?#]*)([^?#]*)(?:\?([^#]*))?(?:#([^#]*))?$',
  );
  static final _label = RegExp(
    r'^[A-Za-z0-9](?:[A-Za-z0-9-]{0,61}[A-Za-z0-9])?$',
  );
  static final _digits = RegExp(r'^[0-9]+$');
  static final _ipv4Like = RegExp(r'^[0-9.]+$');
  static final _hex = RegExp(r'^[0-9A-Fa-f]{2}$');
  static const _userInfoCharacters = "-._~!\$&'()*+,;=:";
  static const _pathCharacters = "$_userInfoCharacters@/";
  static const _queryCharacters = '$_pathCharacters?';

  static void _authority(String text) {
    String host;
    String? port;
    if (text.startsWith('[')) {
      final close = text.indexOf(']');
      if (close < 0) throw const FormatException();
      host = text.substring(1, close);
      if (host.contains('%')) throw const FormatException();
      Uri.parseIPv6Address(host);
      final rest = text.substring(close + 1);
      if (rest.isNotEmpty) {
        if (!rest.startsWith(':')) throw const FormatException();
        port = rest.substring(1);
      }
    } else {
      final colon = text.indexOf(':');
      host = colon < 0 ? text : text.substring(0, colon);
      if (colon >= 0) port = text.substring(colon + 1);
      _host(host);
    }
    if (port != null) {
      if (!_digits.hasMatch(port)) throw const FormatException();
      final number = int.tryParse(port);
      if (number == null || number > 65535) throw const FormatException();
    }
  }

  static void _host(String host) {
    if (host.endsWith('.')) host = host.substring(0, host.length - 1);
    if (host.isEmpty || host.length > 253) throw const FormatException();
    if (host.contains('.') && _ipv4Like.hasMatch(host)) {
      Uri.parseIPv4Address(host);
      return;
    }
    if (host.split('.').any((label) => !_label.hasMatch(label))) {
      throw const FormatException();
    }
  }

  static void _component(String text, String punctuation) {
    for (var index = 0; index < text.length; index++) {
      final code = text.codeUnitAt(index);
      if (code == 0x25) {
        if (index + 2 >= text.length ||
            !_hex.hasMatch(text.substring(index + 1, index + 3))) {
          throw const FormatException();
        }
        index += 2;
      } else if (code < 128 &&
          !(code >= 65 && code <= 90) &&
          !(code >= 97 && code <= 122) &&
          !(code >= 48 && code <= 57) &&
          !punctuation.contains(text[index])) {
        throw const FormatException();
      }
    }
  }

  /// Equality uses the exact original spelling, not normalized URI equality.
  @override
  bool operator ==(Object other) =>
      other is UrlValue && original == other.original;

  @override
  int get hashCode => original.hashCode;

  /// A secret-safe display value; use `original` explicitly to serialize.
  @override
  String toString() => '[URL]';
}
