part of '../command.dart';

/// Internal metadata identifying a filesystem-path declaration.
mixin PathValidated;

/// Internal metadata identifying a host-bearing URL declaration.
mixin UrlValidated;

/// An optional filesystem path, preserved exactly as received from argv.
///
/// A drive prefix or leading backslash selects Windows; otherwise a leading
/// `/`, `./` or `../` selects POSIX, then any backslash selects Windows, with
/// POSIX as the fallback. This host-independent inference cannot determine
/// every ambiguous filename's intended dialect. Ordinary Windows and extended
/// drive/UNC paths are supported; device namespaces are not.
///
/// No filesystem checks, home/environment expansion, quote stripping or path
/// normalization occur. An output path need not exist. Use [PathOption.required]
/// or [PathOption.withDefault] for a non-null handle.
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
  const new(super.name, {super.short, super.description, super.hidden});

  /// Requires an explicitly supplied, valid hosted URL.
  static RequiredOption<UrlValue> required(
    String name, {
    String? short,
    String? description,
    bool hidden = false,
  }) => _RequiredUrlOption(
    name,
    short: short,
    description: description,
    hidden: hidden,
  );

  /// Uses an already validated fallback constructed by [UrlValue.parse].
  static DefaultedOption<UrlValue> withDefault(
    String name, {
    required UrlValue defaultValue,
    String? short,
    String? description,
    bool hidden = false,
  }) => _DefaultedUrlOption(
    name,
    defaultValue: defaultValue,
    short: short,
    description: description,
    hidden: hidden,
  );
}

final class _RequiredUrlOption extends RequiredOption<UrlValue>
    with UrlValidated {
  const new(super.name, {super.short, super.description, super.hidden});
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
  });
  @override
  final UrlValue defaultValue;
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

  /// Uses a defensively copied fallback, checked by the registry.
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
  });

  /// Rejects exact-text duplicates when true; otherwise preserves them.
  @override
  final bool unique;

  /// Requires at least one explicit URL and returns an immutable list.
  static RequiredRepeatableOption<UrlValue> required(
    String name, {
    bool unique = false,
    String? short,
    String? description,
    bool hidden = false,
  }) => _RequiredRepeatableUrlOption(
    name,
    unique: unique,
    short: short,
    description: description,
    hidden: hidden,
  );

  /// Uses a defensively copied list of already validated URL values.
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
  }) => _DefaultedRepeatableUrlOption(
    name,
    defaultValue: defaultValue,
    unique: unique,
    short: short,
    description: description,
    hidden: hidden,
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
  });
  @override
  final bool unique;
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
  });
  @override
  final bool unique;
}
