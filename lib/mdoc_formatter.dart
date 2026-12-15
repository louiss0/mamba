import 'package:mamba/command.dart';
import 'package:mamba/errors.dart';
import 'package:mamba/manual_formatter.dart';
import 'package:mamba/parser.dart';
import 'package:mamba/registry.dart';
import 'package:mamba/src/alias_labels.dart';
import 'package:mamba/src/lightweight_documentation_markup.dart';
import 'package:mamba/src/manual_relationships.dart';
import 'package:mamba/src/registry_inputs.dart';

/// Macro names that `mdoc` invokes when they appear as macro arguments.
const _callableMdocMacros = {
  'Ac',
  'Ad',
  'An',
  'Ao',
  'Ap',
  'Aq',
  'Ar',
  'At',
  'Bc',
  'Bo',
  'Bq',
  'Brc',
  'Bro',
  'Brq',
  'Bsx',
  'Bx',
  'Cd',
  'Cm',
  'Dc',
  'Do',
  'Dq',
  'Dv',
  'Dx',
  'Ec',
  'Em',
  'En',
  'Eo',
  'Er',
  'Es',
  'Ev',
  'Fa',
  'Fc',
  'Fl',
  'Fn',
  'Fr',
  'Ft',
  'Fx',
  'Ic',
  'In',
  'Li',
  'Lk',
  'Ms',
  'Mt',
  'Nm',
  'No',
  'Ns',
  'Nx',
  'Oc',
  'Oo',
  'Op',
  'Ot',
  'Ox',
  'Pa',
  'Pc',
  'Pf',
  'Po',
  'Pq',
  'Qc',
  'Ql',
  'Qo',
  'Qq',
  'Sc',
  'So',
  'Sq',
  'Sx',
  'Sy',
  'Ta',
  'Tn',
  'Ux',
  'Va',
  'Vt',
  'Xc',
  'Xo',
  'Xr',
};

const _mdocDelimiterCharacters = '([.,;:)]?!|';
const _trailingPunctuationCharacters = '.,;:!?)]}';

/// The semantic `mdoc(7)` manual-page formatter.
///
/// The adapter preserves registry input-scope provenance in `OPTIONS`
/// subsections, lowers lightweight or typed inline documentation to semantic
/// macros, explains command-path aliases and default command paths as
/// generated prose, and renders paired, selected, and conflicting input
/// relationships in `SYNOPSIS` notation and an `Option relationships`
/// subsection. Richer typed block typography remains deferred.
final class MambaMdocPageFormatter implements ManPageFormatter {
  /// Creates a formatter with optional publication metadata.
  const new({this.date, this.source});

  /// The single-line revision date rendered by `.Dd`, verbatim when supplied.
  final String? date;

  /// The single-line project source or version rendered by `.Os`.
  final String? source;

  @override
  List<GeneratedManualPage> format(RegistryRecord registry) {
    final defaultSource =
        source ??
        (registry.version == null
            ? null
            : '${registry.name} ${registry.version}');
    final pages = [
      _commandPage(
        [registry.name],
        shortDescription: registry.shortDescription,
        longDescription: registry.longDescription,
        source: defaultSource,
        positionals: registry.positionals,
        variadic: registry.variadic,
        inputScopes: registry.inputScopes,
        flags: registry.flags,
        options: registry.options,
        accessors: registry.accessors,
        optionGroups: registry.optionGroups,
        conflicts: registry.conflicts,
        defaultCommandPath: registry.defaultCommandPath,
        exitStatuses: registry.exitStatuses,
        examples: registry.examples,
        environmentVariables: registry.environmentVariables,
        files: registry.files,
        seeAlso: registry.seeAlso,
        additionalSections: registry.additionalSections,
      ),
      ..._commandPages(
        registry.commands,
        [registry.name],
        defaultSource,
        environmentVariables:
            registry.environmentVariables ??
            const <DocumentationEnvironmentVariable>[],
        files: registry.files ?? const <DocumentationFile>[],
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

  List<GeneratedManualPage> _commandPages(
    List<RegistryCommand>? commands,
    List<String> path,
    String? source, {
    required List<DocumentationEnvironmentVariable> environmentVariables,
    required List<DocumentationFile> files,
    List<ManualAliasScope> aliasScopes = const <ManualAliasScope>[],
  }) {
    return [
      for (final command in commands ?? const <RegistryCommand>[])
        ...() {
          final commandPath = [...path, command.name];
          final effectiveVariables = [
            ...environmentVariables,
            ...command.environmentVariables ??
                const <DocumentationEnvironmentVariable>[],
          ];
          final effectiveFiles = [
            ...files,
            ...command.files ?? const <DocumentationFile>[],
          ];
          final currentScopes = [
            ...aliasScopes,
            (name: command.name, aliases: command.aliases),
          ];
          return [
            if (!command.isGroup || _usefulGroup(command))
              _commandPage(
                commandPath,
                shortDescription: command.shortDescription,
                longDescription: command.longDescription,
                source: source,
                positionals: command.positionals,
                variadic: command.variadic,
                inputScopes: command.inputScopes,
                flags: command.flags,
                options: command.options,
                accessors: command.accessors,
                optionGroups: command.optionGroups,
                conflicts: command.conflicts,
                aliasScopes: currentScopes,
                defaultCommandPath: command.isGroup
                    ? command.defaultCommandPath
                    : null,
                automaticExitStatuses: !command.isGroup,
                exitStatuses: command.exitStatuses,
                examples: command.examples,
                environmentVariables: effectiveVariables,
                files: effectiveFiles,
                seeAlso: command.seeAlso,
                additionalSections: command.additionalSections,
                childCommands: command.commands,
                groupPage: command.isGroup,
              ),
            if (command.isGroup)
              ..._commandPages(
                command.commands,
                commandPath,
                source,
                environmentVariables: effectiveVariables,
                files: effectiveFiles,
                aliasScopes: currentScopes,
              ),
          ];
        }(),
    ];
  }

  bool _usefulGroup(RegistryCommand command) =>
      command.longDescription != null ||
      command.defaultCommandPath != null ||
      command.propagatesInputs ||
      (command.exitStatuses?.isNotEmpty ?? false) ||
      (command.examples?.isNotEmpty ?? false) ||
      (command.environmentVariables?.isNotEmpty ?? false) ||
      (command.files?.isNotEmpty ?? false) ||
      (command.seeAlso?.isNotEmpty ?? false) ||
      (command.additionalSections?.isNotEmpty ?? false);

  GeneratedManualPage _commandPage(
    List<String> path, {
    required String shortDescription,
    required String? longDescription,
    required String? source,
    List<RegistryPositional>? positionals,
    RegistryVariadic? variadic,
    List<RegistryInputScope>? inputScopes,
    List<RegistryFlag>? flags,
    List<RegistryOption>? options,
    List<RegistryAccessor>? accessors,
    List<RegistryOptionGroup>? optionGroups,
    Map<String, List<String>> conflicts = const {},
    List<ManualAliasScope>? aliasScopes,
    List<String>? defaultCommandPath,
    bool automaticExitStatuses = false,
    List<DocumentationExitStatus>? exitStatuses,
    List<DocumentationExample>? examples,
    List<DocumentationEnvironmentVariable>? environmentVariables,
    List<DocumentationFile>? files,
    List<DocumentationReference>? seeAlso,
    List<DocumentationSection>? additionalSections,
    List<RegistryCommand>? childCommands,
    bool groupPage = false,
  }) {
    final pageName = path.join('-');
    final summary = shortDescription.split('\n').first;
    final visibleInputs = orderedRegistryInputsByScope(
      path.skip(1).toList(),
      inputScopes,
      fallbackFlags: flags,
      fallbackOptions: options,
      fallbackAccessors: accessors,
    );
    final visibleFlags = [
      for (final flag in visibleInputs.flags)
        if (!flag.hidden) flag,
    ];
    final visibleOptions = [
      for (final option in visibleInputs.options)
        if (!option.hidden) option,
    ];
    final accessorOptions = [
      for (final accessor in visibleInputs.accessors)
        ...registryAccessorLeaves(accessor, accessor.name),
    ];
    final positionalEntries = [
      for (final positional in positionals ?? const <RegistryPositional>[])
        _positionalEntry(positional),
      if (!groupPage) _variadicEntry(variadic),
    ];
    final commandEntries = [
      for (final command in childCommands ?? const <RegistryCommand>[])
        _childCommandEntry(command),
    ];
    final contents = [
      _prologue(pageName, 1, source),
      '.Sh NAME\n.Nm $pageName\n.Nd ${_nameDescription(summary)}',
      '.Sh SYNOPSIS\n${_invocation(path, visibleFlags, visibleOptions, accessorOptions, positionals, groupPage, optionGroups: optionGroups)}',
      '.Sh DESCRIPTION\n${_prose(shortDescription, longDescription, aliasExplanation: manualAliasSentence(aliasScopes), defaultPathExplanation: manualDefaultPathSentence(defaultCommandPath))}',
      if (!groupPage) _taggedSection('ARGUMENTS', positionalEntries),
      if (groupPage) _taggedSection('COMMANDS', commandEntries),
      _options(
        path,
        inputScopes,
        groupPage: groupPage,
        flags: flags,
        options: options,
        accessors: accessors,
        optionGroups: optionGroups,
        conflicts: conflicts,
      ),
      _environment(environmentVariables),
      _files(files),
      _exitStatus(exitStatuses, automatic: automaticExitStatuses),
      _examples(examples),
      _additionalSections(additionalSections),
      _seeAlso(seeAlso),
    ].whereType<String>().join('\n');
    return GeneratedManualPage('man1/$pageName.1', '$contents\n');
  }

  String? _taggedSection(String title, List<String> entries) => entries.isEmpty
      ? null
      : '.Sh $title\n.Bl -tag -width Ds\n${entries.join('\n')}\n.El';

  String _childCommandEntry(RegistryCommand command) {
    final summary = command.shortDescription.split('\n').first;
    final sentence = summary.endsWith('.') ? summary : '$summary.';
    final aliases = formatAliases(command.aliases);
    final description = aliases.isEmpty
        ? sentence
        : '$sentence Aliases: $aliases.';
    return '.It Cm ${_arg(command.name)}\n${_text(description)}';
  }

  String _positionalEntry(RegistryPositional positional) =>
      '.It Ar ${_arg(positional.name)}\n'
      '${_descriptionWithContract(positional.description, _positionalContract(positional))}';

  String _variadicEntry(RegistryVariadic? variadic) =>
      '.It Cm -- Ar args ...\n'
      '${_lightweightInline(variadic?.description ?? 'Trailing arguments passed after --.')}';

  String _flagEntry(RegistryFlag flag, {bool contract = true}) =>
      '.It ${_flagLabel(flag)}\n'
      '${contract ? _descriptionWithContract(flag.description, _flagContract(flag)) : _lightweightInline(flag.description ?? '')}';

  String _optionEntry(RegistryOption option) =>
      '.It ${_optionLabel(option)} Ar ${_arg(option.name)}\n'
      '${_descriptionWithContract(option.description, _optionContract(option))}';

  String _accessorEntry(RegistryAccessorLeaf leaf) =>
      '.It Fl ${_longFlag(leaf.path)} Ar ${_arg(leaf.accessor.name)}\n'
      '${_descriptionWithContract(leaf.accessor.description, _accessorContract(leaf.accessor))}';

  String _descriptionWithContract(String? description, String contract) =>
      _inlineWithPlainSuffix(description, '($contract)');

  String _longFlag(String name) => '\\-$name';

  String _flagLabel(RegistryFlag flag) => [
    if (flag.short != null) 'Fl ${_arg(flag.short!)}',
    'Fl ${_longFlag(flag.name)}',
  ].join(' , ');

  String _optionLabel(RegistryOption option) => [
    if (option.short != null) 'Fl ${_arg(option.short!)}',
    'Fl ${_longFlag(option.name)}',
  ].join(' , ');

  String _invocation(
    List<String> path,
    List<RegistryFlag> flags,
    List<RegistryOption> options,
    List<RegistryAccessorLeaf> accessors,
    List<RegistryPositional>? positionals,
    bool groupPage, {
    List<RegistryOptionGroup>? optionGroups,
  }) {
    return [
      [
        '.Nm ${path.first}',
        for (final part in path.skip(1)) 'Cm $part',
      ].join(' '),
      for (final flag in flags) '.Op Fl ${_longFlag(flag.name)}',
      ..._synopsisOptions(options, optionGroups),
      for (final leaf in accessors) _synopsisAccessor(leaf),
      for (final control in Parser.controlFlags)
        '.Op Fl ${_longFlag(control.name)}',
      for (final positional in positionals ?? const <RegistryPositional>[])
        positional.required
            ? '.Ar ${_arg(positional.name)}'
            : '.Op Ar ${_arg(positional.name)}',
      if (groupPage) ...['.Op Ar command', '.Op Ar args ...'],
      if (!groupPage) ...['.Op Cm --', '.Op Ar args ...'],
    ].join('\n');
  }

  List<String> _synopsisOptions(
    List<RegistryOption> options,
    List<RegistryOptionGroup>? optionGroups,
  ) {
    final visibleOptionsByName = {
      for (final option in options)
        if (!option.hidden) option.name: option,
    };
    final completeGroups = {
      for (final group in manualVisibleGroups(
        optionGroups,
        visibleOptionsByName,
      ))
        group.group: group.members,
    };
    final groupByMember = <String, RegistryOptionGroup>{
      for (final group in optionGroups ?? const <RegistryOptionGroup>[])
        for (final member in group.members) member: group,
    };
    final emittedGroups = <RegistryOptionGroup>{};
    final lines = <String>[];
    for (final option in options) {
      if (option.hidden) continue;
      if (option.pairedOptions == null) {
        lines.add(_synopsisOption(option));
        continue;
      }
      final group = groupByMember[option.name];
      if (group == null || !emittedGroups.add(group)) continue;
      final members = completeGroups[group];
      if (members == null) continue;
      lines.add(_synopsisGroupComposite(group, members));
    }
    return lines;
  }

  // Composite relationship expressions are grammar notation rather than
  // semantic input references, so each is lowered as one protected literal
  // macro argument.
  String _synopsisGroupComposite(
    RegistryOptionGroup group,
    List<RegistryOption> members,
  ) {
    final literal = 'Li ${_arg(manualGroupExpression(group, members))}';
    return group.required ? '.$literal' : '.Op $literal';
  }

  String _synopsisOption(RegistryOption option) {
    final invocation = 'Fl ${_longFlag(option.name)} Ar ${_arg(option.name)}';
    return option.required ? '.$invocation' : '.Op $invocation';
  }

  String _synopsisAccessor(RegistryAccessorLeaf leaf) {
    final invocation =
        'Fl ${_longFlag(leaf.path)} Ar ${_arg(leaf.accessor.name)}';
    return leaf.accessor.required ? '.$invocation' : '.Op $invocation';
  }

  String _options(
    List<String> commandPath,
    List<RegistryInputScope>? inputScopes, {
    required bool groupPage,
    List<RegistryFlag>? flags,
    List<RegistryOption>? options,
    List<RegistryAccessor>? accessors,
    List<RegistryOptionGroup>? optionGroups,
    Map<String, List<String>> conflicts = const {},
  }) {
    final currentPath = commandPath.skip(1).toList();
    final effectiveScopes = registryInputScopesWithFallback(
      commandPath,
      inputScopes,
      fallbackFlags: flags,
      fallbackOptions: options,
      fallbackAccessors: accessors,
    );

    String subsection(String title, List<String> entries) =>
        '.Ss $title\n.Bl -tag -width Ds\n${entries.join('\n')}\n.El';

    List<String> ordinaryEntries(RegistryInputScope scope) => [
      for (final flag in scope.flags ?? const <RegistryFlag>[])
        if (!flag.hidden) _flagEntry(flag),
      for (final option in scope.options ?? const <RegistryOption>[])
        if (!option.hidden) _optionEntry(option),
    ];

    final sections = <String>[];
    final partitioned = partitionRegistryInputScopes(
      currentPath,
      effectiveScopes,
    );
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

    List<String> scopedAccessorEntries(RegistryInputScope scope) => [
      for (final accessor in scope.accessors ?? const <RegistryAccessor>[])
        for (final leaf in registryAccessorLeaves(accessor, accessor.name))
          _accessorEntry(leaf),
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
    addAccessorSection('Global accessor options', partitioned.global);

    final relationshipEntries = _relationshipEntries(
      orderedRegistryInputsByScope(
        currentPath,
        inputScopes,
        fallbackFlags: flags,
        fallbackOptions: options,
        fallbackAccessors: accessors,
      ),
      optionGroups,
      conflicts,
    );
    if (relationshipEntries.isNotEmpty) {
      sections.add(subsection('Option relationships', relationshipEntries));
    }

    final globalEntries = [
      if (partitioned.global != null) ...ordinaryEntries(partitioned.global!),
      for (final control in Parser.controlFlags)
        _flagEntry(control, contract: false),
    ];
    sections.add(subsection('Global options', globalEntries));
    return '.Sh OPTIONS\n${sections.join('\n')}';
  }

  List<String> _relationshipEntries(
    OrderedRegistryInputs inputs,
    List<RegistryOptionGroup>? optionGroups,
    Map<String, List<String>> conflicts,
  ) {
    final visibleNames = <String>{
      for (final flag in inputs.flags)
        if (!flag.hidden) flag.name,
      for (final option in inputs.options)
        if (!option.hidden) option.name,
    };
    for (final accessor in inputs.accessors) {
      for (final leaf in registryAccessorLeaves(accessor, accessor.name)) {
        visibleNames.add(leaf.path);
      }
    }
    final visibleOptionsByName = {
      for (final option in inputs.options)
        if (!option.hidden) option.name: option,
    };

    String label(Iterable<String> names) =>
        names.map((name) => 'Fl ${_longFlag(name)}').join(' , ');

    return [
      for (final group in manualVisibleGroups(
        optionGroups,
        visibleOptionsByName,
      ))
        '.It ${label(group.group.members)}\n'
            '${_inlineWithPlainSuffix(group.group.description, manualGroupRelationshipSuffix(group.group, group.members))}',
      for (final pair in manualVisibleConflictPairs(conflicts, visibleNames))
        '.It ${label([pair.$1, pair.$2])}\n'
            '${_text(manualConflictDescription)}',
    ];
  }

  String _inlineWithPlainSuffix(String? description, String suffix) =>
      _renderInlineMdoc([
        ...parseLightweightDocumentationInline(description ?? ''),
        TextDocumentationInline(' $suffix'),
      ]);

  GeneratedManualPage _authoredPage(AuthoredManualPage page, String? source) {
    final contents = [
      _prologue(page.name, page.section.number, source),
      '.Sh NAME\n.Nm ${page.name}\n.Nd ${_nameDescription(page.shortDescription.split('\n').first)}',
      '.Sh DESCRIPTION\n${_prose(page.shortDescription, page.longDescription)}',
      _environment(page.environmentVariables),
      _files(page.files),
      _examples(page.examples),
      _additionalSections(page.additionalSections),
      _seeAlso(page.seeAlso),
    ].whereType<String>().join('\n');
    return GeneratedManualPage(
      'man${page.section.number}/${page.name}.${page.section.number}',
      '$contents\n',
    );
  }

  String _prologue(String name, int section, String? source) => [
    '.Dd ${_publicationText(date ?? r'$Mdocdate$')}',
    '.Dt ${name.toUpperCase()} $section',
    source == null ? '.Os' : '.Os ${_publicationText(source)}',
  ].join('\n');

  String _publicationText(String value) {
    if (value.contains('\n') || value.contains('\r')) {
      throw ArgumentError.value(
        value,
        'publication metadata',
        'must be single-line',
      );
    }
    return _escape(value);
  }

  String _prose(
    String short,
    String? long, {
    String? aliasExplanation,
    String? defaultPathExplanation,
  }) => _joinBlockParts([
    _text(short),
    if (aliasExplanation != null) _text(aliasExplanation),
    if (defaultPathExplanation != null) _text(defaultPathExplanation),
    if (long != null && long.isNotEmpty) _lightweightBlocks(long),
  ]);

  String? _exitStatus(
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
    if (entries.isEmpty) return null;
    final keys = entries.keys.toList()..sort();
    return _taggedSection('EXIT STATUS', [
      for (final key in keys)
        '.It Li $key\n${_lightweightInline(entries[key]!)}',
    ]);
  }

  String? _environment(
    List<DocumentationEnvironmentVariable>? variables,
  ) => _taggedSection('ENVIRONMENT', [
    for (final variable
        in variables ?? const <DocumentationEnvironmentVariable>[])
      '.It Ev ${_arg(variable.name)}\n${_lightweightInline(variable.description)}',
  ]);

  String? _files(List<DocumentationFile>? files) => _taggedSection('FILES', [
    for (final file in files ?? const <DocumentationFile>[])
      '.It Pa ${_arg(file.path)}\n${_lightweightInline(file.description)}',
  ]);

  String? _examples(List<DocumentationExample>? examples) =>
      examples == null || examples.isEmpty
      ? null
      : '.Sh EXAMPLES\n${_joinBlockParts([
          for (final example in examples) _joinBlockParts(['.Bd -literal -offset indent\n${_text(example.literal)}\n.Ed', if (example.description != null) _lightweightBlocks(example.description!)]),
        ])}';

  String? _additionalSections(List<DocumentationSection>? sections) =>
      sections == null || sections.isEmpty
      ? null
      : [
          for (final section in sections)
            '.Sh ${_arg(section.title)}\n${_sectionBody(section)}',
        ].join('\n');

  String _sectionBody(DocumentationSection section) => switch (section) {
    LightweightDocumentationSection lightweight => _lightweightBlocks(
      lightweight.body,
    ),
    BlockDocumentationSection typed => _blocksText(typed.blocks),
  };

  String _lightweightBlocks(String source) =>
      _blocksText(parseLightweightDocumentationBlocks(source));

  String _blocksText(List<DocumentationBlock> blocks) =>
      _joinBlockParts([for (final block in blocks) _blockText(block)]);

  // Paragraph breaks are not needed before displays or lists because they
  // assert vertical space of their own; mandoc skips a `Pp` in that position.
  // Every other block transition keeps its `Pp` break.
  String _joinBlockParts(List<String> parts) => [
    for (var index = 0; index < parts.length; index++)
      if (index == 0)
        parts[index]
      else if (_startsDisplayOrList(parts[index]))
        '\n${parts[index]}'
      else
        '\n.Pp\n${parts[index]}',
  ].join();

  bool _startsDisplayOrList(String rendered) =>
      rendered.startsWith('.Bl ') || rendered.startsWith('.Bd ');

  String _blockText(DocumentationBlock block) => switch (block) {
    ParagraphDocumentationBlock paragraph => _renderInlineMdoc(
      paragraph.inlines,
    ),
    LiteralDocumentationBlock literal =>
      '.Bd -literal -offset indent\n${_text(literal.literal)}\n.Ed',
    BulletListDocumentationBlock list =>
      '.Bl -bullet\n${[for (final item in list.items) '.It\n${_itemText(item)}'].join('\n')}\n.El',
    NumberedListDocumentationBlock list =>
      '.Bl -enum\n${[for (final item in list.items) '.It\n${_itemText(item)}'].join('\n')}\n.El',
  };

  String _itemText(DocumentationListItem item) => _blocksText(item.blocks);

  String _lightweightInline(String text) =>
      _renderInlineMdoc(parseLightweightDocumentationInline(text));

  // Inline streams lower to mdoc lines split at whitespace boundaries, where
  // filling re-inserts exactly one space. Adjacent roles cannot span lines
  // that way, so each maximal run of adjacent roles is composed onto a single
  // macro line: `No` embeds leading plain text and `Ns` suppresses the space
  // before each following role, the composition documented in mdoc(7).
  String _renderInlineMdoc(List<DocumentationInline> inlines) {
    final elements = [
      for (final inline in inlines)
        switch (_semanticMacro(inline)) {
          final macro? => _InlineElement.macro(
            macro.macro,
            List.of(macro.arguments),
          ),
          null => _InlineElement.text((inline as TextDocumentationInline).text),
        },
    ];

    // Punctuation immediately following a macro joins its line as delimiter
    // arguments, which close up without a space of their own accord.
    for (var index = 0; index + 1 < elements.length; index++) {
      final element = elements[index];
      final following = elements[index + 1];
      if (!element.isMacro || following.isMacro) continue;
      final text = following.text!;
      var end = 0;
      while (end < text.length &&
          _trailingPunctuationCharacters.contains(text[end])) {
        end++;
      }
      if (end == 0) continue;
      element.arguments.addAll(text.substring(0, end).split(''));
      following.text = text.substring(end);
    }

    final leadingWhitespace = <bool>[];
    final trailingWhitespace = <bool>[];
    for (final element in elements) {
      if (element.isMacro) {
        leadingWhitespace.add(false);
        trailingWhitespace.add(false);
        continue;
      }
      final raw = element.text!;
      leadingWhitespace.add(RegExp(r'^\s').hasMatch(raw));
      trailingWhitespace.add(RegExp(r'\s$').hasMatch(raw));
      element.text = raw.replaceAll(RegExp(r'\s+'), ' ').trim();
    }

    final spaceBefore = List<bool>.generate(
      elements.length,
      (index) =>
          index > 0 &&
          (trailingWhitespace[index - 1] || leadingWhitespace[index]),
    );
    for (var index = elements.length - 1; index >= 0; index--) {
      final element = elements[index];
      if (element.isMacro || element.text!.isNotEmpty) continue;
      if (index + 1 < elements.length) {
        spaceBefore[index + 1] = spaceBefore[index] || spaceBefore[index + 1];
      }
      elements.removeAt(index);
      spaceBefore.removeAt(index);
    }

    // Consecutive plain-text roles merge exactly because no line break can
    // fall inside them; their boundary spacing becomes a single authored
    // space inside the merged text.
    final merged = <_InlineElement>[];
    final mergedSpaceBefore = <bool>[];
    for (var index = 0; index < elements.length; index++) {
      final element = elements[index];
      if (merged.isNotEmpty && !merged.last.isMacro && !element.isMacro) {
        merged.last.text =
            '${merged.last.text}${spaceBefore[index] ? ' ' : ''}${element.text}';
        continue;
      }
      mergedSpaceBefore.add(merged.isEmpty ? false : spaceBefore[index]);
      merged.add(element);
    }

    final lines = <String>[];
    var start = 0;
    for (var index = 1; index <= merged.length; index++) {
      if (index == merged.length || mergedSpaceBefore[index]) {
        lines.add(_inlineUnit(merged.sublist(start, index)));
        start = index;
      }
    }
    return lines.join('\n');
  }

  String _inlineUnit(List<_InlineElement> unit) {
    if (unit.every((element) => !element.isMacro)) {
      return _text(unit.map((element) => element.text!).join());
    }
    final composed = StringBuffer();
    for (var position = 0; position < unit.length; position++) {
      final element = unit[position];
      if (position == 0) {
        if (element.isMacro) {
          composed.write('.${element.macro}');
        } else {
          composed.write('.No ${_composedText(element.text!)}');
          continue;
        }
      } else {
        composed.write(
          ' Ns ${element.isMacro ? element.macro : _composedText(element.text!)}',
        );
      }
      if (element.isMacro && element.arguments.isNotEmpty) {
        composed.write(' ${element.arguments.join(' ')}');
      }
    }
    return composed.toString();
  }

  // Text embedded in a macro line is still parsed for callable macros and
  // delimiters, so words that spell either are zero-width-space guarded just
  // like macro arguments.
  String _composedText(String normalized) =>
      normalized.split(' ').map(_arg).join(' ');

  ({String macro, List<String> arguments})? _semanticMacro(
    DocumentationInline inline,
  ) => switch (inline) {
    EmphasisDocumentationInline emphasis => (
      macro: 'Em',
      arguments: [_arg(emphasis.text)],
    ),
    StrongDocumentationInline strong => (
      macro: 'Sy',
      arguments: [_arg(strong.text)],
    ),
    LiteralDocumentationInline literal => (
      macro: 'Li',
      arguments: [_arg(literal.text)],
    ),
    HyperlinkDocumentationInline hyperlink => (
      macro: 'Lk',
      arguments: [_arg(hyperlink.uri), _arg(hyperlink.label)],
    ),
    ManualPageDocumentationInline manual => (
      macro: 'Xr',
      arguments: [_arg(manual.name), '${manual.section.number}'],
    ),
    CommandDocumentationInline command => (
      macro: 'Cm',
      arguments: [_arg(command.name)],
    ),
    FlagDocumentationInline flag => (
      macro: 'Fl',
      arguments: [_flagInlineArgument(flag.spelling)],
    ),
    ArgumentDocumentationInline argument => (
      macro: 'Ar',
      arguments: [_arg(argument.placeholder)],
    ),
    PathDocumentationInline path => (macro: 'Pa', arguments: [_arg(path.path)]),
    EnvironmentVariableDocumentationInline variable => (
      macro: 'Ev',
      arguments: [_arg(variable.name)],
    ),
    TextDocumentationInline() => null,
  };

  String _flagInlineArgument(String spelling) {
    if (spelling.startsWith('--')) {
      return _prefixedMacroArgument(r'\-', spelling.substring(2));
    }
    return _arg(spelling.startsWith('-') ? spelling.substring(1) : spelling);
  }

  String _prefixedMacroArgument(String prefix, String value) {
    final combined = '$prefix${_escape(value)}';
    return value.contains(RegExp(r'\s')) ? '"$combined"' : combined;
  }

  String? _seeAlso(List<DocumentationReference>? references) =>
      references == null || references.isEmpty
      ? null
      : '.Sh SEE ALSO\n${[for (final reference in references) switch (reference) {
            ManualPageDocumentationReference manual => '.Xr ${_arg(manual.name)} ${manual.section.number}',
            UriDocumentationReference uri => '.Lk ${_arg(uri.uri)}${uri.label == null ? '' : ' ${_arg(uri.label!)}'}',
          }].join('\n.Pp\n')}';

  String _positionalContract(RegistryPositional positional) => _contract(
    valueType: positional.valueType,
    required: positional.required,
    cardinality: positional.repeatable == true
        ? 'repeated; ${positional.required ? 1 : 0}..${positional.max} values'
        : 'scalar',
    unique: positional.unique == true,
    choices: positional.choices,
    defaultValue: positional.defaultValue,
    min: positional.range?.min,
    max: positional.range?.max,
    step: positional.step,
    allowedSchemes: positional.allowedSchemes,
    suffixes: positional.suffixes,
  );

  String _optionContract(RegistryOption option) => _contract(
    valueType: option.valueType,
    required: option.required,
    cardinality: option.repeatable == true ? 'repeated' : 'scalar',
    unique: option.unique == true,
    choices: option.choices,
    defaultValue: option.defaultValue,
    min: option.min,
    max: option.max,
    step: option.step,
    allowedSchemes: option.allowedSchemes,
    suffixes: option.suffixes,
  );

  String _accessorContract(RegistryAccessor accessor) => _contract(
    valueType: accessor.valueType ?? 'string',
    required: accessor.required,
    choices: accessor.choices,
    defaultValue: accessor.defaultValue,
    min: accessor.min,
    max: accessor.max,
    step: accessor.step,
  );

  String _flagContract(RegistryFlag flag) => [
    flag.defaultValue == null ? 'count' : 'boolean',
    'optional',
    'scalar',
    'default: ${flag.defaultValue ?? 0}',
  ].join('; ');

  String _contract({
    required String valueType,
    required bool required,
    String cardinality = 'scalar',
    bool unique = false,
    List<String>? choices,
    String? defaultValue,
    num? min,
    num? max,
    num? step,
    List<String>? allowedSchemes,
    List<String>? suffixes,
  }) => [
    _valueKindLabel(valueType),
    required ? 'required' : 'optional',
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
  ].join('; ');

  String _displayDefault(String value) => value.isEmpty ? '""' : value;

  String _valueKindLabel(String valueType) => switch (valueType) {
    'int' => 'integer',
    'double' => 'decimal',
    'folder' => 'folder (trailing separator)',
    'url' => 'hosted URL',
    _ => valueType,
  };

  // The conventional `Nd` line is a fragment without sentence punctuation;
  // mandoc style flags a trailing delimiter, so a single trailing full stop
  // is dropped from the one-line description.
  String _nameDescription(String summary) => _escape(
    summary.endsWith('.') ? summary.substring(0, summary.length - 1) : summary,
  );

  String _escape(String value) =>
      value.replaceAll('\\', '\\e').replaceAll('"', '\\(dq');

  String _arg(String value) {
    final escaped = _escape(value);
    final delimiter =
        value.length == 1 && _mdocDelimiterCharacters.contains(value);
    final guarded = _callableMdocMacros.contains(value) || delimiter
        ? '\\&$escaped'
        : escaped;
    return value.contains(RegExp(r'\s')) ? '"$guarded"' : guarded;
  }

  String _text(String value) => [
    for (final line in _escape(value).split('\n'))
      line.startsWith('.') || line.startsWith("'") ? '\\&$line' : line,
  ].join('\n');
}

final class _InlineElement {
  new macro(this.macro, this.arguments) : text = null;

  new text(this.text) : macro = null, arguments = const [];

  final String? macro;
  final List<String> arguments;
  String? text;

  bool get isMacro => macro != null;
}
