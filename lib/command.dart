import 'dart:async';

import 'package:mamba/context.dart';
import 'package:mamba/errors.dart';
import 'package:mamba/processed_standard_input.dart';
import 'package:mamba/registry.dart' show MambaCommandNotFoundException;

export 'completion_command.dart'
    show CompletionCommand, CompletionFileWriter, ShellCompletion;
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
  /// The nonempty, immutable offered choices with unique CLI spellings.
  List<T> get choices;
}

/// Internal metadata for inclusive numeric bounds.
mixin NumericRangeValidated<T extends num> {
  /// The inclusive lower bound, or `null` for no lower bound.
  T? get min;

  /// The inclusive upper bound, or `null` for no upper bound.
  T? get max;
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

List<T>? _copyList<T>(List<T>? items) =>
    items == null ? null : List.unmodifiable(items);

Map<String, List<String>>? _copyStringLists(
  Map<String, List<String>>? entries,
) => entries == null
    ? null
    : Map<String, List<String>>.unmodifiable({
        for (final entry in entries.entries)
          entry.key: List<String>.unmodifiable(entry.value),
      });

void _validateRepeatedTimes(int times) {
  if (times <= 0) {
    throw MambaRegistryError.value(times, 'times', 'must be positive');
  }
}

/// A value assigned by its position before the first `--` delimiter.
///
/// Positionals are allocated in declaration order, not by validator matching.
/// A supplied regex must match the entire assigned token. The default accepts
/// empty and whitespace-containing strings; shell tokenization is already done.
sealed class Positional<T> extends Input<T> with RegExpValidated {
  new(this.name, {this.description, RegExp? regex})
    : _regex = regex ?? RegExpValidated.anyToken;
  @override
  final String name;
  @override
  final String? description;
  final RegExp _regex;
  @override
  RegExp get regex => _regex;
}

/// A positional that must receive at least one token.
sealed class MandatoryPositional<T> extends Positional<T>
    implements RequiredInput<T> {
  new(super.name, {super.description, super.regex});
}

/// A positional that may be omitted, returning null or a declared default.
sealed class DiscretionaryPositional<T> extends Positional<T> {
  new(super.name, {super.description, super.regex});
}

/// A positional whose omitted value is `null`.
sealed class OptionalPositional<T> extends DiscretionaryPositional<T?>
    implements OptionalInput<T> {
  new(super.name, {super.description, super.regex});
}

/// A positional whose omitted value is its declared default.
sealed class DefaultedPositional<T> extends DiscretionaryPositional<T>
    implements DefaultedInput<T> {
  new(super.name, {super.description, super.regex});
}

/// A required string positional validated against an optional whole-token regex.
///
/// Use [optional] when omission should read as `null` instead of failing.
final class NormalPositional extends MandatoryPositional<String> {
  new(super.name, {super.description, super.regex});

  /// Declares a string positional that reads as `null` when omitted.
  static OptionalPositional<String> optional(
    String name, {
    String? description,
    RegExp? regex,
  }) => _OptionalNormalPositional(name, description: description, regex: regex);
}

final class _OptionalNormalPositional extends OptionalPositional<String> {
  new(super.name, {super.description, super.regex});
}

/// A required positional that resolves an exact spelling to an enum member.
///
/// Offered choices must be nonempty and have unique spellings. Ordinary enums
/// use their member names; [MambaEnumValue] enums use their declared values.
/// Choices are copied into an immutable list.
final class ChoicePositional<T extends Enum> extends MandatoryPositional<T>
    with ChoiceValidated<T> {
  new(super.name, {super.description, required List<T> choices})
    : choices = List.unmodifiable(choices);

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
  new(super.name, {super.description, required List<T> choices})
    : choices = List.unmodifiable(choices);

  @override
  final List<T> choices;
}

final class _DefaultedChoicePositional<T extends Enum>
    extends DefaultedPositional<T>
    with ChoiceValidated<T>
    implements DefaultValue<T> {
  new(
    super.name, {
    super.description,
    required List<T> choices,
    required this.defaultValue,
  }) : choices = List.unmodifiable(choices);

  @override
  final List<T> choices;
  @override
  final T defaultValue;
}

/// Internal cardinality and immutable-storage metadata for repeated positionals.
abstract interface class RepeatedPositionalDefinition
    implements InputDefinition {
  int get times;
  Object freezeValues(List<Object> values);
}

/// A required positional collecting one to [times] values into an immutable list.
///
/// [times] is a positive finite maximum, not an exact count. Allocation reserves
/// one token for each following required positional before assigning this list.
/// A validator rejects assigned values; it never discovers a boundary.
sealed class RepeatedPositional<T> extends MandatoryPositional<List<T>>
    implements RepeatedPositionalDefinition {
  new(super.name, {super.description, super.regex, this.times = 1}) {
    _validateRepeatedTimes(times);
  }
  @override
  final int times;
  @override
  List<T> freezeValues(List<Object> values) =>
      List.unmodifiable(values.cast<T>());
}

/// A required, finite list of string positionals.
///
/// Each assigned token must match the supplied whole-token regex. See
/// [RepeatedPositional] for allocation and maximum-cardinality rules.
final class RepeatedStringPositional extends RepeatedPositional<String> {
  new(super.name, {super.description, super.regex, super.times = 1});

  /// Declares a finite string list that reads as `null` when omitted.
  ///
  /// [times] must be positive; supplied lists are immutable.
  static OptionalPositional<List<String>> optional(
    String name, {
    String? description,
    RegExp? regex,
    int times = 1,
  }) => _OptionalRepeatedStringPositional(
    name,
    description: description,
    regex: regex,
    times: times,
  );
}

final class _OptionalRepeatedStringPositional
    extends OptionalPositional<List<String>>
    implements RepeatedPositionalDefinition {
  new(super.name, {super.description, super.regex, this.times = 1}) {
    _validateRepeatedTimes(times);
  }

  @override
  final int times;
  @override
  List<String> freezeValues(List<Object> values) =>
      List.unmodifiable(values.cast<String>());
}

/// A required, finite list of enum positionals using exact choice spellings.
///
/// Supplied lists and retained choices are immutable. See [ChoicePositional]
/// for spelling rules and [RepeatedPositional] for token allocation.
final class RepeatedChoicePositional<T extends Enum>
    extends RepeatedPositional<T>
    with ChoiceValidated<T> {
  new(
    super.name, {
    super.description,
    required List<T> choices,
    super.times = 1,
  }) : choices = List.unmodifiable(choices);

  /// Declares a finite enum list that reads as `null` when omitted.
  static OptionalPositional<List<T>> optional<T extends Enum>(
    String name, {
    String? description,
    required List<T> choices,
    int times = 1,
  }) => _OptionalRepeatedChoicePositional(
    name,
    description: description,
    choices: choices,
    times: times,
  );

  /// Declares a finite enum list with an immutable fallback for omission.
  ///
  /// Every [defaultValue] member must be in [choices], and the default list
  /// must fit within [times]. Explicit values replace the default list.
  static DefaultedPositional<List<T>> withDefault<T extends Enum>(
    String name, {
    String? description,
    required List<T> choices,
    required List<T> defaultValue,
    int times = 1,
  }) => _DefaultedRepeatedChoicePositional(
    name,
    description: description,
    choices: choices,
    defaultValue: defaultValue,
    times: times,
  );

  @override
  final List<T> choices;
}

final class _OptionalRepeatedChoicePositional<T extends Enum>
    extends OptionalPositional<List<T>>
    with ChoiceValidated<T>
    implements RepeatedPositionalDefinition {
  new(super.name, {super.description, required List<T> choices, this.times = 1})
    : choices = List.unmodifiable(choices) {
    _validateRepeatedTimes(times);
  }

  @override
  final List<T> choices;
  @override
  final int times;
  @override
  List<T> freezeValues(List<Object> values) =>
      List.unmodifiable(values.cast<T>());
}

final class _DefaultedRepeatedChoicePositional<T extends Enum>
    extends DefaultedPositional<List<T>>
    with ChoiceValidated<T>
    implements DefaultValue<List<T>>, RepeatedPositionalDefinition {
  new(
    super.name, {
    super.description,
    required List<T> choices,
    required List<T> defaultValue,
    this.times = 1,
  }) : choices = List.unmodifiable(choices),
       defaultValue = List.unmodifiable(defaultValue) {
    _validateRepeatedTimes(times);
  }

  @override
  final List<T> choices;
  @override
  final List<T> defaultValue;
  @override
  final int times;
  @override
  List<T> freezeValues(List<Object> values) =>
      List.unmodifiable(values.cast<T>());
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
class ChoiceVariadic<T extends Enum> extends Variadic with ChoiceValidated<T> {
  new({super.description, required List<T> choices})
    : choices = List.unmodifiable(choices);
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
/// must not collide with another declaration. When repeated, the last explicit
/// occurrence wins.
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

/// An optional string option that reads as `null` when omitted.
///
/// A regex must match the entire string, not just a substring. Without a regex,
/// empty, whitespace-containing, and multiline strings are accepted.
///
/// ```dart
/// final label = StringOption.withDefault('label', defaultValue: 'untitled');
/// final token = StringOption.required('token', regex: RegExp(r'.+'));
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
final class IntOption extends SingleOption<int?>
    with NumericRangeValidated<int>
    implements OptionalInput<int> {
  const new(
    super.name, {
    this.min,
    this.max,
    super.short,
    super.description,
    super.hidden,
  });

  /// Declares an integer option that must be supplied within inclusive bounds.
  static RequiredOption<int> required(
    String name, {
    int? min,
    int? max,
    String? short,
    String? description,
    bool hidden = false,
  }) => _RequiredIntOption(
    name,
    min: min,
    max: max,
    short: short,
    description: description,
    hidden: hidden,
  );

  @override
  final int? min;

  /// Declares an integer option whose omitted value is [defaultValue].
  ///
  /// Registry creation rejects a default outside the inclusive bounds.
  static DefaultedOption<int> withDefault(
    String name, {
    required int defaultValue,
    int? min,
    int? max,
    String? short,
    String? description,
    bool hidden = false,
  }) => _DefaultedIntOption(
    name,
    defaultValue: defaultValue,
    min: min,
    max: max,
    short: short,
    description: description,
    hidden: hidden,
  );

  @override
  final int? max;
}

final class _DefaultedIntOption extends DefaultedOption<int>
    with NumericRangeValidated<int>
    implements DefaultValue<int> {
  const new(
    super.name, {
    required this.defaultValue,
    this.min,
    this.max,
    super.short,
    super.description,
    super.hidden,
  });
  @override
  final int defaultValue;
  @override
  final int? min;
  @override
  final int? max;
}

final class _RequiredIntOption extends RequiredOption<int>
    with NumericRangeValidated<int> {
  const new(
    super.name, {
    this.min,
    this.max,
    super.short,
    super.description,
    super.hidden,
  });

  @override
  final int? min;
  @override
  final int? max;
}

/// An optional finite decimal with inclusive bounds and an optional step.
///
/// Omission reads as `null`. Signed integer or decimal syntax is accepted;
/// exponent notation, NaN, and infinity are not. Bounds must be finite and
/// ordered. A [step] must be finite and positive and requires both [min] and
/// [max]; accepted increments start at [min], not zero.
final class DoubleOption extends SingleOption<double?>
    with NumericRangeValidated<double>, NumericStepValidated
    implements OptionalInput<double> {
  const new(
    super.name, {
    this.min,
    this.max,
    this.step,
    super.short,
    super.description,
    super.hidden,
  });

  /// Declares a required decimal using finite inclusive bounds and step rules.
  static RequiredOption<double> required(
    String name, {
    double? min,
    double? max,
    double? step,
    String? short,
    String? description,
    bool hidden = false,
  }) => _RequiredDoubleOption(
    name,
    min: min,
    max: max,
    step: step,
    short: short,
    description: description,
    hidden: hidden,
  );

  @override
  final double? min;
  @override
  final double? max;

  /// Declares a decimal whose omitted value is [defaultValue].
  ///
  /// The default must be finite and satisfy the inclusive bounds and step.
  static DefaultedOption<double> withDefault(
    String name, {
    required double defaultValue,
    double? min,
    double? max,
    double? step,
    String? short,
    String? description,
    bool hidden = false,
  }) => _DefaultedDoubleOption(
    name,
    defaultValue: defaultValue,
    min: min,
    max: max,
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
    this.min,
    this.max,
    this.step,
    super.short,
    super.description,
    super.hidden,
  });
  @override
  final double defaultValue;
  @override
  final double? min;
  @override
  final double? max;
  @override
  final double? step;
}

final class _RequiredDoubleOption extends RequiredOption<double>
    with NumericRangeValidated<double>, NumericStepValidated {
  const new(
    super.name, {
    this.min,
    this.max,
    this.step,
    super.short,
    super.description,
    super.hidden,
  });

  @override
  final double? min;
  @override
  final double? max;
  @override
  final double? step;
}

/// An optional named enum value that reads as `null` when omitted.
///
/// Choices are copied into an immutable, nonempty list with unique spellings.
/// Matching is exact and case-sensitive; see [MambaEnumValue] for custom text.
final class ChoiceOption<T extends Enum> extends SingleOption<T?>
    with ChoiceValidated<T>
    implements OptionalInput<T> {
  new(
    super.name, {
    required List<T> choices,
    super.short,
    super.description,
    super.hidden,
  }) : choices = List.unmodifiable(choices);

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
  new(
    super.name, {
    required List<T> choices,
    super.short,
    super.description,
    super.hidden,
  }) : choices = List.unmodifiable(choices);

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
  new(
    super.name, {
    required List<T> choices,
    required this.defaultValue,
    super.short,
    super.description,
    super.hidden,
  }) : choices = List.unmodifiable(choices);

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

/// A named list with an immutable default used only when omitted.
///
/// Explicit occurrences replace, rather than extend, the default list. An empty
/// default is allowed and remains a readable, non-null immutable list.
sealed class DefaultedRepeatableOption<T> extends Option<List<T>>
    implements
        DefaultedInput<List<T>>,
        RepeatableOptionDefinition,
        DefaultValue<List<T>> {
  new(
    super.name, {
    required List<T> defaultValue,
    super.short,
    super.description,
    super.hidden,
  }) : defaultValue = List.unmodifiable(defaultValue);

  @override
  final List<T> defaultValue;
  @override
  bool get unique => false;
  @override
  List<T> appendValue(Object value, Object? existing) =>
      List.unmodifiable([...?existing as List<T>?, value as T]);
}

/// An optional list of strings, each checked against a whole-content regex.
///
/// See [RepeatableOption] for omission and ordering rules.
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
final class RepeatableIntOption extends RepeatableOption<int>
    with NumericRangeValidated<int> {
  const new(
    super.name, {
    this.min,
    this.max,
    super.short,
    super.description,
    super.hidden,
  });

  /// Declares an integer list requiring at least one in-range occurrence.
  static RequiredRepeatableOption<int> required(
    String name, {
    int? min,
    int? max,
    String? short,
    String? description,
    bool hidden = false,
  }) => _RequiredRepeatableIntOption(
    name,
    min: min,
    max: max,
    short: short,
    description: description,
    hidden: hidden,
  );

  @override
  final int? min;

  /// Declares an integer list with an immutable, in-range default for omission.
  ///
  /// Explicit occurrences replace [defaultValue], rather than extend it.
  static DefaultedRepeatableOption<int> withDefault(
    String name, {
    required List<int> defaultValue,
    int? min,
    int? max,
    String? short,
    String? description,
    bool hidden = false,
  }) => _DefaultedRepeatableIntOption(
    name,
    defaultValue: defaultValue,
    min: min,
    max: max,
    short: short,
    description: description,
    hidden: hidden,
  );

  @override
  final int? max;
}

final class _DefaultedRepeatableIntOption extends DefaultedRepeatableOption<int>
    with NumericRangeValidated<int> {
  new(
    super.name, {
    required super.defaultValue,
    this.min,
    this.max,
    super.short,
    super.description,
    super.hidden,
  });
  @override
  final int? min;
  @override
  final int? max;
}

final class _RequiredRepeatableIntOption extends RequiredRepeatableOption<int>
    with NumericRangeValidated<int> {
  const new(
    super.name, {
    this.min,
    this.max,
    super.short,
    super.description,
    super.hidden,
  });
  @override
  final int? min;
  @override
  final int? max;
}

/// An optional immutable list of finite decimals with inclusive bounds and steps.
///
/// Each occurrence follows [DoubleOption]'s numeric syntax and validation rules.
final class RepeatableDoubleOption extends RepeatableOption<double>
    with NumericRangeValidated<double>, NumericStepValidated {
  const new(
    super.name, {
    this.min,
    this.max,
    this.step,
    super.short,
    super.description,
    super.hidden,
  });

  /// Declares a decimal list requiring at least one valid occurrence.
  static RequiredRepeatableOption<double> required(
    String name, {
    double? min,
    double? max,
    double? step,
    String? short,
    String? description,
    bool hidden = false,
  }) => _RequiredRepeatableDoubleOption(
    name,
    min: min,
    max: max,
    step: step,
    short: short,
    description: description,
    hidden: hidden,
  );

  @override
  final double? min;
  @override
  final double? max;

  /// Declares a decimal list with an immutable, validated fallback for omission.
  ///
  /// All defaults must satisfy the finite bounds and step. Explicit occurrences
  /// replace [defaultValue], rather than extend it.
  static DefaultedRepeatableOption<double> withDefault(
    String name, {
    required List<double> defaultValue,
    double? min,
    double? max,
    double? step,
    String? short,
    String? description,
    bool hidden = false,
  }) => _DefaultedRepeatableDoubleOption(
    name,
    defaultValue: defaultValue,
    min: min,
    max: max,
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
    this.min,
    this.max,
    this.step,
    super.short,
    super.description,
    super.hidden,
  });
  @override
  final double? min;
  @override
  final double? max;
  @override
  final double? step;
}

final class _RequiredRepeatableDoubleOption
    extends RequiredRepeatableOption<double>
    with NumericRangeValidated<double>, NumericStepValidated {
  const new(
    super.name, {
    this.min,
    this.max,
    this.step,
    super.short,
    super.description,
    super.hidden,
  });
  @override
  final double? min;
  @override
  final double? max;
  @override
  final double? step;
}

/// An optional immutable list of enum values using exact offered spellings.
///
/// [unique] rejects duplicate explicitly supplied choices instead of silently
/// deduplicating them. It also requires defaults without duplicates.
final class RepeatableChoiceOption<T extends Enum> extends RepeatableOption<T>
    with ChoiceValidated<T> {
  new(
    super.name,
    List<T> choices, {
    super.short,
    super.description,
    super.hidden,
    this.unique = false,
  }) : choices = List.unmodifiable(choices);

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
  new(
    super.name,
    List<T> choices, {
    required super.defaultValue,
    super.short,
    super.description,
    super.hidden,
    this.unique = false,
  }) : choices = List.unmodifiable(choices);
  @override
  final List<T> choices;
  @override
  final bool unique;
}

final class _RequiredRepeatableChoiceOption<T extends Enum>
    extends RequiredRepeatableOption<T>
    with ChoiceValidated<T> {
  new(
    super.name,
    List<T> choices, {
    super.short,
    super.description,
    super.hidden,
    this.unique = false,
  }) : choices = List.unmodifiable(choices);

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
  new(List<PairOption<T>> options, {this.description})
    : options = List.unmodifiable(options),
      required = false;

  /// Declares a group whose every member must be supplied.
  new required(List<PairOption<T>> options, {this.description})
    : options = List.unmodifiable(options),
      required = true;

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
final class PairStringOption extends PairOption<String> with RegExpValidated {
  new(super.name, {RegExp? regex, super.short, super.description})
    : regex = regex ?? RegExpValidated.anyToken;
  @override
  final RegExp regex;
}

/// A grouped signed-decimal integer with inclusive optional bounds.
final class PairIntOption extends PairOption<int>
    with NumericRangeValidated<int> {
  const new(super.name, {this.min, this.max, super.short, super.description});
  @override
  final int? min;
  @override
  final int? max;
}

/// A grouped finite decimal using [DoubleOption]'s bounds and step rules.
final class PairDoubleOption extends PairOption<double>
    with NumericRangeValidated<double>, NumericStepValidated {
  const new(
    super.name, {
    this.min,
    this.max,
    this.step,
    super.short,
    super.description,
  });
  @override
  final double? min;
  @override
  final double? max;
  @override
  final double? step;
}

/// A grouped enum option using exact, case-sensitive offered spellings.
final class PairChoiceOption<T extends Enum> extends PairOption<T>
    with ChoiceValidated<T> {
  new(super.name, {required List<T> choices, super.short, super.description})
    : choices = List.unmodifiable(choices);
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
final class RepeatablePairStringOption extends RepeatablePairOption<String>
    with RegExpValidated {
  new(super.name, {RegExp? regex, super.short, super.description})
    : regex = regex ?? RegExpValidated.anyToken;
  @override
  final RegExp regex;
}

/// A grouped list of signed-decimal integers within inclusive optional bounds.
final class RepeatablePairIntOption extends RepeatablePairOption<int>
    with NumericRangeValidated<int> {
  const new(super.name, {this.min, this.max, super.short, super.description});
  @override
  final int? min;
  @override
  final int? max;
}

/// A grouped decimal list using [DoubleOption]'s bounds and step rules.
final class RepeatablePairDoubleOption extends RepeatablePairOption<double>
    with NumericRangeValidated<double>, NumericStepValidated {
  const new(
    super.name, {
    this.min,
    this.max,
    this.step,
    super.short,
    super.description,
  });
  @override
  final double? min;
  @override
  final double? max;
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
  new(List<PairOption<T>> options, {this.description, this.single = false})
    : options = List.unmodifiable(options),
      required = false;

  /// Declares a selection requiring at least one member, or exactly one if single.
  new required(
    List<PairOption<T>> options, {
    this.description,
    this.single = false,
  }) : options = List.unmodifiable(options),
       required = true;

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
  new(
    this.name,
    List<AccessorOption> options, {
    this.description,
    this.hidden = false,
  }) : options = List.unmodifiable(options);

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

/// An optional signed-decimal integer leaf without range constraints.
///
/// Omission reads as `null`. Hexadecimal and exponent syntax are not accepted.
final class AccessorIntOption extends AccessorPrimitiveOption<int?>
    implements OptionalInput<int> {
  const new(super.name, {super.description});

  /// The whole-token signed-decimal syntax accepted for integer leaves.
  static final RegExp syntax = RegExp(r'[+-]?\d+');

  /// Declares an integer leaf that must be supplied through its dotted path.
  static RequiredAccessorOption<int> required(
    String name, {
    String? description,
  }) => _RequiredAccessorIntOption(name, description: description);

  /// Declares an integer leaf whose omission reads as [defaultValue].
  static DefaultedAccessorOption<int> withDefault(
    String name, {
    required int defaultValue,
    String? description,
  }) => _DefaultedAccessorIntOption(
    name,
    defaultValue: defaultValue,
    description: description,
  );
  RegExp get regex => AccessorIntOption.syntax;
}

final class _RequiredAccessorIntOption extends RequiredAccessorOption<int>
    with NumericRangeValidated<int> {
  const new(super.name, {super.description});
  @override
  int? get min => null;
  @override
  int? get max => null;
}

final class _DefaultedAccessorIntOption extends DefaultedAccessorOption<int>
    with NumericRangeValidated<int>
    implements DefaultValue<int> {
  const new(super.name, {required this.defaultValue, super.description});
  @override
  final int defaultValue;
  @override
  int? get min => null;
  @override
  int? get max => null;
}

/// An optional finite-decimal leaf without range or step constraints.
///
/// Omission reads as `null`. Signed integer or decimal syntax is accepted;
/// exponent notation, NaN, and infinity are not.
final class AccessorDoubleOption extends AccessorPrimitiveOption<double?>
    implements OptionalInput<double> {
  const new(super.name, {super.description});

  /// The whole-token signed-decimal syntax accepted for decimal leaves.
  static final RegExp syntax = RegExp(r'[+-]?(?:\d+\.\d+|\d+)');

  /// Declares a finite-decimal leaf that must be supplied through its dotted path.
  static RequiredAccessorOption<double> required(
    String name, {
    String? description,
  }) => _RequiredAccessorDoubleOption(name, description: description);

  /// Declares a decimal leaf with a finite [defaultValue] for omission.
  static DefaultedAccessorOption<double> withDefault(
    String name, {
    required double defaultValue,
    String? description,
  }) => _DefaultedAccessorDoubleOption(
    name,
    defaultValue: defaultValue,
    description: description,
  );
  RegExp get regex => AccessorDoubleOption.syntax;
}

final class _RequiredAccessorDoubleOption extends RequiredAccessorOption<double>
    with NumericRangeValidated<double>, NumericStepValidated {
  const new(super.name, {super.description});
  @override
  double? get min => null;
  @override
  double? get max => null;
  @override
  double? get step => null;
}

final class _DefaultedAccessorDoubleOption
    extends DefaultedAccessorOption<double>
    with NumericRangeValidated<double>, NumericStepValidated
    implements DefaultValue<double> {
  const new(super.name, {required this.defaultValue, super.description});
  @override
  final double defaultValue;
  @override
  double? get min => null;
  @override
  double? get max => null;
  @override
  double? get step => null;
}

/// An accessor leaf that reads as its non-null fallback when omitted.
sealed class DefaultedAccessorOption<T> extends AccessorPrimitiveOption<T>
    implements DefaultedInput<T> {
  const new(super.name, {super.description});
}

/// An optional enum leaf using exact, case-sensitive offered spellings.
///
/// Omission reads as `null`. See [MambaEnumValue] for custom spelling rules.
final class AccessorChoiceOption<T extends Enum>
    extends AccessorPrimitiveOption<T?>
    with ChoiceValidated<T>
    implements OptionalInput<T> {
  new(super.name, {required List<T> choices, super.description})
    : choices = List.unmodifiable(choices);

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
  new(super.name, {required List<T> choices, super.description})
    : choices = List.unmodifiable(choices);
  @override
  final List<T> choices;
}

final class _DefaultedAccessorChoiceOption<T extends Enum>
    extends DefaultedAccessorOption<T>
    with ChoiceValidated<T>
    implements DefaultValue<T> {
  new(
    super.name, {
    required List<T> choices,
    required this.defaultValue,
    super.description,
  }) : choices = List.unmodifiable(choices);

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

/// A command's local syntax, help metadata, and application-owned behavior.
///
/// Subclass this type and implement [name], [shortDescription], and [run]. Retain
/// input declarations, register them in the constructor, and read those same
/// handles through [ValueOf]. Input lists are copied into immutable collections.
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
abstract class Command {
  /// Detailed help text, or `null` for no extended description.
  final String? longDescription;

  /// Additional command spellings, copied into an immutable list.
  ///
  /// Set `aliases: ['r']` in the constructor to accept `r` as well as [name].
  /// The [conflicts] example combines an alias with help and validation settings.
  final List<String>? aliases;

  /// Required positionals assigned before discretionary positionals.
  ///
  /// Register handles in CLI order; both tokens are required in this example.
  /// Read them through [ValueOf], not through [run]'s trailing `args` channel.
  ///
  /// ```dart
  /// import 'package:mamba/mamba.dart';
  ///
  /// final class CopyCommand() extends Command {
  ///   static final source = NormalPositional('source');
  ///   static final destination = NormalPositional('destination');
  ///   this : super(mandatoryPositionals: [source, destination]);
  ///
  ///   @override
  ///   String get name => 'copy';
  ///   @override
  ///   String get shortDescription => 'Display a copy plan.';
  ///   @override
  ///   String run(ValueOf valueOf, List<String> args) =>
  ///       '${valueOf(source)} -> ${valueOf(destination)}\n';
  /// }
  ///
  /// Future<void> main() => Executor('files', 'File tools.', '1.0.0', [
  ///   CopyCommand(),
  /// ]).create().execute(['copy', 'input.txt', 'output.txt']);
  /// // input.txt -> output.txt
  /// ```
  final List<MandatoryPositional<Object?>>? mandatoryPositionals;

  /// Optional or defaulted positionals assigned after mandatory positionals.
  ///
  /// Register an optional handle here when the token may be omitted. Its read
  /// is nullable; choose an application fallback or use a defaulted declaration.
  ///
  /// ```dart
  /// import 'package:mamba/mamba.dart';
  ///
  /// final class OptionalGreetingCommand() extends Command {
  ///   static final recipient = NormalPositional.optional('recipient');
  ///   this : super(discretionaryPositionals: [recipient]);
  ///
  ///   @override
  ///   String get name => 'greet';
  ///   @override
  ///   String get shortDescription => 'Greet an optional recipient.';
  ///   @override
  ///   String run(ValueOf valueOf, List<String> args) =>
  ///       'Hello, ${valueOf(recipient) ?? 'world'}!\n';
  /// }
  ///
  /// Future<void> main() async {
  ///   final cli = Executor('hello', 'Greeting tools.', '1.0.0', [
  ///     OptionalGreetingCommand(),
  ///   ]).create();
  ///   await cli.execute(['greet']); // Hello, world!
  ///   await cli.execute(['greet', 'Dart']); // Hello, Dart!
  /// }
  /// ```
  final List<DiscretionaryPositional<Object?>>? discretionaryPositionals;

  /// Validation for the separate raw trailing-argument channel after `--`.
  final Variadic? variadic;

  /// Valueless switches available only when this command is selected.
  ///
  /// Register a switch in `super(flags: [...])` and retain its handle for reads.
  /// This flag belongs to `diagnose`, not sibling commands or group descendants.
  ///
  /// ```dart
  /// import 'package:mamba/mamba.dart';
  ///
  /// final class DiagnosticsCommand() extends Command {
  ///   static const verbose = BooleanFlag('verbose', short: 'V');
  ///   this : super(flags: [verbose]);
  ///
  ///   @override
  ///   String get name => 'diagnose';
  ///   @override
  ///   String get shortDescription => 'Display diagnostics.';
  ///   @override
  ///   String run(ValueOf valueOf, List<String> args) =>
  ///       valueOf(verbose) ? 'Verbose diagnostics.\n' : 'Diagnostics.\n';
  /// }
  ///
  /// Future<void> main() => Executor('system', 'System tools.', '1.0.0', [
  ///   DiagnosticsCommand(),
  /// ]).create().execute(['diagnose', '-V']); // Verbose diagnostics.
  /// ```
  final List<Flag<Object?>>? flags;

  /// Named value options available only when this command is selected.
  ///
  /// Register a value-taking option in `super(options: [...])`. The required
  /// declaration below rejects omission before [run]; its read is a `String`.
  ///
  /// ```dart
  /// import 'package:mamba/mamba.dart';
  ///
  /// final class TargetCommand() extends Command {
  ///   static final target = StringOption.required('target', short: 't');
  ///   this : super(options: [target]);
  ///
  ///   @override
  ///   String get name => 'target';
  ///   @override
  ///   String get shortDescription => 'Display the selected target.';
  ///   @override
  ///   String run(ValueOf valueOf, List<String> args) =>
  ///       'Target: ${valueOf(target)}\n';
  /// }
  ///
  /// Future<void> main() => Executor('deploy', 'Deployment tools.', '1.0.0', [
  ///   TargetCommand(),
  /// ]).create().execute(['target', '--target', 'staging']); // Target: staging
  /// ```
  final List<Option<Object?>>? options;

  /// All-or-none groups read through their retained [PairedOptions] handles.
  final List<PairedOptionsDefinition>? pairedOptions;

  /// Selection groups read through their retained [SelectedOptions] handles.
  final List<SelectedOptions>? selectedOptions;

  /// Dotted input trees available only when this command is selected.
  final List<AccessorListOption>? accessors;

  /// Inputs that cannot be explicitly supplied together, keyed by input name.
  ///
  /// Names refer to applicable flags, options, group members, or dotted accessor
  /// leaves, never positionals or accessor containers. Defaults do not activate
  /// conflicts; explicit negations do. Registry construction rejects unknown
  /// endpoints and conflicts with required inputs. Edges inherit through
  /// compatible overrides by declaration identity, not just matching names.
  ///
  /// This less common configuration rejects incompatible output switches. The
  /// constructor also sets an alias and extended help without changing [run].
  /// `reports r --json` selects this command; adding `--text` fails validation.
  /// One edge is sufficient to reject both switches together.
  ///
  /// ```dart
  /// import 'package:mamba/mamba.dart';
  ///
  /// final class ReportCommand() extends Command {
  ///   static const json = BooleanFlag('json');
  ///   static const text = BooleanFlag('text');
  ///   this : super(
  ///     aliases: ['r'],
  ///     longDescription: 'Choose --json or --text, but not both.',
  ///     flags: [json, text],
  ///     conflicts: {'json': ['text']},
  ///   );
  ///
  ///   @override
  ///   String get name => 'report';
  ///   @override
  ///   String get shortDescription => 'Choose a report format.';
  ///   @override
  ///   String run(ValueOf valueOf, List<String> args) =>
  ///       '${valueOf(json) ? 'JSON' : 'Text'} report.\n';
  /// }
  ///
  /// Future<void> main() => Executor('reports', 'Report tools.', '1.0.0', [
  ///   ReportCommand(),
  /// ]).create().execute(['r', '--json']); // JSON report.
  /// ```
  final Map<String, List<String>>? conflicts;

  /// Registers immutable copies of this command's input declarations.
  new({
    this.longDescription,
    List<String>? aliases,
    List<MandatoryPositional<Object?>>? mandatoryPositionals,
    List<DiscretionaryPositional<Object?>>? discretionaryPositionals,
    this.variadic,
    List<Flag<Object?>>? flags,
    List<Option<Object?>>? options,
    List<PairedOptionsDefinition>? pairedOptions,
    List<SelectedOptions>? selectedOptions,
    List<AccessorListOption>? accessors,
    Map<String, List<String>>? conflicts,
  }) : aliases = _copyList(aliases),
       mandatoryPositionals = _copyList(mandatoryPositionals),
       discretionaryPositionals = _copyList(discretionaryPositionals),
       flags = _copyList(flags),
       options = _copyList(options),
       pairedOptions = _copyList(pairedOptions),
       selectedOptions = _copyList(selectedOptions),
       accessors = _copyList(accessors),
       conflicts = _copyStringLists(conflicts);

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
abstract class GroupCommand extends Command {
  /// The child path selected when no child is explicitly named at this group.
  ///
  /// The path excludes this group's name and the application name. Paths may
  /// use aliases and nested defaults, but must resolve to an executable command.
  ///
  /// Configure `defaultSubCommandPath` to make `tasks` behave like `tasks list`.
  /// Use `propagatedFlags`, rather than the group's local `flags`, when children
  /// must be able to read a group setting. An explicitly named child overrides
  /// the default; `tasks --help` still describes the group.
  ///
  /// ```dart
  /// import 'package:mamba/mamba.dart';
  ///
  /// final class TasksCommand() extends GroupCommand {
  ///   static const quiet = BooleanFlag('quiet');
  ///   this : super(
  ///     [ListTasksCommand()],
  ///     defaultSubCommandPath: ['list'],
  ///     propagatedFlags: [quiet],
  ///   );
  ///
  ///   @override
  ///   String get name => 'tasks';
  ///   @override
  ///   String get shortDescription => 'Manage tasks.';
  /// }
  ///
  /// final class ListTasksCommand() extends Command {
  ///   @override
  ///   String get name => 'list';
  ///   @override
  ///   String get shortDescription => 'List tasks.';
  ///   @override
  ///   String run(ValueOf valueOf, List<String> args) =>
  ///       valueOf(TasksCommand.quiet) ? 'Quiet listing.\n' : 'Listing tasks.\n';
  /// }
  ///
  /// Future<void> main() => Executor('todo', 'Task tools.', '1.0.0', [
  ///   TasksCommand(),
  /// ]).create().execute(['tasks', '--quiet']); // Quiet listing.
  /// ```
  final List<String>? defaultSubCommandPath;

  /// Propagated flags available to this group and all descendants.
  ///
  /// Register with `propagatedFlags`, not the group's local `flags`, to make a
  /// switch available to children. It does not become application-wide.
  ///
  /// ```dart
  /// import 'package:mamba/mamba.dart';
  ///
  /// final class ServerCommands() extends GroupCommand {
  ///   static const verbose = BooleanFlag('verbose');
  ///   this : super([PingCommand()], propagatedFlags: [verbose]);
  ///   @override
  ///   String get name => 'server';
  ///   @override
  ///   String get shortDescription => 'Server tools.';
  /// }
  ///
  /// final class PingCommand() extends Command {
  ///   @override
  ///   String get name => 'ping';
  ///   @override
  ///   String get shortDescription => 'Display a ping mode.';
  ///   @override
  ///   String run(ValueOf valueOf, List<String> args) =>
  ///       valueOf(ServerCommands.verbose) ? 'Verbose ping.\n' : 'Ping.\n';
  /// }
  ///
  /// Future<void> main() => Executor('network', 'Network tools.', '1.0.0', [
  ///   ServerCommands(),
  /// ]).create().execute(['server', 'ping', '--verbose']); // Verbose ping.
  /// ```
  final List<Flag<Object?>>? inheritedFlags;

  /// Propagated options available to this group and all descendants.
  ///
  /// Register with `propagatedOptions` so a child can read a group setting
  /// through the same handle, without registering another local declaration.
  ///
  /// ```dart
  /// import 'package:mamba/mamba.dart';
  ///
  /// final class ConfigCommands() extends GroupCommand {
  ///   static final profile = StringOption.withDefault(
  ///     'profile', defaultValue: 'development',
  ///   );
  ///   this : super([ShowProfileCommand()], propagatedOptions: [profile]);
  ///   @override
  ///   String get name => 'config';
  ///   @override
  ///   String get shortDescription => 'Configuration tools.';
  /// }
  ///
  /// final class ShowProfileCommand() extends Command {
  ///   @override
  ///   String get name => 'show';
  ///   @override
  ///   String get shortDescription => 'Display the group profile.';
  ///   @override
  ///   String run(ValueOf valueOf, List<String> args) =>
  ///       'Profile: ${valueOf(ConfigCommands.profile)}\n';
  /// }
  ///
  /// Future<void> main() => Executor('service', 'Service tools.', '1.0.0', [
  ///   ConfigCommands(),
  /// ]).create().execute(['config', 'show', '--profile', 'production']);
  /// // Profile: production
  /// ```
  final List<Option<Object?>>? inheritedOptions;

  /// The immutable list of immediate child commands.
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
    List<Command> commands, {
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
    super.conflicts,
  }) : commands = List.unmodifiable(commands),
       inheritedFlags = _copyList(propagatedFlags),
       inheritedOptions = _copyList(propagatedOptions),
       defaultSubCommandPath = _copyPath(defaultSubCommandPath);
  static List<String>? _copyPath(List<String>? path) {
    if (path == null) return null;
    if (path.isEmpty || path.any((part) => part.isEmpty)) {
      throw MambaRegistryError(
        'defaultSubCommandPath must contain command names',
      );
    }
    return List.unmodifiable(path);
  }

  /// Calls a descendant's [Command.run] directly using the supplied reader.
  ///
  /// [path] is relative to this group and may contain aliases. This low-level
  /// method does not parse inputs or invoke child hooks; use an executor for a
  /// complete invocation. Throws [MambaException] for an empty path or
  /// [MambaCommandNotFoundException] for a missing child.
  FutureOr<String?> runChildCommand(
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
                candidate.aliases?.contains(part) == true,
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
    if (path != null) return runChildCommand(path, valueOf, args);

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
mixin HookRunner on Command {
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
mixin PersistentHookRunner on GroupCommand {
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
