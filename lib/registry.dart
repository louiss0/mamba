import 'package:mamba/command.dart';
import 'package:mamba/errors.dart';
import 'package:mamba/src/input_validation.dart' as validation;
import 'package:mamba/src/semantic_version.dart';
import 'package:mamba/src/choice_spelling.dart';
import 'package:mamba/src/invocation_syntax.dart' show InvocationSyntax;

typedef _ConflictEdge = ({
  String sourceName,
  InputDefinition source,
  String targetName,
  InputDefinition target,
});

/// A declaration snapshot for help and completion integrations.
///
/// Obtain records through [CommandRegistry.toRecord] rather than constructing
/// them manually: consumers assume valid spellings, constraints, and paths.
/// Records contain declared inputs, not built-in help/version flag controls;
/// completion converters and the default help renderer add those controls.
///
/// `commands` holds child snapshots. `flags`, `options`, and `accessors` describe
/// applicable inputs at this scope. The nullable `persistentFlags` and
/// `persistentOptions` fields support manually supplied propagated metadata;
/// registry-produced records already resolve propagation and leave them null.
/// `conflicts` names incompatible explicit occurrences, and `defaultCommandPath`
/// is a canonical path relative to this scope. Nullable sections mean no entries.
/// `description` is the legacy combined short and long help text retained for
/// completion consumers, while `shortDescription` and `longDescription` expose
/// those documentation components separately. Documentation metadata such as
/// `exitStatuses`, `examples`, `seeAlso`, and `additionalSections` contains
/// entries declared exactly at this scope; environment-variable and file
/// documentation is likewise snapshot-local even though manual formatters
/// propagate it while traversing descendants. Records are metadata, not handles.
typedef RegistryRecord = ({
  String name,
  String? version,
  String description,
  String shortDescription,
  String? longDescription,
  List<DocumentationExitStatus>? exitStatuses,
  List<DocumentationExample>? examples,
  List<DocumentationEnvironmentVariable>? environmentVariables,
  List<DocumentationFile>? files,
  List<DocumentationReference>? seeAlso,
  List<DocumentationSection>? additionalSections,
  List<AuthoredManualPage>? authoredPages,
  List<RegistryCommand>? commands,
  RegistryVariadic? variadic,
  List<RegistryPositional>? positionals,
  List<RegistryFlag>? flags,
  List<RegistryFlag>? persistentFlags,
  List<RegistryOption>? options,
  List<RegistryOption>? persistentOptions,
  List<RegistryOptionGroup>? optionGroups,
  List<RegistryAccessor>? accessors,
  List<RegistryInputScope>? inputScopes,
  Map<String, List<String>> conflicts,
  List<String>? defaultCommandPath,
});

/// Metadata for a valueless switch, without a readable declaration identity.
///
/// A null `defaultValue` identifies a count flag; otherwise it is the boolean
/// fallback. `negatable` describes generated negative supply. `hidden` affects
/// advertisement, not acceptance; `short` omits its leading dash.
typedef RegistryFlag = ({
  String name,
  String? short,
  bool? defaultValue,
  bool? negatable,
  bool hidden,
  String? description,
});

/// Metadata for a named scalar or repeatable value option.
///
/// `valueType` is `string`, `int`, `double`, `choice`, `file`, `folder`, or `url`.
/// URL defaults are redacted display text, never their original spelling.
/// Nullable constraints
/// are absent when not applicable; numeric bounds are inclusive and `step` is
/// anchored at `min`. `choices` contains exact CLI spellings. `defaultValue`
/// is display text, with lists comma-joined, not a lossless serialized value.
/// `repeatable` and `unique` describe accumulation and duplicate rejection.
/// `pairedOptions` lists paired members, is empty for selected members, and is
/// null for ordinary options. Group-level requiredness lives in option groups.
/// `suffixes` is an immutable literal case-sensitive file acceptance restriction
/// and completion filter, empty for unrestricted files and null for other kinds.
/// `allowedSchemes` is an immutable URL scheme-name allowlist, preserving declared
/// case; null imposes no scheme restriction. Comparisons ignore ASCII case.
typedef RegistryOption = ({
  String name,
  String? short,
  bool required,
  bool hidden,
  String? description,
  String valueType,
  bool? repeatable,
  bool? unique,
  List<String>? choices,
  String? defaultValue,
  String? pattern,
  num? min,
  num? max,
  num? step,
  List<String>? pairedOptions,
  List<String>? allowedSchemes,
  List<String>? suffixes,
});

/// Metadata for one positional declaration, including finite repetition.
///
/// `max` is the positive maximum when `repeatable` is true, otherwise null.
/// Required repeated declarations need at least one value, not exactly `max`.
/// `pattern` applies to the entire assigned token. Choices and defaults use
/// CLI spelling text; default lists are comma-joined for display, with URL values
/// redacted as `[URL]`. `valueType` uses the same kinds as [RegistryOption].
/// `suffixes` restricts file acceptance and completion; `unique` marks exact-text
/// duplicate rejection for repeated typed paths/URLs. `allowedSchemes` has the
/// same immutable optional URL restriction as [RegistryOption]. Numeric `range`
/// holds inclusive value bounds independently of token-count `max`; `step` is
/// the finite decimal increment anchored at the range minimum.
typedef RegistryPositional = ({
  String name,
  bool required,
  String? description,
  List<String>? choices,
  String? defaultValue,
  bool? repeatable,
  int? max,
  ({num? min, num? max})? range,
  double? step,
  String? pattern,
  String valueType,
  List<String>? allowedSchemes,
  List<String>? suffixes,
  bool? unique,
});

/// Internal slot-count interpretation of registry positional metadata.
///
/// This extension is not exported by `package:mamba/mamba.dart`.
extension RegistryPositionalCardinality on RegistryPositional {
  /// The maximum token slots represented by a valid positional record.
  int get slots => repeatable == true ? max! : 1;
}

/// Validation metadata for the separate raw trailing-argument channel.
///
/// A non-null `choices` list describes at most one offered spelling. A `pattern`
/// validates every trailing string; absent metadata accepts raw strings.
typedef RegistryVariadic = ({
  String? description,
  List<String>? choices,
  String? pattern,
});

/// Inputs accepted at one declaring command scope.
///
/// `path` is the declaring scope's canonical path relative to the application
/// root; an empty path identifies application-global inputs. Entries are ordered
/// from the root toward the command scope. Overrides are represented by their
/// effective metadata at the original propagated scope rather than duplicated at
/// every refining scope. Nullable input families mean no entries.
typedef RegistryInputScope = ({
  String name,
  List<String> path,
  List<RegistryFlag>? flags,
  List<RegistryOption>? options,
  List<RegistryAccessor>? accessors,
});

/// One group of related options: a paired set or a selected set.
///
/// `required` requires all paired members or at least one selected member.
/// `single` limits a selected group to at most one member and is false for a
/// paired group. `description` is optional group-level explanatory text;
/// manual pages interpret it as inline lightweight markup.
/// In registry-produced records, a member's `pairedOptions` is empty for a
/// selected group and lists the partners for a paired group.
typedef RegistryOptionGroup = ({
  bool required,
  bool single,
  String? description,
  List<String> members,
});

/// A child command snapshot using [RegistryRecord]'s metadata conventions.
///
/// [aliases] are additional command spellings. Paths are relative to this
/// command. Manual construction does not validate or defensively copy supplied
/// collections; prefer snapshots from [CommandRegistry.toRecord].
final class RegistryCommand {
  new({
    required this.name,
    required this.description,
    required this.shortDescription,
    this.longDescription,
    this.exitStatuses,
    this.examples,
    this.environmentVariables,
    this.files,
    this.seeAlso,
    this.additionalSections,
    this.aliases,
    this.commands,
    this.variadic,
    this.positionals,
    this.flags,
    this.persistentFlags,
    this.options,
    this.persistentOptions,
    this.optionGroups,
    this.accessors,
    this.inputScopes,
    this.conflicts = const {},
    this.defaultCommandPath,
    bool? propagatesInputs,
    bool? isGroup,
  }) : propagatesInputs =
           propagatesInputs ??
           (persistentFlags?.isNotEmpty == true ||
               persistentOptions?.isNotEmpty == true),
       isGroup = isGroup ?? (commands != null);
  final String name;
  final String description;
  final String shortDescription;
  final String? longDescription;
  final List<DocumentationExitStatus>? exitStatuses;
  final List<DocumentationExample>? examples;
  final List<DocumentationEnvironmentVariable>? environmentVariables;
  final List<DocumentationFile>? files;
  final List<DocumentationReference>? seeAlso;
  final List<DocumentationSection>? additionalSections;
  final List<Alias>? aliases;
  final List<RegistryCommand>? commands;
  final RegistryVariadic? variadic;
  final List<RegistryPositional>? positionals;
  final List<RegistryFlag>? flags;
  final List<RegistryFlag>? persistentFlags;
  final List<RegistryOption>? options;
  final List<RegistryOption>? persistentOptions;
  final List<RegistryOptionGroup>? optionGroups;
  final List<RegistryAccessor>? accessors;
  final List<RegistryInputScope>? inputScopes;
  final Map<String, List<String>> conflicts;
  final List<String>? defaultCommandPath;

  /// Whether this command scope declares inputs propagated to descendants.
  final bool propagatesInputs;

  /// Whether this command is a group rather than an executable leaf.
  final bool isGroup;
}

/// The supported input value kinds used by integration metadata.
enum RegistryValueKind {
  /// Whole-content validated text.
  string('string'),

  /// A signed-decimal integer.
  integer('int'),

  /// A finite signed-decimal number.
  decimal('double'),

  /// An exact offered enum spelling.
  choice('choice'),

  /// An unchanged lexical file path.
  file('file'),

  /// An unchanged, separator-terminated folder path.
  folder('folder'),

  /// An unchanged, dialect-validated filesystem path.
  path('path'),

  /// A validated hosted URL with its original spelling retained.
  url('url');

  const new(this.wireName);

  /// The spelling used in record `valueType` fields.
  final String wireName;
}

/// Internal interpretation shared by parsing and registry output.
///
/// This helper is not exported by `package:mamba/mamba.dart`.
RegistryValueKind valueKindOf(InputDefinition input) {
  if (input is FilePathValidated) return RegistryValueKind.file;
  if (input is FolderPathValidated) return RegistryValueKind.folder;
  if (input is PathValidated) return RegistryValueKind.path;
  if (input is UrlValidated) return RegistryValueKind.url;
  if (input is ChoiceValidated) return RegistryValueKind.choice;
  if (input is AccessorIntOption || input is NumericValueRangeValidated<int>) {
    return RegistryValueKind.integer;
  }
  if (input is AccessorDoubleOption ||
      input is NumericValueRangeValidated<double>) {
    return RegistryValueKind.decimal;
  }
  return RegistryValueKind.string;
}

/// A group or leaf snapshot in a dotted accessor tree.
///
/// A group's [options] contain nested records; a leaf has [valueType] and optional
/// choices, defaults, and validation metadata. Use pattern matching on
/// [RegistryAccessorGroup] and [RegistryAccessorValue] to access variant fields.
sealed class RegistryAccessor {
  const new(this.name, this.description);

  /// Creates a container snapshot with an immutable copy of [options].
  factory group({
    required String name,
    required bool hidden,
    String? description,
    required List<RegistryAccessor> options,
  }) => RegistryAccessorGroup(
    name: name,
    hidden: hidden,
    description: description,
    options: options,
  );

  /// Creates a leaf snapshot with an immutable copy of [choices], if supplied.
  ///
  /// [valueType] must be `string`, `int`, `double`, or `choice`; other spellings
  /// throw [ArgumentError]. This factory does not validate other constraints.
  factory value({
    required String name,
    required String valueType,
    bool required = false,
    String? description,
    List<String>? choices,
    String? defaultValue,
    String? pattern,
    num? min,
    num? max,
    double? step,
  }) => RegistryAccessorValue(
    name: name,
    required: required,
    valueKind: switch (valueType) {
      'string' => RegistryValueKind.string,
      'int' => RegistryValueKind.integer,
      'double' => RegistryValueKind.decimal,
      'choice' => RegistryValueKind.choice,
      _ => throw ArgumentError.value(valueType, 'valueType'),
    },
    description: description,
    choices: choices,
    defaultValue: defaultValue,
    pattern: pattern,
    min: min,
    max: max,
    step: step,
  );

  /// This path segment, without its parent path or leading dashes.
  final String name;

  /// Optional help text for this node.
  final String? description;

  /// The variant spelling: `group` or `value`.
  String get kind;

  /// Whether a leaf must be supplied; always false for containers.
  bool get required => false;

  /// Whether a container hides its subtree; null for leaves.
  bool? get hidden => null;

  /// The leaf's wire value kind, or null for containers.
  String? get valueType => null;

  /// Exact offered leaf spellings, or null when not applicable.
  List<String>? get choices => null;

  /// Display text for the leaf's fallback, or null when absent.
  String? get defaultValue => null;

  /// The leaf's whole-content regex pattern, or null when absent.
  String? get pattern => null;

  /// The leaf's inclusive lower bound, or null for an unbounded minimum.
  num? get min => null;

  /// The leaf's inclusive upper bound, or null for an unbounded maximum.
  num? get max => null;

  /// The leaf's decimal increment anchored at [min], or null for no step.
  double? get step => null;

  /// Nested nodes, or null for leaves.
  List<RegistryAccessor>? get options => null;
}

/// An accessor container snapshot with immutable children.
///
/// Hiding the container suppresses advertisement of every descendant leaf.
final class RegistryAccessorGroup extends RegistryAccessor {
  new({
    required String name,
    required this.hidden,
    String? description,
    required List<RegistryAccessor> options,
  }) : options = List.unmodifiable(options),
       super(name, description);
  @override
  String get kind => 'group';
  @override
  final bool hidden;
  @override
  final List<RegistryAccessor> options;
}

/// An accessor leaf snapshot with requiredness and value metadata.
///
/// Manual construction copies choices but does not validate declaration rules.
final class RegistryAccessorValue extends RegistryAccessor {
  new({
    required String name,
    required this.valueKind,
    this.required = false,
    String? description,
    List<String>? choices,
    this.defaultValue,
    this.pattern,
    this.min,
    this.max,
    this.step,
  }) : choices = choices == null ? null : List.unmodifiable(choices),
       super(name, description);
  @override
  String get kind => 'value';

  /// The typed value kind represented by this leaf.
  final RegistryValueKind valueKind;
  @override
  final bool required;
  @override
  String get valueType => valueKind.wireName;
  @override
  final List<String>? choices;
  @override
  final String? defaultValue;
  @override
  final String? pattern;
  @override
  final num? min;
  @override
  final num? max;
  @override
  final double? step;
}

/// The identity of one explicitly selected command token.
///
/// Internal resolution metadata, not exported by `package:mamba/mamba.dart`.
/// Tokens consumed as input values and implicitly selected defaults never
/// produce an entry. The canonical [commandPath] includes the application name.
final class SelectedCommandToken(
  final int index,
  final String spelling,
  List<String> commandPath, {
  final Alias? alias,
}) {
  final List<String> commandPath = List.unmodifiable(commandPath);
}

/// An explicitly resolved command scope and the argv indices naming its path.
///
/// Paths, index sets, and selected token identities are immutable. This result
/// does not include defaults or prove that all arguments are valid.
final class CommandResolution {
  new({
    required this.registry,
    required List<String> path,
    required Set<int> tokenIndices,
    Set<int> valueTokenIndices = const {},
    List<SelectedCommandToken> selectedTokens = const [],
  }) : path = List.unmodifiable(path),
       tokenIndices = Set.unmodifiable(tokenIndices),
       valueTokenIndices = Set.unmodifiable(valueTokenIndices),
       selectedTokens = List.unmodifiable(selectedTokens);

  /// The deepest explicitly selected scope, or the application root.
  final CommandRegistry registry;

  /// Canonical command names excluding the application name.
  final List<String> path;

  /// Indices of command tokens in the original argument list.
  final Set<int> tokenIndices;

  /// Indices of value tokens (option/positional values) in the original argument list.
  final Set<int> valueTokenIndices;

  /// Explicit command tokens in path order, including accepted alias identity.
  ///
  /// Input ownership must be settled before adding an entry; argv text and
  /// canonical/default paths alone are not evidence of explicit alias use.
  final List<SelectedCommandToken> selectedTokens;
}

/// A recoverable missing-child failure listing the available command names.
final class MambaCommandNotFoundException extends MambaException {
  new(String name, List<String> parentPath, List<String> available)
    : super(
        'Command $name was not found under ${parentPath.join(' ')}. ${available.isEmpty ? 'This command has no subcommands.' : 'Available commands: ${available.join(', ')}'}',
      );
}

/// A recoverable rejection of an application name supplied as a root command.
final class MambaApplicationNameException extends MambaException {
  new(String name)
    : super(
        'A command path never begins with the application name. "$name" is the application, not a command under it.',
      );
}

/// A validated command tree resolving scopes, inputs, and integration metadata.
///
/// Build it with [CommandRegistry.create] before using a parser or converter.
/// Declaration errors
/// are [MambaRegistryError]s, distinct from recoverable invocation failures.
/// Root inputs and propagated group inputs apply to descendants; command-local
/// inputs do not. Compatible overrides preserve retained input types.
///
/// Paths passed to [descendant] and [canonicalCommandPath] are relative to this
/// registry. [registryForPath] instead requires this registry's name first.
final class CommandRegistry {
  new _({
    required this.name,
    required this.shortDescription,
    this.version,
    this.defaultCommandPath,
    this.longDescription,
    List<DocumentationExitStatus>? exitStatuses,
    List<DocumentationExample>? examples,
    List<DocumentationEnvironmentVariable>? environmentVariables,
    List<DocumentationFile>? files,
    List<DocumentationReference>? seeAlso,
    List<DocumentationSection>? additionalSections,
    List<AuthoredManualPage>? authoredPages,
    this.commandAliases,
    this.parent,
    this.isGroup = false,
    List<Flag<Object?>>? flags,
    List<Option<Object?>>? options,
    List<PairedOptionsDefinition>? pairedOptions,
    List<SelectedOptions>? selectedOptions,
    Map<String, List<String>>? conflicts,
    List<MandatoryPositional<Object?>>? mandatoryPositionals,
    List<DiscretionaryPositional<Object?>>? discretionaryPositionals,
    this.variadic,
    List<AccessorListOption>? accessors,
    List<Command>? commands,
    List<Flag<Object?>>? publishedFlags,
    List<Option<Object?>>? publishedOptions,
    List<AccessorListOption>? publishedAccessors,
  }) : exitStatuses = exitStatuses ?? const [],
       examples = examples ?? const [],
       environmentVariables = environmentVariables ?? const [],
       files = files ?? const [],
       seeAlso = seeAlso ?? const [],
       additionalSections = additionalSections ?? const [],
       authoredPages = authoredPages ?? const [],
       flags = flags ?? const [],
       options = options ?? const [],
       pairedOptionGroups = pairedOptions ?? const [],
       selectedOptions = selectedOptions ?? const [],
       _declaredConflicts = conflicts ?? const {},
       mandatoryPositionals = mandatoryPositionals ?? const [],
       discretionaryPositionals = discretionaryPositionals ?? const [],
       accessors = accessors ?? const [],
       publishedFlags = publishedFlags ?? const [],
       publishedOptions = publishedOptions ?? const [],
       publishedAccessors = publishedAccessors ?? const [],
       commands = commands ?? const [] {
    _validateEffectiveSpellings();
    _effectiveConflictEdges;
  }

  /// This scope's canonical application or command name.
  final String name;

  /// This scope's brief help description.
  final String shortDescription;

  /// The application version at the root, or null for command scopes and
  /// low-level registries that did not supply one.
  final String? version;

  /// The configured default path relative to this scope, or null when absent.
  final List<String>? defaultCommandPath;

  /// Extended help and manual-description prose, or null when absent.
  ///
  /// Manual pages interpret lightweight documentation markup in this text;
  /// see [DocumentationSection] for the markup vocabulary.
  final String? longDescription;

  /// Authored exit-status documentation declared at this scope.
  final List<DocumentationExitStatus> exitStatuses;

  /// Authored invocation examples declared at this scope.
  final List<DocumentationExample> examples;

  /// Authored environment-variable documentation declared at this scope.
  final List<DocumentationEnvironmentVariable> environmentVariables;

  /// Authored file documentation declared at this scope.
  final List<DocumentationFile> files;

  /// Authored cross-references declared at this scope.
  final List<DocumentationReference> seeAlso;

  /// Authored additional page sections declared at this scope.
  final List<DocumentationSection> additionalSections;

  /// Non-command manual pages supplied at the application root.
  final List<AuthoredManualPage> authoredPages;

  /// This command's aliases; null for the application root.
  final List<Alias>? commandAliases;

  /// The containing registry, or null for the application root.
  final CommandRegistry? parent;

  /// Whether this scope was created from a group command.
  final bool isGroup;

  /// Locally declared flags; see [applicableFlags] for effective inputs.
  final List<Flag<Object?>> flags;

  /// Locally declared options; see [applicableOptions] for effective inputs.
  final List<Option<Object?>> options;

  /// Locally declared all-or-none option groups.
  final List<PairedOptionsDefinition> pairedOptionGroups;

  /// Locally declared selection groups.
  final List<SelectedOptions> selectedOptions;
  final Map<String, List<String>> _declaredConflicts;

  /// Immutable conflict names resolved through applicable declaration identities.
  ///
  /// These relationships reject explicit supply, not defaulted values. Each pair
  /// is undirected and appears once, even when separate ancestors declare it in
  /// different directions. Author maps must not contain self-pairs, repeated
  /// targets, or both directions of one pair; distinct pairs may share endpoints.
  Map<String, List<String>> get conflicts {
    final result = <String, List<String>>{};
    for (final edge in _effectiveConflictEdges) {
      (result[edge.sourceName] ??= []).add(edge.targetName);
    }
    return Map.unmodifiable({
      for (final entry in result.entries)
        entry.key: List<String>.unmodifiable(entry.value),
    });
  }

  late final List<_ConflictEdge> _localConflictEdges = _resolveConflicts();

  List<_ConflictEdge> get _allConflictEdges => [
    ...?parent?._allConflictEdges,
    ..._localConflictEdges,
  ];

  List<_ConflictEdge> get _effectiveConflictEdges {
    final lineage = inputLineage;
    InputDefinition? applicable(String name, InputDefinition input) =>
        lineage[input] ??
        (identical(conflictInput(name), input) ? input : null);
    final edges = <_ConflictEdge>[
      for (final edge in _allConflictEdges)
        if (applicable(edge.sourceName, edge.source) != null &&
            applicable(edge.targetName, edge.target) != null)
          (
            sourceName: edge.sourceName,
            source: applicable(edge.sourceName, edge.source) as InputDefinition,
            targetName: edge.targetName,
            target: applicable(edge.targetName, edge.target) as InputDefinition,
          ),
    ];
    // Separate authors may repeat a relationship. Normalize only after resolving
    // endpoint identities through overrides, without reconnecting same-name locals.
    final seen = Map<InputDefinition, Set<InputDefinition>>.identity();
    final normalized = <_ConflictEdge>[];
    for (final edge in edges) {
      _validateConflictEdge(edge);
      if (seen[edge.target]?.contains(edge.source) ?? false) continue;
      if (!(seen[edge.source] ??= Set<InputDefinition>.identity()).add(
        edge.target,
      )) {
        continue;
      }
      normalized.add(edge);
    }
    return normalized;
  }

  void _validateConflictEdge(_ConflictEdge edge) {
    bool required(InputDefinition input) =>
        input is RequiredInput ||
        pairedOptionGroups.any(
          (group) => group.required && group.options.contains(input),
        );
    if (required(edge.source) && required(edge.target)) {
      throw MambaRegistryError(
        'Inputs --${edge.sourceName} and --${edge.targetName} are both required but cannot be used together.',
      );
    }
    if (required(edge.source) || required(edge.target)) {
      final requiredName = required(edge.source)
          ? edge.sourceName
          : edge.targetName;
      final optionalName = required(edge.source)
          ? edge.targetName
          : edge.sourceName;
      throw MambaRegistryError(
        'Input --$optionalName cannot be supplied because it conflicts with required input --$requiredName.',
      );
    }
  }

  List<_ConflictEdge> _resolveConflicts() {
    final edges = <_ConflictEdge>[];
    // Only this author's map is validated here, never combined inherited edges.
    final pairs = <(String, String)>{};
    InputDefinition endpoint(String name, String role) {
      final input = conflictInput(name);
      if (input == null) {
        if (applicableFlags.any(
          (flag) =>
              flag is BooleanFlag &&
              flag.negatable &&
              name == 'no-${flag.name}',
        )) {
          throw MambaRegistryError(
            'Conflict $role $name names a generated negative spelling; positive/negative exclusion is automatic. Declare ordinary conflicts against the positive flag name.',
          );
        }
        throw MambaRegistryError(
          'Conflict $role $name is not a registered ordinary input.',
        );
      }
      return input;
    }

    for (final entry in _declaredConflicts.entries) {
      final key = endpoint(entry.key, 'key');
      for (final (index, name) in entry.value.indexed) {
        final member = endpoint(
          name,
          'member at index $index for ${entry.key}:',
        );
        if (identical(key, member)) {
          throw MambaRegistryError(
            'Input --${entry.key} cannot conflict with itself (member at index $index: $name).',
          );
        }
        final pair = entry.key.compareTo(name) < 0
            ? (entry.key, name)
            : (name, entry.key);
        if (!pairs.add(pair)) {
          throw MambaRegistryError(
            'Conflict between --${entry.key} and --$name is repeated (member at index $index); declare each undirected pair once.',
          );
        }
        edges.add((
          sourceName: entry.key,
          source: key,
          targetName: name,
          target: member,
        ));
      }
    }
    return List.unmodifiable(edges);
  }

  /// Required positionals in allocation order.
  final List<MandatoryPositional<Object?>> mandatoryPositionals;

  /// Optional or defaulted positionals after the required declarations.
  final List<DiscretionaryPositional<Object?>> discretionaryPositionals;

  /// Optional validation for raw arguments after `--`.
  final Variadic? variadic;

  /// Local accessor trees; see [applicableAccessors] for effective trees.
  final List<AccessorListOption> accessors;

  /// Flags propagated from this scope to itself and descendants.
  final List<Flag<Object?>> publishedFlags;

  /// Options propagated from this scope to itself and descendants.
  final List<Option<Object?>> publishedOptions;

  /// Accessor trees propagated from the application root.
  final List<AccessorListOption> publishedAccessors;

  /// Immediate child command instances.
  final List<Command> commands;

  /// Validated immediate child registries; treat the returned tree as read-only.
  late final List<CommandRegistry> commandRegistries = [
    for (final command in commands) _fromCommand(command, this),
  ];

  /// This scope's canonical path including the application name.
  List<String> get fullPath => [...?parent?.fullPath, name];

  /// [fullPath] as an invocation names it: without the application name.
  ///
  /// A command path never begins with the application name, so this is the
  /// shape resolution and default-command lookup work in. Keeping it beside
  /// [fullPath] is what stops the two spellings drifting apart.
  List<String> get relativePath =>
      parent == null ? const [] : fullPath.skip(1).toList();

  /// Immutable effective flags after propagation and compatible local overrides.
  List<Flag<Object?>> get applicableFlags {
    final resolved = <String, Flag<Object?>>{
      for (final flag in [
        ...?parent?._publishedFlagsToHere,
        ...publishedFlags,
        ...flags,
      ])
        flag.name: flag,
    };
    return List.unmodifiable(resolved.values);
  }

  List<Flag<Object?>> get _publishedFlagsToHere => [
    ...?parent?._publishedFlagsToHere,
    ...publishedFlags,
  ];

  /// Immutable effective options after propagation and compatible local overrides.
  List<Option<Object?>> get applicableOptions => List.unmodifiable(
    {
      for (final option in [
        ...?parent?._publishedOptionsToHere,
        ...publishedOptions,
        ...options,
      ])
        option.name: option,
    }.values,
  );
  List<Option<Object?>> get _publishedOptionsToHere => [
    ...?parent?._publishedOptionsToHere,
    ...publishedOptions,
  ];

  /// Immutable effective accessor roots after compatible whole-tree overrides.
  List<AccessorListOption> get applicableAccessors => List.unmodifiable(
    {
      for (final accessor in [
        ...?parent?._publishedAccessorsToHere,
        ...publishedAccessors,
        ...accessors,
      ])
        accessor.name: accessor,
    }.values,
  );
  List<AccessorListOption> get _publishedAccessorsToHere => [
    ...?parent?._publishedAccessorsToHere,
    ...publishedAccessors,
  ];

  /// Builds and validates an application root and all its descendants.
  ///
  /// Root [flags], [options], and [accessors] apply at every command scope.
  /// Supplied configuration collections are retained directly and must not be
  /// mutated after registration. Names, aliases, reserved spellings,
  /// collisions, defaults, bounds, steps, groups, and conflicts are validated.
  /// [defaultCommandPath] is relative to the root and may use command aliases.
  ///
  /// Throws [MambaRegistryError] for invalid declarations or default paths.
  /// Group default paths may resolve to another group here; executable-terminal
  /// default chains are additionally checked when constructing an executor.
  factory create(
    String name,
    String shortDescription, {
    String? longDescription,
    String? version,
    List<DocumentationExitStatus>? exitStatuses,
    List<DocumentationExample>? examples,
    List<DocumentationEnvironmentVariable>? environmentVariables,
    List<DocumentationFile>? files,
    List<DocumentationReference>? seeAlso,
    List<DocumentationSection>? additionalSections,
    List<AuthoredManualPage>? authoredPages,
    List<MandatoryPositional<Object?>>? mandatoryPositionals,
    List<DiscretionaryPositional<Object?>>? discretionaryPositionals,
    Variadic? variadic,
    List<Flag<Object?>>? flags,
    List<Option<Object?>>? options,
    List<PairedOptionsDefinition>? pairedOptions,
    List<SelectedOptions>? selectedOptions,
    Map<String, List<String>>? conflicts,
    List<AccessorListOption>? accessors,
    List<Command>? commands,
    List<String>? defaultCommandPath,
  }) {
    if (version != null) requireSemanticVersion(version);
    _validateAuthoredPages(authoredPages);
    _validate(
      name,
      shortDescription,
      exitStatuses: exitStatuses,
      examples: examples,
      environmentVariables: environmentVariables,
      files: files,
      seeAlso: seeAlso,
      additionalSections: additionalSections,
      flags: flags,
      options: options,
      paired: pairedOptions,
      selected: selectedOptions,
      conflicts: conflicts,
      accessors: accessors,
      mandatory: mandatoryPositionals,
      discretionary: discretionaryPositionals,
      variadic: variadic,
      commands: commands,
    );
    final registry = CommandRegistry._(
      name: name,
      defaultCommandPath: defaultCommandPath,
      shortDescription: shortDescription,
      version: version,
      longDescription: longDescription,
      exitStatuses: exitStatuses,
      examples: examples,
      environmentVariables: environmentVariables,
      files: files,
      seeAlso: seeAlso,
      additionalSections: additionalSections,
      authoredPages: authoredPages,
      flags: flags,
      options: options,
      pairedOptions: pairedOptions,
      selectedOptions: selectedOptions,
      conflicts: conflicts,
      mandatoryPositionals: mandatoryPositionals,
      discretionaryPositionals: discretionaryPositionals,
      variadic: variadic,
      accessors: accessors,
      commands: commands,
      publishedFlags: flags,
      publishedOptions: options,
      publishedAccessors: accessors,
    );
    void validateTree(CommandRegistry scope) {
      for (final child in scope.commandRegistries) {
        validateTree(child);
      }
      if (scope.defaultCommandPath != null) {
        scope.canonicalCommandPath(scope.defaultCommandPath!, allowGroup: true);
      }
    }

    validateTree(registry);
    return registry;
  }
  static CommandRegistry _fromCommand(Command command, CommandRegistry parent) {
    final group = command is GroupCommand ? command : null;
    _validate(
      command.name,
      command.shortDescription,
      exitStatuses: command.exitStatuses,
      examples: command.examples,
      environmentVariables: command.environmentVariables,
      files: command.documentedFiles,
      seeAlso: command.seeAlso,
      additionalSections: command.additionalSections,
      flags: command.flags,
      options: command.options,
      paired: command.pairedOptions,
      selected: command.selectedOptions,
      conflicts: command.conflicts,
      accessors: command.accessors,
      mandatory: command.mandatoryPositionals,
      discretionary: command.discretionaryPositionals,
      variadic: command.variadic,
      commands: group?.commands,
      propagatedFlags: group?.inheritedFlags,
      propagatedOptions: group?.inheritedOptions,
    );
    final declaredEnvironmentNames = {
      for (final variable
          in command.environmentVariables ??
              const <DocumentationEnvironmentVariable>[])
        variable.name,
    };
    for (CommandRegistry? scope = parent; scope != null; scope = scope.parent) {
      final inherited = scope.environmentVariables
          .where((variable) => declaredEnvironmentNames.contains(variable.name))
          .firstOrNull;
      if (inherited != null) {
        throw MambaRegistryError(
          'Environment variable "${inherited.name}" for command "${command.name}" redeclares documentation inherited from "${scope.name}".',
        );
      }
    }
    final declaredFilePaths = {
      for (final file in command.documentedFiles ?? const <DocumentationFile>[])
        file.path,
    };
    for (CommandRegistry? scope = parent; scope != null; scope = scope.parent) {
      final inherited = scope.files
          .where((file) => declaredFilePaths.contains(file.path))
          .firstOrNull;
      if (inherited != null) {
        throw MambaRegistryError(
          'File "${inherited.path}" for command "${command.name}" redeclares documentation inherited from "${scope.name}".',
        );
      }
    }
    return CommandRegistry._(
      name: command.name,
      defaultCommandPath: group?.defaultSubCommandPath,
      shortDescription: command.shortDescription,
      longDescription: command.longDescription,
      exitStatuses: command.exitStatuses,
      examples: command.examples,
      environmentVariables: command.environmentVariables,
      files: command.documentedFiles,
      seeAlso: command.seeAlso,
      additionalSections: command.additionalSections,
      commandAliases: command.aliases,
      parent: parent,
      isGroup: group != null,
      flags: command.flags,
      options: command.options,
      pairedOptions: command.pairedOptions,
      selectedOptions: command.selectedOptions,
      conflicts: command.conflicts,
      mandatoryPositionals: command.mandatoryPositionals,
      discretionaryPositionals: command.discretionaryPositionals,
      variadic: command.variadic,
      accessors: command.accessors,
      commands: group?.commands,
      publishedFlags: group?.inheritedFlags,
      publishedOptions: group?.inheritedOptions,
    );
  }

  /// Looks up a canonical [path] beginning with this registry's [name].
  ///
  /// Throws [ArgumentError] for an empty path or different prefix, and
  /// [StateError] for a missing descendant. Aliases are not accepted.
  CommandRegistry registryForPath(List<String> path) {
    if (path.isEmpty || path.first != name) {
      throw ArgumentError.value(path, 'path', 'must start with $name');
    }
    return descendant(path.skip(1));
  }

  /// The registry [path] names below this one, empty path being this registry.
  ///
  /// A command path never begins with the application name, so this is the
  /// shape an invocation resolves to. Only canonical names are accepted;
  /// throws [StateError] for a missing descendant.
  CommandRegistry descendant(Iterable<String> path) {
    var registry = this;
    for (final segment in path) {
      registry = registry.commandRegistries.singleWhere(
        (child) => child.name == segment,
      );
    }
    return registry;
  }

  /// Resolves a nonempty relative [path], accepting aliases, to canonical names.
  ///
  /// Returns an immutable list. Unless [allowGroup] is true, the final registry
  /// must have no child commands. Throws [MambaRegistryError] for an empty,
  /// unknown, or disallowed group path.
  List<String> canonicalCommandPath(
    List<String> path, {
    bool allowGroup = false,
  }) {
    if (path.isEmpty) {
      throw MambaRegistryError('defaultCommandPath must not be empty.');
    }
    var registry = this;
    final canonical = <String>[];
    for (final segment in path) {
      final child = registry.commandRegistries
          .where(
            (candidate) =>
                candidate.name == segment ||
                candidate.commandAliases?.any(
                      (alias) => alias.name == segment,
                    ) ==
                    true,
          )
          .firstOrNull;
      if (child == null) {
        throw MambaRegistryError(
          'Unknown default command segment $segment under ${registry.fullPath.join(' ')}.',
        );
      }
      canonical.add(child.name);
      registry = child;
    }
    if (!allowGroup && registry.commandRegistries.isNotEmpty) {
      throw MambaRegistryError(
        'defaultCommandPath must end at an executable command.',
      );
    }
    return List.unmodifiable(canonical);
  }

  Iterable<InputDefinition> get _allValueInputs sync* {
    yield* applicableOptions;
    for (final group in pairedOptionGroups) {
      yield* group.options;
    }
    for (final group in selectedOptions) {
      yield* group.options;
    }
  }

  AccessorPrimitiveOption<Object?>? _accessorFor(String path) {
    AccessorOption? current = applicableAccessors
        .where((root) => root.name == path.split('.').first)
        .firstOrNull;
    for (final part in path.split('.').skip(1)) {
      if (current is! AccessorListOption) return null;
      current = current.options
          .where((child) => child.name == part)
          .firstOrNull;
    }
    return current is AccessorPrimitiveOption ? current : null;
  }

  /// The effective named conflict endpoint, or null when [name] is unavailable.
  ///
  /// Only flags, options, group members, and dotted accessor leaves qualify.
  InputDefinition? conflictInput(String name) =>
      applicableFlags.where((input) => input.name == name).firstOrNull ??
      _allValueInputs.where((input) => input.name == name).firstOrNull ??
      _accessorFor(name);

  /// Checks the spellings that actually answer for this command.
  ///
  /// Local declarations shadow propagated ones by name, so the effective set is
  /// the one the parser reads. A short alias may only answer for one of them,
  /// and no declaration may claim a spelling Mamba always interprets itself.
  void _validateEffectiveSpellings() {
    // Computing lineage also checks that every override preserves retained types.
    inputLineage;
    for (final flag in applicableFlags) {
      if (applicableFlags.any((other) => other.name == 'no-${flag.name}')) {
        throw MambaRegistryError(
          'Flags --${flag.name} and --no-${flag.name} cannot be separately declared; use a single positive boolean declaration with negation enabled.',
        );
      }
    }
    final shorts = <String, String>{};
    final longs = <String, String>{};
    void claim(String spelling, String owner) {
      final previous = longs[spelling];
      if (previous != null) {
        throw MambaRegistryError(
          'Spelling --$spelling is used by both $previous and $owner.',
        );
      }
      longs[spelling] = owner;
    }

    final leaves = <AccessorPrimitiveOption<Object?>>{};
    for (final accessor in applicableAccessors) {
      _rejectReservedSpelling(accessor);
      void visit(AccessorOption input, String path) {
        if (input is AccessorPrimitiveOption && !leaves.add(input)) {
          throw MambaRegistryError(
            'Accessor leaf ${input.name} is reused in multiple effective paths.',
          );
        }
        claim(path, accessor.name);
        if (input is AccessorListOption) {
          for (final child in input.options) {
            visit(child, '$path.${child.name}');
          }
        }
      }

      visit(accessor, accessor.name);
    }
    final inputs = <InputDefinition>[
      ...applicableFlags,
      ...applicableOptions,
      for (final group in pairedOptionGroups) ...group.options,
      for (final group in selectedOptions) ...group.options,
    ];
    for (final input in inputs) {
      claim(input.name, input.name);
      if (input is BooleanFlag && input.negatable) {
        claim('no-${input.name}', input.name);
      }
      _rejectReservedSpelling(input);
      final short = _shortOf(input);
      if (short == null) continue;
      if (RegExp(r'^[0-9]$').hasMatch(short) &&
          [
            ...mandatoryPositionals,
            ...discretionaryPositionals,
          ].any((positional) => positional is NumericValueRangeValidated)) {
        throw MambaRegistryError(
          'Digit short alias -$short conflicts with numeric positionals in $name.',
        );
      }
      final previous = shorts[short];
      if (previous != null) {
        throw MambaRegistryError(
          'Short alias -$short is used by both $previous and ${input.name}.',
        );
      }
      shorts[short] = input.name;
    }
  }

  /// Maps actual applicable declaration identities to their effective handles.
  ///
  /// Names alone never connect declarations from an unavailable local scope.
  /// Treat this validation/parser metadata as read-only; application value reads
  /// should use [ValueOf] instead.
  late final Map<InputDefinition, InputDefinition> inputLineage =
      _resolveInputLineage();

  Map<InputDefinition, InputDefinition> _resolveInputLineage() {
    final aliases = <InputDefinition, InputDefinition>{};
    void pair(InputDefinition ancestor, InputDefinition effective) {
      if (ancestor is! Input ||
          effective is! Input ||
          ancestor.outputType != effective.outputType ||
          (ancestor is Flag) != (effective is Flag) ||
          (ancestor is AccessorListOption) !=
              (effective is AccessorListOption) ||
          (ancestor is AccessorPrimitiveOption) !=
              (effective is AccessorPrimitiveOption) ||
          (ancestor is RepeatableOptionDefinition) !=
              (effective is RepeatableOptionDefinition) ||
          (ancestor is! AccessorListOption &&
              valueKindOf(ancestor) != valueKindOf(effective))) {
        throw MambaRegistryError(
          'Override of ${ancestor.name} must preserve kind, output type, and cardinality.',
        );
      }
      aliases[ancestor] = effective;
      if (ancestor is AccessorListOption && effective is AccessorListOption) {
        for (final child in ancestor.options) {
          final replacement = effective.options
              .where((item) => item.name == child.name)
              .firstOrNull;
          if (replacement == null) {
            throw MambaRegistryError(
              'Accessor override ${ancestor.name} omits ${child.name}.',
            );
          }
          pair(child, replacement);
        }
      }
    }

    void family(List<InputDefinition> candidates) {
      final effective = <String, InputDefinition>{
        for (final input in candidates) input.name: input,
      };
      for (final input in candidates) {
        pair(input, effective[input.name] as InputDefinition);
      }
    }

    family([...?parent?._publishedFlagsToHere, ...publishedFlags, ...flags]);
    family([
      ...?parent?._publishedOptionsToHere,
      ...publishedOptions,
      ...options,
    ]);
    family([
      ...?parent?._publishedAccessorsToHere,
      ...publishedAccessors,
      ...accessors,
    ]);
    return Map.unmodifiable(aliases);
  }

  /// Rejects [input] when it claims a spelling Mamba always reads itself.
  ///
  /// Checked in two places on purpose, because they see different sets: a
  /// declaration and the inputs it propagates arrive here through [_validate],
  /// while the set that actually answers for a command — inherited plus local
  /// — arrives through [_validateEffectiveSpellings]. An ancestor can publish a
  /// flag only its descendants ever see, so neither check covers the other.
  static void _rejectReservedSpelling(InputDefinition input) {
    final reserved = _reservedSpelling(input);
    if (reserved == null) return;
    throw MambaRegistryError(
      'Input $reserved for ${input.name} is reserved for Mamba.',
    );
  }

  /// The reserved spelling [input] claims, or null when it claims none.
  ///
  /// Built-in help and version flags are parser controls, not declarations.
  /// Neither their long names nor their short aliases may be registered.
  static String? _reservedSpelling(InputDefinition input) {
    if (input.name == 'help' || input.name == 'version') {
      return '--${input.name}';
    }
    final short = _shortOf(input);
    if (short == 'h' || short == 'v') return '-$short';
    return null;
  }

  static String? _shortOf(InputDefinition input) =>
      InvocationSyntax.shortOf(input);

  /// Snapshots declared input metadata and canonical default paths for converters.
  ///
  /// Produced collections are immutable. Applicable propagation and compatible
  /// overrides are already resolved. Built-in help/version flag controls are not
  /// included; completion converters add them independently.
  RegistryRecord toRecord() => _record(this);
  static RegistryRecord _record(CommandRegistry registry) {
    final options = [
      ...registry.applicableOptions,
      for (final group in registry.pairedOptionGroups) ...group.options,
      for (final group in registry.selectedOptions) ...group.options,
    ];
    final positionals = [
      for (final input in registry.mandatoryPositionals)
        _positionalRecord(input, true),
      for (final input in registry.discretionaryPositionals)
        _positionalRecord(input, false),
    ];
    return (
      name: registry.name,
      version: registry.version,
      conflicts: registry.conflicts,
      defaultCommandPath: registry.defaultCommandPath == null
          ? null
          : registry.canonicalCommandPath(
              registry.defaultCommandPath!,
              allowGroup: true,
            ),
      description: registry.longDescription == null
          ? registry.shortDescription
          : '${registry.shortDescription}\n\n${registry.longDescription}',
      shortDescription: registry.shortDescription,
      longDescription: registry.longDescription,
      exitStatuses: registry.exitStatuses.isEmpty
          ? null
          : List.unmodifiable(registry.exitStatuses),
      environmentVariables: registry.environmentVariables.isEmpty
          ? null
          : List.unmodifiable(registry.environmentVariables),
      files: registry.files.isEmpty ? null : List.unmodifiable(registry.files),
      seeAlso: registry.seeAlso.isEmpty
          ? null
          : List.unmodifiable(registry.seeAlso),
      additionalSections: registry.additionalSections.isEmpty
          ? null
          : List.unmodifiable(registry.additionalSections),
      authoredPages: registry.authoredPages.isEmpty
          ? null
          : List.unmodifiable(registry.authoredPages),
      examples: registry.examples.isEmpty
          ? null
          : List.unmodifiable(registry.examples),
      commands: registry.commandRegistries.isEmpty
          ? null
          : List.unmodifiable([
              for (final child in registry.commandRegistries)
                _commandRecord(child),
            ]),
      variadic: registry.variadic == null
          ? null
          : _variadicRecord(registry.variadic!),
      positionals: registry.parent == null && positionals.isEmpty
          ? null
          : List.unmodifiable(positionals),
      flags: List.unmodifiable([
        for (final flag in registry.applicableFlags) _flagRecord(flag),
      ]),
      persistentFlags: null,
      options: options.isEmpty
          ? null
          : List.unmodifiable([
              for (final option in options) _optionRecord(option, registry),
            ]),
      persistentOptions: null,
      optionGroups: List<RegistryOptionGroup>.unmodifiable([
        for (final group in <PairedOptionsDefinition>[
          ...registry.pairedOptionGroups,
          ...registry.selectedOptions,
        ])
          (
            required: group.required,
            single: group is SelectedOptions && group.single,
            description: group.description,
            members: List<String>.unmodifiable(
              group.options.map((item) => item.name),
            ),
          ),
      ]),
      accessors: registry.applicableAccessors.isEmpty
          ? null
          : List.unmodifiable([
              for (final accessor in registry.applicableAccessors)
                _accessorRecord(accessor),
            ]),
      inputScopes: _inputScopes(registry),
    );
  }

  static RegistryCommand _commandRecord(CommandRegistry registry) {
    final record = _record(registry);
    return RegistryCommand(
      name: record.name,
      description: record.description,
      shortDescription: record.shortDescription,
      longDescription: record.longDescription,
      exitStatuses: record.exitStatuses,
      examples: record.examples,
      environmentVariables: record.environmentVariables,
      files: record.files,
      seeAlso: record.seeAlso,
      additionalSections: record.additionalSections,
      aliases: registry.commandAliases == null
          ? null
          : List.unmodifiable(registry.commandAliases!),
      commands: record.commands,
      variadic: record.variadic,
      positionals: record.positionals,
      flags: record.flags,
      options: record.options,
      optionGroups: record.optionGroups,
      accessors: record.accessors,
      inputScopes: record.inputScopes,
      conflicts: record.conflicts,
      defaultCommandPath: record.defaultCommandPath,
      propagatesInputs:
          registry.publishedFlags.isNotEmpty ||
          registry.publishedOptions.isNotEmpty ||
          registry.publishedAccessors.isNotEmpty,
      isGroup: registry.isGroup,
    );
  }

  static List<RegistryInputScope>? _inputScopes(CommandRegistry registry) {
    final ancestry = <CommandRegistry>[];
    for (var scope = registry.parent; scope != null; scope = scope.parent) {
      ancestry.insert(0, scope);
    }

    T effective<T extends InputDefinition>(T input) {
      final replacement = registry.inputLineage[input];
      return replacement is T ? replacement : input;
    }

    List<RegistryFlag> flagRecords(Iterable<Flag<Object?>> inputs) => [
      for (final input in inputs) _flagRecord(effective(input)),
    ];
    List<RegistryOption> optionRecords(Iterable<InputDefinition> inputs) => [
      for (final input in inputs) _optionRecord(effective(input), registry),
    ];
    List<RegistryAccessor> accessorRecords(
      Iterable<AccessorListOption> inputs,
    ) => [for (final input in inputs) _accessorRecord(effective(input))];

    List<T>? orNull<T>(List<T> values) =>
        values.isEmpty ? null : List.unmodifiable(values);

    final scopes = <RegistryInputScope>[];
    final seenFlags = <String>{};
    final seenOptions = <String>{};
    final seenAccessors = <String>{};
    void addScope(
      CommandRegistry scope,
      Iterable<Flag<Object?>> flags,
      Iterable<InputDefinition> options,
      Iterable<AccessorListOption> accessors,
    ) {
      List<T> firstByName<T extends InputDefinition>(
        Iterable<T> inputs,
        Set<String> seen,
      ) => [
        for (final input in inputs)
          if (seen.add(input.name)) input,
      ];
      final scopedFlags = firstByName(flags, seenFlags);
      final scopedOptions = firstByName(options, seenOptions);
      final scopedAccessors = firstByName(accessors, seenAccessors);
      if (scopedFlags.isEmpty &&
          scopedOptions.isEmpty &&
          scopedAccessors.isEmpty) {
        return;
      }
      scopes.add((
        name: scope.name,
        path: List.unmodifiable(scope.relativePath),
        flags: orNull(flagRecords(scopedFlags)),
        options: orNull(optionRecords(scopedOptions)),
        accessors: orNull(accessorRecords(scopedAccessors)),
      ));
    }

    for (final scope in ancestry) {
      addScope(
        scope,
        scope.publishedFlags,
        scope.publishedOptions,
        scope.publishedAccessors,
      );
    }

    final localOptions = <InputDefinition>[
      ...registry.publishedOptions,
      ...registry.options,
      for (final group in registry.pairedOptionGroups) ...group.options,
      for (final group in registry.selectedOptions) ...group.options,
    ];
    addScope(
      registry,
      [...registry.publishedFlags, ...registry.flags],
      localOptions,
      [...registry.publishedAccessors, ...registry.accessors],
    );
    return scopes.isEmpty ? null : List.unmodifiable(scopes);
  }

  static RegistryFlag _flagRecord(Flag<Object?> flag) => (
    name: flag.name,
    short: flag.short,
    defaultValue: flag is BooleanFlag ? flag.defaultValue : null,
    negatable: flag is BooleanFlag ? flag.negatable : null,
    hidden: flag.hidden,
    description: flag.description,
  );
  static RegistryOption _optionRecord(
    InputDefinition input,
    CommandRegistry registry,
  ) {
    final choice = input is ChoiceValidated
        ? (input as ChoiceValidated).choices.cast<Enum>()
        : null;
    final range = input is NumericValueRangeValidated
        ? (input as NumericValueRangeValidated).range
        : null;
    return (
      name: input.name,
      short: _shortOf(input),
      required: input is Option ? input.isRequired : false,
      hidden: input is Option ? input.hidden : false,
      description: input.description,
      valueType: valueKindOf(input).wireName,
      allowedSchemes: _schemeSnapshot(input),
      suffixes: input is FilePathValidated
          ? List.unmodifiable((input as FilePathValidated).suffixes)
          : null,
      repeatable:
          input is RepeatableOptionDefinition || input is RepeatablePairOption
          ? true
          : null,
      unique: input is RepeatableOptionDefinition && input.unique ? true : null,
      choices: choice == null
          ? null
          : List.unmodifiable(choice.map(choiceSpelling)),
      defaultValue: switch (input) {
        DefaultValue(:final defaultValue) => _defaultText(defaultValue),
        _ => null,
      },
      pattern: input is RegExpValidated
          ? (input as RegExpValidated).regex.pattern
          : null,
      min: range?.min,
      max: range?.max,
      step: input is NumericStepValidated
          ? (input as NumericStepValidated).step
          : null,
      pairedOptions: input is PairOption
          ? List.unmodifiable([
              for (final group in registry.pairedOptionGroups)
                if (group.options.contains(input))
                  ...group.options.map((item) => item.name),
            ])
          : null,
    );
  }

  static List<String>? _schemeSnapshot(InputDefinition input) {
    if (input is! UrlValidated) return null;
    final schemes = (input as UrlValidated).allowedSchemes;
    return schemes == null ? null : List.unmodifiable(schemes);
  }

  static String _defaultText(Object? value) => switch (value) {
    Enum value => choiceSpelling(value),
    List<Object?> values => values.map(_defaultText).join(','),
    _ => value.toString(),
  };

  static RegistryPositional _positionalRecord(
    Positional<Object?> input,
    bool required,
  ) {
    final choices = input is ChoiceValidated
        ? (input as ChoiceValidated).choices.cast<Enum>()
        : null;
    return (
      name: input.name,
      required: required,
      description: input.description,
      choices: choices == null
          ? null
          : List.unmodifiable(choices.map(choiceSpelling)),
      defaultValue: switch (input) {
        DefaultValue(:final defaultValue) => _defaultText(defaultValue),
        _ => null,
      },
      valueType: valueKindOf(input).wireName,
      allowedSchemes: _schemeSnapshot(input),
      suffixes: input is FilePathValidated
          ? List.unmodifiable((input as FilePathValidated).suffixes)
          : null,
      unique:
          input is PositionalUniqueness &&
              (input as PositionalUniqueness).unique
          ? true
          : null,
      repeatable: input is RepeatedPositionalDefinition ? true : null,
      max: input is RepeatedPositionalDefinition
          ? (input as RepeatedPositionalDefinition).max
          : null,
      range: input is NumericValueRangeValidated
          ? (input as NumericValueRangeValidated).range
          : null,
      step: input is NumericStepValidated
          ? (input as NumericStepValidated).step
          : null,
      pattern: input.regex.pattern,
    );
  }

  static RegistryVariadic _variadicRecord(Variadic input) {
    final choices = input is ChoiceVariadic ? input.choices : null;
    return (
      description: input.description,
      choices: choices == null
          ? null
          : List.unmodifiable(choices.map(choiceSpelling)),
      pattern: input is NormalVariadic ? input.regex.pattern : null,
    );
  }

  static RegistryAccessor _accessorRecord(AccessorOption input) =>
      switch (input) {
        AccessorListOption(:final hidden, :final options) =>
          RegistryAccessor.group(
            name: input.name,
            hidden: hidden,
            description: input.description,
            options: [for (final child in options) _accessorRecord(child)],
          ),
        AccessorPrimitiveOption() => RegistryAccessor.value(
          name: input.name,
          valueType: valueKindOf(input).wireName,
          required: input is RequiredInput,
          description: input.description,
          choices: input is ChoiceValidated
              ? List.unmodifiable(
                  (input as ChoiceValidated).choices.cast<Enum>().map(
                    choiceSpelling,
                  ),
                )
              : null,
          defaultValue: input is DefaultValue
              ? _defaultText((input as DefaultValue).defaultValue)
              : null,
          pattern: input is RegExpValidated
              ? (input as RegExpValidated).regex.pattern
              : null,
          min: input is NumericValueRangeValidated
              ? (input as NumericValueRangeValidated).range?.min
              : null,
          max: input is NumericValueRangeValidated
              ? (input as NumericValueRangeValidated).range?.max
              : null,
          step: input is NumericStepValidated
              ? (input as NumericStepValidated).step
              : null,
        ),
      };
  static final _name = RegExp(
    r'^[A-Za-z][A-Za-z0-9]*(?:[-_][A-Za-z][A-Za-z0-9]*)*$',
  );
  static final _portablePageName = RegExp(r'^[A-Za-z0-9][A-Za-z0-9._-]*$');

  /// The name shape every command, alias, and input shares.
  ///
  /// A word leads with a letter and may carry digits, so `max-workers2` is a
  /// legal name. Words are separated by exactly one hyphen or underscore,
  /// which keeps `dry__run` and `2fast` out.
  static String _invalidName(String name, String kind) =>
      '$kind "$name" must be letter-led words of letters and digits '
      'separated by a single hyphen or underscore.';

  static void _validateDocumentation({
    required String owner,
    List<DocumentationExitStatus>? exitStatuses,
    List<DocumentationExample>? examples,
    List<DocumentationEnvironmentVariable>? environmentVariables,
    List<DocumentationFile>? files,
    List<DocumentationReference>? seeAlso,
    List<DocumentationSection>? additionalSections,
  }) {
    final statuses = <int>{};
    for (final entry in exitStatuses ?? const <DocumentationExitStatus>[]) {
      if (entry.status < 0 || entry.status > 255) {
        throw MambaRegistryError(
          'Exit status ${entry.status} for $owner must be between 0 and 255.',
        );
      }
      if (entry.description.trim().isEmpty) {
        throw MambaRegistryError(
          'Exit status ${entry.status} for $owner must have a description.',
        );
      }
      if (!statuses.add(entry.status)) {
        throw MambaRegistryError(
          'Exit status ${entry.status} for $owner is documented twice.',
        );
      }
    }
    final exampleLiterals = <String>{};
    for (final example in examples ?? const <DocumentationExample>[]) {
      if (example.literal.trim().isEmpty) {
        throw MambaRegistryError('An example for $owner must have a literal.');
      }
      if (example.description != null && example.description!.trim().isEmpty) {
        throw MambaRegistryError(
          'An example for $owner must have a meaningful description when supplied.',
        );
      }
      if (!exampleLiterals.add(example.literal)) {
        throw MambaRegistryError(
          'Example literal "${example.literal}" for $owner is documented twice.',
        );
      }
    }
    final environmentVariableNames = <String>{};
    final portableEnvironmentName = RegExp(r'^[A-Za-z_][A-Za-z0-9_]*$');
    for (final variable
        in environmentVariables ?? const <DocumentationEnvironmentVariable>[]) {
      if (!portableEnvironmentName.hasMatch(variable.name)) {
        throw MambaRegistryError(
          'Environment variable name "${variable.name}" for $owner is not a portable shell variable name.',
        );
      }
      if (variable.description.trim().isEmpty) {
        throw MambaRegistryError(
          'Environment variable "${variable.name}" for $owner must have a description.',
        );
      }
      if (!environmentVariableNames.add(variable.name)) {
        throw MambaRegistryError(
          'Environment variable "${variable.name}" for $owner is documented twice.',
        );
      }
    }
    final filePaths = <String>{};
    for (final file in files ?? const <DocumentationFile>[]) {
      if (file.path.trim().isEmpty ||
          file.path.contains('\n') ||
          file.path.contains('\r')) {
        throw MambaRegistryError(
          'A documented file for $owner must have a single-line path.',
        );
      }
      if (file.description.trim().isEmpty) {
        throw MambaRegistryError(
          'Documented file "${file.path}" for $owner must have a description.',
        );
      }
      if (!filePaths.add(file.path)) {
        throw MambaRegistryError(
          'File "${file.path}" for $owner is documented twice.',
        );
      }
    }
    String referenceKey(DocumentationReference reference) {
      switch (reference) {
        case ManualPageDocumentationReference manual:
          if (!_portablePageName.hasMatch(manual.name)) {
            throw MambaRegistryError(
              'Manual page reference "${manual.name}" for $owner is not a portable page name.',
            );
          }
          return 'manual:${manual.name}:${manual.section.number}';
        case UriDocumentationReference uriReference:
          final uri = uriReference.uri;
          if (uri.trim().isEmpty ||
              RegExp(r'\s').hasMatch(uri) ||
              Uri.tryParse(uri)?.hasScheme != true) {
            throw MambaRegistryError(
              'URI reference "$uri" for $owner must be an absolute URI.',
            );
          }
          final label = uriReference.label;
          if (label != null &&
              (label.trim().isEmpty ||
                  label.contains('\n') ||
                  label.contains('\r'))) {
            throw MambaRegistryError(
              'A URI reference label for $owner must be meaningful single-line text.',
            );
          }
          return 'uri:$uri';
      }
    }

    final referenceKeys = <String>{};
    for (final reference in seeAlso ?? const <DocumentationReference>[]) {
      if (!referenceKeys.add(referenceKey(reference))) {
        throw MambaRegistryError('A reference for $owner is documented twice.');
      }
    }
    const reservedAdditionalSectionTitles = {
      'NAME',
      'SYNOPSIS',
      'DESCRIPTION',
      'COMMANDS',
      'ARGUMENTS',
      'OPTIONS',
      'EXIT STATUS',
      'ENVIRONMENT',
      'FILES',
      'EXAMPLES',
      'SEE ALSO',
    };
    bool hasControlLineWhitespace(String value) => value.runes.any(
      (rune) =>
          const {0x0a, 0x0b, 0x0c, 0x0d, 0x85, 0x2028, 0x2029}.contains(rune),
    );
    void requireInlineText(String value, String role) {
      if (value.trim().isEmpty || hasControlLineWhitespace(value)) {
        throw MambaRegistryError(
          'A $role inline for $owner must be meaningful single-line text.',
        );
      }
    }

    void validateInline(DocumentationInline inline) {
      switch (inline) {
        case TextDocumentationInline text:
          requireInlineText(text.text, 'text');
        case EmphasisDocumentationInline emphasis:
          requireInlineText(emphasis.text, 'emphasis');
        case StrongDocumentationInline strong:
          requireInlineText(strong.text, 'strong');
        case LiteralDocumentationInline literal:
          requireInlineText(literal.text, 'literal');
        case HyperlinkDocumentationInline hyperlink:
          requireInlineText(hyperlink.label, 'hyperlink label');
          final uri = hyperlink.uri;
          if (uri.isEmpty ||
              RegExp(r'\s').hasMatch(uri) ||
              Uri.tryParse(uri)?.hasScheme != true) {
            throw MambaRegistryError(
              'A hyperlink URI for $owner must be an absolute URI.',
            );
          }
        case ManualPageDocumentationInline manual:
          if (!_portablePageName.hasMatch(manual.name)) {
            throw MambaRegistryError(
              'A manual page inline for $owner must use a portable page name.',
            );
          }
        case CommandDocumentationInline command:
          requireInlineText(command.name, 'command');
        case FlagDocumentationInline flag:
          requireInlineText(flag.spelling, 'flag');
        case ArgumentDocumentationInline argument:
          requireInlineText(argument.placeholder, 'argument');
        case PathDocumentationInline path:
          requireInlineText(path.path, 'path');
        case EnvironmentVariableDocumentationInline variable:
          if (!portableEnvironmentName.hasMatch(variable.name)) {
            throw MambaRegistryError(
              'An environment variable inline for $owner must use a portable shell variable name.',
            );
          }
      }
    }

    void validateBlock(
      DocumentationBlock block, [
      Set<DocumentationBlock>? activeBlocks,
    ]) {
      final active = activeBlocks ?? <DocumentationBlock>{};
      if (!active.add(block)) {
        throw MambaRegistryError(
          'Documentation blocks for $owner must not form a cycle.',
        );
      }
      try {
        void validateList(List<DocumentationListItem> items, String kind) {
          if (items.isEmpty) {
            throw MambaRegistryError(
              'A $kind documentation list for $owner must contain an item.',
            );
          }
          for (final item in items) {
            if (item.blocks.isEmpty) {
              throw MambaRegistryError(
                'A $kind documentation list item for $owner must contain a block.',
              );
            }
            for (final itemBlock in item.blocks) {
              validateBlock(itemBlock, active);
            }
          }
        }

        switch (block) {
          case ParagraphDocumentationBlock paragraph:
            if (paragraph.inlines.isEmpty) {
              throw MambaRegistryError(
                'A documentation paragraph for $owner must contain inline content.',
              );
            }
            for (final inline in paragraph.inlines) {
              validateInline(inline);
            }
          case LiteralDocumentationBlock literal:
            if (literal.literal.trim().isEmpty) {
              throw MambaRegistryError(
                'A documentation literal block for $owner must be meaningful.',
              );
            }
          case BulletListDocumentationBlock list:
            validateList(list.items, 'bullet');
          case NumberedListDocumentationBlock list:
            validateList(list.items, 'numbered');
        }
      } finally {
        active.remove(block);
      }
    }

    final sectionTitles = <String>{};
    for (final section
        in additionalSections ?? const <DocumentationSection>[]) {
      if (section.title.trim().isEmpty ||
          hasControlLineWhitespace(section.title)) {
        throw MambaRegistryError(
          'An additional section for $owner must have a meaningful single-line title.',
        );
      }
      if (reservedAdditionalSectionTitles.contains(
        section.title.trim().toUpperCase(),
      )) {
        throw MambaRegistryError(
          'Additional section "${section.title}" for $owner duplicates a generated manual section.',
        );
      }
      switch (section) {
        case LightweightDocumentationSection lightweight:
          if (lightweight.body.trim().isEmpty) {
            throw MambaRegistryError(
              'Additional section "${section.title}" for $owner must have a meaningful body.',
            );
          }
        case BlockDocumentationSection typed:
          if (typed.blocks.isEmpty) {
            throw MambaRegistryError(
              'Additional section "${section.title}" for $owner must contain at least one documentation block.',
            );
          }
          for (final block in typed.blocks) {
            validateBlock(block);
          }
      }
      if (!sectionTitles.add(section.title)) {
        throw MambaRegistryError(
          'Additional section "${section.title}" for $owner is documented twice.',
        );
      }
    }
  }

  static void _validateAuthoredPages(List<AuthoredManualPage>? pages) {
    final identities = <String>{};
    for (final page in pages ?? const <AuthoredManualPage>[]) {
      if (!_portablePageName.hasMatch(page.name)) {
        throw MambaRegistryError(
          'Authored manual page name "${page.name}" is not a portable page name.',
        );
      }
      if (page.shortDescription.trim().isEmpty) {
        throw MambaRegistryError(
          'Authored manual page "${page.name}" must have a description.',
        );
      }
      if (page.longDescription != null &&
          page.longDescription!.trim().isEmpty) {
        throw MambaRegistryError(
          'Authored manual page "${page.name}" must have a meaningful long description when supplied.',
        );
      }
      _validateDocumentation(
        owner: 'authored manual page "${page.name}"',
        examples: page.examples,
        environmentVariables: page.environmentVariables,
        files: page.files,
        seeAlso: page.seeAlso,
        additionalSections: page.additionalSections,
      );
      if (!identities.add('${page.name}:${page.section.number}')) {
        throw MambaRegistryError(
          'Authored manual page "${page.name}" in section ${page.section.number} is documented twice.',
        );
      }
    }
  }

  static void _validate(
    String name,
    String description, {
    List<DocumentationExitStatus>? exitStatuses,
    List<DocumentationExample>? examples,
    List<DocumentationEnvironmentVariable>? environmentVariables,
    List<DocumentationFile>? files,
    List<DocumentationReference>? seeAlso,
    List<DocumentationSection>? additionalSections,
    List<Flag<Object?>>? flags,
    List<Option<Object?>>? options,
    List<PairedOptionsDefinition>? paired,
    List<SelectedOptions>? selected,
    List<Flag<Object?>>? propagatedFlags,
    List<Option<Object?>>? propagatedOptions,
    Map<String, List<String>>? conflicts,
    List<AccessorListOption>? accessors,
    List<Positional<Object?>>? mandatory,
    List<Positional<Object?>>? discretionary,
    Variadic? variadic,
    List<Command>? commands,
  }) {
    if (!_name.hasMatch(name)) {
      throw MambaRegistryError(_invalidName(name, 'Command name'));
    }
    if (description.isEmpty) {
      throw MambaRegistryError('Command "$name" must have a description.');
    }
    _validateDocumentation(
      owner: 'command "$name"',
      exitStatuses: exitStatuses,
      examples: examples,
      environmentVariables: environmentVariables,
      files: files,
      seeAlso: seeAlso,
      additionalSections: additionalSections,
    );
    if ((paired ?? const <PairedOptionsDefinition>[]).any(
          (group) => group.options.isEmpty,
        ) ||
        (selected ?? const <SelectedOptions>[]).any(
          (group) => group.options.isEmpty,
        )) {
      throw MambaRegistryError(
        'Option groups must contain at least one member.',
      );
    }
    final inputs = [
      ...?flags,
      ...?options,
      ...?propagatedFlags,
      ...?propagatedOptions,
      for (final group in paired ?? const <PairedOptionsDefinition>[])
        ...group.options,
      for (final group in selected ?? const <SelectedOptions>[])
        ...group.options,
    ];
    final names = <String>{};
    final shorts = <String, InputDefinition>{};
    for (final input in inputs) {
      if (!_name.hasMatch(input.name)) {
        throw MambaRegistryError(_invalidName(input.name, 'Input name'));
      }
      _rejectReservedSpelling(input);
      if (!names.add(input.name)) {
        throw MambaRegistryError('Input --${input.name} is registered twice.');
      }
      final short = _shortOf(input);
      if (short == null) continue;
      if (!RegExp(r'^[A-Za-z0-9]$').hasMatch(short)) {
        throw MambaRegistryError(
          'Short alias $short for ${input.name} must be one ASCII letter or digit without a dash.',
        );
      }
      final previous = shorts[short];
      if (previous != null) {
        throw MambaRegistryError(
          'Short alias -$short is used by both ${previous.name} and ${input.name}.',
        );
      }
      shorts[short] = input;
    }
    final commandNames = <String>{};
    for (final command in commands ?? const <Command>[]) {
      if (!_name.hasMatch(command.name)) {
        throw MambaRegistryError(_invalidName(command.name, 'Command name'));
      }
      if (!commandNames.add(command.name)) {
        throw MambaRegistryError(
          'Command ${command.name} is registered twice.',
        );
      }
      for (final alias in command.aliases ?? const <Alias>[]) {
        if (!_name.hasMatch(alias.name)) {
          throw MambaRegistryError(_invalidName(alias.name, 'Command alias'));
        }
        if (!commandNames.add(alias.name)) {
          throw MambaRegistryError(
            'Alias ${alias.name} for ${command.name} is registered twice.',
          );
        }
      }
    }
    if (variadic is ChoiceVariadic) {
      final spellings = variadic.choices.map(choiceSpelling).toList();
      if (spellings.isEmpty || spellings.toSet().length != spellings.length) {
        throw MambaRegistryError(
          'Variadic choices must have nonempty, unique offered entries.',
        );
      }
    }
    final leaves = <AccessorPrimitiveOption<Object?>>{};
    void visit(AccessorOption input) {
      if (!_name.hasMatch(input.name)) {
        throw MambaRegistryError(_invalidName(input.name, 'Accessor name'));
      }
      if (input is AccessorPrimitiveOption && !leaves.add(input)) {
        throw MambaRegistryError(
          'Accessor leaf ${input.name} is reused in multiple paths.',
        );
      }
      if (input is AccessorListOption) {
        final level = <String>{};
        for (final child in input.options) {
          if (!level.add(child.name)) {
            throw MambaRegistryError('Duplicate accessor ${child.name}');
          }
          visit(child);
        }
      }
    }

    final accessorNames = <String>{};
    for (final accessor in accessors ?? const <AccessorListOption>[]) {
      if (!accessorNames.add(accessor.name)) {
        throw MambaRegistryError('Duplicate accessor ${accessor.name}');
      }
      visit(accessor);
    }
    void validateChoices(InputDefinition input) {
      if (input is ChoiceValidated) {
        final choices = (input as ChoiceValidated).choices.cast<Enum>();
        if (choices.isEmpty) {
          throw MambaRegistryError(
            'Choices for ${input.name} must not be empty.',
          );
        }
        if (choices.map(choiceSpelling).toSet().length != choices.length) {
          throw MambaRegistryError(
            'Offered choice spellings for ${input.name} must be unique.',
          );
        }
        final defaultValue = switch (input) {
          DefaultValue(:final defaultValue) => defaultValue,
          _ => null,
        };
        final defaultsAreRegistered = switch (defaultValue) {
          null => true,
          List<Enum> values => values.every(choices.contains),
          Enum value => choices.contains(value),
          _ => false,
        };
        if (input is RepeatableOptionDefinition &&
            input.unique &&
            defaultValue is List &&
            defaultValue.toSet().length != defaultValue.length) {
          throw MambaRegistryError(
            'Unique defaults for ${input.name} must not repeat a choice.',
          );
        }
        if (!defaultsAreRegistered) {
          throw MambaRegistryError(
            'Every default must be a registered choice for ${input.name}.',
          );
        }
      }
      if (input is AccessorListOption) {
        for (final child in input.options) {
          validateChoices(child);
        }
      }
    }

    for (final input in [
      ...?options,
      ...?propagatedOptions,
      ...?mandatory,
      ...?discretionary,
      ...?accessors,
      for (final group in paired ?? const <PairedOptionsDefinition>[])
        ...group.options,
      for (final group in selected ?? const <SelectedOptions>[])
        ...group.options,
    ]) {
      validateChoices(input);
    }
    for (final positional in [...?mandatory, ...?discretionary]) {
      if (positional is! RepeatedPositionalDefinition) continue;
      final repeated = positional as RepeatedPositionalDefinition;
      if (repeated.max <= 0) {
        throw MambaRegistryError.value(repeated.max, 'max', 'must be positive');
      }
      if (positional is! DefaultValue) continue;
      final defaults = (positional as DefaultValue).defaultValue;
      if (defaults is List && defaults.length > repeated.max) {
        throw MambaRegistryError(
          'Default for ${repeated.name} declares ${defaults.length} values but holds at most ${repeated.max}.',
        );
      }
    }
    void validateNumeric(InputDefinition input) {
      if (input is UrlValidated) {
        final schemes = (input as UrlValidated).allowedSchemes;
        if (schemes != null &&
            (schemes.isEmpty ||
                schemes.any(
                  (scheme) => !validation.isValidUrlScheme(scheme),
                ))) {
          throw MambaRegistryError(
            'URL allowedSchemes for ${input.name} must be nonempty valid scheme names.',
          );
        }
      }
      if (input is FilePathValidated &&
          (input as FilePathValidated).suffixes.any(
            (suffix) => !validation.isValidFileSuffix(suffix),
          )) {
        throw MambaRegistryError(
          'Suffix filters for ${input.name} must start with a leading dot followed by a nonempty literal suffix using letters, digits, dots, underscores, plus or minus.',
        );
      }
      if (input is NumericValueRangeValidated) {
        final range = (input as NumericValueRangeValidated).range;
        if ((range?.min != null && !range!.min!.isFinite) ||
            (range?.max != null && !range!.max!.isFinite)) {
          throw MambaRegistryError('Bounds must be finite for ${input.name}.');
        }
        if (range?.min != null &&
            range?.max != null &&
            range!.min! > range.max!) {
          throw MambaRegistryError(
            'Minimum must not exceed maximum for ${input.name}.',
          );
        }
      }
      if (input is NumericStepValidated) {
        final stepped = input as NumericStepValidated;
        final step = stepped.step;
        if (step != null) {
          if (!step.isFinite || step <= 0) {
            throw MambaRegistryError(
              'Step must be finite and positive for ${input.name}.',
            );
          }
          final range = (input as NumericValueRangeValidated).range;
          if (range?.min == null || range?.max == null) {
            throw MambaRegistryError(
              'Stepped doubles require both finite bounds for ${input.name}.',
            );
          }
        }
      }
      if (input is DefaultValue) {
        final defaulted = input as DefaultValue;
        final defaults = defaulted.defaultValue is List
            ? defaulted.defaultValue as List
            : [defaulted.defaultValue];
        if ((input is PathValidated ||
                input is UrlValidated ||
                input is NumericValueRangeValidated) &&
            ((input is RepeatableOptionDefinition && input.unique) ||
                (input is PositionalUniqueness &&
                    (input as PositionalUniqueness).unique)) &&
            defaults.toSet().length != defaults.length) {
          throw MambaRegistryError(
            'Unique defaults for ${input.name} must not repeat a value.',
          );
        }
        for (final value in defaults) {
          if (input is UrlValidated &&
              value is UrlValue &&
              !validation.acceptsUrlScheme(
                (input as UrlValidated).allowedSchemes,
                value.uri.scheme,
              )) {
            throw MambaRegistryError(
              'Default URL scheme is not allowed for ${input.name}.',
            );
          }
          if (value is num && !value.isFinite) {
            throw MambaRegistryError(
              'Default must be finite for ${input.name}.',
            );
          }
          if (input is RegExpValidated &&
              input is! ChoiceValidated &&
              input is! NumericValueRangeValidated &&
              input is! UrlValidated &&
              (value is! String ||
                  !validation.matchesEntireValue(
                    (input as RegExpValidated).regex,
                    value,
                  ))) {
            throw MambaRegistryError(
              input is PathValidated
                  ? 'Default path is invalid for ${input.name}.'
                  : 'Default value is invalid for ${input.name}.',
            );
          }
          if (input is FilePathValidated &&
              value is String &&
              !validation.acceptsFileSuffix(
                (input as FilePathValidated).suffixes,
                value,
              )) {
            throw MambaRegistryError(
              'Default path does not match the suffixes for ${input.name}.',
            );
          }
          if (input is NumericStepValidated &&
              input is NumericValueRangeValidated &&
              value is num) {
            final stepped = input as NumericStepValidated;
            final range = (input as NumericValueRangeValidated).range;
            if (stepped.step != null &&
                range?.min != null &&
                !validation.followsNumericStep(
                  value,
                  range!.min!,
                  stepped.step!,
                )) {
              throw MambaRegistryError(
                'Default value does not follow the step for ${input.name}.',
              );
            }
          }
          if (input is NumericValueRangeValidated && value is num) {
            final range = (input as NumericValueRangeValidated).range;
            final min = range?.min;
            final max = range?.max;
            if ((min != null && value < min) || (max != null && value > max)) {
              throw MambaRegistryError(
                'Default value is outside the range for ${input.name}.',
              );
            }
          }
        }
      }
      if (input is AccessorListOption) {
        for (final child in input.options) {
          validateNumeric(child);
        }
      }
    }

    for (final input in [
      ...?options,
      ...?propagatedOptions,
      ...?mandatory,
      ...?discretionary,
      ...?accessors,
      for (final group in paired ?? const <PairedOptionsDefinition>[])
        ...group.options,
      for (final group in selected ?? const <SelectedOptions>[])
        ...group.options,
    ]) {
      validateNumeric(input);
    }
  }
}
