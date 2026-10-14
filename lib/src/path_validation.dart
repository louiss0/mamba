/// Checks path spelling only; never resolves a path or accesses the filesystem.
///
/// Drive prefixes and leading backslashes select Windows. Explicit POSIX roots
/// and dot-relative prefixes win over later backslashes; otherwise a backslash
/// selects Windows and the fallback is POSIX. There is no dialect retry.
bool isValidPath(String text) {
  if (text.isEmpty || text.contains('\u0000')) return false;
  final windows =
      _drive.hasMatch(text) ||
      text.startsWith(r'\') ||
      (!(text.startsWith('/') ||
              text.startsWith('./') ||
              text.startsWith('../')) &&
          text.contains(r'\'));
  if (!windows) return true;
  if (text.startsWith(r'\\.\')) return false;
  if (text.startsWith(r'\\?\')) {
    final body = text.substring(4);
    if (body.toUpperCase().startsWith(r'UNC\')) {
      return _unc(body.substring(4), extended: true);
    }
    if (!_extendedDrive.hasMatch(body)) return false;
    return _components(body.substring(3), extended: true);
  }
  // Forward slashes are ordinary Win32 separators, but never rewrite argv.
  final ordinary = text.replaceAll('/', r'\');
  if (ordinary.startsWith(r'\\')) {
    return _unc(ordinary.substring(2), extended: false);
  }
  var body = _drive.hasMatch(ordinary) ? ordinary.substring(2) : ordinary;
  if (body.startsWith(r'\')) body = body.substring(1);
  return _components(body, extended: false);
}

final _drive = RegExp(r'^[A-Za-z]:');
final _extendedDrive = RegExp(r'^[A-Za-z]:\\');
final _forbidden = RegExp(r'[\x00-\x1f<>:"/|?*]');
final _device = RegExp(r'^(CON|PRN|AUX|NUL|COM[1-9¹²³]|LPT[1-9¹²³])$');
final _trailingAsciiSpaces = RegExp(r' +$');

bool _unc(String body, {required bool extended}) {
  final parts = body.split(r'\');
  if (parts.length < 2 ||
      parts
          .take(2)
          .any(
            (part) =>
                part.isEmpty ||
                part == '.' ||
                part == '..' ||
                !_component(part, extended: false),
          )) {
    return false;
  }
  return _components(parts.skip(2).join(r'\'), extended: extended);
}

bool _components(String body, {required bool extended}) {
  final parts = body.split(r'\');
  // A root or one trailing separator is valid; an interior empty name is not.
  if (extended && parts.take(parts.length - 1).any((part) => part.isEmpty)) {
    return false;
  }
  return parts.every((part) => _component(part, extended: extended));
}

bool _component(String part, {required bool extended}) {
  if (_forbidden.hasMatch(part)) return false;
  if (extended || part.isEmpty || part == '.' || part == '..') return true;
  if (part.endsWith(' ') || part.endsWith('.')) return false;
  // Other Unicode whitespace is significant filename text, not Win32 padding.
  final base = part
      .split('.')
      .first
      .replaceFirst(_trailingAsciiSpaces, '')
      .toUpperCase();
  return !_device.hasMatch(base);
}
