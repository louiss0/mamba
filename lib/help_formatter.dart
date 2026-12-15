import 'package:chalkdart/chalk.dart';

import 'command.dart';
import 'registry.dart';
import 'parser.dart';
import 'src/alias_labels.dart';
import 'src/choice_spelling.dart';
import 'src/lightweight_documentation_markup.dart';

/// The default help palette, exposed for custom formatter composition.
abstract final class MambaColors {
  static final yellow = chalk.hex('#D3C85E');
  static final bright = chalk.hex('#B3CD58');
  static final primary = chalk.hex('#92C362');
  static final mid = chalk.hex('#81AC4E');
  static final deep = chalk.hex('#50631F');
  static final black = chalk.hex('#11130A');
}

/// Help-only overrides. Unset fields use the adapter's defaults.
///
/// Standalone formatters default to color/80; fake execution to plain/80.
/// Production resolves unset fields from the terminal.
final class HelpPresentation {
  new({this.color, this.width}) {
    if (width != null && width! <= 0) {
      throw ArgumentError.value(width, 'width', 'must be positive');
    }
  }

  /// Whether help uses ANSI color, or `null` for the adapter default.
  final bool? color;

  /// Prose wrapping width, or `null` for the adapter default.
  final int? width;
}

// Never read or mutate application-wide Chalk settings.
final _helpChalk = Chalk(level: 3, outputMode: ChalkOutputMode.ansi);
String _style(String text, Chalk style, bool color) =>
    color ? style(text) : text;

/// A help fragment, with or without ANSI styling.
extension type FormattedString(String string) {
  static final _ansiColorRegex = RegExp(r'\x1B\[[0-9;]*m');
}

/// A help fragment that must be supplied.
extension type RequiredString._(FormattedString string)
    implements FormattedString {
  new(String string) : this._(FormattedString('< ${_parse(string)} >'));

  static String _parse(String string) {
    final unformatted = string.replaceAll(FormattedString._ansiColorRegex, '');
    if (unformatted.contains('<') || unformatted.contains('>')) {
      throw FormatException('Required strings must not contain < or >', string);
    }
    return string;
  }
}

/// A help fragment enclosed in optional square brackets.
extension type OptionalString._(FormattedString string)
    implements FormattedString {
  new(String string) : this._(FormattedString('[ ${_parse(string)} ]'));

  static String _parse(String string) {
    final unformatted = string.replaceAll(FormattedString._ansiColorRegex, '');
    if (unformatted.contains('[') || unformatted.contains(']')) {
      throw FormatException('Optional strings must not contain [ or ]', string);
    }
    return string;
  }
}

/// Joins members that must be supplied together.
extension type PairString._(FormattedString string) implements FormattedString {
  new(String primaryMember, Iterable<String> pairMembers, {bool color = true})
    : this._(
        FormattedString(
          _style(
            [primaryMember, ...pairMembers].join(' & '),
            _helpChalk.hex('#B3CD58'),
            color,
          ),
        ),
      );
}

/// Joins mutually exclusive alternatives.
extension type OrString._(FormattedString string) implements FormattedString {
  new(
    String primaryMember,
    Iterable<String> alternativeMembers, {
    bool color = true,
  }) : this._(
         FormattedString(
           _style(
             [primaryMember, ...alternativeMembers].join('|'),
             _helpChalk.hex('#81AC4E'),
             color,
           ),
         ),
       );
}

/// Joins members that can be selected independently.
extension type SelectionString._(FormattedString string)
    implements FormattedString {
  new(
    String primaryMember,
    Iterable<String> selectableMembers, {
    bool color = true,
  }) : this._(
         FormattedString(
           _style(
             [primaryMember, ...selectableMembers].join(' * '),
             _helpChalk.hex('#81AC4E'),
             color,
           ),
         ),
       );
}

/// A green title for a help section.
extension type SectionTitleString._(FormattedString string)
    implements FormattedString {
  new(String string, {bool color = true})
    : this._(FormattedString(_style(string, _helpChalk.hex('#50631F'), color)));
}

/// A yellow description for a help entry.
extension type EntryDescriptionString._(FormattedString string)
    implements FormattedString {
  new(String string, {bool color = true})
    : this._(FormattedString(_style(string, _helpChalk.hex('#D3C85E'), color)));
}

/// The customization boundary for rendering a [CommandRegistry] as help text.
///
/// Extend this class and implement [format] and [formatLongDescription]. To
/// retain the default layout, delegate those methods to a [MambaHelpFormatter]
/// instance; that final class cannot be subclassed. Formatting helpers produce
/// styled or plain fragments according to [presentation]. Delimiter validation
/// applies equally to plain and colored fragments.
abstract class HelpFormatter {
  /// Creates deterministic help without environment detection.
  new({HelpPresentation? presentation})
    : presentation = presentation ?? HelpPresentation();

  /// Help-only color and wrapping settings.
  final HelpPresentation presentation;

  /// Whether this renderer emits color (standalone default: true).
  bool get color => presentation.color ?? true;

  /// Prose width (standalone default: 80).
  int get width => presentation.width ?? 80;

  /// Styles a required grammar fragment and surrounds it with angle brackets.
  RequiredString formatIntoRequiredString(String string) =>
      RequiredString(_style(string, _helpChalk.red, color));

  /// Styles an optional grammar fragment and surrounds it with square brackets.
  OptionalString formatIntoOptionalString(String string) =>
      OptionalString(_style(string, _helpChalk.hex('#696969'), color));

  /// Styles a help-section heading using the default palette.
  SectionTitleString formatIntoSectionTitle(String string) =>
      SectionTitleString(string, color: color);

  /// Styles a help-entry description using the default palette.
  EntryDescriptionString formatIntoEntryDescription(String string) =>
      EntryDescriptionString(string, color: color);

  /// Joins mutually exclusive alternatives into a styled grammar fragment.
  OrString formatIntoOrString(
    String primaryMember,
    Iterable<String> alternativeMembers,
  ) => OrString(primaryMember, alternativeMembers, color: color);

  /// Joins members that must be supplied together into a styled fragment.
  PairString formatIntoPairString(
    String primaryMember,
    Iterable<String> pairMembers,
  ) => PairString(primaryMember, pairMembers, color: color);

  /// Joins independently selectable members into a styled fragment.
  SelectionString formatIntoSelectionString(
    String primaryMember,
    Iterable<String> selectableMembers,
  ) => SelectionString(primaryMember, selectableMembers, color: color);

  /// Writes a registry long description into [buffer].
  void formatLongDescription(StringBuffer buffer, String longDescription);

  /// Renders all visible help for [registry].
  String format(CommandRegistry registry);
}

/// The internal formatter/registry bridge assigned to a selected group.
///
/// Applications customize [HelpFormatter] or implement [GroupHelp] instead;
/// this bridge is not exported by `package:mamba/mamba.dart`.
///
/// It is how a group answers a question it has no inputs for. A group
/// selected without a child under it has nothing of its own to run, so it
/// renders [registry] and lets the reader see the children they can pick.
final class CommandHelp implements GroupHelp {
  new(this.formatter, this.registry);

  /// Renders help the way the application configured it.
  final HelpFormatter formatter;

  /// The registry the command line resolved to.
  final CommandRegistry registry;

  /// Renders all visible help for [registry].
  @override
  String format() => formatter.format(registry);
}

/// Renders a [CommandRegistry] as plain or colored, width-aware help text.
///
/// The output contains usage, an optional long description, and non-empty
/// Arguments, Flags, Accessor flags, Options, and Commands sections. Hidden
/// inputs are accepted by Mamba but omitted from this formatter's output.
/// Built-in help/version flags are included without registered declarations.
final class MambaHelpFormatter extends HelpFormatter {
  /// Creates deterministic help; does not inspect the process environment.
  new({super.presentation});

  String _primary(String text) =>
      _style(text, _helpChalk.hex('#92C362'), color);
  String _mid(String text) => _style(text, _helpChalk.hex('#81AC4E'), color);
  @override
  void formatLongDescription(StringBuffer buffer, String longDescription) {
    buffer
      ..writeln(_mid('-' * 10))
      ..writeln(_primary(_wrapProse(longDescription)))
      ..writeln(_mid('-' * 10));
  }

  @override
  String format(CommandRegistry registry) {
    final buffer = StringBuffer();
    final positionals = <FormattedString>[
      ...registry.mandatoryPositionals.map(_requiredPositional),
      ...registry.discretionaryPositionals.map(_optionalPositional),
      if (registry.variadic case final variadic?) _variadic(variadic),
    ];
    final positionalExpression = positionals
        .map((positional) => positional.string)
        .join(' ');
    final commandLine =
        '${registry.fullPath.join(' ')}${positionals.isEmpty ? '' : ' $positionalExpression'}';

    buffer
      ..writeln(
        _describe(
          commandLine,
          "'${registry.shortDescription}'",
          spacing: '  ',
          primary: true,
        ),
      )
      ..writeln();

    final aliases = formatAliases(registry.commandAliases);
    if (aliases.isNotEmpty) {
      buffer
        ..writeln(_primary('Aliases: $aliases'))
        ..writeln();
    }

    final longDescription = registry.longDescription;
    if (longDescription != null) {
      formatLongDescription(buffer, longDescription);
      buffer.writeln();
    }

    final variadic = registry.variadic;
    final variadicDescription = variadic?.description;
    final argumentEntries = <String>[
      for (final positional in registry.mandatoryPositionals)
        _describe(
          _requiredPositional(positional).string.string,
          _contractDescription(positional),
        ),
      for (final positional in registry.discretionaryPositionals)
        _describe(
          _optionalPositional(positional).string.string,
          _contractDescription(positional),
        ),
      if (variadic != null && variadicDescription != null)
        _variadicEntry(
          variadic,
          '${_inlineStyles(variadicDescription)} (raw trailing arguments; separate from positionals)',
        ),
    ];
    if (argumentEntries.isNotEmpty) {
      _writeSection(buffer, 'Arguments', argumentEntries);
      buffer.writeln();
    }

    _writeSection(buffer, 'Flags', [
      ...registry.applicableFlags.where((flag) => !flag.hidden).map(_flag),
      for (final flag in Parser.controlFlags)
        _entry(
          name: flag.name,
          short: flag.short,
          description: flag.description,
          required: false,
        ),
    ]);
    buffer.writeln();
    _writeSection(buffer, 'Accessor flags', _accessors(registry));
    buffer.writeln();
    _writeSection(buffer, 'Options', [
      ...registry.applicableOptions
          .where((option) => !option.hidden)
          .map(_option),
      ...registry.pairedOptionGroups.map(_pairedOptions),
      ...registry.selectedOptions.map(_selectedOptions),
    ]);
    buffer.writeln();
    _writeSection(buffer, 'Relationships', _conflictEntries(registry));
    buffer.writeln();
    final defaultPath = registry.defaultCommandPath;
    if (defaultPath != null) {
      final canonical = registry.canonicalCommandPath(
        defaultPath,
        allowGroup: true,
      );
      buffer.writeln(
        _describe(
          'Default command:',
          [...registry.fullPath, ...canonical].join(' '),
        ),
      );
      buffer.writeln();
    }
    _writeSection(
      buffer,
      'Commands',
      registry.commandRegistries.map((command) {
        final aliases = formatAliases(command.commandAliases);
        final name = aliases.isEmpty
            ? command.name
            : '${command.name} (aliases: $aliases)';
        return _describe(name, _inlineStyles(command.shortDescription));
      }).toList(),
    );

    return buffer.toString();
  }

  String _variadicEntry(Variadic variadic, String description) =>
      _describe(_variadic(variadic).string, description);

  RequiredString _requiredPositional(Positional<Object?> positional) =>
      formatIntoRequiredString(_positionalExpression(positional));

  OptionalString _optionalPositional(Positional<Object?> positional) =>
      formatIntoOptionalString(_positionalExpression(positional));

  FormattedString _variadic(Variadic variadic) {
    final expression = switch (variadic) {
      ChoiceVariadic(:final choices) => '(${_choiceExpression(choices)})',
      NormalVariadic() => '...',
    };
    return FormattedString(
      _style('-- $expression', _helpChalk.hex('#696969'), color),
    );
  }

  String _positionalExpression(Positional<Object?> positional) {
    final expression = positional is ChoiceValidated
        ? _choiceExpression(
            (positional as ChoiceValidated).choices.cast<Enum>(),
          )
        : positional.name;
    if (positional is! RepeatedPositionalDefinition) return expression;
    final repeatedExpression = positional is ChoiceValidated
        ? '($expression)'
        : expression;
    final max = (positional as RepeatedPositionalDefinition).max;
    return '$repeatedExpression{1,$max}';
  }

  String _choiceExpression(Iterable<Enum> choices) =>
      choices.map(choiceSpelling).join('|');

  String _flag(Flag<Object?> flag) => _entry(
    name: flag.name,
    short: flag.short,
    description: _contractDescription(flag),
    required: false,
    negatable: flag is BooleanFlag && flag.negatable,
  );

  String _option(Option<Object?> option) => _entry(
    name: option.name,
    short: option.short,
    description: _contractDescription(option),
    required: option.isRequired,
    repeatable: option is RepeatableOptionDefinition,
    takesValue: true,
    choices: option is ChoiceValidated
        ? (option as ChoiceValidated).choices.cast<Enum>()
        : null,
  );

  List<String> _conflictEntries(CommandRegistry registry) {
    final visible = <String>{
      for (final flag in registry.applicableFlags)
        if (!flag.hidden) flag.name,
      for (final option in registry.applicableOptions)
        if (!option.hidden) option.name,
      for (final group in registry.pairedOptionGroups)
        ...group.options.map((member) => member.name),
      for (final group in registry.selectedOptions)
        ...group.options.map((member) => member.name),
    };
    void addLeaves(String path, AccessorOption accessor) {
      switch (accessor) {
        case AccessorPrimitiveOption():
          visible.add(path);
        case AccessorListOption(hidden: true):
          return;
        case AccessorListOption(:final options):
          for (final child in options) {
            addLeaves('$path.${child.name}', child);
          }
      }
    }

    for (final accessor in registry.applicableAccessors) {
      addLeaves(accessor.name, accessor);
    }
    final entries = <String>[];
    final seen = <String>{};
    for (final entry in registry.conflicts.entries) {
      for (final target in entry.value) {
        if (!visible.contains(entry.key) || !visible.contains(target)) continue;
        final endpoints = [entry.key, target]..sort();
        if (!seen.add(endpoints.join('|'))) continue;
        entries.add(
          _describe(
            '--${entry.key} conflicts with --$target',
            '(explicit occurrences only)',
          ),
        );
      }
    }
    return entries;
  }

  String _contractDescription(
    InputDefinition input, {
    bool requiredness = true,
  }) {
    final details = <String>[
      if (input is Flag) ...[
        input is CountFlag ? 'count' : 'boolean',
        'optional',
      ] else ...[
        switch (valueKindOf(input)) {
          RegistryValueKind.integer => 'integer',
          RegistryValueKind.decimal => 'decimal',
          RegistryValueKind.file => 'file',
          RegistryValueKind.folder => 'folder (trailing separator)',
          RegistryValueKind.path => 'path',
          RegistryValueKind.url => 'hosted URL',
          RegistryValueKind.choice => 'choice',
          RegistryValueKind.string => 'string',
        },
        if (requiredness) input is RequiredInput ? 'required' : 'optional',
      ],
    ];
    if (input is RepeatedPositionalDefinition) {
      final repeated = input;
      details.add(
        'repeated; ${input is RequiredInput ? 1 : 0}..${repeated.max} values',
      );
    } else if (input is RepeatableOptionDefinition ||
        input is RepeatablePairOption) {
      details.add('repeated');
    } else {
      details.add('scalar');
    }
    if ((input is RepeatableOptionDefinition && input.unique) ||
        (input is PositionalUniqueness &&
            (input as PositionalUniqueness).unique)) {
      details.add('unique');
    }
    if (input is ChoiceValidated) {
      details.add(
        'choices: ${(input as ChoiceValidated).choices.cast<Enum>().map(choiceSpelling).join(', ')}',
      );
    }
    if (input is NumericValueRangeValidated) {
      final range = (input as NumericValueRangeValidated).range;
      if (range?.min != null || range?.max != null) {
        details.add(
          'range: ${range?.min ?? "unbounded"}..${range?.max ?? "unbounded"}',
        );
      }
    }
    if (input is NumericStepValidated &&
        (input as NumericStepValidated).step != null) {
      details.add('step: ${(input as NumericStepValidated).step}');
    }
    if (input is FilePathValidated &&
        (input as FilePathValidated).suffixes.isNotEmpty) {
      details.add(
        'suffixes: ${(input as FilePathValidated).suffixes.join(', ')}',
      );
    }
    if (input is UrlValidated &&
        (input as UrlValidated).allowedSchemes != null) {
      details.add(
        'schemes: ${(input as UrlValidated).allowedSchemes!.join(', ')}',
      );
    }
    if (input is DefaultValue) {
      details.add(
        'default: ${_displayDefault((input as DefaultValue).defaultValue)}',
      );
    } else if (input is BooleanFlag) {
      details.add('default: ${input.defaultValue}');
    } else if (input is CountFlag) {
      details.add('default: 0');
    }
    return [
      if (input.description case final description? when description.isNotEmpty)
        _inlineStyles(description),
      '(${details.join('; ')})',
    ].join(' ');
  }

  String _displayDefault(Object? value) => switch (value) {
    UrlValue() => '[URL]',
    Enum() => choiceSpelling(value),
    List() => '[${value.map(_displayDefault).join(', ')}]',
    String() when value.isEmpty => '""',
    _ => '$value',
  };

  String _pairedOptions(PairedOptionsDefinition group) {
    final members = group.options;
    final expression = formatIntoPairString(
      _groupMember(members.first),
      members.skip(1).map(_groupMember),
    );
    return _groupEntry(
      expression,
      group.required,
      group.description,
      members,
      'all members must be supplied together',
    );
  }

  String _selectedOptions(SelectedOptions group) {
    final members = group.options;
    final expression = group.single
        ? formatIntoOrString(
            _groupMember(members.first),
            members.skip(1).map(_groupMember),
          )
        : formatIntoSelectionString(
            _groupMember(members.first),
            members.skip(1).map(_groupMember),
          );
    return _groupEntry(
      expression,
      group.required,
      group.description,
      members,
      group.single ? 'select at most one member' : 'select one or more members',
    );
  }

  String _groupEntry(
    FormattedString expression,
    bool required,
    String? description,
    List<PairOption<Object?>> members,
    String relationship,
  ) {
    final grammar = required
        ? formatIntoRequiredString(expression.string)
        : formatIntoOptionalString(expression.string);
    final resolvedDescription = _inlineStyles(
      description ??
          members
              .map((member) => member.description)
              .whereType<String>()
              .join('; '),
    );
    return [
      _describe(
        grammar.string,
        '$resolvedDescription (${required ? "required" : "optional"}; $relationship)',
      ),
      for (final member in members)
        _describe(
          _groupMember(member),
          _contractDescription(member, requiredness: false),
        ),
    ].join('\n');
  }

  String _groupMember(PairOption<Object?> option) {
    final choices = option is ChoiceValidated
        ? (option as ChoiceValidated).choices.cast<Enum>()
        : null;
    final expression = _valueTakingInput(
      option.name,
      short: option.short,
      choices: choices,
    );
    return option is RepeatablePairOption ? '($expression)+' : expression;
  }

  List<String> _accessors(CommandRegistry registry) {
    final entries = <String>[];
    for (final accessor in registry.applicableAccessors) {
      _writeAccessorEntries(entries, accessor.name, accessor);
    }
    return entries;
  }

  void _writeAccessorEntries(
    List<String> entries,
    String path,
    AccessorOption accessor,
  ) {
    switch (accessor) {
      case AccessorPrimitiveOption():
        entries.add(_accessorEntry(path, accessor));
      case AccessorListOption(hidden: true):
        return;
      case AccessorListOption(:final options):
        for (final option in options) {
          _writeAccessorEntries(entries, '$path.${option.name}', option);
        }
    }
  }

  String _accessorEntry(String name, AccessorPrimitiveOption<Object?> option) =>
      _entry(
        name: name,
        description: _contractDescription(option),
        required: option is RequiredInput,
        takesValue: true,
        choices: option is ChoiceValidated
            ? (option as ChoiceValidated).choices.cast<Enum>()
            : null,
      );

  String _entry({
    required String name,
    required String? description,
    required bool required,
    bool repeatable = false,
    bool takesValue = false,
    bool negatable = false,
    Iterable<Enum>? choices,
    String? short,
  }) {
    final expression = takesValue
        ? _valueTakingInput(name, short: short, choices: choices)
        : _namedInput(name, short: short, negatable: negatable);
    final repeatedExpression = repeatable ? '($expression)+' : expression;
    final grammar = required
        ? formatIntoRequiredString(repeatedExpression)
        : formatIntoOptionalString(repeatedExpression);

    return _describe(grammar.string, description ?? '');
  }

  String _valueTakingInput(
    String name, {
    String? short,
    Iterable<Enum>? choices,
  }) {
    final value = choices == null
        ? _valuePlaceholder(name)
        : '(${_choiceExpression(choices)})';
    return '${_namedInput(name, short: short)} $value';
  }

  String _namedInput(String name, {String? short, bool negatable = false}) {
    final long = negatable ? '--$name|--no-$name' : '--$name';
    return short == null ? long : '-$short|$long';
  }

  String _valuePlaceholder(String name) => name
      .replaceAllMapped(
        RegExp(r'([a-z0-9])([A-Z])'),
        (match) => '${match[1]}_${match[2]}',
      )
      .replaceAll(RegExp(r'[-.]'), '_')
      .toUpperCase();

  int _visibleLength(String text) =>
      text.replaceAll(FormattedString._ansiColorRegex, '').runes.length;

  /// Renders lightweight inline markup in authored descriptions using
  /// semantic terminal styles: emphasis italicizes, strong text emboldens,
  /// literals brighten, and hyperlinks show their target in parentheses.
  /// When color is disabled the markup is stripped to its visible text.
  String _inlineStyles(String text) {
    final inlines = parseLightweightDocumentationInline(text);
    return inlines.map((inline) {
      final plain = documentationInlinePlainText(inline);
      return switch (inline) {
        EmphasisDocumentationInline() => _style(
          plain,
          _helpChalk.italic,
          color,
        ),
        StrongDocumentationInline() => _style(plain, _helpChalk.bold, color),
        LiteralDocumentationInline() => _style(
          plain,
          _helpChalk.hex('#B3CD58'),
          color,
        ),
        _ => plain,
      };
    }).join();
  }

  String _describe(
    String grammar,
    String prose, {
    String spacing = ' ',
    bool primary = false,
  }) {
    final wrapped = _wrapProse(
      prose,
      prefix: '$grammar$spacing',
      continuation: '  ',
    );
    // Color only after layout; generated escape sequences never affect width.
    if (primary) return _primary(wrapped);
    final prefix = '$grammar$spacing';
    if (wrapped.startsWith(prefix)) {
      return '$prefix${formatIntoEntryDescription(wrapped.substring(prefix.length)).string}';
    }
    return '$grammar\n${formatIntoEntryDescription(wrapped.substring(grammar.length + 1)).string}';
  }

  String _wrapProse(
    String prose, {
    String prefix = '',
    String continuation = '',
  }) {
    final output = <String>[];
    var fenced = false;
    for (final (index, authored) in prose.split('\n').indexed) {
      final firstPrefix = index == 0 ? prefix : continuation;
      if (authored.trimLeft().startsWith('```') ||
          authored.trimLeft().startsWith('~~~')) {
        fenced = !fenced;
        output.add('$firstPrefix$authored');
        continue;
      }
      if (fenced ||
          authored.startsWith('    ') ||
          authored.startsWith('\t') ||
          authored.trim().isEmpty) {
        output.add('$firstPrefix$authored');
        continue;
      }
      final structure = RegExp(r'^(\s*(?:[-*+] |\d+[.)] )?)')
          .firstMatch(authored)!
          .group(0)!;
      final words = authored.substring(structure.length).split(RegExp(r'\s+'));
      var line = '$firstPrefix$structure';
      var hasWord = false;
      final nextPrefix = '$continuation${' ' * structure.length}';
      for (final word in words) {
        final separator = hasWord ? ' ' : '';
        if (_visibleLength('$line$separator$word') > width &&
            (hasWord || (index == 0 && prefix.isNotEmpty))) {
          output.add(line.trimRight());
          line = nextPrefix;
          hasWord = false;
        }
        line += '${hasWord ? ' ' : ''}$word';
        hasWord = true;
      }
      output.add(line);
    }
    return output.join('\n');
  }

  void _writeSection(StringBuffer buffer, String title, List<String> entries) {
    if (entries.isEmpty) return;
    buffer
      ..writeln(formatIntoSectionTitle(title).string)
      ..writeln();
    for (final entry in entries) {
      buffer.writeln(entry);
      final longestLine = entry
          .split('\n')
          .map(_visibleLength)
          .fold(0, (a, b) => a > b ? a : b);
      final separatorWidth = longestLine > width ? width : longestLine;
      buffer.writeln(
        _style('_' * separatorWidth, _helpChalk.hex('#11130A'), color),
      );
    }
  }
}
