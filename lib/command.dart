import 'dart:async';

import 'package:mamba/context.dart';
import 'package:mamba/errors.dart';
import 'package:mamba/processed_standard_input.dart';
import 'package:mamba/registry.dart' show MambaCommandNotFoundException;

export 'completion_command.dart'
    show CompletionCommand, CompletionFileWriter, ShellCompletion;
export 'manual_command.dart' show ManualCommand;
export 'processed_standard_input.dart' show ProcessedStandardInput;

/// The name and help text of a declared command-line input.
abstract interface class InputDefinition {
  /// The declaration name, without leading dashes.
  ///
  /// Names are letter-led words separated by single hyphens or underscores.
  /// Accessor paths join independently valid names with dots. Help and version
  /// names and their short aliases are reserved.
  String get name;

  /// The optional description displayed in help and completion metadata.
  ///
  /// Manual pages interpret this text as the inline lightweight markup
  /// vocabulary documented by [DocumentationSection]. Help output renders the
  /// same markup with semantic terminal styles, while shell completion
  /// integrations strip it to the visible plain text.
  String? get description;
}

/// A retained scalar or aggregate declaration readable through [ValueOf].
///
/// Keep the same instance used when registering the input or group; creating
/// another declaration with an equal name does not produce a valid handle.
abstract interface class ParsedValue<T>;

/// An identity-based, typed handle for a parsed command value.
///
/// The declaration family is closed: applications use the concrete input types
/// rather than adding new value codecs. Register a declaration before reading
/// it through [ValueOf].
sealed class Input<T> implements InputDefinition, ParsedValue<T> {
  const new();

  /// The exact output type promised by this retained declaration.
  Type get outputType => T;
}

/// A declaration that must be supplied and reads as a non-null [T].
abstract interface class RequiredInput<T> implements Input<T>;

/// A declaration that reads as `null` when omitted.
abstract interface class OptionalInput<T> implements Input<T?>;

/// A declaration that reads as a non-null [T], including when omitted.
abstract interface class DefaultedInput<T> implements Input<T>;

/// Internal validation metadata for whole-content regular-expression checks.
///
/// This mixin is not exported by `package:mamba/mamba.dart`.
mixin RegExpValidated {
  /// The pattern that must match the entire supplied string.
  RegExp get regex;

  /// A pattern accepting every string, including empty and multiline values.
  static final RegExp anyToken = RegExp(r'[\s\S]*');
}

/// Internal regex metadata for filesystem-path declarations.
///
/// Declarations describe accepted spelling; Parser executes the regex. Registry
/// creation uses the same metadata to check defaults. This mixin has no validation
/// methods and is not exported by `package:mamba/mamba.dart`.
mixin PathValidated implements RegExpValidated {
  @override
  RegExp get regex => syntax;

  // Drive prefixes and leading backslashes select Windows. Otherwise explicit
  // POSIX roots/dot-relative prefixes win; a remaining backslash selects Windows.
  static const _windowsSelector =
      r'(?:[A-Za-z]:|\\|(?!(?:/|\./|\.\./))(?=[\s\S]*\\))';
  static const _end = r'(?![\s\S])';
  static const _separator = r'[\\/]';
  static const _character = r'[^\\/\x00-\x1f<>:"|?*]';
  static const _lastCharacter = r'[^\\/\x00-\x1f<>:"|?* .]';
  static const _device = r'(?:CON|PRN|AUX|NUL|COM[1-9¹²³]|LPT[1-9¹²³])';

  // Ordinary names reject devices (even before an extension or ASCII padding)
  // and trailing spaces/dots. Empty and navigation components remain legal.
  static const _name =
      '(?!$_device *(?:\\.|$_separator|$_end))$_character*$_lastCharacter';
  static const _component = '(?:\\.{1,2}|$_name)?';
  static const _ordinaryBody = '(?:$_component$_separator)*$_component';
  static const _ordinaryUnc =
      '$_separator{2}$_name$_separator$_name(?:$_separator$_ordinaryBody)?';
  static const _ordinaryLocal =
      '(?!$_separator{2})(?:[A-Za-z]:)?$_separator?$_ordinaryBody';

  // Extended paths use backslashes only and forbid empty interior components.
  // Their server/share names still follow ordinary rules; later names may be
  // devices or end in spaces/dots.
  static const _extendedBody = '(?:$_character+\\\\)*$_character*';
  static const _extended =
      r'\\\\\?\\'
      '(?:[A-Za-z]:\\\\$_extendedBody|'
      'UNC\\\\$_name\\\\$_name(?:\\\\$_extendedBody)?)';

  /// Whole-path spelling, without resolution, rewriting, or filesystem access.
  static final RegExp syntax = RegExp(
    '^(?:(?!$_windowsSelector)[^\\x00]+|'
    '(?=$_windowsSelector)(?:$_extended|$_ordinaryUnc|$_ordinaryLocal))$_end',
    caseSensitive: false,
  );
}

/// Internal metadata for file paths with a non-navigation final component.
///
/// Not exported by `package:mamba/mamba.dart`.
mixin FilePathValidated implements PathValidated {
  /// Literal case-sensitive suffix restrictions for parsing and completion.
  /// An empty list accepts all lexical filenames, including extensionless ones. Each suffix must start with a dot and
  /// contain at least one following character, for example `.txt` or `.tar.gz`.
  /// Registry creation rejects suffixes without a leading dot.
  /// The supplied list is retained, not copied. Prefer a const list and do not
  /// mutate it after registration. The registry validates its entries.
  List<String> get suffixes;

  @override
  RegExp get regex => syntax;

  /// A nonempty filename beyond any drive or UNC share root, not `.` or `..`.
  static final RegExp syntax = RegExp(
    '^(?=${PathValidated.syntax.pattern})'
    '(?:(?!${PathValidated._windowsSelector})'
    '(?:[^\\x00]*/)?(?!\\.{1,2}${PathValidated._end})[^/\\x00]+|'
    '(?=${PathValidated._windowsSelector})'
    '(?!(?:${PathValidated._separator}{2}|\\\\\\\\\\?\\\\UNC\\\\)'
    '[^\\\\/]+${PathValidated._separator}[^\\\\/]+${PathValidated._end})'
    '(?:[\\s\\S]*${PathValidated._separator}|[A-Za-z]:)?'
    '(?!\\.{1,2}${PathValidated._end})[^\\\\/:]+)${PathValidated._end}',
    caseSensitive: false,
  );
}

/// Internal metadata for separator-terminated folder paths.
///
/// Not exported by `package:mamba/mamba.dart`.
mixin FolderPathValidated implements PathValidated {
  @override
  RegExp get regex => syntax;

  /// A trailing separator belonging to the inferred path dialect.
  static final RegExp syntax = RegExp(
    '^(?=${PathValidated.syntax.pattern})'
    '(?:[\\s\\S]*/|(?=${PathValidated._windowsSelector})[\\s\\S]*\\\\)'
    '${PathValidated._end}',
    caseSensitive: false,
  );
}

/// Internal metadata identifying a host-bearing URL declaration.
mixin UrlValidated {
  /// Optional scheme-name allowlist, compared case-insensitively.
  /// Null accepts any hosted scheme; a supplied list must be nonempty.
  /// Retained configuration is validated at registration, not mutated.
  List<String>? get allowedSchemes;
}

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

/// An enum-owned, exact CLI spelling instead of the enum member's `name`.
///
/// Implement this on an enum to opt in. Spellings are case-sensitive and must
/// be unique among the choices offered by a declaration. Member names are not
/// accepted as implicit aliases after opting in.
abstract interface class MambaEnumValue {
  /// The exact text accepted for this enum member.
  String get value;
}

/// Internal metadata for the enum members offered by a choice declaration.
mixin ChoiceValidated<T extends Enum> {
  /// Retained offered choices, validated for nonempty unique CLI spellings.
  List<T> get choices;
}

/// Shared value-bound metadata, independent of repeated token cardinality.
///
/// Repeated positionals reserve `max` for token count, so numeric consumers
/// read [range] rather than inferring value bounds from a `max` getter.
mixin NumericValueRangeValidated<T extends num> {
  /// Inclusive bounds; omitted ranges and null bounds are unbounded.
  ({T? min, T? max})? get range;
}

/// Internal metadata for inclusive numeric bounds on single-valued inputs.
mixin NumericRangeValidated<T extends num>
    implements NumericValueRangeValidated<T> {
  @override
  ({T? min, T? max})? get range;

  /// The inclusive lower bound, or `null` for no lower bound.
  T? get min => range?.min;

  /// The inclusive upper bound, or `null` for no upper bound.
  T? get max => range?.max;
}

/// Internal metadata for finite decimal increments anchored at the lower bound.
mixin NumericStepValidated {
  /// The finite positive increment, or `null` for no step constraint.
  ///
  /// A non-null step requires both finite, ordered bounds. Accepted values are
  /// increments from the minimum, with floating-point tolerance applied by the
  /// parser; an unreachable maximum is not an accepted stepped value.
  double? get step;
}

/// Internal metadata for a declaration's fallback value.
abstract interface class DefaultValue<T> {
  /// The value used only when the declaration is omitted.
  T get defaultValue;
}

/// A value assigned by its position before the first `--` delimiter.
///
/// Positionals are allocated in declaration order, not by validator matching.
/// A supplied regex must match the entire assigned token. The default accepts
/// empty and whitespace-containing strings; shell tokenization is already done.
sealed class Positional<T> extends Input<T> with RegExpValidated {
  // Retain the public regex parameter while deferring the default lookup so
  // declarations without a regex can be const.
  // ignore: prefer_initializing_formals
  const new(this.name, {this.description, RegExp? regex}) : _regex = regex;
  @override
  final String name;
  @override
  final String? description;
  final RegExp? _regex;
  @override
  RegExp get regex => _regex ?? RegExpValidated.anyToken;
}

/// A positional that must receive at least one token.
sealed class MandatoryPositional<T> extends Positional<T>
    implements RequiredInput<T> {
  const new(super.name, {super.description, super.regex});
}

/// A positional that may be omitted, returning null or a declared default.
sealed class DiscretionaryPositional<T> extends Positional<T> {
  const new(super.name, {super.description, super.regex});
}

/// A positional whose omitted value is `null`.
sealed class OptionalPositional<T> extends DiscretionaryPositional<T?>
    implements OptionalInput<T> {
  const new(super.name, {super.description, super.regex});
}

/// A positional whose omitted value is its declared default.
sealed class DefaultedPositional<T> extends DiscretionaryPositional<T>
    implements DefaultedInput<T> {
  const new(super.name, {super.description, super.regex});
}

/// A required string positional validated against an optional whole-token regex.
///
/// Use [optional] when omission should read as `null` instead of failing.
///
/// Register this declaration as a mandatory positional. A regex can constrain
/// the whole token; retain the declaration to read its validated string.
///
/// ```dart
/// import 'package:mamba/mamba.dart';
///
/// final class SlugCommand() extends Command {
///   static final slug = NormalPositional('slug', regex: RegExp(r'[a-z][a-z0-9-]*'));
///   this : super(mandatoryPositionals: [slug]);
///   @override
///   String get name => 'slug';
///   @override
///   String get shortDescription => 'Display a validated slug.';
///   @override
///   String run(ValueOf valueOf, List<String> args) => 'Slug: ${valueOf(slug)}\n';
/// }
///
/// Future<void> main() => Executor('tool', 'Slug tools.', '1.0.0', [
///   SlugCommand(),
/// ]).create().execute(['slug', 'release-1']); // Slug: release-1
/// ```
final class NormalPositional extends MandatoryPositional<String> {
  const new(super.name, {super.description, super.regex});

  /// Declares a string positional that reads as `null` when omitted.
  static OptionalPositional<String> optional(
    String name, {
    String? description,
    RegExp? regex,
  }) => _OptionalNormalPositional(name, description: description, regex: regex);
}

final class _OptionalNormalPositional extends OptionalPositional<String> {
  const new(super.name, {super.description, super.regex});
}

/// A required positional that resolves an exact spelling to an enum member.
///
/// Offered choices must be nonempty and have unique spellings. Ordinary enums
/// use their member names; [MambaEnumValue] enums use their declared values.
/// Choices are retained directly and validated at registration.
///
/// The positional spelling resolves to an enum member, not a raw string.
///
/// ```dart
/// import 'package:mamba/mamba.dart';
///
/// enum Format { json, text }
/// final class FormatCommand() extends Command {
///   static final format = ChoicePositional<Format>('format', choices: Format.values);
///   this : super(mandatoryPositionals: [format]);
///   @override
///   String get name => 'format';
///   @override
///   String get shortDescription => 'Display a format choice.';
///   @override
///   String run(ValueOf valueOf, List<String> args) => 'Format: ${valueOf(format).name}\n';
/// }
///
/// Future<void> main() => Executor('tool', 'Format tools.', '1.0.0', [
///   FormatCommand(),
/// ]).create().execute(['format', 'json']); // Format: json
/// ```
final class ChoicePositional<T extends Enum> extends MandatoryPositional<T>
    with ChoiceValidated<T> {
  const new(super.name, {super.description, required this.choices});

  /// Declares an enum positional that reads as `null` when omitted.
  static OptionalPositional<T> optional<T extends Enum>(
    String name, {
    String? description,
    required List<T> choices,
  }) => _OptionalChoicePositional(
    name,
    description: description,
    choices: choices,
  );

  /// Declares an enum positional with an offered [defaultValue] for omission.
  ///
  /// Registry creation rejects a default that is not in [choices].
  static DefaultedPositional<T> withDefault<T extends Enum>(
    String name, {
    String? description,
    required List<T> choices,
    required T defaultValue,
  }) => _DefaultedChoicePositional(
    name,
    description: description,
    choices: choices,
    defaultValue: defaultValue,
  );

  @override
  final List<T> choices;
}

final class _OptionalChoicePositional<T extends Enum>
    extends OptionalPositional<T>
    with ChoiceValidated<T> {
  const new(super.name, {super.description, required this.choices});

  @override
  final List<T> choices;
}

final class _DefaultedChoicePositional<T extends Enum>
    extends DefaultedPositional<T>
    with ChoiceValidated<T>
    implements DefaultValue<T> {
  const new(
    super.name, {
    super.description,
    required this.choices,
    required this.defaultValue,
  });

  @override
  final List<T> choices;
  @override
  final T defaultValue;
}

/// Internal cardinality and immutable-storage metadata for repeated positionals.
abstract interface class RepeatedPositionalDefinition
    implements InputDefinition {
  int get max;
  Object freezeValues(List<Object> values);
}

/// A required positional collecting one to [max] values into an immutable list.
///
/// [max] is a positive finite maximum, not an exact count. Allocation reserves
/// one token for each following required positional before assigning this list.
/// A validator rejects assigned values; it never discovers a boundary.
sealed class RepeatedPositional<T> extends MandatoryPositional<List<T>>
    implements RepeatedPositionalDefinition {
  const new(super.name, {super.description, super.regex, this.max = 1});

  @override
  final int max;
  @override
  List<T> freezeValues(List<Object> values) =>
      List.unmodifiable(values.cast<T>());
}

/// A required, finite list of string positionals.
///
/// Each assigned token must match the supplied whole-token regex. See
/// [RepeatedPositional] for allocation and maximum-cardinality rules.
///
/// Set `max` to the maximum number of positional tokens to collect. This
/// invocation supplies two files even though the maximum is three.
///
/// ```dart
/// import 'package:mamba/mamba.dart';
///
/// final class FilesCommand() extends Command {
///   static final files = RepeatedStringPositional('files', max: 3);
///   this : super(mandatoryPositionals: [files]);
///   @override
///   String get name => 'files';
///   @override
///   String get shortDescription => 'Display selected files.';
///   @override
///   String run(ValueOf valueOf, List<String> args) => '${valueOf(files).join(', ')}\n';
/// }
///
/// Future<void> main() => Executor('tool', 'File tools.', '1.0.0', [
///   FilesCommand(),
/// ]).create().execute(['files', 'one.txt', 'two.txt']); // one.txt, two.txt
/// ```
final class RepeatedStringPositional extends RepeatedPositional<String> {
  const new(super.name, {super.description, super.regex, super.max = 1});

  /// Declares a finite string list that reads as `null` when omitted.
  ///
  /// [max] must be positive; supplied lists are immutable.
  static OptionalPositional<List<String>> optional(
    String name, {
    String? description,
    RegExp? regex,
    int max = 1,
  }) => _OptionalRepeatedStringPositional(
    name,
    description: description,
    regex: regex,
    max: max,
  );
}

final class _OptionalRepeatedStringPositional
    extends OptionalPositional<List<String>>
    implements RepeatedPositionalDefinition {
  const new(super.name, {super.description, super.regex, this.max = 1});

  @override
  final int max;
  @override
  List<String> freezeValues(List<Object> values) =>
      List.unmodifiable(values.cast<String>());
}

/// A required, finite list of enum positionals using exact choice spellings.
///
/// Parsed lists are immutable; choices are retained directly. See [ChoicePositional]
/// for spelling rules and [RepeatedPositional] for token allocation.
///
/// Register a bounded list of enum positionals and read the resulting members.
///
/// ```dart
/// import 'package:mamba/mamba.dart';
///
/// enum Platform { linux, windows }
/// final class PlatformsCommand() extends Command {
///   static final platforms = RepeatedChoicePositional<Platform>(
///     'platforms', choices: Platform.values, max: 2,
///   );
///   this : super(mandatoryPositionals: [platforms]);
///   @override
///   String get name => 'platforms';
///   @override
///   String get shortDescription => 'Display selected platforms.';
///   @override
///   String run(ValueOf valueOf, List<String> args) =>
///       '${valueOf(platforms).map((platform) => platform.name).join(', ')}\n';
/// }
///
/// Future<void> main() => Executor('tool', 'Platform tools.', '1.0.0', [
///   PlatformsCommand(),
/// ]).create().execute(['platforms', 'linux', 'windows']); // linux, windows
/// ```
final class RepeatedChoicePositional<T extends Enum>
    extends RepeatedPositional<T>
    with ChoiceValidated<T> {
  const new(
    super.name, {
    super.description,
    required this.choices,
    super.max = 1,
  });

  /// Declares a finite enum list that reads as `null` when omitted.
  static OptionalPositional<List<T>> optional<T extends Enum>(
    String name, {
    String? description,
    required List<T> choices,
    int max = 1,
  }) => _OptionalRepeatedChoicePositional(
    name,
    description: description,
    choices: choices,
    max: max,
  );

  /// Declares a finite enum list with an immutable fallback for omission.
  ///
  /// Every [defaultValue] member must be in [choices], and the default list
  /// must fit within [max]. Explicit values replace the default list.
  static DefaultedPositional<List<T>> withDefault<T extends Enum>(
    String name, {
    String? description,
    required List<T> choices,
    required List<T> defaultValue,
    int max = 1,
  }) => _DefaultedRepeatedChoicePositional(
    name,
    description: description,
    choices: choices,
    defaultValue: defaultValue,
    max: max,
  );

  @override
  final List<T> choices;
}

final class _OptionalRepeatedChoicePositional<T extends Enum>
    extends OptionalPositional<List<T>>
    with ChoiceValidated<T>
    implements RepeatedPositionalDefinition {
  const new(
    super.name, {
    super.description,
    required this.choices,
    this.max = 1,
  });

  @override
  final List<T> choices;
  @override
  final int max;
  @override
  List<T> freezeValues(List<Object> values) =>
      List.unmodifiable(values.cast<T>());
}

final class _DefaultedRepeatedChoicePositional<T extends Enum>
    extends DefaultedPositional<List<T>>
    with ChoiceValidated<T>
    implements DefaultValue<List<T>>, RepeatedPositionalDefinition {
  const new(
    super.name, {
    super.description,
    required this.choices,
    required this.defaultValue,
    this.max = 1,
  });

  @override
  final List<T> choices;
  @override
  final List<T> defaultValue;
  @override
  final int max;
  @override
  List<T> freezeValues(List<Object> values) =>
      List.unmodifiable(values.cast<T>());
}

/// A required signed decimal integer, with inclusive [range] bounds.
///
/// Retain this handle and read it with [ValueOf]. Use [optional] for nullable
/// omission or [withDefault] for a validated fallback. Bare negative numbers
/// are accepted before `--`; raw trailing arguments never fill positionals.
final class IntPositional extends MandatoryPositional<int>
    with NumericRangeValidated<int> {
  const new(super.name, {super.description, this.range});

  /// Declares an explicitly required integer positional.
  static MandatoryPositional<int> required(
    String name, {
    String? description,
    ({int? min, int? max})? range,
  }) => IntPositional(name, description: description, range: range);

  /// Declares an integer that reads as null when omitted.
  static OptionalPositional<int> optional(
    String name, {
    String? description,
    ({int? min, int? max})? range,
  }) => _OptionalIntPositional(name, description: description, range: range);

  /// Declares an integer fallback, checked against [range] at registration.
  static DefaultedPositional<int> withDefault(
    String name, {
    String? description,
    ({int? min, int? max})? range,
    required int defaultValue,
  }) => _DefaultedIntPositional(
    name,
    description: description,
    range: range,
    defaultValue: defaultValue,
  );

  @override
  final ({int? min, int? max})? range;
}

final class _OptionalIntPositional extends OptionalPositional<int>
    with NumericRangeValidated<int> {
  const new(super.name, {super.description, this.range});
  @override
  final ({int? min, int? max})? range;
}

final class _DefaultedIntPositional extends DefaultedPositional<int>
    with NumericRangeValidated<int>
    implements DefaultValue<int> {
  const new(
    super.name, {
    super.description,
    this.range,
    required this.defaultValue,
  });
  @override
  final ({int? min, int? max})? range;
  @override
  final int defaultValue;
}

/// A required finite decimal positional using [DoubleOption]'s numeric rules.
///
/// Accepts signed integer or decimal syntax, not exponent notation, NaN or
/// infinity. [range] bounds are inclusive. A finite positive [step] requires
/// both finite bounds and is anchored at the minimum. Defaults obey these same
/// rules. Use [optional] or [withDefault] for discretionary declarations.
final class DoublePositional extends MandatoryPositional<double>
    with NumericRangeValidated<double>, NumericStepValidated {
  const new(super.name, {super.description, this.range, this.step});

  /// Declares an explicitly required decimal positional.
  static MandatoryPositional<double> required(
    String name, {
    String? description,
    ({double? min, double? max})? range,
    double? step,
  }) => DoublePositional(
    name,
    description: description,
    range: range,
    step: step,
  );

  /// Declares a decimal that reads as null when omitted.
  static OptionalPositional<double> optional(
    String name, {
    String? description,
    ({double? min, double? max})? range,
    double? step,
  }) => _OptionalDoublePositional(
    name,
    description: description,
    range: range,
    step: step,
  );

  /// Declares a finite fallback checked against the bounds and step.
  static DefaultedPositional<double> withDefault(
    String name, {
    String? description,
    ({double? min, double? max})? range,
    double? step,
    required double defaultValue,
  }) => _DefaultedDoublePositional(
    name,
    description: description,
    range: range,
    step: step,
    defaultValue: defaultValue,
  );

  @override
  final ({double? min, double? max})? range;
  @override
  final double? step;
}

final class _OptionalDoublePositional extends OptionalPositional<double>
    with NumericRangeValidated<double>, NumericStepValidated {
  const new(super.name, {super.description, this.range, this.step});
  @override
  final ({double? min, double? max})? range;
  @override
  final double? step;
}

final class _DefaultedDoublePositional extends DefaultedPositional<double>
    with NumericRangeValidated<double>, NumericStepValidated
    implements DefaultValue<double> {
  const new(
    super.name, {
    super.description,
    this.range,
    this.step,
    required this.defaultValue,
  });
  @override
  final ({double? min, double? max})? range;
  @override
  final double? step;
  @override
  final double defaultValue;
}

/// A finite immutable list of signed integers using [IntPositional]'s rules.
///
/// [max] is the positive token maximum, not a numeric bound; [range] constrains
/// each value. Allocation reserves tokens for later required positionals and
/// never reallocates an invalid assigned value. Set [unique] to reject duplicates.
final class RepeatedIntPositional extends RepeatedPositional<int>
    with NumericValueRangeValidated<int>, PositionalUniqueness {
  const new(
    super.name, {
    super.description,
    super.max = 1,
    this.range,
    this.unique = false,
  });

  /// Declares an explicitly required integer list.
  static RepeatedPositional<int> required(
    String name, {
    String? description,
    int max = 1,
    ({int? min, int? max})? range,
    bool unique = false,
  }) => RepeatedIntPositional(
    name,
    description: description,
    max: max,
    range: range,
    unique: unique,
  );

  /// Declares an integer list that reads as null when omitted.
  static OptionalPositional<List<int>> optional(
    String name, {
    String? description,
    int max = 1,
    ({int? min, int? max})? range,
    bool unique = false,
  }) => _OptionalRepeatedIntPositional(
    name,
    description: description,
    max: max,
    range: range,
    unique: unique,
  );

  /// Declares an immutable fallback; explicit values replace the entire list.
  ///
  /// Defaults must fit [max] and obey [range] and [unique].
  static DefaultedPositional<List<int>> withDefault(
    String name, {
    String? description,
    int max = 1,
    ({int? min, int? max})? range,
    bool unique = false,
    required List<int> defaultValue,
  }) => _DefaultedRepeatedIntPositional(
    name,
    description: description,
    max: max,
    range: range,
    unique: unique,
    defaultValue: defaultValue,
  );

  @override
  final ({int? min, int? max})? range;
  @override
  final bool unique;
}

final class _OptionalRepeatedIntPositional extends OptionalPositional<List<int>>
    with NumericValueRangeValidated<int>, PositionalUniqueness
    implements RepeatedPositionalDefinition {
  const new(
    super.name, {
    super.description,
    this.max = 1,
    this.range,
    this.unique = false,
  });
  @override
  final int max;
  @override
  final ({int? min, int? max})? range;
  @override
  final bool unique;
  @override
  List<int> freezeValues(List<Object> values) =>
      List.unmodifiable(values.cast<int>());
}

final class _DefaultedRepeatedIntPositional
    extends DefaultedPositional<List<int>>
    with NumericValueRangeValidated<int>, PositionalUniqueness
    implements RepeatedPositionalDefinition, DefaultValue<List<int>> {
  const new(
    super.name, {
    super.description,
    this.max = 1,
    this.range,
    this.unique = false,
    required this.defaultValue,
  });
  @override
  final int max;
  @override
  final ({int? min, int? max})? range;
  @override
  final bool unique;
  @override
  final List<int> defaultValue;
  @override
  List<int> freezeValues(List<Object> values) =>
      List.unmodifiable(values.cast<int>());
}

/// A finite immutable decimal list using [DoublePositional]'s validation rules.
///
/// [max] limits token count; [range] and [step] constrain each assigned value.
/// Defaults and supplied values follow the same finite, range, step and
/// [unique] rules. See [RepeatedPositional] for structural allocation.
final class RepeatedDoublePositional extends RepeatedPositional<double>
    with
        NumericValueRangeValidated<double>,
        NumericStepValidated,
        PositionalUniqueness {
  const new(
    super.name, {
    super.description,
    super.max = 1,
    this.range,
    this.step,
    this.unique = false,
  });

  /// Declares an explicitly required decimal list.
  static RepeatedPositional<double> required(
    String name, {
    String? description,
    int max = 1,
    ({double? min, double? max})? range,
    double? step,
    bool unique = false,
  }) => RepeatedDoublePositional(
    name,
    description: description,
    max: max,
    range: range,
    step: step,
    unique: unique,
  );

  /// Declares a decimal list that reads as null when omitted.
  static OptionalPositional<List<double>> optional(
    String name, {
    String? description,
    int max = 1,
    ({double? min, double? max})? range,
    double? step,
    bool unique = false,
  }) => _OptionalRepeatedDoublePositional(
    name,
    description: description,
    max: max,
    range: range,
    step: step,
    unique: unique,
  );

  /// Declares an immutable fallback; explicit values replace the entire list.
  ///
  /// Defaults must fit [max] and obey [range], [step] and [unique].
  static DefaultedPositional<List<double>> withDefault(
    String name, {
    String? description,
    int max = 1,
    ({double? min, double? max})? range,
    double? step,
    bool unique = false,
    required List<double> defaultValue,
  }) => _DefaultedRepeatedDoublePositional(
    name,
    description: description,
    max: max,
    range: range,
    step: step,
    unique: unique,
    defaultValue: defaultValue,
  );

  @override
  final ({double? min, double? max})? range;
  @override
  final double? step;
  @override
  final bool unique;
}

final class _OptionalRepeatedDoublePositional
    extends OptionalPositional<List<double>>
    with
        NumericValueRangeValidated<double>,
        NumericStepValidated,
        PositionalUniqueness
    implements RepeatedPositionalDefinition {
  const new(
    super.name, {
    super.description,
    this.max = 1,
    this.range,
    this.step,
    this.unique = false,
  });
  @override
  final int max;
  @override
  final ({double? min, double? max})? range;
  @override
  final double? step;
  @override
  final bool unique;
  @override
  List<double> freezeValues(List<Object> values) =>
      List.unmodifiable(values.cast<double>());
}

final class _DefaultedRepeatedDoublePositional
    extends DefaultedPositional<List<double>>
    with
        NumericValueRangeValidated<double>,
        NumericStepValidated,
        PositionalUniqueness
    implements RepeatedPositionalDefinition, DefaultValue<List<double>> {
  const new(
    super.name, {
    super.description,
    this.max = 1,
    this.range,
    this.step,
    this.unique = false,
    required this.defaultValue,
  });
  @override
  final int max;
  @override
  final ({double? min, double? max})? range;
  @override
  final double? step;
  @override
  final bool unique;
  @override
  final List<double> defaultValue;
  @override
  List<double> freezeValues(List<Object> values) =>
      List.unmodifiable(values.cast<double>());
}

/// A required file path, preserved exactly like [FilePathOption].
///
/// [suffixes] restricts accepted filenames and Carapace suggestions.
/// Use [optional] or [withDefault] for discretionary declarations.
final class FilePathPositional extends MandatoryPositional<String>
    with FilePathValidated {
  const new(super.name, {super.description, this.suffixes = const []});
  @override
  final List<String> suffixes;

  /// Declares a required file positional, equivalent to the constructor.
  static MandatoryPositional<String> required(
    String name, {
    String? description,
    List<String> suffixes = const [],
  }) => FilePathPositional(name, description: description, suffixes: suffixes);

  /// Declares a file positional that reads as null when omitted.
  static OptionalPositional<String> optional(
    String name, {
    String? description,
    List<String> suffixes = const [],
  }) => _OptionalFilePathPositional(
    name,
    description: description,
    suffixes: suffixes,
  );

  /// Uses a fallback validated by the registry with the same rules as argv.
  static DefaultedPositional<String> withDefault(
    String name, {
    required String defaultValue,
    String? description,
    List<String> suffixes = const [],
  }) => _DefaultedFilePathPositional(
    name,
    defaultValue: defaultValue,
    description: description,
    suffixes: suffixes,
  );
}

final class _OptionalFilePathPositional extends OptionalPositional<String>
    with FilePathValidated {
  const new(super.name, {super.description, this.suffixes = const []});
  @override
  final List<String> suffixes;
}

final class _DefaultedFilePathPositional extends DefaultedPositional<String>
    with FilePathValidated
    implements DefaultValue<String> {
  const new(
    super.name, {
    required this.defaultValue,
    super.description,
    this.suffixes = const [],
  });
  @override
  final String defaultValue;
  @override
  final List<String> suffixes;
}

/// A required separator-terminated folder path, following [FolderPathOption].
final class FolderPathPositional extends MandatoryPositional<String>
    with FolderPathValidated {
  const new(super.name, {super.description});

  /// Declares a required folder positional, equivalent to the constructor.
  static MandatoryPositional<String> required(
    String name, {
    String? description,
  }) => FolderPathPositional(name, description: description);

  /// Declares a folder positional that reads as null when omitted.
  static OptionalPositional<String> optional(
    String name, {
    String? description,
  }) => _OptionalFolderPathPositional(name, description: description);

  /// Uses a fallback validated by the registry with the same rules as argv.
  static DefaultedPositional<String> withDefault(
    String name, {
    required String defaultValue,
    String? description,
  }) => _DefaultedFolderPathPositional(
    name,
    defaultValue: defaultValue,
    description: description,
  );
}

final class _OptionalFolderPathPositional extends OptionalPositional<String>
    with FolderPathValidated {
  const new(super.name, {super.description});
}

final class _DefaultedFolderPathPositional extends DefaultedPositional<String>
    with FolderPathValidated
    implements DefaultValue<String> {
  const new(super.name, {required this.defaultValue, super.description});
  @override
  final String defaultValue;
}

/// A required hosted URL, returning a validated [UrlValue] like [UrlOption].
///
/// Original text is explicit raw data; automatic default displays are redacted.
final class UrlPositional extends MandatoryPositional<UrlValue>
    with UrlValidated {
  const new(super.name, {super.description, this.allowedSchemes});
  @override
  final List<String>? allowedSchemes;

  /// Declares a required URL positional, equivalent to the constructor.
  static MandatoryPositional<UrlValue> required(
    String name, {
    String? description,
    List<String>? allowedSchemes,
  }) => UrlPositional(
    name,
    description: description,
    allowedSchemes: allowedSchemes,
  );

  /// Declares a URL positional that reads as null when omitted.
  static OptionalPositional<UrlValue> optional(
    String name, {
    String? description,
    List<String>? allowedSchemes,
  }) => _OptionalUrlPositional(
    name,
    description: description,
    allowedSchemes: allowedSchemes,
  );

  /// Uses an already validated fallback from [UrlValue.parse].
  static DefaultedPositional<UrlValue> withDefault(
    String name, {
    required UrlValue defaultValue,
    String? description,
    List<String>? allowedSchemes,
  }) => _DefaultedUrlPositional(
    name,
    defaultValue: defaultValue,
    description: description,
    allowedSchemes: allowedSchemes,
  );
}

final class _OptionalUrlPositional extends OptionalPositional<UrlValue>
    with UrlValidated {
  const new(super.name, {super.description, this.allowedSchemes});
  @override
  final List<String>? allowedSchemes;
}

final class _DefaultedUrlPositional extends DefaultedPositional<UrlValue>
    with UrlValidated
    implements DefaultValue<UrlValue> {
  const new(
    super.name, {
    required this.defaultValue,
    super.description,
    this.allowedSchemes,
  });
  @override
  final List<String>? allowedSchemes;
  @override
  final UrlValue defaultValue;
}

/// Internal exact-value duplicate policy for typed repeated positionals.
mixin PositionalUniqueness {
  bool get unique;
}

/// A required immutable list of file paths, collecting one to [max] tokens.
///
/// Allocation follows [RepeatedPositional], not suffix or validator matching.
/// [unique] rejects exact-text duplicates. Suffixes restrict parsing and completion.
final class RepeatedFilePathPositional extends RepeatedPositional<String>
    with FilePathValidated, PositionalUniqueness {
  const new(
    super.name, {
    super.description,
    super.max = 1,
    this.unique = false,
    this.suffixes = const [],
  });
  @override
  final bool unique;
  @override
  final List<String> suffixes;

  /// Declares a required file list, equivalent to the constructor.
  static MandatoryPositional<List<String>> required(
    String name, {
    String? description,
    int max = 1,
    bool unique = false,
    List<String> suffixes = const [],
  }) => RepeatedFilePathPositional(
    name,
    description: description,
    max: max,
    unique: unique,
    suffixes: suffixes,
  );

  /// Declares a bounded file list that reads as null when omitted.
  static OptionalPositional<List<String>> optional(
    String name, {
    String? description,
    int max = 1,
    bool unique = false,
    List<String> suffixes = const [],
  }) => _OptionalRepeatedFilePathPositional(
    name,
    description: description,
    max: max,
    unique: unique,
    suffixes: suffixes,
  );

  /// Retains a fallback list; parsed values are immutable and explicit tokens replace it.
  static DefaultedPositional<List<String>> withDefault(
    String name, {
    required List<String> defaultValue,
    String? description,
    int max = 1,
    bool unique = false,
    List<String> suffixes = const [],
  }) => _DefaultedRepeatedFilePathPositional(
    name,
    defaultValue: defaultValue,
    description: description,
    max: max,
    unique: unique,
    suffixes: suffixes,
  );
}

final class _OptionalRepeatedFilePathPositional
    extends OptionalPositional<List<String>>
    with FilePathValidated, PositionalUniqueness
    implements RepeatedPositionalDefinition {
  const new(
    super.name, {
    super.description,
    this.max = 1,
    this.unique = false,
    this.suffixes = const [],
  });
  @override
  final int max;
  @override
  final bool unique;
  @override
  final List<String> suffixes;
  @override
  List<String> freezeValues(List<Object> values) =>
      List.unmodifiable(values.cast<String>());
}

final class _DefaultedRepeatedFilePathPositional
    extends DefaultedPositional<List<String>>
    with FilePathValidated, PositionalUniqueness
    implements RepeatedPositionalDefinition, DefaultValue<List<String>> {
  const new(
    super.name, {
    required this.defaultValue,
    super.description,
    this.max = 1,
    this.unique = false,
    this.suffixes = const [],
  });
  @override
  final List<String> defaultValue;
  @override
  final int max;
  @override
  final bool unique;
  @override
  final List<String> suffixes;
  @override
  List<String> freezeValues(List<Object> values) =>
      List.unmodifiable(values.cast<String>());
}

/// A required immutable folder list with a finite [max] maximum.
///
/// Each token follows [FolderPathOption]; [unique] compares exact original text.
final class RepeatedFolderPathPositional extends RepeatedPositional<String>
    with FolderPathValidated, PositionalUniqueness {
  const new(
    super.name, {
    super.description,
    super.max = 1,
    this.unique = false,
  });
  @override
  final bool unique;

  /// Declares a required folder list, equivalent to the constructor.
  static MandatoryPositional<List<String>> required(
    String name, {
    String? description,
    int max = 1,
    bool unique = false,
  }) => RepeatedFolderPathPositional(
    name,
    description: description,
    max: max,
    unique: unique,
  );

  /// Declares a bounded folder list that reads as null when omitted.
  static OptionalPositional<List<String>> optional(
    String name, {
    String? description,
    int max = 1,
    bool unique = false,
  }) => _OptionalRepeatedFolderPathPositional(
    name,
    description: description,
    max: max,
    unique: unique,
  );

  /// Retains a fallback list; parsed values are immutable and explicit tokens replace it.
  static DefaultedPositional<List<String>> withDefault(
    String name, {
    required List<String> defaultValue,
    String? description,
    int max = 1,
    bool unique = false,
  }) => _DefaultedRepeatedFolderPathPositional(
    name,
    defaultValue: defaultValue,
    description: description,
    max: max,
    unique: unique,
  );
}

final class _OptionalRepeatedFolderPathPositional
    extends OptionalPositional<List<String>>
    with FolderPathValidated, PositionalUniqueness
    implements RepeatedPositionalDefinition {
  const new(super.name, {super.description, this.max = 1, this.unique = false});
  @override
  final int max;
  @override
  final bool unique;
  @override
  List<String> freezeValues(List<Object> values) =>
      List.unmodifiable(values.cast<String>());
}

final class _DefaultedRepeatedFolderPathPositional
    extends DefaultedPositional<List<String>>
    with FolderPathValidated, PositionalUniqueness
    implements RepeatedPositionalDefinition, DefaultValue<List<String>> {
  const new(
    super.name, {
    required this.defaultValue,
    super.description,
    this.max = 1,
    this.unique = false,
  });
  @override
  final List<String> defaultValue;
  @override
  final int max;
  @override
  final bool unique;
  @override
  List<String> freezeValues(List<Object> values) =>
      List.unmodifiable(values.cast<String>());
}

/// A required immutable URL list with a finite [max] maximum.
///
/// Each token returns [UrlValue]; [unique] compares exact original spellings.
final class RepeatedUrlPositional extends RepeatedPositional<UrlValue>
    with UrlValidated, PositionalUniqueness {
  const new(
    super.name, {
    super.description,
    super.max = 1,
    this.unique = false,
    this.allowedSchemes,
  });
  @override
  final bool unique;
  @override
  final List<String>? allowedSchemes;

  /// Declares a required URL list, equivalent to the constructor.
  static MandatoryPositional<List<UrlValue>> required(
    String name, {
    String? description,
    int max = 1,
    bool unique = false,
    List<String>? allowedSchemes,
  }) => RepeatedUrlPositional(
    name,
    description: description,
    max: max,
    unique: unique,
    allowedSchemes: allowedSchemes,
  );

  /// Declares a bounded URL list that reads as null when omitted.
  static OptionalPositional<List<UrlValue>> optional(
    String name, {
    String? description,
    int max = 1,
    bool unique = false,
    List<String>? allowedSchemes,
  }) => _OptionalRepeatedUrlPositional(
    name,
    description: description,
    max: max,
    unique: unique,
    allowedSchemes: allowedSchemes,
  );

  /// Retains already validated defaults; parsed values are frozen and explicit tokens replace them.
  static DefaultedPositional<List<UrlValue>> withDefault(
    String name, {
    required List<UrlValue> defaultValue,
    String? description,
    int max = 1,
    bool unique = false,
    List<String>? allowedSchemes,
  }) => _DefaultedRepeatedUrlPositional(
    name,
    defaultValue: defaultValue,
    description: description,
    max: max,
    unique: unique,
    allowedSchemes: allowedSchemes,
  );
}

final class _OptionalRepeatedUrlPositional
    extends OptionalPositional<List<UrlValue>>
    with UrlValidated, PositionalUniqueness
    implements RepeatedPositionalDefinition {
  const new(
    super.name, {
    super.description,
    this.max = 1,
    this.unique = false,
    this.allowedSchemes,
  });
  @override
  final List<String>? allowedSchemes;
  @override
  final int max;
  @override
  final bool unique;
  @override
  List<UrlValue> freezeValues(List<Object> values) =>
      List.unmodifiable(values.cast<UrlValue>());
}

final class _DefaultedRepeatedUrlPositional
    extends DefaultedPositional<List<UrlValue>>
    with UrlValidated, PositionalUniqueness
    implements RepeatedPositionalDefinition, DefaultValue<List<UrlValue>> {
  const new(
    super.name, {
    required this.defaultValue,
    super.description,
    this.max = 1,
    this.unique = false,
    this.allowedSchemes,
  });
  @override
  final List<String>? allowedSchemes;
  @override
  final List<UrlValue> defaultValue;
  @override
  final int max;
  @override
  final bool unique;
  @override
  List<UrlValue> freezeValues(List<Object> values) =>
      List.unmodifiable(values.cast<UrlValue>());
}

/// Validation for the separate raw arguments after the first `--` delimiter.
///
/// Trailing arguments never satisfy ordinary positionals and are passed to
/// [Command.run] as immutable strings, not read through [ValueOf]. Omission is
/// always allowed. Without a variadic declaration, trailing strings are accepted
/// without content validation.
sealed class Variadic {
  const new({this.description});
  final String? description;
}

/// A trailing-argument validator accepting any number of whole-regex matches.
///
/// The default regex accepts every string. Later `--` tokens are literal values.
///
/// Register this validator on `Command.variadic`. Values after `--` arrive in
/// `run`'s raw `args` list, not through `ValueOf`; the regex validates each one.
///
/// ```dart
/// import 'package:mamba/mamba.dart';
///
/// final class ForwardCommand() extends Command {
///   this : super(variadic: NormalVariadic(regex: RegExp(r'\S+')));
///   @override
///   String get name => 'forward';
///   @override
///   String get shortDescription => 'Display forwarded arguments.';
///   @override
///   String run(ValueOf valueOf, List<String> args) => '${args.join(' ')}\n';
/// }
///
/// Future<void> main() => Executor('tool', 'Forwarding tools.', '1.0.0', [
///   ForwardCommand(),
/// ]).create().execute(['forward', '--', '--dry-run', 'input.txt']);
/// // --dry-run input.txt
/// ```
final class NormalVariadic extends Variadic with RegExpValidated {
  new({super.description, RegExp? regex})
    : regex = regex ?? RegExpValidated.anyToken;
  @override
  final RegExp regex;
}

/// A trailing-argument validator accepting at most one offered enum spelling.
///
/// The command still receives the raw spelling as a string, not an enum value.
/// See [MambaEnumValue] for custom spellings.
///
/// A choice variadic validates at most one trailing spelling. Unlike a choice
/// positional, it leaves that spelling as a string in `args`; omission is valid.
///
/// ```dart
/// import 'package:mamba/mamba.dart';
///
/// enum Action { start, stop }
/// final class ActionCommand() extends Command {
///   this : super(variadic: ChoiceVariadic<Action>(choices: Action.values));
///   @override
///   String get name => 'action';
///   @override
///   String get shortDescription => 'Display a trailing action.';
///   @override
///   String run(ValueOf valueOf, List<String> args) =>
///       args.isEmpty ? 'No action.\n' : 'Action: ${args.single}\n';
/// }
///
/// Future<void> main() => Executor('tool', 'Action tools.', '1.0.0', [
///   ActionCommand(),
/// ]).create().execute(['action', '--', 'start']); // Action: start
/// ```
class ChoiceVariadic<T extends Enum> extends Variadic with ChoiceValidated<T> {
  const new({super.description, required this.choices});
  @override
  final List<T> choices;
}

/// A valueless named switch, read as a boolean or occurrence count.
///
/// Long supply uses `--name`; a short alias uses `-x`. Flag-only short bundles
/// are supported. Flags do not accept equals-attached values. Hidden flags are
/// accepted normally but omitted from help and completion candidates.
sealed class Flag<T> extends Input<T> {
  const new(
    this.name, {
    required this.short,
    this.description,
    this.hidden = false,
  });
  @override
  final String name;
  final String? short;
  @override
  final String? description;
  final bool hidden;
}

/// A switch that reads as true when supplied and [defaultValue] when omitted.
///
/// [negatable] enables `--no-name`, which reads as false. The generated spelling
/// must not collide with another declaration. Repeating one polarity is legal;
/// supplying both explicit polarities (including a positive short alias) is an
/// invocation error. Defaults do not count as explicit occurrences.
///
/// Use `negatable` when callers need to disable a switch that defaults to true.
///
/// ```dart
/// import 'package:mamba/mamba.dart';
///
/// final class ColorCommand() extends Command {
///   static const color = BooleanFlag('color', defaultValue: true, negatable: true);
///   this : super(flags: [color]);
///   @override
///   String get name => 'color';
///   @override
///   String get shortDescription => 'Display the color setting.';
///   @override
///   String run(ValueOf valueOf, List<String> args) => 'Color: ${valueOf(color)}\n';
/// }
///
/// Future<void> main() => Executor('tool', 'Color tools.', '1.0.0', [
///   ColorCommand(),
/// ]).create().execute(['color', '--no-color']); // Color: false
/// ```
final class BooleanFlag extends Flag<bool> implements DefaultedInput<bool> {
  const new(
    super.name, {
    super.short,
    super.description,
    super.hidden,
    this.defaultValue = false,
    this.negatable = false,
  });

  /// The value read when neither positive nor negative spelling is supplied.
  final bool defaultValue;

  /// Whether the generated `--no-name` spelling is accepted.
  final bool negatable;
}

/// A switch that counts explicit occurrences and reads as zero when omitted.
///
/// Each occurrence in a short bundle counts, so `-VV` contributes two when
/// `V` is this declaration's short alias.
///
/// Register a count flag globally on `Executor` when every command may read it.
/// A repeated short alias increases the integer value rather than toggling it.
///
/// ```dart
/// import 'package:mamba/mamba.dart';
///
/// final class VerbosityCommand() extends Command {
///   static const verbose = CountFlag('verbose', short: 'V');
///   @override
///   String get name => 'verbosity';
///   @override
///   String get shortDescription => 'Display the verbosity level.';
///   @override
///   String run(ValueOf valueOf, List<String> args) => 'Verbosity: ${valueOf(verbose)}\n';
/// }
///
/// Future<void> main() => Executor(
///   'tool', 'Diagnostic tools.', '1.0.0', [VerbosityCommand()],
///   flags: [VerbosityCommand.verbose],
/// ).create().execute(['verbosity', '-VV']); // Verbosity: 2
/// ```
final class CountFlag extends Flag<int> implements DefaultedInput<int> {
  const new(super.name, {super.short, super.description, super.hidden});
}

/// A named value supplied with `--name value` or `--name=value`.
///
/// Short aliases accept `-x value` and `-x=value`. In a mixed short bundle the
/// value-taking option must be last and use equals supply, such as `-Vo=file`.
/// Option-looking string values require inline supply, such as `--label=--help`.
/// A hidden declaration remains accepted but is omitted from advertised help
/// and completion candidates.
sealed class Option<T> extends Input<T> {
  const new(
    this.name, {
    required this.short,
    this.description,
    this.isRequired = false,
    this.hidden = false,
  });
  @override
  final String name;
  final String? short;
  @override
  final String? description;
  final bool isRequired;
  final bool hidden;
}

/// A named scalar value whose last explicit occurrence wins.
sealed class SingleOption<T> extends Option<T> {
  const new(
    super.name, {
    required super.short,
    required super.description,
    super.isRequired,
    super.hidden,
  });
}

/// An optional filesystem path, preserved exactly as received from argv.
///
/// A drive prefix or leading backslash selects Windows; otherwise a leading
/// `/`, `./` or `../` selects POSIX, then any backslash selects Windows, with
/// POSIX as the fallback. This host-independent inference cannot determine
/// every ambiguous filename's intended dialect. Ordinary Windows and extended
/// drive/UNC paths are supported; device namespaces are not.
///
/// No filesystem checks, home/environment expansion, quote stripping or path
/// normalization occur. The final filename must be nonempty and not `.` or `..`.
/// Unconstrained files can be extensionless. An output file need not exist.
/// Use [FilePathOption.required] or [FilePathOption.withDefault] for a non-null handle.
final class FilePathOption extends SingleOption<String?>
    with FilePathValidated
    implements OptionalInput<String> {
  const new(
    super.name, {
    super.short,
    super.description,
    super.hidden,
    this.suffixes = const [],
  });

  @override
  final List<String> suffixes;

  /// Requires an explicitly supplied file path.
  static RequiredOption<String> required(
    String name, {
    String? short,
    String? description,
    bool hidden = false,
    List<String> suffixes = const [],
  }) => _RequiredFilePathOption(
    name,
    short: short,
    description: description,
    hidden: hidden,
    suffixes: suffixes,
  );

  /// Uses a fallback checked by the registry with the same rules as argv.
  static DefaultedOption<String> withDefault(
    String name, {
    required String defaultValue,
    String? short,
    String? description,
    bool hidden = false,
    List<String> suffixes = const [],
  }) => _DefaultedFilePathOption(
    name,
    defaultValue: defaultValue,
    short: short,
    description: description,
    hidden: hidden,
    suffixes: suffixes,
  );
}

final class _RequiredFilePathOption extends RequiredOption<String>
    with FilePathValidated {
  const new(
    super.name, {
    super.short,
    super.description,
    super.hidden,
    this.suffixes = const [],
  });
  @override
  final List<String> suffixes;
}

final class _DefaultedFilePathOption extends DefaultedOption<String>
    with FilePathValidated
    implements DefaultValue<String> {
  const new(
    super.name, {
    required this.defaultValue,
    super.short,
    super.description,
    super.hidden,
    this.suffixes = const [],
  });
  @override
  final String defaultValue;
  @override
  final List<String> suffixes;
}

/// An optional folder path retaining a required trailing separator.
///
/// POSIX paths end in `/`; Windows paths may end in `/` or `\`, subject to
/// ordinary/extended lexical rules. Input and defaults are never rewritten,
/// expanded, or checked for existence. Omission reads as null.
final class FolderPathOption extends SingleOption<String?>
    with FolderPathValidated
    implements OptionalInput<String> {
  const new(super.name, {super.short, super.description, super.hidden});

  /// Requires an explicitly supplied, separator-terminated folder path.
  static RequiredOption<String> required(
    String name, {
    String? short,
    String? description,
    bool hidden = false,
  }) => _RequiredFolderPathOption(
    name,
    short: short,
    description: description,
    hidden: hidden,
  );

  /// Uses a fallback checked by the registry with the same rules as argv.
  static DefaultedOption<String> withDefault(
    String name, {
    required String defaultValue,
    String? short,
    String? description,
    bool hidden = false,
  }) => _DefaultedFolderPathOption(
    name,
    defaultValue: defaultValue,
    short: short,
    description: description,
    hidden: hidden,
  );
}

final class _RequiredFolderPathOption extends RequiredOption<String>
    with FolderPathValidated {
  const new(super.name, {super.short, super.description, super.hidden});
}

final class _DefaultedFolderPathOption extends DefaultedOption<String>
    with FolderPathValidated
    implements DefaultValue<String> {
  const new(
    super.name, {
    required this.defaultValue,
    super.short,
    super.description,
    super.hidden,
  });
  @override
  final String defaultValue;
}

final class PathOption extends SingleOption<String?>
    with PathValidated
    implements OptionalInput<String> {
  const new(super.name, {super.short, super.description, super.hidden});

  /// Requires an explicitly supplied, valid path.
  static RequiredOption<String> required(
    String name, {
    String? short,
    String? description,
    bool hidden = false,
  }) => _RequiredPathOption(
    name,
    short: short,
    description: description,
    hidden: hidden,
  );

  /// Uses a fallback checked by the registry with the same rules as argv.
  static DefaultedOption<String> withDefault(
    String name, {
    required String defaultValue,
    String? short,
    String? description,
    bool hidden = false,
  }) => _DefaultedPathOption(
    name,
    defaultValue: defaultValue,
    short: short,
    description: description,
    hidden: hidden,
  );
}

final class _RequiredPathOption extends RequiredOption<String>
    with PathValidated {
  const new(super.name, {super.short, super.description, super.hidden});
}

final class _DefaultedPathOption extends DefaultedOption<String>
    with PathValidated
    implements DefaultValue<String> {
  const new(
    super.name, {
    required this.defaultValue,
    super.short,
    super.description,
    super.hidden,
  });
  @override
  final String defaultValue;
}

/// An optional host-bearing URL read as a validated [UrlValue].
///
/// Omission reads as null. [UrlValue.parse] defines accepted syntax, including
/// an explicit scheme, host, optional user-info, port, path, query and fragment.
/// Original text is retained but never used as automatic help/default display.
/// Use [UrlOption.required] or [UrlOption.withDefault] for non-null handles.
final class UrlOption extends SingleOption<UrlValue?>
    with UrlValidated
    implements OptionalInput<UrlValue> {
  const new(
    super.name, {
    super.short,
    super.description,
    super.hidden,
    this.allowedSchemes,
  });

  @override
  final List<String>? allowedSchemes;

  /// Requires an explicitly supplied, valid hosted URL.
  static RequiredOption<UrlValue> required(
    String name, {
    String? short,
    String? description,
    bool hidden = false,
    List<String>? allowedSchemes,
  }) => _RequiredUrlOption(
    name,
    short: short,
    description: description,
    hidden: hidden,
    allowedSchemes: allowedSchemes,
  );

  /// Uses an already validated fallback constructed by [UrlValue.parse].
  static DefaultedOption<UrlValue> withDefault(
    String name, {
    required UrlValue defaultValue,
    String? short,
    String? description,
    bool hidden = false,
    List<String>? allowedSchemes,
  }) => _DefaultedUrlOption(
    name,
    defaultValue: defaultValue,
    short: short,
    description: description,
    hidden: hidden,
    allowedSchemes: allowedSchemes,
  );
}

final class _RequiredUrlOption extends RequiredOption<UrlValue>
    with UrlValidated {
  const new(
    super.name, {
    super.short,
    super.description,
    super.hidden,
    this.allowedSchemes,
  });
  @override
  final List<String>? allowedSchemes;
}

final class _DefaultedUrlOption extends DefaultedOption<UrlValue>
    with UrlValidated
    implements DefaultValue<UrlValue> {
  const new(
    super.name, {
    required this.defaultValue,
    super.short,
    super.description,
    super.hidden,
    this.allowedSchemes,
  });
  @override
  final List<String>? allowedSchemes;
  @override
  final UrlValue defaultValue;
}

/// An optional string option that reads as `null` when omitted.
///
/// A regex must match the entire string, not just a substring. Without a regex,
/// empty, whitespace-containing, and multiline strings are accepted.
///
/// Register a retained string declaration on the command. This defaulted form
/// reads as a non-null string, and its regex also validates the fallback.
///
/// ```dart
/// import 'package:mamba/mamba.dart';
///
/// final class LabelCommand() extends Command {
///   static final label = StringOption.withDefault(
///     'label', defaultValue: 'untitled', regex: RegExp(r'.+'),
///   );
///   this : super(options: [label]);
///   @override
///   String get name => 'label';
///   @override
///   String get shortDescription => 'Display a label.';
///   @override
///   String run(ValueOf valueOf, List<String> args) => 'Label: ${valueOf(label)}\n';
/// }
///
/// Future<void> main() => Executor('tool', 'Label tools.', '1.0.0', [
///   LabelCommand(),
/// ]).create().execute(['label', '--label', 'release-1']); // Label: release-1
/// ```
///
/// Use [required] to reject omission or [withDefault] to supply a fallback.
final class StringOption extends SingleOption<String?>
    with RegExpValidated
    implements OptionalInput<String> {
  new(super.name, {RegExp? regex, super.short, super.description, super.hidden})
    : _regex = regex ?? RegExpValidated.anyToken;

  /// Declares a non-null string option that must be explicitly supplied.
  static RequiredOption<String> required(
    String name, {
    RegExp? regex,
    String? short,
    String? description,
    bool hidden = false,
  }) => _RequiredStringOption(
    name,
    regex: regex,
    short: short,
    description: description,
    hidden: hidden,
  );

  /// Declares a non-null string option with a fallback for omission.
  ///
  /// Registry creation rejects [defaultValue] unless it matches the entire
  /// [regex], when a regex is supplied.
  static DefaultedOption<String> withDefault(
    String name, {
    required String defaultValue,
    RegExp? regex,
    String? short,
    String? description,
    bool hidden = false,
  }) => _DefaultedStringOption(
    name,
    defaultValue: defaultValue,
    regex: regex,
    short: short,
    description: description,
    hidden: hidden,
  );

  final RegExp _regex;
  @override
  RegExp get regex => _regex;
}

final class _DefaultedStringOption extends DefaultedOption<String>
    with RegExpValidated
    implements DefaultValue<String> {
  new(
    super.name, {
    required this.defaultValue,
    RegExp? regex,
    super.short,
    super.description,
    super.hidden,
  }) : regex = regex ?? RegExpValidated.anyToken;
  @override
  final String defaultValue;
  @override
  final RegExp regex;
}

/// A scalar option that rejects omission and reads as a non-null [T].
sealed class RequiredOption<T> extends SingleOption<T>
    implements RequiredInput<T> {
  const new(super.name, {super.short, super.description, super.hidden})
    : super(isRequired: true);
}

final class _RequiredStringOption extends RequiredOption<String>
    with RegExpValidated {
  new(super.name, {RegExp? regex, super.short, super.description, super.hidden})
    : _regex = regex ?? RegExpValidated.anyToken;

  final RegExp _regex;
  @override
  RegExp get regex => _regex;
}

/// An optional signed-decimal integer with inclusive [min] and [max] bounds.
///
/// Omission reads as `null`. Bounds may be omitted, but a supplied minimum must
/// not exceed the maximum. Hexadecimal and exponent syntax are not accepted.
///
/// Use a required, bounded declaration when omission or an out-of-range value
/// should prevent command execution. Its retained handle reads as an integer.
///
/// ```dart
/// import 'package:mamba/mamba.dart';
///
/// final class WorkersCommand() extends Command {
///   static final jobs = IntOption.required('jobs', short: 'j', range: (min: 1, max: 16));
///   this : super(options: [jobs]);
///   @override
///   String get name => 'workers';
///   @override
///   String get shortDescription => 'Display a worker count.';
///   @override
///   String run(ValueOf valueOf, List<String> args) => 'Workers: ${valueOf(jobs)}\n';
/// }
///
/// Future<void> main() => Executor('tool', 'Worker tools.', '1.0.0', [
///   WorkersCommand(),
/// ]).create().execute(['workers', '-j', '4']); // Workers: 4
/// ```
final class IntOption extends SingleOption<int?>
    with NumericRangeValidated<int>
    implements OptionalInput<int> {
  const new(
    super.name, {
    this.range,
    super.short,
    super.description,
    super.hidden,
  });

  /// Declares an integer option that must be supplied within inclusive bounds.
  static RequiredOption<int> required(
    String name, {
    ({int? min, int? max})? range,
    String? short,
    String? description,
    bool hidden = false,
  }) => _RequiredIntOption(
    name,
    range: range,
    short: short,
    description: description,
    hidden: hidden,
  );

  @override
  final ({int? min, int? max})? range;

  /// Declares an integer option whose omitted value is [defaultValue].
  ///
  /// Registry creation rejects a default outside the inclusive bounds.
  static DefaultedOption<int> withDefault(
    String name, {
    required int defaultValue,
    ({int? min, int? max})? range,
    String? short,
    String? description,
    bool hidden = false,
  }) => _DefaultedIntOption(
    name,
    defaultValue: defaultValue,
    range: range,
    short: short,
    description: description,
    hidden: hidden,
  );
}

final class _DefaultedIntOption extends DefaultedOption<int>
    with NumericRangeValidated<int>
    implements DefaultValue<int> {
  const new(
    super.name, {
    required this.defaultValue,
    this.range,
    super.short,
    super.description,
    super.hidden,
  });
  @override
  final int defaultValue;
  @override
  final ({int? min, int? max})? range;
}

final class _RequiredIntOption extends RequiredOption<int>
    with NumericRangeValidated<int> {
  const new(
    super.name, {
    this.range,
    super.short,
    super.description,
    super.hidden,
  });

  @override
  final ({int? min, int? max})? range;
}

/// An optional finite decimal with inclusive bounds and an optional step.
///
/// Omission reads as `null`. Signed integer or decimal syntax is accepted;
/// exponent notation, NaN, and infinity are not. Bounds must be finite and
/// ordered. A [step] must be finite and positive and requires both [min] and
/// [max]; accepted increments start at [min], not zero.
///
/// A stepped decimal declaration can constrain accepted values while providing
/// a non-null fallback. The step is anchored at the minimum.
///
/// ```dart
/// import 'package:mamba/mamba.dart';
///
/// final class ThresholdCommand() extends Command {
///   static final threshold = DoubleOption.withDefault(
///     'threshold', defaultValue: 0.5, range: (min: 0, max: 1), step: 0.1,
///   );
///   this : super(options: [threshold]);
///   @override
///   String get name => 'threshold';
///   @override
///   String get shortDescription => 'Display a validated threshold.';
///   @override
///   String run(ValueOf valueOf, List<String> args) => 'Threshold: ${valueOf(threshold)}\n';
/// }
///
/// Future<void> main() => Executor('tool', 'Threshold tools.', '1.0.0', [
///   ThresholdCommand(),
/// ]).create().execute(['threshold', '--threshold', '0.7']); // Threshold: 0.7
/// ```
final class DoubleOption extends SingleOption<double?>
    with NumericRangeValidated<double>, NumericStepValidated
    implements OptionalInput<double> {
  const new(
    super.name, {
    this.range,
    this.step,
    super.short,
    super.description,
    super.hidden,
  });

  /// Declares a required decimal using finite inclusive bounds and step rules.
  static RequiredOption<double> required(
    String name, {
    ({double? min, double? max})? range,
    double? step,
    String? short,
    String? description,
    bool hidden = false,
  }) => _RequiredDoubleOption(
    name,
    range: range,
    step: step,
    short: short,
    description: description,
    hidden: hidden,
  );

  @override
  final ({double? min, double? max})? range;

  /// Declares a decimal whose omitted value is [defaultValue].
  ///
  /// The default must be finite and satisfy the inclusive bounds and step.
  static DefaultedOption<double> withDefault(
    String name, {
    required double defaultValue,
    ({double? min, double? max})? range,
    double? step,
    String? short,
    String? description,
    bool hidden = false,
  }) => _DefaultedDoubleOption(
    name,
    defaultValue: defaultValue,
    range: range,
    step: step,
    short: short,
    description: description,
    hidden: hidden,
  );

  @override
  final double? step;
}

final class _DefaultedDoubleOption extends DefaultedOption<double>
    with NumericRangeValidated<double>, NumericStepValidated
    implements DefaultValue<double> {
  const new(
    super.name, {
    required this.defaultValue,
    this.range,
    this.step,
    super.short,
    super.description,
    super.hidden,
  });
  @override
  final double defaultValue;
  @override
  final ({double? min, double? max})? range;
  @override
  final double? step;
}

final class _RequiredDoubleOption extends RequiredOption<double>
    with NumericRangeValidated<double>, NumericStepValidated {
  const new(
    super.name, {
    this.range,
    this.step,
    super.short,
    super.description,
    super.hidden,
  });

  @override
  final ({double? min, double? max})? range;
  @override
  final double? step;
}

/// An optional named enum value that reads as `null` when omitted.
///
/// Choices are retained directly; registration checks nonempty unique spellings.
/// Matching is exact and case-sensitive; see [MambaEnumValue] for custom text.
///
/// Register the enum declaration, then read an enum member rather than parsing
/// its CLI spelling yourself. The default must be one of the offered choices.
///
/// ```dart
/// import 'package:mamba/mamba.dart';
///
/// enum Mode { fast, safe }
/// final class ModeCommand() extends Command {
///   static final mode = ChoiceOption.withDefault<Mode>(
///     'mode', choices: Mode.values, defaultValue: Mode.safe,
///   );
///   this : super(options: [mode]);
///   @override
///   String get name => 'mode';
///   @override
///   String get shortDescription => 'Display an execution mode.';
///   @override
///   String run(ValueOf valueOf, List<String> args) => 'Mode: ${valueOf(mode).name}\n';
/// }
///
/// Future<void> main() => Executor('tool', 'Mode tools.', '1.0.0', [
///   ModeCommand(),
/// ]).create().execute(['mode', '--mode', 'fast']); // Mode: fast
/// ```
final class ChoiceOption<T extends Enum> extends SingleOption<T?>
    with ChoiceValidated<T>
    implements OptionalInput<T> {
  const new(
    super.name, {
    required this.choices,
    super.short,
    super.description,
    super.hidden,
  });

  /// Declares an enum option that must be supplied using an offered spelling.
  static RequiredOption<T> required<T extends Enum>(
    String name, {
    required List<T> choices,
    String? short,
    String? description,
    bool hidden = false,
  }) => _RequiredChoiceOption(
    name,
    choices: choices,
    short: short,
    description: description,
    hidden: hidden,
  );

  /// Declares an enum option whose omitted value is the offered [defaultValue].
  static DefaultedOption<T> withDefault<T extends Enum>(
    String name, {
    required List<T> choices,
    required T defaultValue,
    String? short,
    String? description,
    bool hidden = false,
  }) => _DefaultedChoiceOption(
    name,
    choices: choices,
    defaultValue: defaultValue,
    short: short,
    description: description,
    hidden: hidden,
  );

  @override
  final List<T> choices;
}

final class _RequiredChoiceOption<T extends Enum> extends RequiredOption<T>
    with ChoiceValidated<T> {
  const new(
    super.name, {
    required this.choices,
    super.short,
    super.description,
    super.hidden,
  });

  @override
  final List<T> choices;
}

/// A scalar option that returns a non-null fallback when omitted.
sealed class DefaultedOption<T> extends SingleOption<T>
    implements DefaultedInput<T> {
  const new(super.name, {super.short, super.description, super.hidden});
}

final class _DefaultedChoiceOption<T extends Enum> extends DefaultedOption<T>
    with ChoiceValidated<T>
    implements DefaultValue<T> {
  const new(
    super.name, {
    required this.choices,
    required this.defaultValue,
    super.short,
    super.description,
    super.hidden,
  });

  @override
  final List<T> choices;
  @override
  final T defaultValue;
}

/// Internal accumulation and duplicate-policy metadata for repeated options.
abstract interface class RepeatableOptionDefinition implements InputDefinition {
  bool get unique;
  Object appendValue(Object value, Object? existing);
}

/// An optional named list, collected in supply order and immutable when read.
///
/// Omission reads as `null`, not an empty list. Each occurrence supplies one
/// value. Use a concrete type's `required` or `withDefault` creation method for
/// non-null list handles.
sealed class RepeatableOption<T> extends Option<List<T>?>
    implements OptionalInput<List<T>>, RepeatableOptionDefinition {
  const new(super.name, {super.short, super.description, super.hidden});

  @override
  bool get unique => false;
  @override
  List<T> appendValue(Object value, Object? existing) =>
      List.unmodifiable([...?existing as List<T>?, value as T]);
}

/// A named list requiring at least one explicit value.
///
/// [ValueOf] returns an immutable list in supply order.
sealed class RequiredRepeatableOption<T> extends Option<List<T>>
    implements RequiredInput<List<T>>, RepeatableOptionDefinition {
  const new(super.name, {super.short, super.description, super.hidden})
    : super(isRequired: true);

  @override
  bool get unique => false;
  @override
  List<T> appendValue(Object value, Object? existing) =>
      List.unmodifiable([...?existing as List<T>?, value as T]);
}

/// A named list retaining its fallback directly, frozen into an immutable parsed value.
///
/// Explicit occurrences replace, rather than extend, the default list. An empty
/// default is allowed and remains a readable, non-null immutable list.
sealed class DefaultedRepeatableOption<T> extends Option<List<T>>
    implements
        DefaultedInput<List<T>>,
        RepeatableOptionDefinition,
        DefaultValue<List<T>> {
  const new(
    super.name, {
    required this.defaultValue,
    super.short,
    super.description,
    super.hidden,
  });

  /// Freezes a retained fallback only when producing a parsed result.
  List<T> freezeDefaultValue() => List.unmodifiable(defaultValue);

  @override
  final List<T> defaultValue;
  @override
  bool get unique => false;
  @override
  List<T> appendValue(Object value, Object? existing) =>
      List.unmodifiable([...?existing as List<T>?, value as T]);
}

/// An optional immutable list of file paths.
///
/// Each occurrence follows [FilePathOption]. Omission reads as null. [unique]
/// rejects exact original strings, without case or separator normalization.
final class RepeatableFilePathOption extends RepeatableOption<String>
    with FilePathValidated {
  const new(
    super.name, {
    this.unique = false,
    super.short,
    super.description,
    super.hidden,
    this.suffixes = const [],
  });

  /// Whether exact-text duplicates are rejected.
  @override
  final bool unique;
  @override
  final List<String> suffixes;

  /// Requires at least one explicit file path.
  static RequiredRepeatableOption<String> required(
    String name, {
    bool unique = false,
    String? short,
    String? description,
    bool hidden = false,
    List<String> suffixes = const [],
  }) => _RequiredRepeatableFilePathOption(
    name,
    unique: unique,
    short: short,
    description: description,
    hidden: hidden,
    suffixes: suffixes,
  );

  /// Retains a fallback list, validated at registration; explicit occurrences replace it.
  static DefaultedRepeatableOption<String> withDefault(
    String name, {
    required List<String> defaultValue,
    bool unique = false,
    String? short,
    String? description,
    bool hidden = false,
    List<String> suffixes = const [],
  }) => _DefaultedRepeatableFilePathOption(
    name,
    defaultValue: defaultValue,
    unique: unique,
    short: short,
    description: description,
    hidden: hidden,
    suffixes: suffixes,
  );
}

final class _RequiredRepeatableFilePathOption
    extends RequiredRepeatableOption<String>
    with FilePathValidated {
  const new(
    super.name, {
    this.unique = false,
    super.short,
    super.description,
    super.hidden,
    this.suffixes = const [],
  });
  @override
  final bool unique;
  @override
  final List<String> suffixes;
}

final class _DefaultedRepeatableFilePathOption
    extends DefaultedRepeatableOption<String>
    with FilePathValidated {
  new(
    super.name, {
    required super.defaultValue,
    this.unique = false,
    super.short,
    super.description,
    super.hidden,
    this.suffixes = const [],
  });
  @override
  final bool unique;
  @override
  final List<String> suffixes;
}

/// An optional immutable list of separator-terminated folder paths.
///
/// Each occurrence follows [FolderPathOption]. Omission reads as null. [unique]
/// rejects exact original strings without filesystem resolution.
final class RepeatableFolderPathOption extends RepeatableOption<String>
    with FolderPathValidated {
  const new(
    super.name, {
    this.unique = false,
    super.short,
    super.description,
    super.hidden,
  });

  /// Whether exact-text duplicates are rejected.
  @override
  final bool unique;

  /// Requires at least one explicit folder path.
  static RequiredRepeatableOption<String> required(
    String name, {
    bool unique = false,
    String? short,
    String? description,
    bool hidden = false,
  }) => _RequiredRepeatableFolderPathOption(
    name,
    unique: unique,
    short: short,
    description: description,
    hidden: hidden,
  );

  /// Retains a fallback list, validated at registration; explicit occurrences replace it.
  static DefaultedRepeatableOption<String> withDefault(
    String name, {
    required List<String> defaultValue,
    bool unique = false,
    String? short,
    String? description,
    bool hidden = false,
  }) => _DefaultedRepeatableFolderPathOption(
    name,
    defaultValue: defaultValue,
    unique: unique,
    short: short,
    description: description,
    hidden: hidden,
  );
}

final class _RequiredRepeatableFolderPathOption
    extends RequiredRepeatableOption<String>
    with FolderPathValidated {
  const new(
    super.name, {
    this.unique = false,
    super.short,
    super.description,
    super.hidden,
  });
  @override
  final bool unique;
}

final class _DefaultedRepeatableFolderPathOption
    extends DefaultedRepeatableOption<String>
    with FolderPathValidated {
  new(
    super.name, {
    required super.defaultValue,
    this.unique = false,
    super.short,
    super.description,
    super.hidden,
  });
  @override
  final bool unique;
}

/// An optional immutable list of paths, accumulated in supply order.
///
/// Each occurrence supplies one path validated as by [PathOption]. Omission
/// reads as null. With [unique], identical original strings are rejected;
/// case, separators and relative components are not normalized for comparison.
final class RepeatablePathOption extends RepeatableOption<String>
    with PathValidated {
  const new(
    super.name, {
    this.unique = false,
    super.short,
    super.description,
    super.hidden,
  });

  /// Rejects exact-text duplicates when true; otherwise preserves them.
  @override
  final bool unique;

  /// Requires at least one explicit path and returns an immutable list.
  static RequiredRepeatableOption<String> required(
    String name, {
    bool unique = false,
    String? short,
    String? description,
    bool hidden = false,
  }) => _RequiredRepeatablePathOption(
    name,
    unique: unique,
    short: short,
    description: description,
    hidden: hidden,
  );

  /// Uses a retained fallback, checked by the registry and frozen when parsed.
  ///
  /// Explicit occurrences replace the whole fallback rather than extending it.
  /// Empty defaults are allowed; duplicates are rejected when [unique] is true.
  static DefaultedRepeatableOption<String> withDefault(
    String name, {
    required List<String> defaultValue,
    bool unique = false,
    String? short,
    String? description,
    bool hidden = false,
  }) => _DefaultedRepeatablePathOption(
    name,
    defaultValue: defaultValue,
    unique: unique,
    short: short,
    description: description,
    hidden: hidden,
  );
}

final class _RequiredRepeatablePathOption
    extends RequiredRepeatableOption<String>
    with PathValidated {
  const new(
    super.name, {
    this.unique = false,
    super.short,
    super.description,
    super.hidden,
  });
  @override
  final bool unique;
}

final class _DefaultedRepeatablePathOption
    extends DefaultedRepeatableOption<String>
    with PathValidated {
  new(
    super.name, {
    required super.defaultValue,
    this.unique = false,
    super.short,
    super.description,
    super.hidden,
  });
  @override
  final bool unique;
}

/// An optional immutable list of hosted URLs, accumulated in supply order.
///
/// Each occurrence supplies one [UrlValue]. Omission reads as null. With
/// [unique], duplicate original spellings are rejected without URI normalization.
final class RepeatableUrlOption extends RepeatableOption<UrlValue>
    with UrlValidated {
  const new(
    super.name, {
    this.unique = false,
    super.short,
    super.description,
    super.hidden,
    this.allowedSchemes,
  });

  /// Rejects exact-text duplicates when true; otherwise preserves them.
  @override
  final bool unique;
  @override
  final List<String>? allowedSchemes;

  /// Requires at least one explicit URL and returns an immutable list.
  static RequiredRepeatableOption<UrlValue> required(
    String name, {
    bool unique = false,
    String? short,
    String? description,
    bool hidden = false,
    List<String>? allowedSchemes,
  }) => _RequiredRepeatableUrlOption(
    name,
    unique: unique,
    short: short,
    description: description,
    hidden: hidden,
    allowedSchemes: allowedSchemes,
  );

  /// Retains a list of already validated URLs, frozen when producing parsed values.
  ///
  /// Explicit occurrences replace the whole fallback. Empty defaults are
  /// allowed; duplicates are rejected when [unique] is true.
  static DefaultedRepeatableOption<UrlValue> withDefault(
    String name, {
    required List<UrlValue> defaultValue,
    bool unique = false,
    String? short,
    String? description,
    bool hidden = false,
    List<String>? allowedSchemes,
  }) => _DefaultedRepeatableUrlOption(
    name,
    defaultValue: defaultValue,
    unique: unique,
    short: short,
    description: description,
    hidden: hidden,
    allowedSchemes: allowedSchemes,
  );
}

final class _RequiredRepeatableUrlOption
    extends RequiredRepeatableOption<UrlValue>
    with UrlValidated {
  const new(
    super.name, {
    this.unique = false,
    super.short,
    super.description,
    super.hidden,
    this.allowedSchemes,
  });
  @override
  final bool unique;
  @override
  final List<String>? allowedSchemes;
}

final class _DefaultedRepeatableUrlOption
    extends DefaultedRepeatableOption<UrlValue>
    with UrlValidated {
  new(
    super.name, {
    required super.defaultValue,
    this.unique = false,
    super.short,
    super.description,
    super.hidden,
    this.allowedSchemes,
  });
  @override
  final bool unique;
  @override
  final List<String>? allowedSchemes;
}

/// An optional list of strings, each checked against a whole-content regex.
///
/// See [RepeatableOption] for omission and ordering rules.
///
/// Repeat the option for each string. Explicit occurrences replace this
/// declaration's default list, so the result contains `lib` and `test`, not `src`.
///
/// ```dart
/// import 'package:mamba/mamba.dart';
///
/// final class IncludesCommand() extends Command {
///   static final includes = RepeatableStringOption.withDefault(
///     'include', defaultValue: ['src'], regex: RegExp(r'.+'),
///   );
///   this : super(options: [includes]);
///   @override
///   String get name => 'includes';
///   @override
///   String get shortDescription => 'Display included paths.';
///   @override
///   String run(ValueOf valueOf, List<String> args) => '${valueOf(includes).join(', ')}\n';
/// }
///
/// Future<void> main() => Executor('tool', 'Path tools.', '1.0.0', [
///   IncludesCommand(),
/// ]).create().execute(['includes', '--include', 'lib', '--include', 'test']);
/// // lib, test
/// ```
final class RepeatableStringOption extends RepeatableOption<String>
    with RegExpValidated {
  new(super.name, {RegExp? regex, super.short, super.description, super.hidden})
    : regex = regex ?? RegExpValidated.anyToken;

  /// Declares an immutable string list requiring at least one occurrence.
  static RequiredRepeatableOption<String> required(
    String name, {
    RegExp? regex,
    String? short,
    String? description,
    bool hidden = false,
  }) => _RequiredRepeatableStringOption(
    name,
    regex: regex,
    short: short,
    description: description,
    hidden: hidden,
  );

  /// Declares a string list whose omission uses an immutable [defaultValue].
  ///
  /// Each default must satisfy [regex]. Explicit occurrences replace the list.
  static DefaultedRepeatableOption<String> withDefault(
    String name, {
    required List<String> defaultValue,
    RegExp? regex,
    String? short,
    String? description,
    bool hidden = false,
  }) => _DefaultedRepeatableStringOption(
    name,
    defaultValue: defaultValue,
    regex: regex,
    short: short,
    description: description,
    hidden: hidden,
  );

  @override
  final RegExp regex;
}

final class _DefaultedRepeatableStringOption
    extends DefaultedRepeatableOption<String>
    with RegExpValidated {
  new(
    super.name, {
    required super.defaultValue,
    RegExp? regex,
    super.short,
    super.description,
    super.hidden,
  }) : regex = regex ?? RegExpValidated.anyToken;
  @override
  final RegExp regex;
}

final class _RequiredRepeatableStringOption
    extends RequiredRepeatableOption<String>
    with RegExpValidated {
  new(super.name, {RegExp? regex, super.short, super.description, super.hidden})
    : regex = regex ?? RegExpValidated.anyToken;

  @override
  final RegExp regex;
}

/// An optional immutable list of signed-decimal integers within inclusive bounds.
///
/// Each occurrence supplies one integer; omission reads as `null`.
///
/// Require at least one occurrence and validate every integer against the
/// bounds. Repeated occurrences produce a typed list in supply order.
///
/// ```dart
/// import 'package:mamba/mamba.dart';
///
/// final class PortsCommand() extends Command {
///   static final ports = RepeatableIntOption.required('port', range: (min: 1, max: 65535));
///   this : super(options: [ports]);
///   @override
///   String get name => 'ports';
///   @override
///   String get shortDescription => 'Display selected ports.';
///   @override
///   String run(ValueOf valueOf, List<String> args) => '${valueOf(ports).join(', ')}\n';
/// }
///
/// Future<void> main() => Executor('tool', 'Port tools.', '1.0.0', [
///   PortsCommand(),
/// ]).create().execute(['ports', '--port', '8080', '--port', '9000']); // 8080, 9000
/// ```
final class RepeatableIntOption extends RepeatableOption<int>
    with NumericRangeValidated<int> {
  const new(
    super.name, {
    this.range,
    super.short,
    super.description,
    super.hidden,
  });

  /// Declares an integer list requiring at least one in-range occurrence.
  static RequiredRepeatableOption<int> required(
    String name, {
    ({int? min, int? max})? range,
    String? short,
    String? description,
    bool hidden = false,
  }) => _RequiredRepeatableIntOption(
    name,
    range: range,
    short: short,
    description: description,
    hidden: hidden,
  );

  @override
  final ({int? min, int? max})? range;

  /// Declares an integer list with an immutable, in-range default for omission.
  ///
  /// Explicit occurrences replace [defaultValue], rather than extend it.
  static DefaultedRepeatableOption<int> withDefault(
    String name, {
    required List<int> defaultValue,
    ({int? min, int? max})? range,
    String? short,
    String? description,
    bool hidden = false,
  }) => _DefaultedRepeatableIntOption(
    name,
    defaultValue: defaultValue,
    range: range,
    short: short,
    description: description,
    hidden: hidden,
  );
}

final class _DefaultedRepeatableIntOption extends DefaultedRepeatableOption<int>
    with NumericRangeValidated<int> {
  new(
    super.name, {
    required super.defaultValue,
    this.range,
    super.short,
    super.description,
    super.hidden,
  });
  @override
  final ({int? min, int? max})? range;
}

final class _RequiredRepeatableIntOption extends RequiredRepeatableOption<int>
    with NumericRangeValidated<int> {
  const new(
    super.name, {
    this.range,
    super.short,
    super.description,
    super.hidden,
  });
  @override
  final ({int? min, int? max})? range;
}

/// An optional immutable list of finite decimals with inclusive bounds and steps.
///
/// Each occurrence follows [DoubleOption]'s numeric syntax and validation rules.
///
/// Each occurrence follows the same stepped-decimal rules. A defaulted list
/// stays non-null, and explicit values replace its fallback list.
///
/// ```dart
/// import 'package:mamba/mamba.dart';
///
/// final class WeightsCommand() extends Command {
///   static final weights = RepeatableDoubleOption.withDefault(
///     'weight', defaultValue: [0.5], range: (min: 0, max: 1), step: 0.25,
///   );
///   this : super(options: [weights]);
///   @override
///   String get name => 'weights';
///   @override
///   String get shortDescription => 'Display selected weights.';
///   @override
///   String run(ValueOf valueOf, List<String> args) => '${valueOf(weights).join(', ')}\n';
/// }
///
/// Future<void> main() => Executor('tool', 'Weight tools.', '1.0.0', [
///   WeightsCommand(),
/// ]).create().execute(['weights', '--weight', '0.25', '--weight', '0.75']);
/// // 0.25, 0.75
/// ```
final class RepeatableDoubleOption extends RepeatableOption<double>
    with NumericRangeValidated<double>, NumericStepValidated {
  const new(
    super.name, {
    this.range,
    this.step,
    super.short,
    super.description,
    super.hidden,
  });

  /// Declares a decimal list requiring at least one valid occurrence.
  static RequiredRepeatableOption<double> required(
    String name, {
    ({double? min, double? max})? range,
    double? step,
    String? short,
    String? description,
    bool hidden = false,
  }) => _RequiredRepeatableDoubleOption(
    name,
    range: range,
    step: step,
    short: short,
    description: description,
    hidden: hidden,
  );

  @override
  final ({double? min, double? max})? range;

  /// Declares a decimal list with an immutable, validated fallback for omission.
  ///
  /// All defaults must satisfy the finite bounds and step. Explicit occurrences
  /// replace [defaultValue], rather than extend it.
  static DefaultedRepeatableOption<double> withDefault(
    String name, {
    required List<double> defaultValue,
    ({double? min, double? max})? range,
    double? step,
    String? short,
    String? description,
    bool hidden = false,
  }) => _DefaultedRepeatableDoubleOption(
    name,
    defaultValue: defaultValue,
    range: range,
    step: step,
    short: short,
    description: description,
    hidden: hidden,
  );

  @override
  final double? step;
}

final class _DefaultedRepeatableDoubleOption
    extends DefaultedRepeatableOption<double>
    with NumericRangeValidated<double>, NumericStepValidated {
  new(
    super.name, {
    required super.defaultValue,
    this.range,
    this.step,
    super.short,
    super.description,
    super.hidden,
  });
  @override
  final ({double? min, double? max})? range;
  @override
  final double? step;
}

final class _RequiredRepeatableDoubleOption
    extends RequiredRepeatableOption<double>
    with NumericRangeValidated<double>, NumericStepValidated {
  const new(
    super.name, {
    this.range,
    this.step,
    super.short,
    super.description,
    super.hidden,
  });
  @override
  final ({double? min, double? max})? range;
  @override
  final double? step;
}

/// An optional immutable list of enum values using exact offered spellings.
///
/// [unique] rejects duplicate explicitly supplied choices instead of silently
/// deduplicating them. It also requires defaults without duplicates.
///
/// Use `unique` when repeating the same offered choice should be an error.
/// Reads return enum members; there is no need to decode their spellings again.
///
/// ```dart
/// import 'package:mamba/mamba.dart';
///
/// enum Platform { linux, windows }
/// final class TargetsCommand() extends Command {
///   static final targets = RepeatableChoiceOption.required<Platform>(
///     'target', Platform.values, unique: true,
///   );
///   this : super(options: [targets]);
///   @override
///   String get name => 'targets';
///   @override
///   String get shortDescription => 'Display distinct target platforms.';
///   @override
///   String run(ValueOf valueOf, List<String> args) =>
///       '${valueOf(targets).map((target) => target.name).join(', ')}\n';
/// }
///
/// Future<void> main() => Executor('tool', 'Target tools.', '1.0.0', [
///   TargetsCommand(),
/// ]).create().execute(['targets', '--target', 'linux', '--target', 'windows']);
/// // linux, windows
/// ```
final class RepeatableChoiceOption<T extends Enum> extends RepeatableOption<T>
    with ChoiceValidated<T> {
  const new(
    super.name,
    this.choices, {
    super.short,
    super.description,
    super.hidden,
    this.unique = false,
  });

  /// Declares an enum list requiring at least one offered choice.
  ///
  /// [unique] rejects duplicate supplied values when enabled.
  static RequiredRepeatableOption<T> required<T extends Enum>(
    String name,
    List<T> choices, {
    String? short,
    String? description,
    bool hidden = false,
    bool unique = false,
  }) => _RequiredRepeatableChoiceOption(
    name,
    choices,
    short: short,
    description: description,
    hidden: hidden,
    unique: unique,
  );

  /// Declares an enum list with an immutable fallback of offered choices.
  ///
  /// Explicit values replace [defaultValue]. When [unique] is enabled, both
  /// default and supplied lists must contain no duplicate choices.
  static DefaultedRepeatableOption<T> withDefault<T extends Enum>(
    String name,
    List<T> choices, {
    required List<T> defaultValue,
    String? short,
    String? description,
    bool hidden = false,
    bool unique = false,
  }) => _DefaultedRepeatableChoiceOption(
    name,
    choices,
    defaultValue: defaultValue,
    short: short,
    description: description,
    hidden: hidden,
    unique: unique,
  );

  @override
  final List<T> choices;
  @override
  final bool unique;
}

final class _DefaultedRepeatableChoiceOption<T extends Enum>
    extends DefaultedRepeatableOption<T>
    with ChoiceValidated<T> {
  const new(
    super.name,
    this.choices, {
    required super.defaultValue,
    super.short,
    super.description,
    super.hidden,
    this.unique = false,
  });
  @override
  final List<T> choices;
  @override
  final bool unique;
}

final class _RequiredRepeatableChoiceOption<T extends Enum>
    extends RequiredRepeatableOption<T>
    with ChoiceValidated<T> {
  const new(
    super.name,
    this.choices, {
    super.short,
    super.description,
    super.hidden,
    this.unique = false,
  });

  @override
  final List<T> choices;
  @override
  final bool unique;
}

/// Internal group-validation and aggregate-storage metadata.
///
/// Applications declare [PairedOptions] or [SelectedOptions], not implementations
/// of this interface. It is not exported by `package:mamba/mamba.dart`.
abstract interface class PairedOptionsDefinition {
  List<PairOption<Object?>> get options;
  String? get description;
  bool get required;
  Map<String, Object?> valuesFrom(Map<Object, Object?> parsed);
}

/// A group whose members must either all be supplied or all be omitted.
///
/// Read the retained group through [ValueOf] to obtain an immutable map keyed
/// by member name. An omitted optional group reads as an empty map. Members
/// cannot be read individually through [ValueOf].
///
/// Register the group on a command, then read the group rather than its members.
/// This example accepts either both credentials or neither; supplying only
/// `--user` is rejected before `run` is called.
///
/// ```dart
/// import 'package:mamba/mamba.dart';
///
/// final class PublishCommand() extends Command {
///   static final credentials = PairedOptions<String>([
///     PairStringOption('user'),
///     PairStringOption('token'),
///   ]);
///   this : super(pairedOptions: [credentials]);
///
///   @override
///   String get name => 'publish';
///   @override
///   String get shortDescription => 'Choose a publishing identity.';
///   @override
///   String run(ValueOf valueOf, List<String> args) {
///     final identity = valueOf(credentials);
///     return identity.isEmpty
///         ? 'Anonymous publish.\n'
///         : 'Publish as ${identity['user']}.\n';
///   }
/// }
///
/// Future<void> main() async {
///   final cli = Executor('packages', 'Package tools.', '1.0.0', [
///     PublishCommand(),
///   ]).create();
///   await cli.execute(['publish']); // Anonymous publish.
///   await cli.execute([
///     'publish', '--user', 'ada', '--token', 'example-only',
///   ]); // Publish as ada.
/// }
/// ```
final class PairedOptions<T extends Object>
    implements PairedOptionsDefinition, ParsedValue<Map<String, T>> {
  const new(this.options, {this.description}) : required = false;

  /// Declares a group whose every member must be supplied.
  const new required(this.options, {this.description}) : required = true;

  @override
  final List<PairOption<T>> options;
  @override
  final String? description;
  @override
  final bool required;

  @override
  Map<String, T> valuesFrom(Map<Object, Object?> parsed) =>
      _valuesFrom(options, parsed);
}

/// The supplied members of a group, keyed by the name they were declared under.
///
/// Shared by [PairedOptions] and [SelectedOptions]: both resolve a group to the
/// same map, and only their validation rules differ.
Map<String, T> _valuesFrom<T extends Object>(
  List<PairOption<T>> options,
  Map<Object, Object?> parsed,
) => Map<String, T>.unmodifiable({
  for (final option in options)
    if (parsed.containsKey(option)) option.name: parsed[option] as T,
});

/// A named value readable only through its paired or selected aggregate group.
///
/// Members use ordinary option syntax and validators, but are not independently
/// readable handles. A scalar member cannot be supplied more than once.
sealed class PairOption<T> implements InputDefinition {
  const new(this.name, {required this.short, this.description});
  @override
  final String name;
  final String? short;
  @override
  final String? description;
}

/// A grouped string option with optional whole-content regex validation.
///
/// Place grouped string members inside a retained pair, not `Command.options`.
/// Read the group's map; individual members are not readable handles.
///
/// ```dart
/// import 'package:mamba/mamba.dart';
///
/// final class StorageCommand() extends Command {
///   static final target = PairedOptions<String>.required([
///     PairStringOption('bucket', regex: RegExp(r'[a-z][a-z0-9-]*')),
///     PairStringOption('path'),
///   ]);
///   this : super(pairedOptions: [target]);
///   @override
///   String get name => 'storage';
///   @override
///   String get shortDescription => 'Display a storage target.';
///   @override
///   String run(ValueOf valueOf, List<String> args) {
///     final fields = valueOf(target);
///     return '${fields['bucket']}/${fields['path']}\n';
///   }
/// }
///
/// Future<void> main() => Executor('tool', 'Storage tools.', '1.0.0', [
///   StorageCommand(),
/// ]).create().execute(['storage', '--bucket', 'assets', '--path', 'logo.png']);
/// // assets/logo.png
/// ```
final class PairStringOption extends PairOption<String> with RegExpValidated {
  new(super.name, {RegExp? regex, super.short, super.description})
    : regex = regex ?? RegExpValidated.anyToken;
  @override
  final RegExp regex;
}

/// A grouped signed-decimal integer with inclusive optional bounds.
///
/// Bound each integer member, register the containing pair, and read its map.
/// This required pair ensures both dimensions are supplied before `run`.
///
/// ```dart
/// import 'package:mamba/mamba.dart';
///
/// final class SizeCommand() extends Command {
///   static final size = PairedOptions<int>.required([
///     PairIntOption('width', range: (min: 1, max: 4096)),
///     PairIntOption('height', range: (min: 1, max: 4096)),
///   ]);
///   this : super(pairedOptions: [size]);
///   @override
///   String get name => 'size';
///   @override
///   String get shortDescription => 'Display validated dimensions.';
///   @override
///   String run(ValueOf valueOf, List<String> args) {
///     final dimensions = valueOf(size);
///     return '${dimensions['width']} x ${dimensions['height']}\n';
///   }
/// }
///
/// Future<void> main() => Executor('tool', 'Size tools.', '1.0.0', [
///   SizeCommand(),
/// ]).create().execute(['size', '--width', '640', '--height', '480']); // 640 x 480
/// ```
final class PairIntOption extends PairOption<int>
    with NumericRangeValidated<int> {
  const new(super.name, {this.range, super.short, super.description});
  @override
  final ({int? min, int? max})? range;
}

/// A grouped finite decimal using [DoubleOption]'s bounds and step rules.
///
/// Numeric step validation applies to each member before the group is read.
/// Register the pair once and use its immutable aggregate, not member reads.
///
/// ```dart
/// import 'package:mamba/mamba.dart';
///
/// final class IntervalCommand() extends Command {
///   static final interval = PairedOptions<double>.required([
///     PairDoubleOption('start', range: (min: 0, max: 1), step: 0.1),
///     PairDoubleOption('end', range: (min: 0, max: 1), step: 0.1),
///   ]);
///   this : super(pairedOptions: [interval]);
///   @override
///   String get name => 'interval';
///   @override
///   String get shortDescription => 'Display interval endpoints.';
///   @override
///   String run(ValueOf valueOf, List<String> args) => '${valueOf(interval).values.join('..')}\n';
/// }
///
/// Future<void> main() => Executor('tool', 'Interval tools.', '1.0.0', [
///   IntervalCommand(),
/// ]).create().execute(['interval', '--start', '0.2', '--end', '0.8']); // 0.2..0.8
/// ```
final class PairDoubleOption extends PairOption<double>
    with NumericRangeValidated<double>, NumericStepValidated {
  const new(
    super.name, {
    this.range,
    this.step,
    super.short,
    super.description,
  });
  @override
  final ({double? min, double? max})? range;
  @override
  final double? step;
}

/// A grouped enum option using exact, case-sensitive offered spellings.
///
/// Enum members resolve inside the group's map. Retain and register the pair,
/// rather than trying to read a `PairChoiceOption` independently.
///
/// ```dart
/// import 'package:mamba/mamba.dart';
///
/// enum Format { json, text }
/// final class FormatsCommand() extends Command {
///   static final formats = PairedOptions<Format>.required([
///     PairChoiceOption<Format>('primary', choices: Format.values),
///     PairChoiceOption<Format>('backup', choices: Format.values),
///   ]);
///   this : super(pairedOptions: [formats]);
///   @override
///   String get name => 'formats';
///   @override
///   String get shortDescription => 'Display primary and backup formats.';
///   @override
///   String run(ValueOf valueOf, List<String> args) =>
///       '${valueOf(formats).values.map((format) => format.name).join(', ')}\n';
/// }
///
/// Future<void> main() => Executor('tool', 'Format tools.', '1.0.0', [
///   FormatsCommand(),
/// ]).create().execute(['formats', '--primary', 'json', '--backup', 'text']);
/// // json, text
/// ```
final class PairChoiceOption<T extends Enum> extends PairOption<T>
    with ChoiceValidated<T> {
  const new(
    super.name, {
    required this.choices,
    super.short,
    super.description,
  });
  @override
  final List<T> choices;
}

/// A grouped option collecting explicit occurrences into an immutable list.
///
/// The list is read as one member of the containing group's map.
sealed class RepeatablePairOption<T> extends PairOption<List<T>> {
  const new(super.name, {super.short, super.description});
}

/// A grouped string list with whole-content validation for each occurrence.
///
/// A repeatable member contributes one list to its containing selection. Here
/// exactly one member is selected, but that member may occur multiple times.
///
/// ```dart
/// import 'package:mamba/mamba.dart';
///
/// final class PathsCommand() extends Command {
///   static final paths = SelectedOptions<List<String>>.required([
///     RepeatablePairStringOption('include', regex: RegExp(r'.+')),
///     RepeatablePairStringOption('exclude', regex: RegExp(r'.+')),
///   ], single: true);
///   this : super(selectedOptions: [paths]);
///   @override
///   String get name => 'paths';
///   @override
///   String get shortDescription => 'Display one selected path list.';
///   @override
///   String run(ValueOf valueOf, List<String> args) {
///     final selected = valueOf(paths).entries.single;
///     return '${selected.key}: ${selected.value.join(', ')}\n';
///   }
/// }
///
/// Future<void> main() => Executor('tool', 'Path tools.', '1.0.0', [
///   PathsCommand(),
/// ]).create().execute(['paths', '--include', 'lib', '--include', 'test']);
/// // include: lib, test
/// ```
final class RepeatablePairStringOption extends RepeatablePairOption<String>
    with RegExpValidated {
  new(super.name, {RegExp? regex, super.short, super.description})
    : regex = regex ?? RegExpValidated.anyToken;
  @override
  final RegExp regex;
}

/// A grouped list of signed-decimal integers within inclusive optional bounds.
///
/// Select one protocol while supplying several bounded ports for that member.
/// The group reads as a map whose selected value is an immutable integer list.
///
/// ```dart
/// import 'package:mamba/mamba.dart';
///
/// final class ProtocolCommand() extends Command {
///   static final ports = SelectedOptions<List<int>>.required([
///     RepeatablePairIntOption('tcp', range: (min: 1, max: 65535)),
///     RepeatablePairIntOption('udp', range: (min: 1, max: 65535)),
///   ], single: true);
///   this : super(selectedOptions: [ports]);
///   @override
///   String get name => 'protocol';
///   @override
///   String get shortDescription => 'Display a protocol and its ports.';
///   @override
///   String run(ValueOf valueOf, List<String> args) {
///     final selected = valueOf(ports).entries.single;
///     return '${selected.key}: ${selected.value.join(', ')}\n';
///   }
/// }
///
/// Future<void> main() => Executor('tool', 'Protocol tools.', '1.0.0', [
///   ProtocolCommand(),
/// ]).create().execute(['protocol', '--tcp', '8080', '--tcp', '9000']);
/// // tcp: 8080, 9000
/// ```
final class RepeatablePairIntOption extends RepeatablePairOption<int>
    with NumericRangeValidated<int> {
  const new(super.name, {this.range, super.short, super.description});
  @override
  final ({int? min, int? max})? range;
}

/// A grouped decimal list using [DoubleOption]'s bounds and step rules.
///
/// Repeat a selected member to collect validated, stepped decimals. Read the
/// retained selection's map, not the individual repeatable member.
///
/// ```dart
/// import 'package:mamba/mamba.dart';
///
/// final class MeasurementsCommand() extends Command {
///   static final values = SelectedOptions<List<double>>.required([
///     RepeatablePairDoubleOption('weights', range: (min: 0, max: 1), step: 0.25),
///     RepeatablePairDoubleOption('thresholds', range: (min: 0, max: 1), step: 0.25),
///   ], single: true);
///   this : super(selectedOptions: [values]);
///   @override
///   String get name => 'measurements';
///   @override
///   String get shortDescription => 'Display one measurement list.';
///   @override
///   String run(ValueOf valueOf, List<String> args) {
///     final selected = valueOf(values).entries.single;
///     return '${selected.key}: ${selected.value.join(', ')}\n';
///   }
/// }
///
/// Future<void> main() => Executor('tool', 'Measurement tools.', '1.0.0', [
///   MeasurementsCommand(),
/// ]).create().execute(['measurements', '--weights', '0.25', '--weights', '0.75']);
/// // weights: 0.25, 0.75
/// ```
final class RepeatablePairDoubleOption extends RepeatablePairOption<double>
    with NumericRangeValidated<double>, NumericStepValidated {
  const new(
    super.name, {
    this.range,
    this.step,
    super.short,
    super.description,
  });
  @override
  final ({double? min, double? max})? range;
  @override
  final double? step;
}

/// A selection of named options resolving to an immutable map of supplied values.
///
/// By default, zero or more members may be supplied; omission reads as an empty
/// map. [SelectedOptions.required] requires at least one member. [single] limits
/// either form to at most one member, making the required form exactly-one.
/// Read the group through [ValueOf], not its individual members.
///
/// Use a required single selection when the caller must choose exactly one
/// output destination. Each member still takes a value: `--json report.json`,
/// not a valueless `--json` switch. Supplying both destinations is rejected.
///
/// ```dart
/// import 'package:mamba/mamba.dart';
///
/// final class ExportCommand() extends Command {
///   static final destination = SelectedOptions<String>.required([
///     PairStringOption('json'),
///     PairStringOption('text'),
///   ], single: true);
///   this : super(selectedOptions: [destination]);
///
///   @override
///   String get name => 'export';
///   @override
///   String get shortDescription => 'Choose an export destination.';
///   @override
///   String run(ValueOf valueOf, List<String> args) {
///     final selected = valueOf(destination).entries.single;
///     return 'Selected ${selected.key} destination: ${selected.value}.\n';
///   }
/// }
///
/// Future<void> main() => Executor('reports', 'Report tools.', '1.0.0', [
///   ExportCommand(),
/// ]).create().execute(['export', '--json', 'report.json']);
/// // Selected json destination: report.json.
/// ```
final class SelectedOptions<T extends Object>
    implements PairedOptionsDefinition, ParsedValue<Map<String, T>> {
  const new(this.options, {this.description, this.single = false})
    : required = false;

  /// Declares a selection requiring at least one member, or exactly one if single.
  const new required(this.options, {this.description, this.single = false})
    : required = true;

  @override
  final String? description;

  /// Whether at most one member may be explicitly supplied.
  final bool single;
  @override
  final bool required;
  @override
  final List<PairOption<T>> options;

  @override
  Map<String, T> valuesFrom(Map<Object, Object?> parsed) =>
      _valuesFrom(options, parsed);
}

/// A value or a group of values inside an accessor tree.
///
/// Every implementer extends [Input] and supplies its own [name] and
/// [description]; this declares the shape they share rather than a constructor
/// they would have to call.
sealed class AccessorOption implements InputDefinition {
  @override
  String get name;
  @override
  String? get description;
}

/// A typed accessor leaf supplied through its containing dotted path.
sealed class AccessorPrimitiveOption<T> extends Input<T>
    implements AccessorOption {
  const new(this.name, {this.description});
  @override
  final String name;
  @override
  final String? description;
}

/// An accessor tree readable as an immutable map, including when empty.
///
/// Supply leaves with dotted paths such as `--database.port=5432`. Retain root,
/// nested-container, and leaf declarations to read any of them through [ValueOf].
/// Optional omitted leaves are absent from aggregate maps and read as `null`.
/// Required and defaulted leaves keep their own omission rules. Hidden containers
/// suppress advertisement of their entire subtree, not parsing.
///
/// For a less common nested configuration, register the container but retain
/// and read its typed leaves. The container name becomes part of the CLI path;
/// the leaf's own name stays `port`, not `server.port`.
///
/// ```dart
/// import 'package:mamba/mamba.dart';
///
/// final class EndpointCommand() extends Command {
///   static final host = AccessorStringOption.withDefault(
///     'host', defaultValue: 'localhost',
///   );
///   static final port = AccessorIntOption.withDefault('port', defaultValue: 8080);
///   static final server = AccessorListOption('server', [host, port]);
///   this : super(accessors: [server]);
///
///   @override
///   String get name => 'endpoint';
///   @override
///   String get shortDescription => 'Display the configured endpoint.';
///   @override
///   String run(ValueOf valueOf, List<String> args) =>
///       '${valueOf(host)}:${valueOf(port)}\n';
/// }
///
/// Future<void> main() => Executor('network', 'Network tools.', '1.0.0', [
///   EndpointCommand(),
/// ]).create().execute(['endpoint', '--server.port', '9000']);
/// // localhost:9000
/// ```
///
/// For application-wide configuration, register `accessors: [EndpointCommand.server]`
/// on `Executor` instead of on the command; reads still use the same leaf handles.
final class AccessorListOption extends Input<Map<String, Object?>>
    implements AccessorOption {
  const new(this.name, this.options, {this.description, this.hidden = false});

  @override
  final String name;
  @override
  final String? description;
  final bool hidden;
  final List<AccessorOption> options;
}

/// An optional string leaf with whole-content regex validation.
///
/// Omission reads as `null`; use [required] or [withDefault] for non-null handles.
///
/// Retain a typed leaf, place it inside a container, and register that container.
/// Registering it on `Executor` makes the dotted path available to every command.
///
/// ```dart
/// import 'package:mamba/mamba.dart';
///
/// final class HostCommand() extends Command {
///   static final host = AccessorStringOption.required(
///     'host', regex: RegExp(r'[a-z0-9.-]+'),
///   );
///   static final server = AccessorListOption('server', [host]);
///   @override
///   String get name => 'host';
///   @override
///   String get shortDescription => 'Display the configured host.';
///   @override
///   String run(ValueOf valueOf, List<String> args) => 'Host: ${valueOf(host)}\n';
/// }
///
/// Future<void> main() => Executor(
///   'tool', 'Host tools.', '1.0.0', [HostCommand()],
///   accessors: [HostCommand.server],
/// ).create().execute(['host', '--server.host', 'api.example.com']);
/// // Host: api.example.com
/// ```
final class AccessorStringOption extends AccessorPrimitiveOption<String?>
    with RegExpValidated
    implements OptionalInput<String> {
  new(super.name, {super.description, RegExp? regex})
    : _regex = regex ?? RegExpValidated.anyToken;

  /// Declares a string leaf that must be supplied through its dotted path.
  static RequiredAccessorOption<String> required(
    String name, {
    RegExp? regex,
    String? description,
  }) => _RequiredAccessorStringOption(
    name,
    regex: regex,
    description: description,
  );

  /// Declares a string leaf with a validated fallback for omission.
  static DefaultedAccessorOption<String> withDefault(
    String name, {
    required String defaultValue,
    RegExp? regex,
    String? description,
  }) => _DefaultedAccessorStringOption(
    name,
    defaultValue: defaultValue,
    regex: regex,
    description: description,
  );

  final RegExp _regex;
  @override
  RegExp get regex => _regex;
}

/// An accessor leaf that rejects omission and reads as a non-null [T].
sealed class RequiredAccessorOption<T> extends AccessorPrimitiveOption<T>
    implements RequiredInput<T> {
  const new(super.name, {super.description});
}

final class _RequiredAccessorStringOption extends RequiredAccessorOption<String>
    with RegExpValidated {
  new(super.name, {RegExp? regex, super.description})
    : regex = regex ?? RegExpValidated.anyToken;
  @override
  final RegExp regex;
}

final class _DefaultedAccessorStringOption
    extends DefaultedAccessorOption<String>
    with RegExpValidated
    implements DefaultValue<String> {
  new(
    super.name, {
    required this.defaultValue,
    RegExp? regex,
    super.description,
  }) : regex = regex ?? RegExpValidated.anyToken;
  @override
  final String defaultValue;
  @override
  final RegExp regex;
}

/// An optional signed-decimal integer leaf with inclusive optional bounds.
///
/// Omission reads as `null`. Hexadecimal and exponent syntax are not accepted.
///
/// The container supplies the dotted CLI path; reads use the retained integer
/// leaf. A defaulted leaf remains non-null when its dotted option is omitted.
///
/// ```dart
/// import 'package:mamba/mamba.dart';
///
/// final class PortCommand() extends Command {
///   static final port = AccessorIntOption.withDefault('port', defaultValue: 8080);
///   static final server = AccessorListOption('server', [port]);
///   this : super(accessors: [server]);
///   @override
///   String get name => 'port';
///   @override
///   String get shortDescription => 'Display the configured port.';
///   @override
///   String run(ValueOf valueOf, List<String> args) => 'Port: ${valueOf(port)}\n';
/// }
///
/// Future<void> main() => Executor('tool', 'Port tools.', '1.0.0', [
///   PortCommand(),
/// ]).create().execute(['port', '--server.port', '9000']); // Port: 9000
/// ```
final class AccessorIntOption extends AccessorPrimitiveOption<int?>
    with NumericRangeValidated<int>
    implements OptionalInput<int> {
  const new(super.name, {this.range, super.description});

  @override
  final ({int? min, int? max})? range;

  /// The whole-token signed-decimal syntax accepted for integer leaves.
  static final RegExp syntax = RegExp(r'[+-]?\d+');

  /// Declares an integer leaf that must be supplied through its dotted path.
  static RequiredAccessorOption<int> required(
    String name, {
    ({int? min, int? max})? range,
    String? description,
  }) =>
      _RequiredAccessorIntOption(name, range: range, description: description);

  /// Declares an integer leaf whose omission reads as [defaultValue].
  static DefaultedAccessorOption<int> withDefault(
    String name, {
    required int defaultValue,
    ({int? min, int? max})? range,
    String? description,
  }) => _DefaultedAccessorIntOption(
    name,
    defaultValue: defaultValue,
    range: range,
    description: description,
  );
  RegExp get regex => AccessorIntOption.syntax;
}

final class _RequiredAccessorIntOption extends RequiredAccessorOption<int>
    with NumericRangeValidated<int> {
  const new(super.name, {this.range, super.description});
  @override
  final ({int? min, int? max})? range;
}

final class _DefaultedAccessorIntOption extends DefaultedAccessorOption<int>
    with NumericRangeValidated<int>
    implements DefaultValue<int> {
  const new(
    super.name, {
    required this.defaultValue,
    this.range,
    super.description,
  });
  @override
  final int defaultValue;
  @override
  final ({int? min, int? max})? range;
}

/// An optional finite-decimal leaf with inclusive bounds and optional steps.
///
/// Omission reads as `null`. Signed integer or decimal syntax is accepted;
/// exponent notation, NaN, and infinity are not.
///
/// Register the container and read its defaulted decimal leaf without casting
/// the container's aggregate map. Its [range] and [step] follow [DoubleOption]'s
/// rules, including finite ordered bounds and increments anchored at the minimum.
///
/// ```dart
/// import 'package:mamba/mamba.dart';
///
/// final class RatioCommand() extends Command {
///   static final ratio = AccessorDoubleOption.withDefault('ratio', defaultValue: 0.5);
///   static final tuning = AccessorListOption('tuning', [ratio]);
///   this : super(accessors: [tuning]);
///   @override
///   String get name => 'ratio';
///   @override
///   String get shortDescription => 'Display the configured ratio.';
///   @override
///   String run(ValueOf valueOf, List<String> args) => 'Ratio: ${valueOf(ratio)}\n';
/// }
///
/// Future<void> main() => Executor('tool', 'Ratio tools.', '1.0.0', [
///   RatioCommand(),
/// ]).create().execute(['ratio', '--tuning.ratio', '0.75']); // Ratio: 0.75
/// ```
final class AccessorDoubleOption extends AccessorPrimitiveOption<double?>
    with NumericRangeValidated<double>, NumericStepValidated
    implements OptionalInput<double> {
  const new(super.name, {this.range, this.step, super.description});

  @override
  final ({double? min, double? max})? range;
  @override
  final double? step;

  /// The whole-token signed-decimal syntax accepted for decimal leaves.
  static final RegExp syntax = RegExp(r'[+-]?(?:\d+\.\d+|\d+)');

  /// Declares a finite-decimal leaf that must be supplied through its dotted path.
  static RequiredAccessorOption<double> required(
    String name, {
    ({double? min, double? max})? range,
    double? step,
    String? description,
  }) => _RequiredAccessorDoubleOption(
    name,
    range: range,
    step: step,
    description: description,
  );

  /// Declares a decimal leaf with a finite [defaultValue] for omission.
  static DefaultedAccessorOption<double> withDefault(
    String name, {
    required double defaultValue,
    ({double? min, double? max})? range,
    double? step,
    String? description,
  }) => _DefaultedAccessorDoubleOption(
    name,
    defaultValue: defaultValue,
    range: range,
    step: step,
    description: description,
  );
  RegExp get regex => AccessorDoubleOption.syntax;
}

final class _RequiredAccessorDoubleOption extends RequiredAccessorOption<double>
    with NumericRangeValidated<double>, NumericStepValidated {
  const new(super.name, {this.range, this.step, super.description});
  @override
  final ({double? min, double? max})? range;
  @override
  final double? step;
}

final class _DefaultedAccessorDoubleOption
    extends DefaultedAccessorOption<double>
    with NumericRangeValidated<double>, NumericStepValidated
    implements DefaultValue<double> {
  const new(
    super.name, {
    required this.defaultValue,
    this.range,
    this.step,
    super.description,
  });
  @override
  final double defaultValue;
  @override
  final ({double? min, double? max})? range;
  @override
  final double? step;
}

/// An accessor leaf that reads as its non-null fallback when omitted.
sealed class DefaultedAccessorOption<T> extends AccessorPrimitiveOption<T>
    implements DefaultedInput<T> {
  const new(super.name, {super.description});
}

/// An optional enum leaf using exact, case-sensitive offered spellings.
///
/// Omission reads as `null`. See [MambaEnumValue] for custom spelling rules.
///
/// An enum leaf uses its container's dotted spelling but returns a typed member.
/// Register the tree and retain this defaulted leaf for non-null reads.
///
/// ```dart
/// import 'package:mamba/mamba.dart';
///
/// enum Mode { fast, safe }
/// final class BuildModeCommand() extends Command {
///   static final mode = AccessorChoiceOption.withDefault<Mode>(
///     'mode', choices: Mode.values, defaultValue: Mode.safe,
///   );
///   static final build = AccessorListOption('build', [mode]);
///   this : super(accessors: [build]);
///   @override
///   String get name => 'build-mode';
///   @override
///   String get shortDescription => 'Display the configured build mode.';
///   @override
///   String run(ValueOf valueOf, List<String> args) => 'Build mode: ${valueOf(mode).name}\n';
/// }
///
/// Future<void> main() => Executor('tool', 'Build tools.', '1.0.0', [
///   BuildModeCommand(),
/// ]).create().execute(['build-mode', '--build.mode', 'fast']); // Build mode: fast
/// ```
final class AccessorChoiceOption<T extends Enum>
    extends AccessorPrimitiveOption<T?>
    with ChoiceValidated<T>
    implements OptionalInput<T> {
  const new(super.name, {required this.choices, super.description});

  /// Declares an enum leaf requiring an explicitly supplied offered spelling.
  static RequiredAccessorOption<T> required<T extends Enum>(
    String name, {
    required List<T> choices,
    String? description,
  }) => _RequiredAccessorChoiceOption(
    name,
    choices: choices,
    description: description,
  );

  /// Declares an enum leaf whose omitted value is the offered [defaultValue].
  static DefaultedAccessorOption<T> withDefault<T extends Enum>(
    String name, {
    required List<T> choices,
    required T defaultValue,
    String? description,
  }) => _DefaultedAccessorChoiceOption(
    name,
    choices: choices,
    defaultValue: defaultValue,
    description: description,
  );

  @override
  final List<T> choices;
}

final class _RequiredAccessorChoiceOption<T extends Enum>
    extends RequiredAccessorOption<T>
    with ChoiceValidated<T> {
  const new(super.name, {required this.choices, super.description});
  @override
  final List<T> choices;
}

final class _DefaultedAccessorChoiceOption<T extends Enum>
    extends DefaultedAccessorOption<T>
    with ChoiceValidated<T>
    implements DefaultValue<T> {
  const new(
    super.name, {
    required this.choices,
    required this.defaultValue,
    super.description,
  });

  @override
  final List<T> choices;
  @override
  final T defaultValue;
}

/// Reads the typed value of a retained declaration for one parsed invocation.
///
/// Commands and hooks receive this function directly. Optional declarations
/// return null when omitted; required and defaulted declarations retain their
/// non-null output types on a validated invocation. Reading an unregistered
/// declaration raises [StateError]. On help/version parses, validation and some
/// defaults are bypassed; reading an unsupplied non-null handle can also raise
/// [StateError]. Commands and hooks are not run for these control requests.
///
/// A retained reader stays bound to its original invocation, even after another
/// execution. Lists and aggregate maps are immutable. The reader exposes no
/// parsed-value collection or explicit-occurrence query.
typedef ValueOf = T Function<T>(ParsedValue<T> input);

/// An alternative spelling for a command.
///
/// The registry validates [name] with the same grammar as a command name.
/// [deprecated] retains migration metadata without changing resolution.
final class const Alias(final String name, {final bool deprecated = false});

/// Reference documentation for one process exit status.
///
/// Registry creation validates that [status] is in the portable process-status
/// range and that [description] is meaningful. Supplying status `0` or `1` on
/// an executable command replaces the corresponding automatic manual-page
/// text; other statuses augment the automatic entries.
final class DocumentationExitStatus {
  /// Records documentation for one process status.
  const new(this.status, this.description);

  /// The process exit status being documented.
  final int status;

  /// The meaning of that status for this command.
  ///
  /// Manual pages interpret lightweight inline markup in this text; see
  /// [DocumentationSection] for the markup vocabulary.
  final String description;
}

/// A numbered manual-page category.
enum ManualSection {
  /// User commands, conventionally section 1.
  userCommands(1),

  /// File formats and conventions, conventionally section 5.
  fileFormats(5),

  /// Miscellaneous topics, conventionally section 7.
  miscellaneous(7);

  const new(this.number);

  /// The numeric manual section.
  final int number;
}

/// A typed cross-reference from reference documentation.
sealed class DocumentationReference {
  const new();

  /// References another manual page by portable page name and section.
  const factory manualPage(String name, ManualSection section) =
      ManualPageDocumentationReference;

  /// References an absolute URI, optionally with human-readable label text.
  const factory uri(String uri, {String? label}) = UriDocumentationReference;
}

/// A reference to another manual page.
final class ManualPageDocumentationReference extends DocumentationReference {
  /// Records a manual-page reference.
  const new(this.name, this.section);

  /// The referenced portable manual page name.
  final String name;

  /// The referenced manual section.
  final ManualSection section;
}

/// A reference to an absolute URI.
final class UriDocumentationReference extends DocumentationReference {
  /// Records a URI reference.
  const new(this.uri, {this.label});

  /// The absolute URI text.
  final String uri;

  /// Optional human-readable label text.
  final String? label;
}

/// Reference documentation for one file relevant to a command.
///
/// Registry creation validates that [path] is a meaningful single-line string,
/// that [description] is meaningful, and that the path is unique within its
/// inherited effective documentation set. File documentation propagates to
/// descendant command pages; documented files need not exist.
final class DocumentationFile {
  /// Records one documented file.
  const new(this.path, this.description);

  /// The documented path text, preserved as authored.
  final String path;

  /// Explains how the command uses the file.
  ///
  /// Manual pages interpret lightweight inline markup in this text; see
  /// [DocumentationSection] for the markup vocabulary.
  final String description;
}

/// Reference documentation for one environment variable.
///
/// Registry creation validates that [name] is a portable shell variable name,
/// that [description] is meaningful, and that the variable is unique within its
/// inherited effective documentation set. Environment-variable documentation
/// propagates to descendant command pages.
final class DocumentationEnvironmentVariable {
  /// Records one documented environment variable.
  const new(this.name, this.description);

  /// The environment variable's portable shell name.
  final String name;

  /// Explains how the command uses the variable.
  ///
  /// Manual pages interpret lightweight inline markup in this text; see
  /// [DocumentationSection] for the markup vocabulary.
  final String description;
}

/// Reference documentation for one command invocation example.
///
/// Registry creation validates that [literal] is meaningful and that examples
/// are unique at their declaring scope. [description] is optional explanatory
/// prose; when supplied it must be meaningful. Examples do not propagate to
/// descendant commands.
final class DocumentationExample {
  /// Records one literal example and optional explanation.
  const new({required this.literal, this.description});

  /// The literal command or commands being demonstrated.
  final String literal;

  /// Explains what the example demonstrates, or `null` when self-explanatory.
  ///
  /// Manual pages interpret lightweight documentation markup in this text;
  /// see [DocumentationSection] for the markup vocabulary.
  final String? description;
}

/// A meaning-bearing region within semantic documentation content.
///
/// Inline roles are leaf values: they do not nest inside one another. Registry
/// creation validates their text as meaningful single-line content unless a
/// role documents a more precise contract.
sealed class DocumentationInline {
  const new();

  /// Plain prose text.
  const factory text(String text) = TextDocumentationInline;

  /// Emphasized prose text.
  const factory emphasis(String text) = EmphasisDocumentationInline;

  /// Strongly emphasized prose text.
  const factory strong(String text) = StrongDocumentationInline;

  /// Inline literal text such as a value or fragment of syntax.
  const factory literal(String text) = LiteralDocumentationInline;

  /// A hyperlink with plain-text label and absolute URI target.
  const factory hyperlink(String label, String uri) =
      HyperlinkDocumentationInline;

  /// A reference to another manual page.
  const factory manualPage(String name, ManualSection section) =
      ManualPageDocumentationInline;

  /// A command or command-path spelling.
  const factory command(String name) = CommandDocumentationInline;

  /// A command-line flag or option spelling.
  const factory flag(String spelling) = FlagDocumentationInline;

  /// An argument placeholder.
  const factory argument(String placeholder) = ArgumentDocumentationInline;

  /// A filesystem path.
  const factory path(String path) = PathDocumentationInline;

  /// A shell environment-variable name.
  const factory environmentVariable(String name) =
      EnvironmentVariableDocumentationInline;
}

/// Plain prose text.
final class TextDocumentationInline extends DocumentationInline {
  /// Records plain prose text.
  const new(this.text);

  /// The prose text.
  final String text;
}

/// Emphasized prose text.
final class EmphasisDocumentationInline extends DocumentationInline {
  /// Records emphasized prose text.
  const new(this.text);

  /// The emphasized text.
  final String text;
}

/// Strongly emphasized prose text.
final class StrongDocumentationInline extends DocumentationInline {
  /// Records strongly emphasized prose text.
  const new(this.text);

  /// The strongly emphasized text.
  final String text;
}

/// Inline literal text.
final class LiteralDocumentationInline extends DocumentationInline {
  /// Records inline literal text.
  const new(this.text);

  /// The literal text.
  final String text;
}

/// A hyperlink with plain-text label and absolute URI target.
final class HyperlinkDocumentationInline extends DocumentationInline {
  /// Records a hyperlink.
  const new(this.label, this.uri);

  /// The human-readable label.
  final String label;

  /// The absolute URI target.
  final String uri;
}

/// An inline reference to another manual page.
final class ManualPageDocumentationInline extends DocumentationInline {
  /// Records a manual-page reference.
  const new(this.name, this.section);

  /// The referenced portable manual page name.
  final String name;

  /// The referenced manual section.
  final ManualSection section;
}

/// A command or command-path spelling.
final class CommandDocumentationInline extends DocumentationInline {
  /// Records a command spelling.
  const new(this.name);

  /// The command or command-path spelling.
  final String name;
}

/// A command-line flag or option spelling.
final class FlagDocumentationInline extends DocumentationInline {
  /// Records a flag or option spelling.
  const new(this.spelling);

  /// The flag or option spelling.
  final String spelling;
}

/// An argument placeholder.
final class ArgumentDocumentationInline extends DocumentationInline {
  /// Records an argument placeholder.
  const new(this.placeholder);

  /// The argument placeholder.
  final String placeholder;
}

/// A filesystem path.
final class PathDocumentationInline extends DocumentationInline {
  /// Records a filesystem path.
  const new(this.path);

  /// The filesystem path.
  final String path;
}

/// A shell environment-variable name.
final class EnvironmentVariableDocumentationInline extends DocumentationInline {
  /// Records an environment-variable name.
  const new(this.name);

  /// The environment-variable name.
  final String name;
}

/// An item in a typed documentation list.
///
/// Registry creation requires at least one block. Items may contain multiple
/// blocks and nested lists, but the block graph must not form a cycle.
final class DocumentationListItem {
  /// Records one list item.
  const new(this.blocks);

  /// The item's semantic blocks in authored order.
  final List<DocumentationBlock> blocks;
}

/// A vertical unit of semantic documentation content.
sealed class DocumentationBlock {
  const new();

  /// A paragraph composed of inline content.
  ///
  /// Inline roles concatenate exactly; include separating whitespace in
  /// neighboring plain-text roles where prose requires it.
  const factory paragraph(List<DocumentationInline> inlines) =
      ParagraphDocumentationBlock;

  /// A preformatted literal block.
  const factory literal(String literal) = LiteralDocumentationBlock;

  /// An unordered list with at least one item.
  const factory bulletList(List<DocumentationListItem> items) =
      BulletListDocumentationBlock;

  /// An ordered list with at least one item, numbered from one in authored
  /// order.
  const factory numberedList(List<DocumentationListItem> items) =
      NumberedListDocumentationBlock;
}

/// A paragraph composed of inline content.
final class ParagraphDocumentationBlock extends DocumentationBlock {
  /// Records a paragraph.
  const new(this.inlines);

  /// The paragraph's inline content in authored order.
  final List<DocumentationInline> inlines;
}

/// A preformatted literal block.
final class LiteralDocumentationBlock extends DocumentationBlock {
  /// Records a literal block.
  const new(this.literal);

  /// The literal content, including meaningful line breaks.
  final String literal;
}

/// An unordered documentation list.
final class BulletListDocumentationBlock extends DocumentationBlock {
  /// Records an unordered list.
  const new(this.items);

  /// The list items in authored order.
  final List<DocumentationListItem> items;
}

/// An ordered documentation list.
final class NumberedListDocumentationBlock extends DocumentationBlock {
  /// Records an ordered list.
  const new(this.items);

  /// The list items in authored order, numbered from one when rendered.
  final List<DocumentationListItem> items;
}

/// An authored additional page section.
///
/// Use the lightweight-string constructor for ordinary prose markup or
/// [DocumentationSection.blocks] when content needs typed semantic roles.
/// Lightweight markup supports blank-line-separated paragraphs, flat `-`
/// bullet and `1.` numbered lists, indented or triple-backtick literal blocks,
/// `*emphasis*`, `**strong**`, `` `literal` ``, and `[label](uri)` hyperlinks.
/// Ambiguous or unsupported markup remains plain text.
///
/// Registry creation validates that [title] is meaningful single-line text,
/// that the body is meaningful, and that titles are unique within one command
/// scope. Titles duplicating generated sections such as `OPTIONS` or
/// `SEE ALSO` are reserved. Additional sections are scope-local and do not
/// propagate to descendant command pages.
sealed class DocumentationSection {
  const new _();

  /// Records one lightweight-markup section in authored order.
  const factory(String title, String body) = LightweightDocumentationSection;

  /// Records one typed semantic-content section in authored order.
  const factory blocks(String title, List<DocumentationBlock> blocks) =
      BlockDocumentationSection;

  /// The section heading rendered in the manual page.
  String get title;
}

/// An additional page section authored as lightweight markup.
final class LightweightDocumentationSection extends DocumentationSection {
  /// Records one lightweight-markup section.
  const new(this.title, this.body) : super._();

  /// The section heading rendered in the manual page.
  @override
  final String title;

  /// Lightweight documentation markup for the section body.
  final String body;
}

/// An additional page section authored as typed semantic content.
final class BlockDocumentationSection extends DocumentationSection {
  /// Records one typed semantic-content section.
  const new(this.title, this.blocks) : super._();

  /// The section heading rendered in the manual page.
  @override
  final String title;

  /// The section's semantic blocks in authored order.
  final List<DocumentationBlock> blocks;
}

/// A manual page supplied directly by an application.
///
/// Authored pages describe non-command topics such as configuration file
/// formats or overview documentation. Registry creation validates the page
/// name, descriptions, and documentation metadata. Page identity is the
/// `(name, section)` pair; colliding generated or authored identities are
/// registry errors.
final class AuthoredManualPage {
  /// Records one authored manual page.
  const new({
    required this.name,
    required this.section,
    required this.shortDescription,
    this.longDescription,
    this.examples,
    this.environmentVariables,
    this.files,
    this.seeAlso,
    this.additionalSections,
  });

  /// The portable manual page name without a section suffix.
  final String name;

  /// The numbered manual section containing the page.
  final ManualSection section;

  /// The page's brief description.
  final String shortDescription;

  /// Extended descriptive prose, or `null` when absent.
  ///
  /// Manual pages interpret lightweight documentation markup in this text;
  /// see [DocumentationSection] for the markup vocabulary.
  final String? longDescription;

  /// Authored invocation or configuration examples for this page.
  final List<DocumentationExample>? examples;

  /// Environment-variable documentation for this page.
  final List<DocumentationEnvironmentVariable>? environmentVariables;

  /// File documentation for this page.
  final List<DocumentationFile>? files;

  /// Authored cross-references for this page.
  final List<DocumentationReference>? seeAlso;

  /// Additional page sections in authored order.
  final List<DocumentationSection>? additionalSections;
}

/// A command's local syntax, help metadata, and application-owned behavior.
///
/// Subclass this type and implement [name], [shortDescription], and [run]. Retain
/// input declarations, register them in the constructor, and read those same
/// handles through [ValueOf]. Input lists are retained directly. Prefer const
/// collections and do not mutate configuration after registration; registry
/// construction validates it, but does not make a protective copy.
/// Local inputs are not available to descendants; groups can propagate inputs.
///
/// Command instances may be reused, but their mutable state and injected help
/// or completion metadata are shared. Use fresh instances for isolation.
///
/// A practical command combines a positional, a defaulted option, and a switch.
/// Register only the inputs it needs; the executor supplies parsed values to
/// `run`. Ordinary positionals come from [ValueOf], not the raw `args` list.
///
/// ```dart
/// import 'package:mamba/mamba.dart';
///
/// final class GreetCommand() extends Command {
///   static final recipient = NormalPositional('recipient');
///   static final greeting = StringOption.withDefault(
///     'greeting', defaultValue: 'Hello',
///   );
///   static const shout = BooleanFlag('shout', short: 's');
///   this : super(
///     mandatoryPositionals: [recipient],
///     options: [greeting],
///     flags: [shout],
///   );
///
///   @override
///   String get name => 'greet';
///   @override
///   String get shortDescription => 'Greet someone.';
///   @override
///   String run(ValueOf valueOf, List<String> args) {
///     final message = '${valueOf(greeting)}, ${valueOf(recipient)}!';
///     return '${valueOf(shout) ? message.toUpperCase() : message}\n';
///   }
/// }
///
/// Future<void> main() => Executor('hello', 'Greeting tools.', '1.0.0', [
///   GreetCommand(),
/// ]).create().execute(['greet', 'Dart', '--greeting', 'Ahoy', '-s']);
/// // AHOY, DART!
/// ```
///
/// Command registration keeps the inputs local. To make an option or flag
/// application-wide, move its registration to `Executor.options` or
/// `Executor.flags` and keep reading the same declaration in `run`.
abstract base class Command {
  /// Detailed help and manual-description prose, or `null` for no extended
  /// description.
  ///
  /// Manual pages interpret lightweight documentation markup in this text;
  /// see [DocumentationSection] for the markup vocabulary.
  final String? longDescription;

  /// Retained additional command spellings, validated at registration.
  final List<Alias>? aliases;

  /// Required positionals assigned before discretionary positionals.
  final List<MandatoryPositional<Object?>>? mandatoryPositionals;

  /// Optional or defaulted positionals assigned after mandatory positionals.
  final List<DiscretionaryPositional<Object?>>? discretionaryPositionals;

  /// Validation for the separate raw trailing-argument channel after `--`.
  final Variadic? variadic;

  /// Valueless switches available only when this command is selected.
  final List<Flag<Object?>>? flags;

  /// Named value options available only when this command is selected.
  final List<Option<Object?>>? options;

  /// All-or-none groups read through their retained [PairedOptions] handles.
  final List<PairedOptionsDefinition>? pairedOptions;

  /// Selection groups read through their retained [SelectedOptions] handles.
  final List<SelectedOptions>? selectedOptions;

  /// Dotted input trees available only when this command is selected.
  final List<AccessorListOption>? accessors;

  /// Authored cross-references for this command scope.
  ///
  /// References do not propagate to descendant commands.
  final List<DocumentationReference>? seeAlso;

  /// Authored additional page sections for this command scope.
  ///
  /// Sections do not propagate to descendant commands.
  final List<DocumentationSection>? additionalSections;

  /// Authored file documentation for this command scope.
  ///
  /// Entries propagate to descendant command pages and cannot be redeclared by
  /// those descendants. The constructor label is `files`; the retained property
  /// is named [documentedFiles] so command classes may still use `files` for an
  /// input declaration handle.
  final List<DocumentationFile>? documentedFiles;

  /// Authored environment-variable documentation for this command scope.
  ///
  /// Entries propagate to descendant command pages and cannot be redeclared by
  /// those descendants.
  final List<DocumentationEnvironmentVariable>? environmentVariables;

  /// Authored invocation examples for this command scope.
  ///
  /// Examples do not propagate to descendant commands.
  final List<DocumentationExample>? examples;

  /// Authored exit-status documentation for this command scope.
  ///
  /// Entries do not propagate to descendant commands. On executable commands,
  /// entries for statuses `0` and `1` replace the automatic manual-page text.
  final List<DocumentationExitStatus>? exitStatuses;

  /// Inputs that cannot be explicitly supplied together, keyed by input name.
  ///
  /// Names refer to applicable flags, options, group members, or dotted accessor
  /// leaves, never positionals or accessor containers. Defaults do not activate
  /// conflicts; explicit negations do. Registry construction rejects unknown
  /// endpoints and conflicts with required inputs. Edges inherit through
  /// compatible overrides by declaration identity, not just matching names.
  final Map<String, List<String>>? conflicts;

  /// Retains supplied configuration directly; validation happens at registration.
  /// Prefer const collections and do not mutate configuration after registration.
  const new({
    this.longDescription,
    this.aliases,
    this.mandatoryPositionals,
    this.discretionaryPositionals,
    this.variadic,
    this.flags,
    this.options,
    this.pairedOptions,
    this.selectedOptions,
    this.accessors,
    this.seeAlso,
    this.additionalSections,
    List<DocumentationFile>? files,
    this.environmentVariables,
    this.examples,
    this.exitStatuses,
    this.conflicts,
  }) : documentedFiles = files;

  /// The canonical command spelling, without the application name.
  String get name;

  /// A brief, nonempty description displayed beside this command in help.
  String get shortDescription;

  /// Runs the selected command after parsing, validation, and successful setup.
  ///
  /// [valueOf] reads retained declarations. [args] is the immutable raw list
  /// after the first `--`; it never supplies ordinary positionals.
  ///
  /// Returns text for stdout, or `null` for no output. Production delivery writes
  /// returned text unchanged, without adding a newline. Throw [MambaException]
  /// for a user-facing nonzero failure rather than returning an error string.
  /// Other exceptions are normalized by the executor; Dart [Error]s escape.
  /// Effects and mandatory resource cleanup remain application responsibilities.
  FutureOr<String?> run(ValueOf valueOf, List<String> args);
}

/// A resolved help page supplied to a group that has no selected child.
abstract interface class GroupHelp {
  /// Renders the resolved group help page.
  String format();
}

/// A command owning children, optional propagated inputs, and a default path.
///
/// Without a selected child or default, [run] returns this group's help. Through
/// an executor, defaults are resolved before parsing and run the selected
/// child's full lifecycle. Help describes the explicitly selected group rather
/// than its default child.
abstract base class GroupCommand extends Command {
  /// The child path selected when no child is explicitly named at this group.
  ///
  /// The path excludes this group's name and the application name. Paths may
  /// use aliases and nested defaults, but must resolve to an executable command.
  final List<String>? defaultSubCommandPath;

  /// Propagated flags available to this group and all descendants.
  final List<Flag<Object?>>? inheritedFlags;

  /// Propagated options available to this group and all descendants.
  final List<Option<Object?>>? inheritedOptions;

  /// The retained list of immediate child commands.
  final List<Command> commands;

  /// The help machinery the executor assigns before it runs this group.
  ///
  /// Only a group needs it: a command that owns children is asked which child
  /// was meant, and rendering its own registry is how it answers. An ordinary
  /// command has inputs to run and never looks here. It is null when a group is
  /// invoked directly instead of through an executor, which is what lets [run]
  /// answer with no output rather than reaching for a registry it was never
  /// given.
  GroupHelp? help;
  new(
    this.commands, {
    List<String>? defaultSubCommandPath,
    super.aliases,
    List<Flag<Object?>>? propagatedFlags,
    List<Option<Object?>>? propagatedOptions,
    super.longDescription,
    super.mandatoryPositionals,
    super.discretionaryPositionals,
    super.variadic,
    super.flags,
    super.options,
    super.pairedOptions,
    super.selectedOptions,
    super.accessors,
    super.seeAlso,
    super.additionalSections,
    super.files,
    super.environmentVariables,
    super.examples,
    super.exitStatuses,
    super.conflicts,
  }) : inheritedFlags = propagatedFlags,
       inheritedOptions = propagatedOptions,
       defaultSubCommandPath = _validatePath(defaultSubCommandPath);
  static List<String>? _validatePath(List<String>? path) {
    if (path == null) return null;
    if (path.isEmpty || path.any((part) => part.isEmpty)) {
      throw MambaRegistryError(
        'defaultSubCommandPath must contain command names',
      );
    }
    return path;
  }

  /// Calls a descendant's [Command.run] directly using the supplied reader.
  ///
  /// [path] is relative to this group and may contain aliases. This low-level
  /// method does not parse inputs or invoke child hooks; use an executor for a
  /// complete invocation. Throws [MambaException] for an empty path or
  /// [MambaCommandNotFoundException] for a missing child.
  FutureOr<String?> callChildRun(
    List<String> path,
    ValueOf valueOf,
    List<String> args,
  ) async {
    if (path.isEmpty) {
      throw MambaException('A default path under $name must name a command.');
    }
    Command? current;
    List<Command>? children = commands;
    for (final part in path) {
      current = children
          ?.where(
            (candidate) =>
                candidate.name == part ||
                candidate.aliases?.any((alias) => alias.name == part) == true,
          )
          .firstOrNull;
      if (current == null) {
        // A [MambaCommandNotFoundException] rather than a bare
        // [MambaException]: it is the only rejection in the framework that has
        // to say which commands were on offer, and the executor reports the
        // same failure with the same type.
        throw MambaCommandNotFoundException(part, [
          name,
          ...path.take(path.indexOf(part)),
        ], children?.map((candidate) => candidate.name).toList() ?? const []);
      }
      children = current is GroupCommand ? current.commands : null;
    }
    return current!.run(valueOf, args);
  }

  /// Returns assigned group help or directly calls the configured default child.
  ///
  /// Calling this method yourself does not parse inputs or run child hooks.
  /// Without a default it returns `null` if no help has been assigned.
  @override
  FutureOr<String?> run(ValueOf valueOf, List<String> args) {
    final path = defaultSubCommandPath;
    if (path != null) return callChildRun(path, valueOf, args);

    // Nothing was selected below this group, so the invocation is a question
    // about the children it owns. Rendering the resolved registry is the
    // answer, and it is the group's own rather than the executor's.
    return help?.format();
  }
}

/// Setup and success-only post-processing around a selected command's [run].
///
/// The executor runs [preRun], then [run], then [postRun]. A failure skips later
/// phases, including persistent post-hooks. These hooks are not `finally`-style
/// cleanup: mandatory cleanup belongs in application-owned `try`/`finally`.
base mixin HookRunner on Command {
  /// Runs after persistent setup and before this command's [run].
  ///
  /// [context] is read-only. [input] contains piped stdin, or `null` when absent;
  /// fake execution supplies it explicitly. Help/version requests run no hooks.
  FutureOr<void> preRun(
    ValueOf valueOf,
    MambaReadContext context,
    ProcessedStandardInput? input,
  );

  /// Runs only after this command's setup and [run] succeed.
  ///
  /// [context] is read-only. A failure preserves any returned command output
  /// but skips persistent post-hooks. The default implementation does nothing.
  FutureOr<void> postRun(ValueOf valueOf, MambaReadContext context) {}
}

/// Group hooks participating in the selected group's or descendant's lifecycle.
///
/// Persistent pre-hooks run sequentially, outermost first. Post-hooks run
/// concurrently only after all setup, the selected command, and its ordinary
/// post-hook succeed. Any earlier failure skips the entire post-hook batch.
/// Post-hooks are not guaranteed cleanup and must not depend on sibling order.
base mixin PersistentHookRunner on GroupCommand {
  /// Establishes shared mutable scalar state before selected-command setup.
  ///
  /// [context] is retained across executions of the configured executor.
  /// Failures skip remaining setup, the command, and every post-hook.
  FutureOr<void> prePersistentRun(ValueOf valueOf, MambaContext context);

  /// Runs concurrently with other participating persistent post-hooks.
  ///
  /// [context] is read-only. Success waits for all hooks. The first observed
  /// exception returns a failure immediately; a first observed Dart [Error]
  /// escapes instead. Siblings are not cancelled and may continue producing
  /// effects after execution returns. Later failures do not replace the result.
  /// The default implementation does nothing.
  FutureOr<void> postPersistentRun(ValueOf valueOf, MambaReadContext context) {}
}
