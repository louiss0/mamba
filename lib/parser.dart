import 'package:mamba/command.dart';
import 'package:mamba/errors.dart';
import 'package:mamba/registry.dart';
import 'package:mamba/src/input_validation.dart' as validation;
import 'package:mamba/src/invocation_syntax.dart';
import 'package:mamba/src/suggestion.dart' as suggestion;
import 'package:mamba/src/choice_spelling.dart';

/// A recoverable rejection of command-line syntax or supplied input values.
class MambaParseException extends MambaException {
  new(super.message, {super.exitCode});
}

/// One parsed invocation: canonical command path, typed reader, and raw trailing args.
///
/// The positional fields are the path excluding the application name, an
/// invocation-bound [ValueOf], and an immutable list after the first `--`.
/// Trailing strings do not satisfy positional declarations. Named `help` and
/// `version` fields identify the built-in help/version flags, implemented as
/// parser controls rather than registered input handles.
///
/// Control requests bypass some validation and defaults; an unsupplied non-null
/// handle may not be readable. See [Parser.parse] and [ValueOf].
typedef ParsedArguments = (
  List<String> command,
  ValueOf valueOf,
  List<String> args, {
  bool help,
  bool version,
});

final class _ResolvedInvocation(
  final CommandResolution commands,
  final Map<int, InvocationSupply> supplies,
);

/// A parser for already-tokenized arguments, without command execution or I/O.
///
/// Construct a validated [CommandRegistry] first. Parse results retain input
/// identity: read them using the same declarations that built the registry.
final class Parser {
  /// Uses an existing, validated command tree for parsing and resolution.
  new(this._registry);
  final CommandRegistry _registry;

  static const _helpName = 'help';
  static const _helpShort = 'h';
  static const _versionName = 'version';
  static const _versionShort = 'v';

  /// Built-in help/version flag metadata advertised by help and completions.
  ///
  /// These flags are automatic parser controls, not registered declarations.
  /// Prepared flags such as verbosity and dry-run are not included here; an
  /// application must explicitly register their declaration handles.
  static const List<RegistryFlag> controlFlags = [
    (
      name: _helpName,
      short: _helpShort,
      defaultValue: false,
      negatable: false,
      hidden: false,
      description: 'Show this help message.',
    ),
    (
      name: _versionName,
      short: _versionShort,
      defaultValue: false,
      negatable: false,
      hidden: false,
      description: 'Show the application version.',
    ),
  ];

  /// Whether [token] is exactly `--help` or `-h`.
  static bool isHelp(String token) => InvocationSyntax.isHelp(token);

  /// Whether [token] is exactly `--version` or `-v`.
  static bool isVersion(String token) => InvocationSyntax.isVersion(token);

  /// Whether [token] names or contains a help/version control spelling.
  ///
  /// This lexical check does not validate a short bundle or establish whether
  /// another input owns the token as a value. Use [parse] for actual validation.
  static bool isControl(String token) => InvocationSyntax.isControl(token);

  /// Resolves command tokens while skipping values owned by applicable inputs.
  ///
  /// [args] excludes the application name. Resolution stops at the first `--`
  /// or control token. [defaultTarget] optionally supplies a scope whose input
  /// syntax also owns values, without changing the explicit command path.
  /// Future propagated inputs are considered only along explicit command paths.
  /// A unique structural interpretation is accepted; multiple interpretations
  /// throw [MambaParseException] with group-first guidance, before content checks.
  /// Unknown ordinary tokens are left for [parse] to validate.
  CommandResolution resolveCommandPath(
    List<String> args, {
    CommandRegistry Function(CommandRegistry)? defaultTarget,
  }) => _resolveInvocation(args, defaultTarget: defaultTarget).commands;

  _ResolvedInvocation _resolveInvocation(
    List<String> args, {
    CommandRegistry Function(CommandRegistry)? defaultTarget,
  }) {
    // Each explicit endpoint fixes which future propagated inputs may own
    // syntax. Supply is deterministic within that route; no content is parsed.
    final interpretations = <_ResolvedInvocation>[];
    void visit(CommandRegistry target) {
      final result = _interpret(args, target, defaultTarget: defaultTarget);
      if (result != null) interpretations.add(result);
      for (final child in target.commandRegistries) {
        visit(child);
      }
    }

    visit(_registry);
    if (interpretations.length > 1) {
      throw MambaParseException(
        'Ambiguous propagated input before a group: more than one structural '
        'interpretation is possible. Name the group first, before its inputs.',
      );
    }
    if (interpretations.isNotEmpty) return interpretations.single;
    // Preserve ordinary syntax diagnostics when there is no valid lookahead.
    return _resolveWithoutLookahead(args, defaultTarget: defaultTarget);
  }

  _ResolvedInvocation? _interpret(
    List<String> args,
    CommandRegistry target, {
    CommandRegistry Function(CommandRegistry)? defaultTarget,
  }) {
    var scope = _registry;
    final effective = defaultTarget?.call(target) ?? target;
    final selectedTokens = <SelectedCommandToken>[];
    final indices = <int>{};
    final values = <int>{};
    final supplies = <int, InvocationSupply>{};
    var positionalCount = 0;
    var control = false;
    for (var index = 0; index < args.length; index++) {
      final token = args[index];
      if (token == '--' || isControl(token)) {
        control = isControl(token);
        break;
      }
      var supply = InvocationSupply.before(scope, target, effective);
      if (!supply.recognizes(token) && defaultTarget != null) {
        supply = InvocationSupply.at(defaultTarget(scope));
      }
      final next = index + 1 < args.length ? args[index + 1] : null;
      final length = supply.tokenLength(token, next: next);
      if (length != null) {
        if (!supply.acceptedBy(effective, token)) return null;
        supplies[index] = supply;
        if (length == 2 && index + 1 < args.length) values.add(index + 1);
        index += length - 1;
        continue;
      }
      final child = scope.commandRegistries
          .where(
            (child) =>
                child.name == token ||
                child.commandAliases?.any((alias) => alias.name == token) ==
                    true,
          )
          .firstOrNull;
      if (child != null) {
        final depth = scope.relativePath.length;
        if (depth >= target.relativePath.length ||
            child.name != target.relativePath[depth]) {
          return null;
        }
        scope = child;
        indices.add(index);
        selectedTokens.add(_selectedCommandToken(child, index, token));
      } else {
        if (token.startsWith('-') &&
            token != '-' &&
            !_isNumericPositionalCandidate(effective, token)) {
          return null;
        }
        if (identical(scope, _registry) && token == _registry.name) return null;
        positionalCount++;
      }
    }
    if (!identical(scope, target)) return null;
    if (!control) {
      // Every ordinary token must have a positional slot. Missing required
      // inputs and all content/default validation belong to parse, not routing.
      final slots =
          <Positional<Object?>>[
            ...effective.mandatoryPositionals,
            ...effective.discretionaryPositionals,
          ].fold<int>(
            0,
            (sum, input) =>
                sum +
                (input is RepeatedPositionalDefinition
                    ? (input as RepeatedPositionalDefinition).max
                    : 1),
          );
      if (positionalCount > slots) return null;
    }
    return _ResolvedInvocation(
      CommandResolution(
        registry: target,
        path: List.unmodifiable(target.relativePath),
        tokenIndices: Set.unmodifiable(indices),
        valueTokenIndices: Set.unmodifiable(values),
        selectedTokens: selectedTokens,
      ),
      supplies,
    );
  }

  _ResolvedInvocation _resolveWithoutLookahead(
    List<String> args, {
    CommandRegistry Function(CommandRegistry)? defaultTarget,
  }) {
    var registry = _registry;
    final path = <CommandRegistry>[];
    final indices = <int>{};
    final values = <int>{};
    final supplies = <int, InvocationSupply>{};
    final selectedTokens = <SelectedCommandToken>[];
    for (var index = 0; index < args.length; index++) {
      final token = args[index];
      if (token == '--' || isControl(token)) break;
      final next = index + 1 < args.length ? args[index + 1] : null;
      var supply = InvocationSupply.at(registry);
      var ownedLength = supply.tokenLength(token, next: next);
      if (ownedLength == null && defaultTarget != null) {
        supply = InvocationSupply.at(defaultTarget(registry));
        ownedLength = supply.tokenLength(token, next: next);
      }
      if (ownedLength != null) {
        supplies[index] = supply;
        if (ownedLength == 2 && index + 1 < args.length) values.add(index + 1);
        index += ownedLength - 1;
        continue;
      }
      final child = registry.commandRegistries
          .where(
            (candidate) =>
                candidate.name == token ||
                candidate.commandAliases?.any((alias) => alias.name == token) ==
                    true,
          )
          .firstOrNull;
      if (child != null) {
        registry = child;
        path.add(child);
        indices.add(index);
        selectedTokens.add(_selectedCommandToken(child, index, token));
        continue;
      }
      if (path.isEmpty && token == _registry.name) {
        throw MambaApplicationNameException(_registry.name);
      }
    }
    return _ResolvedInvocation(
      CommandResolution(
        registry: registry,
        path: List.unmodifiable(path.map((item) => item.name)),
        tokenIndices: indices,
        valueTokenIndices: values,
        selectedTokens: selectedTokens,
      ),
      supplies,
    );
  }

  SelectedCommandToken _selectedCommandToken(
    CommandRegistry child,
    int index,
    String token,
  ) => SelectedCommandToken(
    index,
    token,
    child.fullPath,
    alias: child.commandAliases
        ?.where((alias) => alias.name == token)
        .firstOrNull,
  );

  /// The explicitly resolved registry for [args], without default dispatch.
  CommandRegistry registryForArguments(List<String> args) =>
      resolveCommandPath(args).registry;

  /// The number of tokens owned by a declared input or built-in flag control.
  ///
  /// Returns `null` for unrecognized syntax, 1 for inline values and switches,
  /// or 2 for a separate-value option. [next] determines separate-value ownership
  /// when available. A missing next token still returns 2 for an option; this
  /// helper does not validate that supply is complete or content is acceptable.
  static int? registeredInputTokenLength(
    CommandRegistry registry,
    String token, {
    String? next,
  }) => InvocationSyntax.tokenLength(registry, token, next: next);

  /// Reads [tokens] against the resolved registry and returns typed values.
  ///
  /// A `--help` or `--version` token ends validation for everything after it:
  /// the remaining tokens are skipped rather than rejected, so
  /// `--typo --help` fails while `--help --typo` succeeds. This is deliberate —
  /// an invocation that is only asking for help is answered, not corrected —
  /// but it does mean validation depends on argument order. Entire short bundles
  /// are still validated, so `-hx` does not suppress an unknown `x`.
  ///
  /// [tokens] excludes the application name and is not shell-split here.
  /// [defaultPath] selects a canonical path relative to the root; [defaultTarget]
  /// lets resolution recognize inputs owned by a default scope. Neither invokes
  /// commands or hooks. The first `--` starts a separate raw trailing list.
  ///
  /// Throws [MambaParseException] for invalid syntax, missing required input, or
  /// failed content/relationship validation, and [MambaApplicationNameException]
  /// when the root application name is supplied as a command. Invalid low-level
  /// paths can raise registry lookup errors.
  ///
  /// On help/version requests, required, relationship, positional, and trailing
  /// validation and some defaults are bypassed. Do not assume every non-null
  /// handle can be read from such a result; [ValueOf] may throw [StateError].
  ParsedArguments parse(
    List<String> tokens, {
    List<String>? defaultPath,
    CommandRegistry Function(CommandRegistry)? defaultTarget,
  }) {
    final invocation = _resolveInvocation(tokens, defaultTarget: defaultTarget);
    final resolution = invocation.commands;
    final commandPath = defaultPath ?? resolution.path;
    final registry = defaultPath == null
        ? resolution.registry
        : _registry.descendant(defaultPath);
    final values = <Object, Object?>{};
    final flagPolarities = <BooleanFlag, Set<bool>>{};
    final positionals = <String>[];
    final trailing = <String>[];
    var help = false;
    var version = false;
    final consumed = <int>{};
    final optionInputs = InvocationSyntax.options(registry);
    var explicitScope = _registry;
    var commandDepth = 0;
    // Positionals are command-local unnamed inputs, so the same placement rule
    // as named inputs applies: none of them belong before the command path.
    final lastCommandIndex = resolution.tokenIndices.fold<int>(
      -1,
      (last, tokenIndex) => tokenIndex > last ? tokenIndex : last,
    );
    for (var index = 0; index < tokens.length; index++) {
      if (resolution.tokenIndices.contains(index)) {
        explicitScope = explicitScope.descendant([
          resolution.path[commandDepth++],
        ]);
        continue;
      }
      if (consumed.contains(index)) continue;
      final token = tokens[index];
      if (token == '--') {
        trailing.addAll(tokens.skip(index + 1));
        break;
      }
      if (isHelp(token)) {
        help = true;
        continue;
      }
      if (isVersion(token)) {
        version = true;
        continue;
      }
      if ((help || version) && !isControl(token)) continue;
      final availableScope =
          defaultTarget?.call(explicitScope) ??
          (identical(explicitScope, resolution.registry)
              ? registry
              : explicitScope);
      final supplyScope =
          invocation.supplies[index] ??
          InvocationSupply.at(
            InvocationSyntax.recognizes(explicitScope, token)
                ? explicitScope
                : availableScope,
          );
      if (InvocationSyntax.recognizes(registry, token) &&
          !supplyScope.acceptedBy(registry, token)) {
        throw MambaParseException(
          'Input $token must follow its command; name the command first.',
        );
      }
      if (token.startsWith('--') && token.length > 2) {
        final (name, inline) = InvocationSyntax.split(token.substring(2));
        if (name == _helpName || name == _versionName) {
          throw MambaParseException('Flag --$name does not accept a value');
        }
        final accessor = InvocationSyntax.accessorFor(
          name,
          registry.applicableAccessors,
        );
        if (accessor != null) {
          values[accessor] = _parseValue(
            accessor,
            _takeValue(tokens, index, consumed, name, inline, supplyScope),
            path: name,
          );
          continue;
        }
        final input = optionInputs
            .where((item) => item.name == name)
            .firstOrNull;
        if (input != null) {
          _put(
            values,
            input,
            _parseValue(
              input,
              _takeValue(tokens, index, consumed, name, inline, supplyScope),
            ),
          );
          continue;
        }
        final flag =
            registry.applicableFlags
                .where((item) => item.name == name)
                .firstOrNull ??
            registry.applicableFlags
                .where(
                  (item) =>
                      item is BooleanFlag &&
                      item.negatable &&
                      name == 'no-${item.name}',
                )
                .firstOrNull;
        if (flag == null) {
          throw _unknownInput(registry, name);
        }
        if (inline != null) {
          throw MambaParseException('Flag --$name does not accept a value');
        }
        if (flag is BooleanFlag) {
          final positive = name != 'no-${flag.name}';
          (flagPolarities[flag] ??= {}).add(positive);
          values[flag] = positive;
        } else if (flag is CountFlag) {
          values[flag] = ((values[flag] as int?) ?? 0) + 1;
        }
        continue;
      }
      if (token.startsWith('-') &&
          _isNumericPositionalCandidate(registry, token)) {
        if (index < lastCommandIndex) {
          throw _misplacedPositional(token);
        }
        positionals.add(token);
        continue;
      }
      if (token.startsWith('-') && token.length > 1) {
        final (short, inline) = InvocationSyntax.split(token.substring(1));
        if (short.isEmpty) {
          throw MambaParseException(
            'An attached value requires a short option name.',
          );
        }
        final letters = short.split('');
        for (final (letterIndex, letter) in letters.indexed) {
          final input = optionInputs
              .where((item) => InvocationSyntax.shortOf(item) == letter)
              .firstOrNull;
          if (input != null) {
            if (!InvocationSyntax.supportsBundleValue(
              letterIndex,
              letters.length,
              inline,
            )) {
              throw MambaParseException(
                'A bundled value option must be final; use separate or equals-attached supply.',
              );
            }
            _put(
              values,
              input,
              _parseValue(
                input,
                _takeValue(
                  tokens,
                  index,
                  consumed,
                  input.name,
                  inline,
                  supplyScope,
                ),
              ),
            );
            continue;
          }
          if (letterIndex == letters.length - 1 && inline != null) {
            throw MambaParseException('Flag -$letter does not accept a value');
          }
          if (letter == _helpShort) {
            help = true;
            continue;
          }
          if (letter == _versionShort) {
            version = true;
            continue;
          }
          final flag = registry.applicableFlags
              .where((item) => item.short == letter)
              .firstOrNull;
          if (flag == null) {
            throw MambaParseException(
              '"-$letter" isn\'t a registered short flag or option.'
              '${_shortInventory(registry)}',
            );
          }
          if (flag is BooleanFlag) {
            (flagPolarities[flag] ??= {}).add(true);
            values[flag] = true;
          }
          if (flag is CountFlag) {
            values[flag] = ((values[flag] as int?) ?? 0) + 1;
          }
        }
        continue;
      }
      if (index < lastCommandIndex) {
        throw _misplacedPositional(token);
      }
      positionals.add(token);
    }
    if (!help && !version) {
      final occurrences = values.keys.toSet();
      _addDefaults(registry, values);
      _validateRequired(registry, values);
      _validateConflicts(registry, occurrences, flagPolarities);
      _validateGroups(registry, values);
      _parsePositionals(registry, positionals, values);
      _validateVariadic(registry.variadic, trailing);
    }
    for (final flag in registry.applicableFlags) {
      if (flag is BooleanFlag) {
        values.putIfAbsent(flag, () => flag.defaultValue);
      }
      if (flag is CountFlag) values.putIfAbsent(flag, () => 0);
    }
    _addAccessorMaps(registry, values);
    for (final entry in registry.inputLineage.entries) {
      if (values.containsKey(entry.value)) {
        values[entry.key] = values[entry.value];
      }
    }
    return (
      commandPath,
      _valueReader(values, _knownInputs(registry)),
      List.unmodifiable(trailing),
      help: help,
      version: version,
    );
  }

  // Ownership is lexical, independent of range, step and content validation.
  // Once collected, a token is allocated structurally like every positional.
  bool _isNumericPositionalCandidate(CommandRegistry registry, String token) {
    final declarations = [
      ...registry.mandatoryPositionals,
      ...registry.discretionaryPositionals,
    ];
    return declarations.any(
      (input) => switch (valueKindOf(input)) {
        RegistryValueKind.integer => _matches(AccessorIntOption.syntax, token),
        RegistryValueKind.decimal => _matches(
          AccessorDoubleOption.syntax,
          token,
        ),
        _ => false,
      },
    );
  }

  ValueOf _valueReader(Map<Object, Object?> values, Iterable<Object> known) {
    final snapshot = Map<Object, Object?>.unmodifiable(values);
    final handles = Set<Object>.unmodifiable(known);

    T valueOf<T>(ParsedValue<T> input) {
      if (!handles.contains(input)) {
        throw StateError('Unknown parsed input declaration.');
      }
      if (!snapshot.containsKey(input) && null is! T) {
        throw StateError('Parser omitted a non-null input value.');
      }
      return snapshot[input] as T;
    }

    return valueOf;
  }

  String _takeValue(
    List<String> tokens,
    int index,
    Set<int> consumed,
    String name,
    String? inline,
    InvocationSupply supply,
  ) {
    if (inline != null) return inline;
    if (index + 1 >= tokens.length) {
      throw MambaParseException('Option --$name requires a value');
    }
    final value = tokens[index + 1];
    if (!supply.ownsSeparateValue(value)) {
      throw MambaParseException(
        'Option --$name requires a value; use --$name=$value for a literal value.',
      );
    }
    consumed.add(index + 1);
    return value;
  }

  void _put(Map<Object, Object?> values, InputDefinition input, Object value) {
    void appendPairValue<T>(RepeatablePairOption<T> option) {
      final existing = values[option] as List<T>?;
      values[option] = List<T>.unmodifiable([...?existing, value as T]);
    }

    switch (input) {
      case RepeatableOptionDefinition():
        final existing = values[input] as List?;
        if (input.unique && existing?.contains(value) == true) {
          throw MambaParseException(
            value is Enum
                ? 'Option --${input.name} accepts each choice once; ${choiceSpelling(value)} was provided more than once.'
                : 'Option --${input.name} accepts each value once; a duplicate was provided.',
          );
        }
        values[input] = input.appendValue(value, existing);
      case RepeatablePairStringOption():
        appendPairValue<String>(input);
      case RepeatablePairIntOption():
        appendPairValue<int>(input);
      case RepeatablePairDoubleOption():
        appendPairValue<double>(input);
      default:
        if (input is PairOption && values.containsKey(input)) {
          throw MambaParseException(
            'Selected option --${input.name} was provided more than once.',
          );
        }
        values[input] = value;
    }
  }

  Object _parseValue(InputDefinition input, String value, {String? path}) {
    final name = input is Positional ? input.name : '--${path ?? input.name}';
    _validateRegex(input, value, name);
    return switch (valueKindOf(input)) {
      RegistryValueKind.file ||
      RegistryValueKind.folder ||
      RegistryValueKind.path ||
      RegistryValueKind.string => value,
      RegistryValueKind.url => _url(input, value, name),
      RegistryValueKind.integer => _integer(input, value, name),
      RegistryValueKind.decimal => _double(input, value, name),
      RegistryValueKind.choice => _choice(
        input as ChoiceValidated,
        value,
        name,
      ),
    };
  }

  UrlValue _url(InputDefinition input, String value, String name) {
    try {
      final parsed = UrlValue.parse(value);
      if (!validation.acceptsUrlScheme(
        (input as UrlValidated).allowedSchemes,
        parsed.uri.scheme,
      )) {
        throw const FormatException('Disallowed URL scheme.');
      }
      return parsed;
    } on FormatException {
      throw MambaParseException('Invalid URL for $name.');
    }
  }

  // Regex metadata is independent of value kind: every declaration carrying it
  // is checked before typed conversion. Declarations never execute validation.
  void _validateRegex(InputDefinition input, String value, String name) {
    if (_acceptsRegex(input, value)) return;
    if (input is PathValidated) {
      throw MambaParseException('Invalid path for $name.');
    }
    if (input is Positional) {
      throw MambaParseException("'$value' is not an accepted value for $name.");
    }
    throw MambaParseException("Option $name does not accept '$value'.");
  }

  bool _acceptsRegex(Object input, String value) =>
      (input is! RegExpValidated || _matches(input.regex, value)) &&
      (input is! FilePathValidated ||
          validation.acceptsFileSuffix(input.suffixes, value));

  int _integer(InputDefinition input, String value, String name) {
    final parsed = int.tryParse(value);
    if (parsed == null || !_matches(AccessorIntOption.syntax, value)) {
      throw MambaParseException(
        'Invalid int value for $name: must be a signed decimal integer',
      );
    }
    _range(input, parsed, name);
    return parsed;
  }

  double _double(InputDefinition input, String value, String name) {
    final parsed = double.tryParse(value);
    if (parsed == null ||
        !parsed.isFinite ||
        !_matches(AccessorDoubleOption.syntax, value)) {
      throw MambaParseException(
        'Invalid double value for $name: must be a signed decimal number',
      );
    }
    _range(input, parsed, name);
    if (input is NumericStepValidated && input is NumericValueRangeValidated) {
      final stepped = input as NumericStepValidated;
      final range = (input as NumericValueRangeValidated).range;
      if (stepped.step != null && range?.min != null) {
        if (!validation.followsNumericStep(
          parsed,
          range!.min as num,
          stepped.step!,
        )) {
          throw MambaParseException(
            'Option $name must increment by ${stepped.step} from ${range.min} to ${range.max}.',
          );
        }
      }
    }
    return parsed;
  }

  void _range(InputDefinition input, num value, String name) {
    if (input is NumericValueRangeValidated) {
      final range = (input as NumericValueRangeValidated).range;
      final min = range?.min;
      final max = range?.max;
      if ((min != null && value < min) || (max != null && value > max)) {
        throw MambaParseException(
          'Option $name is outside its accepted range.',
        );
      }
    }
  }

  Object _choice(ChoiceValidated input, String value, String name) {
    return input.choices
            .cast<Enum>()
            .where((choice) => choiceSpelling(choice) == value)
            .firstOrNull ??
        (throw MambaParseException(
          'Invalid choice for $name. '
          'Choose from: ${input.choices.cast<Enum>().map(choiceSpelling).join(', ')}.',
        ));
  }

  bool _matches(RegExp regex, String value) =>
      validation.matchesEntireValue(regex, value);

  void _addDefaults(CommandRegistry registry, Map<Object, Object?> values) {
    for (final option in registry.applicableOptions) {
      if (option case DefaultValue(defaultValue: final value)) {
        values.putIfAbsent(
          option,
          () => option is DefaultedRepeatableOption
              ? option.freezeDefaultValue()
              : value,
        );
      }
    }
    void access(AccessorOption input) {
      if (input case DefaultValue(defaultValue: final value)) {
        values.putIfAbsent(input, () => value);
      }
      if (input is AccessorListOption) {
        for (final child in input.options) {
          access(child);
        }
      }
    }

    for (final accessor in registry.applicableAccessors) {
      access(accessor);
    }
  }

  void _validateRequired(
    CommandRegistry registry,
    Map<Object, Object?> values,
  ) {
    for (final option in registry.applicableOptions) {
      if (option.isRequired && !values.containsKey(option)) {
        throw MambaParseException('Option --${option.name} is required.');
      }
    }
    void validateAccessor(AccessorOption option, String path) {
      if (option is AccessorPrimitiveOption &&
          option is RequiredInput &&
          !values.containsKey(option)) {
        throw MambaParseException('Option --$path is required.');
      }
      if (option is AccessorListOption) {
        for (final child in option.options) {
          validateAccessor(child, '$path.${child.name}');
        }
      }
    }

    for (final accessor in registry.applicableAccessors) {
      validateAccessor(accessor, accessor.name);
    }
  }

  void _validateGroups(CommandRegistry registry, Map<Object, Object?> values) {
    for (final group in registry.pairedOptionGroups) {
      final present = group.options.where(values.containsKey).toList();
      if (group.required && present.length != group.options.length) {
        final missing = group.options
            .where((item) => !values.containsKey(item))
            .map((item) => '--${item.name}')
            .join(', ');
        throw MambaParseException(
          'Required paired options are missing: $missing',
        );
      }
      if (present.isNotEmpty && present.length != group.options.length) {
        throw MambaParseException(
          'Paired options ${group.options.map((item) => '--${item.name}').join(', ')} must be passed together',
        );
      }
      _addGroupValuesFor(group, values);
      for (final option in group.options) {
        values.remove(option);
      }
    }
    for (final group in registry.selectedOptions) {
      final selected = group.options.where(values.containsKey).toList();
      if (group.required && selected.isEmpty) {
        throw MambaParseException(
          'At least one selected option is required: ${group.options.map((option) => '--${option.name}').join(', ')}',
        );
      }
      if (group.single && selected.length > 1) {
        throw MambaParseException('Selected options accept only one option.');
      }
      _addGroupValuesFor(group, values);
      for (final option in group.options) {
        values.remove(option);
      }
    }
  }

  void _validateConflicts(
    CommandRegistry registry,
    Set<Object> occurrences,
    Map<BooleanFlag, Set<bool>> flagPolarities,
  ) {
    for (final entry in flagPolarities.entries) {
      if (entry.key.negatable && entry.value.length > 1) {
        throw MambaParseException(
          'Input --${entry.key.name} conflicts with --no-${entry.key.name}.',
        );
      }
    }
    for (final entry in registry.conflicts.entries) {
      final key = registry.conflictInput(entry.key)!;
      if (!occurrences.contains(key)) continue;
      for (final memberName in entry.value) {
        final member = registry.conflictInput(memberName)!;
        if (occurrences.contains(member)) {
          throw MambaParseException(
            'Input --${entry.key} conflicts with --$memberName.',
          );
        }
      }
    }
  }

  void _addAccessorMaps(CommandRegistry registry, Map<Object, Object?> values) {
    Map<String, Object?> mapAccessor(AccessorListOption accessor) {
      final map = <String, Object?>{};
      for (final option in accessor.options) {
        if (option is AccessorListOption) {
          final nested = mapAccessor(option);
          values[option] = nested;
          map[option.name] = nested;
        } else if (values.containsKey(option)) {
          map[option.name] = values[option];
        }
      }
      return Map.unmodifiable(map);
    }

    for (final accessor in registry.applicableAccessors) {
      values[accessor] = mapAccessor(accessor);
    }
  }

  void _addGroupValuesFor(
    PairedOptionsDefinition group,
    Map<Object, Object?> values,
  ) {
    values[group] = group.valuesFrom(values);
  }

  void _parsePositionals(
    CommandRegistry registry,
    List<String> source,
    Map<Object, Object?> values,
  ) {
    var index = 0;
    final declarations = <Positional<Object?>>[
      ...registry.mandatoryPositionals,
      ...registry.discretionaryPositionals,
    ];
    for (final (declarationIndex, positional) in declarations.indexed) {
      final required = registry.mandatoryPositionals.contains(positional);
      if (positional case final RepeatedPositionalDefinition definition) {
        final collected = <Object>[];
        final reserved = declarations
            .skip(declarationIndex + 1)
            .where(registry.mandatoryPositionals.contains)
            .length;
        final available = source.length - index - reserved;
        while (collected.length < available &&
            collected.length < definition.max) {
          final value = _parseValue(positional, source[index]);
          if (positional is PositionalUniqueness &&
              (positional as PositionalUniqueness).unique &&
              collected.contains(value)) {
            throw MambaParseException(
              'Duplicate value for ${positional.name}.',
            );
          }
          collected.add(value);
          index++;
        }
        if (collected.isEmpty && positional is DefaultValue) {
          collected.addAll(
            (positional as DefaultValue<List>).defaultValue.cast<Object>(),
          );
        }
        if (collected.isEmpty && required) {
          throw MambaParseException(
            'The ${positional.name} is required at $index after this command',
          );
        }
        if (collected.isNotEmpty || positional is DefaultValue) {
          values[positional] = definition.freezeValues(collected);
        }
      } else if (index < source.length) {
        values[positional] = _parseValue(positional, source[index++]);
      } else if (positional is DefaultValue) {
        values[positional] = (positional as DefaultValue).defaultValue;
      } else if (required) {
        throw MambaParseException(
          'The ${positional.name} is required at $index after this command',
        );
      }
    }
    if (index != source.length) {
      final leftover = source[index];
      throw _unregisteredTerm(registry, leftover);
    }
  }

  /// Rejects a positional-shaped token written before the command path.
  ///
  /// Positionals are command-local unnamed inputs: like named inputs, they are
  /// applicable only once their command is named, and a token ahead of the
  /// command path can never belong to the command selected after it.
  MambaParseException _misplacedPositional(String token) => MambaParseException(
    '"$token" must follow its command; positional arguments come after '
    'the command.',
  );

  /// Rejects [term] with the context a reader needs to correct it.
  ///
  /// The word is named so the reader knows which token was rejected, and the
  /// registry decides whether a command or a subcommand was the right word for
  /// where they typed it. Nearby commands and aliases are offered by name and
  /// by kind, so a near miss reads as the kind of thing it almost was rather
  /// than as a bare rejection.
  MambaParseException _unregisteredTerm(CommandRegistry registry, String term) {
    final kind = registry.parent == null ? 'command' : 'subcommand';

    return MambaParseException(
      '"$term" isn\'t a registered $kind, alias, or argument.'
      '${suggestion.adviceFor(term, _candidates(registry))}',
    );
  }

  /// Every child command a mistyped command token could plausibly have meant.
  ///
  /// A positional is left out on purpose: its name belongs to whoever declared
  /// it and only the parser matches against it, so offering one would point a
  /// reader at a word they never typed and cannot act on.
  Iterable<suggestion.Suggestion> _candidates(CommandRegistry registry) sync* {
    for (final child in registry.commandRegistries) {
      yield suggestion.Suggestion(
        suggestion.SuggestionKind.command,
        child.name,
      );
      for (final alias in child.commandAliases ?? const <Alias>[]) {
        yield suggestion.Suggestion(
          suggestion.SuggestionKind.alias,
          alias.name,
        );
      }
    }
  }

  /// Rejects a `--` input that matches no registered flag or option.
  MambaParseException _unknownInput(CommandRegistry registry, String name) =>
      MambaParseException(
        'Unknown flag or option --$name.'
        '${suggestion.adviceFor(name, _inputCandidates(registry))}',
      );

  /// Visible, parseable inputs a mistyped `--` input could have meant.
  ///
  /// Hidden inputs remain accepted, but are not advertised. Accessor containers
  /// cannot consume values: offer only dotted leaves below visible ancestors.
  ///
  /// Repeatable options are ordinary options that may be written more than
  /// once, so they are covered by [CommandRegistry.applicableOptions]. The
  /// paired and selected groups are walked too, because their members are
  /// accepted wherever an option is.
  Iterable<suggestion.Suggestion> _inputCandidates(
    CommandRegistry registry,
  ) sync* {
    for (final flag in controlFlags) {
      yield suggestion.Suggestion(suggestion.SuggestionKind.flag, flag.name);
    }
    for (final flag in registry.applicableFlags) {
      if (flag.hidden) continue;
      yield suggestion.Suggestion(suggestion.SuggestionKind.flag, flag.name);
    }
    for (final group in registry.pairedOptionGroups) {
      for (final option in group.options) {
        yield suggestion.Suggestion(
          suggestion.SuggestionKind.option,
          option.name,
        );
      }
    }
    for (final group in registry.selectedOptions) {
      for (final option in group.options) {
        yield suggestion.Suggestion(
          suggestion.SuggestionKind.option,
          option.name,
        );
      }
    }
    for (final option in registry.applicableOptions) {
      if (option.hidden) continue;
      yield suggestion.Suggestion(
        suggestion.SuggestionKind.option,
        option.name,
      );
    }
    Iterable<String> visibleLeaves(AccessorOption input, String path) sync* {
      if (input is AccessorListOption) {
        if (input.hidden) return;
        for (final child in input.options) {
          yield* visibleLeaves(child, '$path.${child.name}');
        }
      } else {
        yield path;
      }
    }

    for (final accessor in registry.applicableAccessors) {
      for (final path in visibleLeaves(accessor, accessor.name)) {
        yield suggestion.Suggestion(suggestion.SuggestionKind.option, path);
      }
    }
  }

  /// Every registered short flag a mistyped letter could have meant.
  /// Lists the short tokens the reader could have typed instead.
  ///
  /// A mistyped letter has nothing worth guessing at, because every other
  /// single letter sits one edit away. The whole inventory is short enough to
  /// read and is what a reader who cannot recall the letter actually wants, so
  /// it is offered in place of a suggestion.
  String _shortInventory(CommandRegistry registry) =>
      ' Registered shorts: ${_shorts(registry).join(', ')}.';

  /// Every short token the clustered short parser would accept.
  ///
  /// Built-in help and version shorts lead because the parser accepts them
  /// without registry declarations, so the inventory is never empty.
  /// Hidden inputs are withheld
  /// because a hidden input is not meant to be advertised.
  List<String> _shorts(CommandRegistry registry) {
    final shorts = <String>[];
    final seen = <String>{};

    void add(String? short, bool hidden) {
      if (short == null || short.isEmpty || hidden) return;
      if (seen.add(short)) shorts.add('-$short');
    }

    for (final flag in controlFlags) {
      add(flag.short, flag.hidden);
    }
    for (final flag in registry.applicableFlags) {
      add(flag.short, flag.hidden);
    }
    for (final input in InvocationSyntax.options(registry)) {
      add(InvocationSyntax.shortOf(input), input is Option && input.hidden);
    }

    return shorts;
  }

  void _validateVariadic(Variadic? variadic, List<String> values) {
    if (values.isEmpty || variadic == null) return;
    if (variadic is ChoiceVariadic && values.length > 1) {
      throw MambaParseException(
        'The registered variadic accepts only one value.',
      );
    }
    for (final value in values) {
      if (!_acceptsRegex(variadic, value)) {
        throw MambaParseException(
          "The term isn't accepted by the registered variadic",
        );
      }
      if (variadic is ChoiceVariadic &&
          !variadic.choices.any((choice) => choiceSpelling(choice) == value)) {
        throw MambaParseException(
          'Invalid choice for trailing argument. '
          'Choose from: ${variadic.choices.map(choiceSpelling).join(', ')}.',
        );
      }
    }
  }

  Iterable<Object> _knownInputs(CommandRegistry registry) sync* {
    final known = <InputDefinition>[];
    yield* registry.inputLineage.keys;
    yield* registry.applicableFlags;
    yield* registry.applicableOptions;
    yield* registry.mandatoryPositionals;
    yield* registry.discretionaryPositionals;
    yield* registry.pairedOptionGroups;
    yield* registry.selectedOptions;
    void collectAccessors(AccessorListOption root) {
      known.add(root);
      for (final option in root.options) {
        if (option is AccessorListOption) {
          collectAccessors(option);
        } else {
          // A leaf is a declaration the reader holds, so it has to answer
          // `valueOf` on its own as well as through the map its root builds.
          known.add(option);
        }
      }
    }

    for (final accessor in registry.applicableAccessors) {
      collectAccessors(accessor);
    }
    yield* known;
  }
}
