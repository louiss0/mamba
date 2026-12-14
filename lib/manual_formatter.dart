import 'package:mamba/command.dart';
import 'package:mamba/errors.dart';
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

typedef _AccessorLeaf = ({RegistryAccessor leaf, String path});

typedef _CommandAliasScope = ({String name, List<Alias>? aliases});

typedef _PropagatedDocumentation = ({
  List<DocumentationEnvironmentVariable> environmentVariables,
  List<DocumentationFile> files,
});

const _emptyPropagatedDocumentation = (
  environmentVariables: <DocumentationEnvironmentVariable>[],
  files: <DocumentationFile>[],
);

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
    final pages = [
      _page(
        [registry.name],
        registry.shortDescription,
        registry.longDescription,
        defaultSource,
        exitStatuses: registry.exitStatuses,
        examples: registry.examples,
        environmentVariables: registry.environmentVariables,
        files: registry.files,
        seeAlso: registry.seeAlso,
        additionalSections: registry.additionalSections,
        positionals: registry.positionals,
        variadic: registry.variadic,
        inputScopes: registry.inputScopes,
        flags: registry.flags,
        options: registry.options,
        accessors: registry.accessors,
        optionGroups: registry.optionGroups,
        conflicts: registry.conflicts,
      ),
      ..._leaves(
        registry.commands,
        [registry.name],
        defaultSource,
        inheritedDocumentation: (
          environmentVariables: registry.environmentVariables ?? const [],
          files: registry.files ?? const [],
        ),
      ),
      for (final page in registry.authoredPages ?? const <AuthoredManualPage>[])
        _authoredPage(page, defaultSource),
    ];
    final paths = <String>{};
    for (final page in pages) {
      if (!paths.add(page.path)) {
        throw MambaRegistryError(
          'Manual page ${page.path} is generated more than once.',
        );
      }
    }
    return pages;
  }

  List<GeneratedManualPage> _leaves(
    List<RegistryCommand>? commands,
    List<String> path,
    String? defaultSource, {
    List<_CommandAliasScope> aliasScopes = const <_CommandAliasScope>[],
    _PropagatedDocumentation inheritedDocumentation =
        _emptyPropagatedDocumentation,
  }) {
    commands ??= const <RegistryCommand>[];
    return [
      for (final command in commands)
        ..._leavesFor(
          command,
          path,
          defaultSource,
          aliasScopes,
          inheritedDocumentation,
        ),
    ];
  }

  List<GeneratedManualPage> _leavesFor(
    RegistryCommand command,
    List<String> path,
    String? defaultSource,
    List<_CommandAliasScope> aliasScopes,
    _PropagatedDocumentation inheritedDocumentation,
  ) {
    final effectiveDocumentation = (
      environmentVariables: [
        ...inheritedDocumentation.environmentVariables,
        ...command.environmentVariables ??
            const <DocumentationEnvironmentVariable>[],
      ],
      files: [
        ...inheritedDocumentation.files,
        ...command.files ?? const <DocumentationFile>[],
      ],
    );
    final currentScopes = [
      ...aliasScopes,
      (name: command.name, aliases: command.aliases),
    ];
    if (command.isGroup) {
      final commandPath = [...path, command.name];
      return [
        if (_hasUsefulGroupPage(command))
          _groupPage(
            commandPath,
            command,
            defaultSource,
            currentScopes,
            effectiveDocumentation,
          ),
        ..._leaves(
          command.commands,
          commandPath,
          defaultSource,
          aliasScopes: currentScopes,
          inheritedDocumentation: effectiveDocumentation,
        ),
      ];
    }
    return [
      _page(
        [...path, command.name],
        command.shortDescription,
        command.longDescription,
        defaultSource,
        positionals: command.positionals,
        variadic: command.variadic,
        inputScopes: command.inputScopes,
        aliasScopes: currentScopes,
        automaticExitStatuses: true,
        exitStatuses: command.exitStatuses,
        examples: command.examples,
        environmentVariables: effectiveDocumentation.environmentVariables,
        files: effectiveDocumentation.files,
        seeAlso: command.seeAlso,
        additionalSections: command.additionalSections,
        flags: command.flags,
        options: command.options,
        accessors: command.accessors,
        optionGroups: command.optionGroups,
        conflicts: command.conflicts,
      ),
    ];
  }

  bool _hasUsefulGroupPage(RegistryCommand command) =>
      command.longDescription != null ||
      command.defaultCommandPath != null ||
      command.propagatesInputs ||
      command.exitStatuses?.isNotEmpty == true ||
      command.examples?.isNotEmpty == true ||
      command.environmentVariables?.isNotEmpty == true ||
      command.files?.isNotEmpty == true ||
      command.seeAlso?.isNotEmpty == true ||
      command.additionalSections?.isNotEmpty == true;

  GeneratedManualPage _groupPage(
    List<String> path,
    RegistryCommand command,
    String? defaultSource,
    List<_CommandAliasScope> aliasScopes,
    _PropagatedDocumentation documentation,
  ) {
    final pageName = path.join('-');
    final summary = command.shortDescription.split('\n').first;
    final description = _description(
      command.shortDescription,
      aliasDescription: _aliasDescription(aliasScopes),
      defaultPathDescription: _defaultPathDescription(
        command.defaultCommandPath,
      ),
      longDescription: command.longDescription,
    );
    return GeneratedManualPage(
      'man1/$pageName.1',
      '${_titleLine(pageName, defaultSource)}\n'
          '.SH NAME\n'
          '$pageName \\- ${_roffText(summary, lineStart: false)}\n'
          '.SH SYNOPSIS\n'
          '${_groupSynopsis(path, command)}\n'
          '.SH DESCRIPTION\n'
          '$description\n'
          '${_childCommands(command.commands)}'
          '${_options(path, command.inputScopes, groupPage: true, flags: command.flags, options: command.options, accessors: command.accessors, optionGroups: command.optionGroups, conflicts: command.conflicts)}'
          '${_exitStatus(command.exitStatuses)}'
          '${_environment(documentation.environmentVariables)}'
          '${_files(documentation.files)}'
          '${_examples(command.examples)}'
          '${_additionalSections(command.additionalSections)}'
          '${_seeAlso(command.seeAlso)}',
    );
  }

  String? _defaultPathDescription(List<String>? path) =>
      path == null ? null : 'Default command path: ${path.join(' ')}.';

  String _groupSynopsis(List<String> path, RegistryCommand command) => [
    '.B ${path.join(' ')}',
    ..._synopsisNamedInputLines(
      path,
      flags: command.flags,
      options: command.options,
      accessors: command.accessors,
      optionGroups: command.optionGroups,
      inputScopes: command.inputScopes,
    ),
    '.RI [ COMMAND ]',
    '.RI [ ARGS... ]',
  ].join('\n');

  String _childCommands(List<RegistryCommand>? commands) {
    final entries = [
      for (final command in commands ?? const <RegistryCommand>[])
        _childCommandEntry(command),
    ];
    if (entries.isEmpty) return '';
    return '.SH COMMANDS\n${entries.join('\n')}\n';
  }

  String _childCommandEntry(RegistryCommand command) {
    final aliases = _aliasNames(command.aliases);
    final label = aliases.isEmpty
        ? command.name
        : '${command.name} (aliases: $aliases)';
    return '.TP\n'
        '.B ${_macroText(label)}\n'
        '${_roffText(command.shortDescription.split('\n').first, lineStart: true)}';
  }

  GeneratedManualPage _authoredPage(
    AuthoredManualPage page,
    String? defaultSource,
  ) {
    final section = page.section.number;
    final description = _description(
      page.shortDescription,
      longDescription: page.longDescription,
    );
    return GeneratedManualPage(
      'man$section/${page.name}.$section',
      '${_titleLine(page.name, defaultSource, section: section)}\n'
          '.SH NAME\n'
          '${page.name} \\- ${_roffText(page.shortDescription.split('\n').first, lineStart: false)}\n'
          '.SH DESCRIPTION\n'
          '$description\n'
          '${_environment(page.environmentVariables)}'
          '${_files(page.files)}'
          '${_examples(page.examples)}'
          '${_additionalSections(page.additionalSections)}'
          '${_seeAlso(page.seeAlso)}',
    );
  }

  GeneratedManualPage _page(
    List<String> path,
    String shortDescription,
    String? longDescription,
    String? defaultSource, {
    List<RegistryPositional>? positionals,
    RegistryVariadic? variadic,
    List<RegistryInputScope>? inputScopes,
    List<_CommandAliasScope>? aliasScopes,
    bool automaticExitStatuses = false,
    List<DocumentationExitStatus>? exitStatuses,
    List<DocumentationExample>? examples,
    List<DocumentationEnvironmentVariable>? environmentVariables,
    List<DocumentationFile>? files,
    List<DocumentationReference>? seeAlso,
    List<DocumentationSection>? additionalSections,
    List<RegistryFlag>? flags,
    List<RegistryOption>? options,
    List<RegistryAccessor>? accessors,
    List<RegistryOptionGroup>? optionGroups,
    Map<String, List<String>> conflicts = const {},
  }) {
    final pageName = path.join('-');
    final summary = shortDescription.split('\n').first;
    final description = _description(
      shortDescription,
      aliasDescription: _aliasDescription(aliasScopes),
      longDescription: longDescription,
    );
    return GeneratedManualPage(
      'man1/$pageName.1',
      '${_titleLine(pageName, defaultSource)}\n'
          '.SH NAME\n'
          '$pageName \\- ${_roffText(summary, lineStart: false)}\n'
          '.SH SYNOPSIS\n'
          '${_synopsis(path, positionals, variadic, flags: flags, options: options, accessors: accessors, optionGroups: optionGroups, inputScopes: inputScopes)}\n'
          '.SH DESCRIPTION\n'
          '$description\n'
          '${_arguments(positionals, variadic)}'
          '${_options(path, inputScopes, flags: flags, options: options, accessors: accessors, optionGroups: optionGroups, conflicts: conflicts)}'
          '${_exitStatus(exitStatuses, automatic: automaticExitStatuses)}'
          '${_environment(environmentVariables)}'
          '${_files(files)}'
          '${_examples(examples)}'
          '${_additionalSections(additionalSections)}'
          '${_seeAlso(seeAlso)}',
    );
  }

  String _description(
    String shortDescription, {
    String? aliasDescription,
    String? defaultPathDescription,
    String? longDescription,
  }) {
    final plain = [
      shortDescription,
      ?aliasDescription,
      ?defaultPathDescription,
    ].join('\n\n');
    return [
      _paragraphs(plain),
      if (longDescription != null) _lightweightMarkup(longDescription),
    ].where((part) => part.isNotEmpty).join('\n.PP\n');
  }

  String? _aliasDescription(List<_CommandAliasScope>? scopes) {
    final segments = [
      for (final scope in scopes ?? const <_CommandAliasScope>[])
        if (scope.aliases case final aliases? when aliases.isNotEmpty)
          '${scope.name} may be spelled ${_aliasNames(aliases)}',
    ];
    if (segments.isEmpty) return null;
    return 'Aliases: ${segments.join('; ')}.';
  }

  String _aliasNames(List<Alias>? aliases) => [
    for (final alias in aliases ?? const <Alias>[])
      '${alias.name}${alias.deprecated ? ' (deprecated)' : ''}',
  ].join(', ');

  String _synopsis(
    List<String> path,
    List<RegistryPositional>? positionals,
    RegistryVariadic? variadic, {
    List<RegistryFlag>? flags,
    List<RegistryOption>? options,
    List<RegistryAccessor>? accessors,
    List<RegistryOptionGroup>? optionGroups,
    List<RegistryInputScope>? inputScopes,
  }) {
    return [
      '.B ${path.join(' ')}',
      ..._synopsisNamedInputLines(
        path,
        flags: flags,
        options: options,
        accessors: accessors,
        optionGroups: optionGroups,
        inputScopes: inputScopes,
      ),
      for (final positional in positionals ?? const <RegistryPositional>[])
        _synopsisPositional(positional),
      ..._synopsisVariadic(variadic),
    ].join('\n');
  }

  List<String> _synopsisNamedInputLines(
    List<String> path, {
    List<RegistryFlag>? flags,
    List<RegistryOption>? options,
    List<RegistryAccessor>? accessors,
    List<RegistryOptionGroup>? optionGroups,
    List<RegistryInputScope>? inputScopes,
  }) {
    final ordered = _orderedInputsByScope(
      path.skip(1).toList(),
      inputScopes,
      fallbackFlags: flags,
      fallbackOptions: options,
      fallbackAccessors: accessors,
    );
    return [
      for (final flag in ordered.flags)
        if (!flag.hidden) _synopsisFlag(flag),
      ..._synopsisNamedOptions(ordered.options, optionGroups),
      for (final accessor in ordered.accessors)
        ..._synopsisAccessor(accessor, accessor.name),
    ];
  }

  String _synopsisFlag(RegistryFlag flag) {
    final expression = flag.defaultValue == null
        ? '(--${flag.name})+'
        : flag.negatable == true
        ? '--${flag.name}|--no-${flag.name}'
        : '--${flag.name}';
    return '.RI [ ${_macroText(expression)} ]';
  }

  String _synopsisOption(RegistryOption option) {
    return _synopsisValueOption(
      '--${option.name}',
      _optionValueExpression(option.name, option.choices),
      required: option.required,
      repeatable: option.repeatable == true,
    );
  }

  List<String> _synopsisNamedOptions(
    List<RegistryOption> options,
    List<RegistryOptionGroup>? optionGroups,
  ) {
    final optionByName = {for (final option in options) option.name: option};
    final groupByMember = <String, RegistryOptionGroup>{
      for (final group in optionGroups ?? const <RegistryOptionGroup>[])
        for (final member in group.members) member: group,
    };
    final emittedGroups = <RegistryOptionGroup>{};
    final lines = <String>[];
    for (final option in options) {
      if (option.hidden) continue;
      final line = _synopsisNamedOption(
        option,
        optionByName,
        groupByMember,
        emittedGroups,
      );
      if (line != null) lines.add(line);
    }
    return lines;
  }

  String? _synopsisNamedOption(
    RegistryOption option,
    Map<String, RegistryOption> optionByName,
    Map<String, RegistryOptionGroup> groupByMember,
    Set<RegistryOptionGroup> emittedGroups,
  ) {
    if (option.pairedOptions == null) return _synopsisOption(option);
    final group = groupByMember[option.name];
    if (group == null || !emittedGroups.add(group)) return null;
    final members = [
      for (final member in group.members)
        if (optionByName[member] case final memberOption?)
          if (!memberOption.hidden) memberOption,
    ];
    if (members.length != group.members.length) return null;
    return _synopsisOptionGroup(group, members);
  }

  String _synopsisOptionGroup(
    RegistryOptionGroup group,
    List<RegistryOption> members,
  ) {
    String memberExpression(RegistryOption option) {
      final name = '--${option.name}';
      final value = _optionValueExpression(option.name, option.choices);
      return '$name $value';
    }

    final paired = members.any(
      (option) => option.pairedOptions?.isNotEmpty == true,
    );
    final expression = paired
        ? members.map(memberExpression).join(' ')
        : '(${members.map(memberExpression).join('|')})${group.single ? '' : '{1,${members.length}}'}';
    if (group.required) return '.B ${_macroText(expression)}';
    return '.RI [ ${_macroText(expression)} ]';
  }

  List<_AccessorLeaf> _accessorLeaves(
    RegistryAccessor accessor,
    String accessorPath,
  ) {
    if (accessor.hidden == true) return const [];
    final children = accessor.options;
    if (children == null) return [(leaf: accessor, path: accessorPath)];
    return [
      for (final child in children)
        ..._accessorLeaves(child, '$accessorPath.${child.name}'),
    ];
  }

  List<String> _synopsisAccessor(
    RegistryAccessor accessor,
    String accessorPath,
  ) {
    return [
      for (final leaf in _accessorLeaves(accessor, accessorPath))
        _synopsisValueOption(
          '--${leaf.path}',
          _optionValueExpression(leaf.leaf.name, leaf.leaf.choices),
          required: leaf.leaf.required,
          repeatable: false,
        ),
    ];
  }

  String _synopsisValueOption(
    String name,
    String value, {
    required bool required,
    required bool repeatable,
  }) {
    final base = '$name $value';
    final expression = repeatable ? '($base)+' : base;
    if (required) {
      if (repeatable) return '.B ${_macroText(expression)}';
      return '.BI ${_macroText(name)} ${_spacedMacroText(value)}';
    }
    if (repeatable || value.startsWith('(')) {
      return '.RI [ ${_macroText(expression)} ]';
    }
    return '.RI [ ${_macroText(name)} ${_spacedMacroText(value)} ]';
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
    return '.TP\n.BR -- ${_spacedMacroText(_variadicExpression(variadic))}'
        '\n${_lightweightInline(description)}';
  }

  bool _samePath(List<String> left, List<String> right) =>
      left.length == right.length &&
      left.indexed.every((entry) => entry.$2 == right[entry.$1]);

  ({
    RegistryInputScope? current,
    List<RegistryInputScope> inheritedNearestFirst,
    RegistryInputScope? global,
  })
  _partitionInputScopes(
    List<String> currentPath,
    List<RegistryInputScope> scopes,
  ) {
    final current = scopes
        .where((scope) => _samePath(scope.path, currentPath))
        .firstOrNull;
    final inherited = [
      for (final scope in scopes)
        if (scope.path.isNotEmpty && !_samePath(scope.path, currentPath)) scope,
    ];
    return (
      current: current,
      inheritedNearestFirst: inherited.reversed.toList(),
      global: scopes.where((scope) => scope.path.isEmpty).firstOrNull,
    );
  }

  ({
    List<RegistryFlag> flags,
    List<RegistryOption> options,
    List<RegistryAccessor> accessors,
  })
  _orderedInputsByScope(
    List<String> currentPath,
    List<RegistryInputScope>? inputScopes, {
    List<RegistryFlag>? fallbackFlags,
    List<RegistryOption>? fallbackOptions,
    List<RegistryAccessor>? fallbackAccessors,
  }) {
    final scopes = inputScopes ?? const <RegistryInputScope>[];
    if (scopes.isEmpty) {
      return (
        flags: fallbackFlags ?? const <RegistryFlag>[],
        options: fallbackOptions ?? const <RegistryOption>[],
        accessors: fallbackAccessors ?? const <RegistryAccessor>[],
      );
    }
    final partitioned = _partitionInputScopes(currentPath, scopes);
    final current = partitioned.current;
    final orderedScopes = [
      if (current != null && currentPath.isNotEmpty) current,
      ...partitioned.inheritedNearestFirst,
      ?partitioned.global,
    ];
    return (
      flags: [
        for (final scope in orderedScopes)
          ...scope.flags ?? const <RegistryFlag>[],
      ],
      options: [
        for (final scope in orderedScopes)
          ...scope.options ?? const <RegistryOption>[],
      ],
      accessors: [
        for (final scope in orderedScopes)
          ...scope.accessors ?? const <RegistryAccessor>[],
      ],
    );
  }

  String _options(
    List<String> commandPath,
    List<RegistryInputScope>? inputScopes, {
    bool groupPage = false,
    List<RegistryFlag>? flags,
    List<RegistryOption>? options,
    List<RegistryAccessor>? accessors,
    List<RegistryOptionGroup>? optionGroups,
    Map<String, List<String>> conflicts = const {},
  }) {
    final scopes = inputScopes ?? const <RegistryInputScope>[];
    final currentPath = commandPath.skip(1).toList();

    String subsection(String title, List<String> entries) =>
        '.SS $title\n${entries.join('\n')}\n';
    List<String> ordinaryEntries(RegistryInputScope scope) => [
      for (final flag in scope.flags ?? const <RegistryFlag>[])
        if (!flag.hidden) _flagEntry(flag),
      for (final option in scope.options ?? const <RegistryOption>[])
        if (!option.hidden) _optionEntry(option),
    ];

    final sections = <String>[];
    final partitioned = _partitionInputScopes(currentPath, scopes);
    final current = partitioned.current;
    if (current != null && currentPath.isNotEmpty) {
      final entries = ordinaryEntries(current);
      if (entries.isNotEmpty) {
        sections.add(
          subsection(groupPage ? 'Group options' : 'Command options', entries),
        );
      }
    }

    for (final scope in partitioned.inheritedNearestFirst) {
      final entries = ordinaryEntries(scope);
      if (entries.isEmpty) continue;
      final displayPath = [commandPath.first, ...scope.path].join(' ');
      sections.add(subsection('Inherited from $displayPath', entries));
    }

    final global = partitioned.global;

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
    for (final scope in partitioned.inheritedNearestFirst) {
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

  String _exitStatus(
    List<DocumentationExitStatus>? authored, {
    bool automatic = false,
  }) {
    final entries = <int, String>{
      if (automatic) ...const {
        0: 'Successful completion.',
        1: 'Command-line parsing or validation failed.',
      },
      for (final entry in authored ?? const <DocumentationExitStatus>[])
        entry.status: entry.description,
    };
    if (entries.isEmpty) return '';
    final statuses = entries.keys.toList()..sort();
    final rendered = [
      for (final status in statuses)
        '.TP\n.B $status\n${_lightweightInline(entries[status]!)}',
    ];
    return '.SH EXIT STATUS\n${rendered.join('\n')}\n';
  }

  String _environment(List<DocumentationEnvironmentVariable>? variables) {
    if (variables == null || variables.isEmpty) return '';
    final rendered = [
      for (final variable in variables)
        '.TP\n'
            '.B ${variable.name}\n'
            '${_lightweightInline(variable.description)}',
    ];
    return '.SH ENVIRONMENT\n${rendered.join('\n')}\n';
  }

  String _additionalSections(List<DocumentationSection>? sections) {
    if (sections == null || sections.isEmpty) return '';
    final rendered = [
      for (final section in sections)
        '.SH ${_macroText(section.title)}\n${switch (section) {
          LightweightDocumentationSection lightweight => _lightweightMarkup(lightweight.body),
          BlockDocumentationSection typed => _semanticBlocks(typed.blocks),
        }}',
    ];
    return '${rendered.join('\n')}\n';
  }

  String _semanticBlocks(List<DocumentationBlock> blocks) {
    final rendered = [for (final block in blocks) _semanticBlock(block)];
    return rendered.join('\n.PP\n');
  }

  String _semanticBlock(DocumentationBlock block) => switch (block) {
    ParagraphDocumentationBlock paragraph => _protectRoffLineStarts(
      paragraph.inlines.map(_semanticInline).join(),
    ),
    LiteralDocumentationBlock literal => _literalBlock(literal.literal),
    BulletListDocumentationBlock list => _semanticList(
      list.items,
      numbered: false,
    ),
    NumberedListDocumentationBlock list => _semanticList(
      list.items,
      numbered: true,
    ),
  };

  String _semanticList(
    List<DocumentationListItem> items, {
    required bool numbered,
  }) {
    final indent = numbered ? 4 : 2;
    final rendered = [
      for (final (index, item) in items.indexed)
        _semanticListItem(
          item,
          numbered ? '${index + 1}. 4' : r'\[bu] 2',
          indent,
        ),
    ];
    return rendered.join('\n');
  }

  String _semanticListItem(
    DocumentationListItem item,
    String marker,
    int indent,
  ) {
    final rendered = [
      for (final block in item.blocks) _semanticListItemBlock(block, indent),
    ];
    return '.IP $marker\n${rendered.join('\n.sp\n')}';
  }

  String _semanticListItemBlock(DocumentationBlock block, int indent) {
    return switch (block) {
      BulletListDocumentationBlock list =>
        '.RS $indent\n${_semanticList(list.items, numbered: false)}\n.RE',
      NumberedListDocumentationBlock list =>
        '.RS $indent\n${_semanticList(list.items, numbered: true)}\n.RE',
      _ => _semanticBlock(block),
    };
  }

  String _semanticInline(DocumentationInline inline) => switch (inline) {
    TextDocumentationInline text => _escapeRoff(text.text),
    EmphasisDocumentationInline emphasis =>
      '\\fI${_escapeRoff(emphasis.text)}\\fR',
    StrongDocumentationInline strong => '\\fB${_escapeRoff(strong.text)}\\fR',
    LiteralDocumentationInline literal =>
      '\\f(CR${_escapeRoff(literal.text)}\\fR',
    HyperlinkDocumentationInline hyperlink => _escapeRoff(
      '${hyperlink.label} <${hyperlink.uri}>',
    ),
    ManualPageDocumentationInline manual =>
      '\\fB${_escapeRoff(manual.name)}\\fR(${manual.section.number})',
    CommandDocumentationInline command =>
      '\\fB${_escapeRoff(command.name)}\\fR',
    FlagDocumentationInline flag => '\\fB${_escapeRoff(flag.spelling)}\\fR',
    ArgumentDocumentationInline argument =>
      '\\fI${_escapeRoff(argument.placeholder)}\\fR',
    PathDocumentationInline path => '\\fI${_escapeRoff(path.path)}\\fR',
    EnvironmentVariableDocumentationInline variable =>
      '\\fB${_escapeRoff(variable.name)}\\fR',
  };

  String _lightweightMarkup(String source) {
    final lines = source
        .replaceAll('\r\n', '\n')
        .replaceAll('\r', '\n')
        .split('\n');
    final blocks = <String>[];
    var index = 0;

    bool isBlank(String line) => line.trim().isEmpty;
    bool isIndentedLiteral(String line) =>
        line.startsWith('    ') || line.startsWith('\t');
    final listItemPattern = RegExp(
      r'^[ \t]{0,3}(?:(?<bullet>[-*])\s+|(?<number>\d+)\.\s+)(?<text>.+)$',
    );
    final fenceStartPattern = RegExp(r'^[ \t]{0,3}```');
    RegExpMatch? listItem(String line) => listItemPattern.firstMatch(line);
    bool isFenceStart(String line) => fenceStartPattern.hasMatch(line);
    bool startsBlock(int lineIndex) {
      final line = lines[lineIndex];
      return isIndentedLiteral(line) ||
          listItem(line) != null ||
          isFenceStart(line);
    }

    String stripLiteralIndent(String line) =>
        line.startsWith('\t') ? line.substring(1) : line.substring(4);

    while (index < lines.length) {
      if (isBlank(lines[index])) {
        index++;
        continue;
      }

      if (isFenceStart(lines[index])) {
        var end = index + 1;
        while (end < lines.length && lines[end].trim() != '```') {
          end++;
        }
        if (end < lines.length) {
          blocks.add(_literalBlock(lines.sublist(index + 1, end).join('\n')));
          index = end + 1;
          continue;
        }
      }

      if (isIndentedLiteral(lines[index])) {
        final literalLines = <String>[];
        while (index < lines.length) {
          if (isIndentedLiteral(lines[index])) {
            literalLines.add(stripLiteralIndent(lines[index]));
            index++;
            continue;
          }
          if (isBlank(lines[index]) &&
              index + 1 < lines.length &&
              isIndentedLiteral(lines[index + 1])) {
            literalLines.add('');
            index++;
            continue;
          }
          break;
        }
        blocks.add(_literalBlock(literalLines.join('\n')));
        continue;
      }

      if (listItem(lines[index]) case final firstItem?) {
        final numberedList = firstItem.namedGroup('number') != null;
        final items = <String>[];
        while (index < lines.length) {
          final item = listItem(lines[index]);
          if (item == null ||
              (item.namedGroup('number') != null) != numberedList) {
            break;
          }
          final marker = item.namedGroup('number') == null
              ? r'\[bu] 2'
              : '${item.namedGroup('number')}. 4';
          items.add(
            '.IP $marker\n${_lightweightInline(item.namedGroup('text')!)}',
          );
          index++;
        }
        blocks.add(items.join('\n'));
        continue;
      }

      final paragraph = <String>[];
      while (index < lines.length && !isBlank(lines[index])) {
        if (paragraph.isNotEmpty && startsBlock(index)) break;
        paragraph.add(lines[index]);
        index++;
      }
      if (paragraph.isNotEmpty) {
        blocks.add(_lightweightInline(paragraph.join('\n')));
      }
    }
    return blocks.join('\n.PP\n');
  }

  String _lightweightInline(String text) {
    final rendered = StringBuffer();
    var index = 0;

    int delimiterRun(int start) {
      var end = start;
      while (end < text.length && text[end] == '*') {
        end++;
      }
      return end - start;
    }

    int closingDelimiterRun(int start, int length) {
      var position = start;
      while (position < text.length) {
        final next = text.indexOf('*', position);
        if (next < 0) return -1;
        final run = delimiterRun(next);
        if (run == length) return next;
        position = next + run;
      }
      return -1;
    }

    void plain(String value) => rendered.write(_escapeRoff(value));

    int linkTargetEnd(int start) {
      var nestedParentheses = 0;
      for (var position = start; position < text.length; position++) {
        if (text[position] == '(') {
          nestedParentheses++;
        } else if (text[position] == ')') {
          if (nestedParentheses == 0) return position;
          nestedParentheses--;
        }
      }
      return -1;
    }

    while (index < text.length) {
      if (text[index] == '*') {
        final run = delimiterRun(index);
        if (run <= 2) {
          final closing = closingDelimiterRun(index + run, run);
          if (closing >= 0) {
            final content = text.substring(index + run, closing);
            if (content.isNotEmpty &&
                content.trim() == content &&
                !content.contains('*') &&
                !content.contains('\n') &&
                !content.contains('\r')) {
              final font = run == 2 ? 'B' : 'I';
              rendered.write('\\f$font${_escapeRoff(content)}\\fR');
              index = closing + run;
              continue;
            }
          }
        }
        plain(text.substring(index, index + run));
        index += run;
        continue;
      }

      if (text[index] == '`') {
        var end = index;
        while (end < text.length && text[end] == '`') {
          end++;
        }
        final run = end - index;
        final closing = run == 1 ? text.indexOf('`', index + 1) : -1;
        if (closing > index + 1) {
          final content = text.substring(index + 1, closing);
          if (!content.contains('\n') && !content.contains('\r')) {
            rendered.write('\\f(CR${_escapeRoff(content)}\\fR');
            index = closing + 1;
            continue;
          }
        }
        plain(text.substring(index, index + run));
        index += run;
        continue;
      }

      if (text[index] == '[') {
        final labelEnd = text.indexOf('](', index + 1);
        if (labelEnd > index + 1) {
          final end = linkTargetEnd(labelEnd + 2);
          if (end > labelEnd + 2) {
            final label = text.substring(index + 1, labelEnd);
            final uri = text.substring(labelEnd + 2, end);
            final construct = text.substring(index, end + 1);
            final valid =
                !label.contains('\n') &&
                !label.contains('\r') &&
                uri.isNotEmpty &&
                !RegExp(r'\s').hasMatch(uri);
            if (valid) {
              rendered.write('${_escapeRoff(label)} <${_escapeRoff(uri)}>');
            } else {
              plain(construct);
            }
            index = end + 1;
            continue;
          }
        }
      }

      plain(text[index]);
      index++;
    }
    return _protectRoffLineStarts(rendered.toString());
  }

  bool _requiresRoffLineStartGuard(String line) =>
      line.startsWith('.') || line.startsWith("'");

  String _protectRoffLineStarts(String text) => [
    for (final line in text.split('\n'))
      _requiresRoffLineStartGuard(line) ? '\\&$line' : line,
  ].join('\n');

  String _literalBlock(String literal) =>
      '.RS 4\n.nf\n${_roffText(literal, lineStart: true)}\n.fi\n.RE';

  String _seeAlso(List<DocumentationReference>? references) {
    if (references == null || references.isEmpty) return '';
    final entries = [
      for (final reference in references)
        switch (reference) {
          ManualPageDocumentationReference manual =>
            '.BR ${_macroText(manual.name)} (${manual.section.number})',
          UriDocumentationReference uri => _roffText(
            uri.label == null ? uri.uri : '${uri.label}: ${uri.uri}',
            lineStart: true,
          ),
        },
    ];
    return '.SH SEE ALSO\n${entries.join('\n.PP\n')}\n';
  }

  String _files(List<DocumentationFile>? files) {
    if (files == null || files.isEmpty) return '';
    final rendered = [
      for (final file in files)
        '.TP\n'
            '.B ${_macroText(file.path)}\n'
            '${_lightweightInline(file.description)}',
    ];
    return '.SH FILES\n${rendered.join('\n')}\n';
  }

  String _examples(List<DocumentationExample>? examples) {
    if (examples == null || examples.isEmpty) return '';
    final rendered = [
      for (final example in examples)
        '.PP\n'
            '${_literalBlock(example.literal)}'
            '${example.description == null ? '' : '\n.PP\n${_lightweightMarkup(example.description!)}'}',
    ];
    return '.SH EXAMPLES\n${rendered.join('\n')}\n';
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
    for (final accessor in accessors ?? const <RegistryAccessor>[]) {
      for (final leaf in _accessorLeaves(accessor, accessor.name)) {
        visible.add(leaf.path);
      }
    }

    String label(Iterable<String> names) =>
        names.map((name) => '--$name').join(', ');
    String entry(String names, String renderedDescription) =>
        '.TP\n.B ${_macroText(names)}\n$renderedDescription';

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
            _roffText(
              'Explicit occurrences cannot be supplied together.',
              lineStart: true,
            ),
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
    return _inlineDescriptionWithSuffix(
      group.description,
      '(${group.required ? 'required' : 'optional'}; $relationship)',
    );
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
    return '.TP\n.BI ${_macroText(label)} ${_spacedMacroText(value)}'
        '${_contractDescription(option.description, _optionContract(option))}';
  }

  List<String> _accessorEntries(
    RegistryAccessor accessor,
    String accessorPath,
  ) {
    return [
      for (final leaf in _accessorLeaves(accessor, accessorPath))
        '.TP\n.BI ${_macroText('--${leaf.path}')} ${_spacedMacroText(_optionValueExpression(leaf.leaf.name, leaf.leaf.choices))}'
            '${_contractDescription(leaf.leaf.description, _accessorContract(leaf.leaf))}',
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

  String _contractDescription(String? description, List<String> details) =>
      '\n${_inlineDescriptionWithSuffix(description, '(${details.join('; ')})')}';

  String _inlineDescriptionWithSuffix(String? description, String suffix) => [
    if (description != null && description.isNotEmpty)
      _lightweightInline(description),
    _roffText(suffix, lineStart: false),
  ].join(' ');

  String _optionValueExpression(String name, List<String>? choices) {
    return choices == null || choices.isEmpty
        ? name.toUpperCase()
        : '(${choices.map(_choiceToken).join('|')})';
  }

  String _entryDescription(String? description) =>
      description == null ? '' : '\n${_lightweightInline(description)}';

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
      } else if (const [
        0x7c,
        0x28,
        0x29,
        0x7b,
        0x7d,
        0x5b,
        0x5d,
        0x2c,
        0x2b,
      ].contains(codeUnit)) {
        escaped.write(r'\');
        escaped.writeCharCode(codeUnit);
      } else {
        escaped.writeCharCode(codeUnit);
      }
    }
    return escaped.toString();
  }

  String _spacedMacroText(String text) => _macroText(' $text');

  String _macroText(String text) {
    final escaped = _escapeRoff(text);
    return text.contains(RegExp(r'\s')) ? '"$escaped"' : escaped;
  }

  String _escapeRoff(String text) =>
      text.replaceAll('\\', '\\e').replaceAll('"', '\\(dq');

  String _titleLine(String pageName, String? defaultSource, {int section = 1}) {
    final optional = [date, source ?? defaultSource, manualTitle];
    var lastSupplied = -1;
    for (final (index, value) in optional.indexed) {
      if (value != null) lastSupplied = index;
    }
    if (lastSupplied < 0) {
      return '.TH ${pageName.toUpperCase()} $section';
    }
    final arguments = [
      for (final value in optional.take(lastSupplied + 1)) _quoted(value ?? ''),
    ];
    return '.TH ${pageName.toUpperCase()} $section ${arguments.join(' ')}';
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
        (index > 0 || lineStart) && _requiresRoffLineStartGuard(line)
            ? '\\&$line'
            : line,
    ].join('\n');
  }
}
