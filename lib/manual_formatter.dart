import 'package:mamba/parser.dart';
import 'package:mamba/registry.dart';

/// One generated manual page and its manual-tree-relative path.
final class GeneratedManualPage {
  const new(this.path, this.contents);

  /// The portable forward-slash path below the manual root.
  final String path;

  /// The complete generated page contents.
  final String contents;
}

/// Formats a registry integration snapshot as manual pages.
abstract class ManPageFormatter {
  /// Generates pages without touching the filesystem.
  List<GeneratedManualPage> format(RegistryRecord registry);
}

/// The initial traditional `man(7)` formatter.
final class MambaManPageFormatter implements ManPageFormatter {
  /// Creates a formatter with deterministic optional publication metadata.
  const new({this.date, this.source, this.manualTitle});

  /// The revision date rendered in `.TH`, conventionally ISO `YYYY-MM-DD`.
  final String? date;

  /// The source or package version rendered in `.TH`.
  final String? source;

  /// The manual title rendered in `.TH`.
  final String? manualTitle;

  @override
  List<GeneratedManualPage> format(RegistryRecord registry) {
    final version = registry.version;
    final defaultSource = version == null ? null : '${registry.name} $version';
    return [
      _page(
        [registry.name],
        registry.shortDescription,
        registry.longDescription,
        defaultSource,
        positionals: registry.positionals,
        variadic: registry.variadic,
        inputScopes: registry.inputScopes,
        flags: registry.flags,
        options: registry.options,
        accessors: registry.accessors,
        optionGroups: registry.optionGroups,
        conflicts: registry.conflicts,
      ),
      ..._leaves(registry.commands, [registry.name], defaultSource),
    ];
  }

  List<GeneratedManualPage> _leaves(
    List<RegistryCommand>? commands,
    List<String> path,
    String? defaultSource,
  ) {
    commands ??= const <RegistryCommand>[];
    return [
      for (final command in commands)
        if (command.commands == null || command.commands!.isEmpty)
          _page(
            [...path, command.name],
            command.shortDescription,
            command.longDescription,
            defaultSource,
            positionals: command.positionals,
            variadic: command.variadic,
            inputScopes: command.inputScopes,
            flags: command.flags,
            options: command.options,
            accessors: command.accessors,
            optionGroups: command.optionGroups,
            conflicts: command.conflicts,
          )
        else
          ..._leaves(command.commands, [...path, command.name], defaultSource),
    ];
  }

  GeneratedManualPage _page(
    List<String> path,
    String shortDescription,
    String? longDescription,
    String? defaultSource, {
    List<RegistryPositional>? positionals,
    RegistryVariadic? variadic,
    List<RegistryInputScope>? inputScopes,
    List<RegistryFlag>? flags,
    List<RegistryOption>? options,
    List<RegistryAccessor>? accessors,
    List<RegistryOptionGroup>? optionGroups,
    Map<String, List<String>> conflicts = const {},
  }) {
    final pageName = path.join('-');
    final summary = shortDescription.split('\n').first;
    final description = longDescription == null
        ? shortDescription
        : '$shortDescription\n\n$longDescription';
    return GeneratedManualPage(
      'man1/$pageName.1',
      '${_titleLine(pageName, defaultSource)}\n'
          '.SH NAME\n'
          '$pageName \\- ${_roffText(summary, lineStart: false)}\n'
          '.SH SYNOPSIS\n'
          '${_synopsis(path, positionals, variadic)}\n'
          '.SH DESCRIPTION\n'
          '${_paragraphs(description)}\n'
          '${_arguments(positionals, variadic)}'
          '${_options(path, inputScopes, flags: flags, options: options, accessors: accessors, optionGroups: optionGroups, conflicts: conflicts)}',
    );
  }

  String _synopsis(
    List<String> path,
    List<RegistryPositional>? positionals,
    RegistryVariadic? variadic,
  ) {
    return [
      '.B ${path.join(' ')}',
      for (final positional in positionals ?? const <RegistryPositional>[])
        _synopsisPositional(positional),
      ..._synopsisVariadic(variadic),
    ].join('\n');
  }

  String _synopsisPositional(RegistryPositional positional) {
    final expression = _positionalExpression(positional);
    final escaped = _macroText(expression);
    if (positional.required) return '.I $escaped';
    return '.RI [ $escaped ]';
  }

  List<String> _synopsisVariadic(RegistryVariadic? variadic) {
    return [
      '.RB [ -- ]',
      '.RI [ ${_macroText(_variadicExpression(variadic))} ]',
    ];
  }

  String _variadicExpression(RegistryVariadic? variadic) {
    final choices = variadic?.choices;
    return choices == null || choices.isEmpty
        ? '...'
        : '(${choices.map(_choiceToken).join('|')})';
  }

  String _positionalExpression(RegistryPositional positional) {
    final choices = positional.choices;
    final base = choices == null || choices.isEmpty
        ? positional.name.toUpperCase()
        : '(${choices.map(_choiceToken).join('|')})';
    if (positional.repeatable != true) return base;
    final minimum = positional.required ? 1 : 0;
    return '$base{$minimum,${positional.max}}';
  }

  String _arguments(
    List<RegistryPositional>? positionals,
    RegistryVariadic? variadic,
  ) {
    final entries = <String>[
      for (final positional in positionals ?? const <RegistryPositional>[])
        _argumentEntry(positional),
      _variadicEntry(variadic),
    ];
    return '.SH ARGUMENTS\n${entries.join('\n')}\n';
  }

  String _argumentEntry(RegistryPositional positional) {
    final expression = _positionalExpression(positional);
    final label = positional.required
        ? '.B ${_macroText(expression)}'
        : '.RB [ ${_macroText(expression)} ]';
    return '.TP\n$label'
        '${_contractDescription(positional.description, _positionalContract(positional))}';
  }

  String _variadicEntry(RegistryVariadic? variadic) {
    final description =
        variadic?.description ?? 'Trailing arguments passed after --.';
    return '.TP\n.BR -- ${_macroText(_variadicExpression(variadic))}'
        '\n${_roffText(description, lineStart: true)}';
  }

  String _options(
    List<String> commandPath,
    List<RegistryInputScope>? inputScopes, {
    List<RegistryFlag>? flags,
    List<RegistryOption>? options,
    List<RegistryAccessor>? accessors,
    List<RegistryOptionGroup>? optionGroups,
    Map<String, List<String>> conflicts = const {},
  }) {
    final scopes = inputScopes ?? const <RegistryInputScope>[];
    final currentPath = commandPath.skip(1).toList();
    bool samePath(List<String> left, List<String> right) =>
        left.length == right.length &&
        left.indexed.every((entry) => entry.$2 == right[entry.$1]);

    String subsection(String title, List<String> entries) =>
        '.SS $title\n${entries.join('\n')}\n';
    List<String> ordinaryEntries(RegistryInputScope scope) => [
      for (final flag in scope.flags ?? const <RegistryFlag>[])
        if (!flag.hidden) _flagEntry(flag),
      for (final option in scope.options ?? const <RegistryOption>[])
        if (!option.hidden) _optionEntry(option),
    ];

    final sections = <String>[];
    final current = scopes
        .where((scope) => samePath(scope.path, currentPath))
        .firstOrNull;
    if (current != null && currentPath.isNotEmpty) {
      final entries = ordinaryEntries(current);
      if (entries.isNotEmpty) {
        sections.add(subsection('Command options', entries));
      }
    }

    final inherited = [
      for (final scope in scopes)
        if (scope.path.isNotEmpty && !samePath(scope.path, currentPath)) scope,
    ];
    for (final scope in inherited.reversed) {
      final entries = ordinaryEntries(scope);
      if (entries.isEmpty) continue;
      final displayPath = [commandPath.first, ...scope.path].join(' ');
      sections.add(subsection('Inherited from $displayPath', entries));
    }

    final global = scopes.where((scope) => scope.path.isEmpty).firstOrNull;

    List<String> scopedAccessorEntries(RegistryInputScope scope) => [
      for (final accessor in scope.accessors ?? const <RegistryAccessor>[])
        ..._accessorEntries(accessor, accessor.name),
    ];
    void addAccessorSection(String title, RegistryInputScope? scope) {
      if (scope == null) return;
      final entries = scopedAccessorEntries(scope);
      if (entries.isNotEmpty) sections.add(subsection(title, entries));
    }

    addAccessorSection('Command accessor options', current);
    for (final scope in inherited.reversed) {
      final displayPath = [commandPath.first, ...scope.path].join(' ');
      addAccessorSection('Inherited accessor options from $displayPath', scope);
    }
    addAccessorSection('Global accessor options', global);

    final relationshipEntries = _relationshipEntries(
      flags: flags,
      options: options,
      accessors: accessors,
      optionGroups: optionGroups,
      conflicts: conflicts,
    );
    if (relationshipEntries.isNotEmpty) {
      sections.add(subsection('Option relationships', relationshipEntries));
    }

    final globalEntries = <String>[
      if (global != null) ...ordinaryEntries(global),
      for (final flag in Parser.controlFlags) _flagEntry(flag, contract: false),
    ];
    sections.add(subsection('Global options', globalEntries));
    return '.SH OPTIONS\n${sections.join('')}';
  }

  List<String> _relationshipEntries({
    List<RegistryFlag>? flags,
    List<RegistryOption>? options,
    List<RegistryAccessor>? accessors,
    List<RegistryOptionGroup>? optionGroups,
    Map<String, List<String>> conflicts = const {},
  }) {
    final visible = <String>{
      for (final flag in flags ?? const <RegistryFlag>[])
        if (!flag.hidden) flag.name,
      for (final option in options ?? const <RegistryOption>[])
        if (!option.hidden) option.name,
    };
    void addAccessorLeaves(RegistryAccessor accessor, String path) {
      final children = accessor.options;
      if (children == null) {
        visible.add(path);
      } else if (accessor.hidden != true) {
        for (final child in children) {
          addAccessorLeaves(child, '$path.${child.name}');
        }
      }
    }

    for (final accessor in accessors ?? const <RegistryAccessor>[]) {
      addAccessorLeaves(accessor, accessor.name);
    }

    String label(Iterable<String> names) =>
        names.map((name) => '--$name').join(', ');
    String entry(String names, String description) =>
        '.TP\n.B ${_macroText(names)}\n${_roffText(description, lineStart: true)}';

    final optionByName = {
      for (final option in options ?? const <RegistryOption>[])
        option.name: option,
    };
    final entries = <String>[
      for (final group in optionGroups ?? const <RegistryOptionGroup>[])
        if (group.members.every(visible.contains))
          entry(
            label(group.members),
            _groupRelationshipDescription(group, optionByName),
          ),
    ];

    final seenConflicts = <String>{};
    for (final conflict in conflicts.entries) {
      for (final target in conflict.value) {
        if (!visible.contains(conflict.key) || !visible.contains(target)) {
          continue;
        }
        final endpoints = [conflict.key, target]..sort();
        if (!seenConflicts.add(endpoints.join('|'))) continue;
        entries.add(
          entry(
            label(endpoints),
            'Explicit occurrences cannot be supplied together.',
          ),
        );
      }
    }
    return entries;
  }

  String _groupRelationshipDescription(
    RegistryOptionGroup group,
    Map<String, RegistryOption> optionByName,
  ) {
    final paired = group.members.any(
      (member) => optionByName[member]?.pairedOptions?.isNotEmpty == true,
    );
    final relationship = paired
        ? 'all members must be supplied together'
        : group.single
        ? 'select at most one member'
        : 'select one or more members';
    return [
      if (group.description != null && group.description!.isNotEmpty)
        group.description!,
      '(${group.required ? 'required' : 'optional'}; $relationship)',
    ].join(' ');
  }

  String _flagEntry(RegistryFlag flag, {bool contract = true}) {
    final long = flag.negatable == true
        ? '--[no-]${flag.name}'
        : '--${flag.name}';
    final label = flag.short == null ? long : '-${flag.short}, $long';
    final description = contract
        ? _contractDescription(flag.description, _flagContract(flag))
        : _entryDescription(flag.description);
    return '.TP\n.B ${_macroText(label)}$description';
  }

  String _optionEntry(RegistryOption option) {
    final long = '--${option.name}';
    final label = option.short == null ? long : '-${option.short}, $long';
    final value = _optionValueExpression(option.name, option.choices);
    return '.TP\n.BI ${_macroText(label)} ${_macroText(value)}'
        '${_contractDescription(option.description, _optionContract(option))}';
  }

  List<String> _accessorEntries(
    RegistryAccessor accessor,
    String accessorPath,
  ) {
    if (accessor.hidden == true) return const [];
    final children = accessor.options;
    if (children == null) {
      final value = _optionValueExpression(accessor.name, accessor.choices);
      return [
        '.TP\n.BI ${_macroText('--$accessorPath')} ${_macroText(value)}'
            '${_contractDescription(accessor.description, _accessorContract(accessor))}',
      ];
    }
    return [
      for (final child in children)
        ..._accessorEntries(child, '$accessorPath.${child.name}'),
    ];
  }

  List<String> _positionalContract(
    RegistryPositional positional,
  ) => _valueContract(
    valueType: positional.valueType,
    isRequired: positional.required,
    cardinality: positional.repeatable == true
        ? 'repeated; ${positional.required ? 1 : 0}..${positional.max} values'
        : 'scalar',
    unique: positional.unique == true,
    choices: positional.choices,
    min: positional.range?.min,
    max: positional.range?.max,
    step: positional.step,
    suffixes: positional.suffixes,
    allowedSchemes: positional.allowedSchemes,
    defaultValue: positional.defaultValue,
  );

  List<String> _flagContract(RegistryFlag flag) => [
    flag.defaultValue == null ? 'count' : 'boolean',
    'optional',
    'scalar',
    'default: ${flag.defaultValue ?? 0}',
  ];

  List<String> _optionContract(RegistryOption option) => _valueContract(
    valueType: option.valueType,
    isRequired: option.required,
    cardinality: option.repeatable == true ? 'repeated' : 'scalar',
    unique: option.unique == true,
    choices: option.choices,
    min: option.min,
    max: option.max,
    step: option.step,
    suffixes: option.suffixes,
    allowedSchemes: option.allowedSchemes,
    defaultValue: option.defaultValue,
  );

  List<String> _accessorContract(RegistryAccessor accessor) => _valueContract(
    valueType: accessor.valueType,
    isRequired: accessor.required,
    cardinality: 'scalar',
    choices: accessor.choices,
    min: accessor.min,
    max: accessor.max,
    step: accessor.step,
    defaultValue: accessor.defaultValue,
  );

  List<String> _valueContract({
    required String? valueType,
    required bool isRequired,
    required String cardinality,
    bool unique = false,
    List<String>? choices,
    num? min,
    num? max,
    num? step,
    List<String>? suffixes,
    List<String>? allowedSchemes,
    String? defaultValue,
  }) => [
    _valueKindLabel(valueType),
    isRequired ? 'required' : 'optional',
    cardinality,
    if (unique) 'unique',
    if (choices != null && choices.isNotEmpty) 'choices: ${choices.join(', ')}',
    if (min != null || max != null)
      'range: ${min ?? 'unbounded'}..${max ?? 'unbounded'}',
    if (step != null) 'step: $step',
    if (suffixes != null && suffixes.isNotEmpty)
      'suffixes: ${suffixes.join(', ')}',
    if (allowedSchemes != null && allowedSchemes.isNotEmpty)
      'schemes: ${allowedSchemes.join(', ')}',
    if (defaultValue != null) 'default: ${_displayDefault(defaultValue)}',
  ];

  String _displayDefault(String value) => value.isEmpty ? '""' : value;

  String _valueKindLabel(String? valueType) => switch (valueType) {
    'int' => 'integer',
    'double' => 'decimal',
    'file' => 'file',
    'folder' => 'folder (trailing separator)',
    'path' => 'path',
    'url' => 'hosted URL',
    'choice' => 'choice',
    _ => 'string',
  };

  String _contractDescription(String? description, List<String> details) {
    final text = [
      if (description != null && description.isNotEmpty) description,
      '(${details.join('; ')})',
    ].join(' ');
    return '\n${_roffText(text, lineStart: true)}';
  }

  String _optionValueExpression(String name, List<String>? choices) {
    return choices == null || choices.isEmpty
        ? name.toUpperCase()
        : '(${choices.map(_choiceToken).join('|')})';
  }

  String _entryDescription(String? description) =>
      description == null ? '' : '\n${_roffText(description, lineStart: true)}';

  String _choiceToken(String value) {
    final escaped = StringBuffer();
    for (final codeUnit in value.runes) {
      if (codeUnit == 0x0a) {
        escaped.write(r'\n');
      } else if (codeUnit == 0x0d) {
        escaped.write(r'\r');
      } else if (codeUnit == 0x09) {
        escaped.write(r'\t');
      } else if (codeUnit < 0x20 || codeUnit == 0x7f) {
        escaped.write(r'\u');
        escaped.write(codeUnit.toRadixString(16).padLeft(4, '0'));
      } else if (codeUnit == 0x5c) {
        escaped.write(r'\\');
      } else if (codeUnit == 0x7c) {
        escaped.write(r'\|');
      } else if (codeUnit == 0x28) {
        escaped.write(r'\(');
      } else if (codeUnit == 0x29) {
        escaped.write(r'\)');
      } else {
        escaped.writeCharCode(codeUnit);
      }
    }
    return escaped.toString();
  }

  String _macroText(String text) {
    final escaped = _escapeRoff(text);
    return text.contains(RegExp(r'\s')) ? '"$escaped"' : escaped;
  }

  String _escapeRoff(String text) =>
      text.replaceAll('\\', '\\e').replaceAll('"', '\\(dq');

  String _titleLine(String pageName, String? defaultSource) {
    final optional = [date, source ?? defaultSource, manualTitle];
    var lastSupplied = -1;
    for (final (index, value) in optional.indexed) {
      if (value != null) lastSupplied = index;
    }
    if (lastSupplied < 0) return '.TH ${pageName.toUpperCase()} 1';
    final arguments = [
      for (final value in optional.take(lastSupplied + 1)) _quoted(value ?? ''),
    ];
    return '.TH ${pageName.toUpperCase()} 1 ${arguments.join(' ')}';
  }

  String _quoted(String value) {
    if (value.contains('\n') || value.contains('\r')) {
      throw ArgumentError.value(
        value,
        'publication metadata',
        'must be single-line',
      );
    }
    return '"${_escapeRoff(value)}"';
  }

  String _paragraphs(String description) {
    final paragraphs = <String>[];
    final current = <String>[];
    void finishParagraph() {
      if (current.isEmpty) return;
      paragraphs.add(_roffText(current.join('\n'), lineStart: true));
      current.clear();
    }

    for (final line in description.split('\n')) {
      if (line.trim().isEmpty) {
        finishParagraph();
      } else {
        current.add(line);
      }
    }
    finishParagraph();
    return paragraphs.join('\n.PP\n');
  }

  String _roffText(String text, {required bool lineStart}) {
    final lines = text.replaceAll('\\', '\\e').split('\n');
    return [
      for (final (index, line) in lines.indexed)
        (index > 0 || lineStart) &&
                (line.startsWith('.') || line.startsWith("'"))
            ? '\\&$line'
            : line,
    ].join('\n');
  }
}
