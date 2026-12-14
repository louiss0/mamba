import 'package:mamba/command.dart';
import 'package:mamba/errors.dart';
import 'package:mamba/manual_formatter.dart';
import 'package:mamba/parser.dart';
import 'package:mamba/registry.dart';

/// The initial semantic `mdoc(7)` manual-page formatter.
///
/// This is a deliberately small first adapter. It preserves core registry
/// documentation while using semantic macros for commands, flags,
/// arguments, environment variables, paths, links, and manual references.
/// Rich scoped input provenance, relationship notation, generated alias and
/// default-path explanations, and lightweight inline typography are deferred.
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
    final visibleInputs = _inputs(
      inputScopes,
      flags: flags,
      options: options,
      accessors: accessors,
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
        ..._accessorLeaves(accessor, accessor.name),
    ];
    final positionalEntries = [
      for (final positional in positionals ?? const <RegistryPositional>[])
        _positionalEntry(positional),
      if (!groupPage) _variadicEntry(variadic),
    ];
    final optionEntries = [
      for (final flag in visibleFlags) _flagEntry(flag),
      for (final option in visibleOptions) _optionEntry(option),
      for (final leaf in accessorOptions) _accessorEntry(leaf),
      for (final control in Parser.controlFlags)
        '.It Fl ${_longFlag(control.name)}\n${control.description}',
    ];
    final commandEntries = [
      for (final command in childCommands ?? const <RegistryCommand>[])
        '.It Cm ${_arg(command.name)}\n${_text(command.shortDescription.split('\n').first)}',
    ];
    final contents = [
      _prologue(pageName, 1, source),
      '.Sh NAME\n.Nm $pageName\n.Nd ${_escape(summary)}',
      '.Sh SYNOPSIS\n${_invocation(path, visibleFlags, visibleOptions, accessorOptions, positionals, groupPage)}',
      '.Sh DESCRIPTION\n${_prose(shortDescription, longDescription)}',
      if (!groupPage) _taggedSection('ARGUMENTS', positionalEntries),
      if (groupPage) _taggedSection('COMMANDS', commandEntries),
      _taggedSection('OPTIONS', optionEntries),
      _exitStatus(exitStatuses, automatic: automaticExitStatuses),
      _environment(environmentVariables),
      _files(files),
      _examples(examples),
      _additionalSections(additionalSections),
      _seeAlso(seeAlso),
    ].whereType<String>().join('\n');
    return GeneratedManualPage('man1/$pageName.1', '$contents\n');
  }

  String? _taggedSection(String title, List<String> entries) => entries.isEmpty
      ? null
      : '.Sh $title\n.Bl -tag -width Ds\n${entries.join('\n')}\n.El';

  String _positionalEntry(RegistryPositional positional) =>
      '.It Ar ${_arg(positional.name)}\n'
      '${_text(_descriptionWithContract(positional.description, _positionalContract(positional)))}';

  String _variadicEntry(RegistryVariadic? variadic) =>
      '.It Cm -- Ar args ...\n'
      '${_text(variadic?.description ?? 'Trailing arguments passed after --.')}';

  String _flagEntry(RegistryFlag flag) =>
      '.It ${_flagLabel(flag)}\n'
      '${_text(_descriptionWithContract(flag.description, _flagContract(flag)))}';

  String _optionEntry(RegistryOption option) =>
      '.It ${_optionLabel(option)} Ar ${_arg(option.name)}\n'
      '${_text(_descriptionWithContract(option.description, _optionContract(option)))}';

  String _accessorEntry((RegistryAccessor, String) leaf) =>
      '.It Fl ${_longFlag(leaf.$2)} Ar ${_arg(leaf.$1.name)}\n'
      '${_text(_descriptionWithContract(leaf.$1.description, _accessorContract(leaf.$1)))}';

  String _descriptionWithContract(String? description, String contract) =>
      '${description ?? ''} ($contract)'.trim();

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
    List<(RegistryAccessor, String)> accessors,
    List<RegistryPositional>? positionals,
    bool groupPage,
  ) {
    return [
      [
        '.Nm ${path.first}',
        for (final part in path.skip(1)) 'Cm $part',
      ].join(' '),
      for (final flag in flags) '.Op Fl ${_longFlag(flag.name)}',
      for (final option in options) _synopsisOption(option),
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

  String _synopsisOption(RegistryOption option) {
    final invocation = 'Fl ${_longFlag(option.name)} Ar ${_arg(option.name)}';
    return option.required ? '.$invocation' : '.Op $invocation';
  }

  String _synopsisAccessor((RegistryAccessor, String) leaf) {
    final invocation = 'Fl ${_longFlag(leaf.$2)} Ar ${_arg(leaf.$1.name)}';
    return leaf.$1.required ? '.$invocation' : '.Op $invocation';
  }

  ({
    List<RegistryFlag> flags,
    List<RegistryOption> options,
    List<RegistryAccessor> accessors,
  })
  _inputs(
    List<RegistryInputScope>? scopes, {
    List<RegistryFlag>? flags,
    List<RegistryOption>? options,
    List<RegistryAccessor>? accessors,
  }) {
    if (scopes == null || scopes.isEmpty) {
      return (
        flags: flags ?? const [],
        options: options ?? const [],
        accessors: accessors ?? const [],
      );
    }
    return (
      flags: [for (final scope in scopes) ...scope.flags ?? const []],
      options: [for (final scope in scopes) ...scope.options ?? const []],
      accessors: [for (final scope in scopes) ...scope.accessors ?? const []],
    );
  }

  List<(RegistryAccessor, String)> _accessorLeaves(
    RegistryAccessor accessor,
    String path,
  ) {
    if (accessor.hidden == true) return const [];
    if (accessor.kind == 'value') return [(accessor, path)];
    return [
      for (final child in accessor.options ?? const <RegistryAccessor>[])
        ..._accessorLeaves(child, '$path.${child.name}'),
    ];
  }

  GeneratedManualPage _authoredPage(AuthoredManualPage page, String? source) {
    final contents = [
      _prologue(page.name, page.section.number, source),
      '.Sh NAME\n.Nm ${page.name}\n.Nd ${_escape(page.shortDescription.split('\n').first)}',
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

  String _prose(String short, String? long) => [
    _text(short),
    if (long != null && long.isNotEmpty) ..._paragraphs(long),
  ].join('\n.Pp\n');

  List<String> _paragraphs(String source) => [
    for (final paragraph in source.split(RegExp(r'\n\s*\n')))
      if (paragraph.trim().isNotEmpty) _text(paragraph.trim()),
  ];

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
      for (final key in keys) '.It Li $key\n${_text(entries[key]!)}',
    ]);
  }

  String? _environment(List<DocumentationEnvironmentVariable>? variables) =>
      _taggedSection('ENVIRONMENT', [
        for (final variable
            in variables ?? const <DocumentationEnvironmentVariable>[])
          '.It Ev ${_arg(variable.name)}\n${_text(variable.description)}',
      ]);

  String? _files(List<DocumentationFile>? files) => _taggedSection('FILES', [
    for (final file in files ?? const <DocumentationFile>[])
      '.It Pa ${_arg(file.path)}\n${_text(file.description)}',
  ]);

  String? _examples(List<DocumentationExample>? examples) =>
      examples == null || examples.isEmpty
      ? null
      : '.Sh EXAMPLES\n${[for (final example in examples) '.Bd -literal -offset indent\n${_text(example.literal)}\n.Ed${example.description == null ? '' : '\n.Pp\n${_text(example.description!)}'}'].join('\n.Pp\n')}';

  String? _additionalSections(List<DocumentationSection>? sections) =>
      sections == null || sections.isEmpty
      ? null
      : [
          for (final section in sections)
            '.Sh ${_arg(section.title)}\n${_sectionBody(section)}',
        ].join('\n');

  String _sectionBody(DocumentationSection section) => switch (section) {
    LightweightDocumentationSection lightweight => _paragraphs(
      lightweight.body,
    ).join('\n.Pp\n'),
    BlockDocumentationSection typed => [
      for (final block in typed.blocks) _blockText(block),
    ].join('\n.Pp\n'),
  };

  String _blockText(DocumentationBlock block) => switch (block) {
    ParagraphDocumentationBlock paragraph => _text(
      paragraph.inlines.map(_inlineText).join(),
    ),
    LiteralDocumentationBlock literal =>
      '.Bd -literal -offset indent\n${_text(literal.literal)}\n.Ed',
    BulletListDocumentationBlock list =>
      '.Bl -bullet\n${[for (final item in list.items) '.It\n${_itemText(item)}'].join('\n')}\n.El',
    NumberedListDocumentationBlock list =>
      '.Bl -enum\n${[for (final item in list.items) '.It\n${_itemText(item)}'].join('\n')}\n.El',
  };

  String _itemText(DocumentationListItem item) =>
      [for (final block in item.blocks) _blockText(block)].join('\n.Pp\n');

  String _inlineText(DocumentationInline inline) => switch (inline) {
    TextDocumentationInline text => text.text,
    EmphasisDocumentationInline emphasis => emphasis.text,
    StrongDocumentationInline strong => strong.text,
    LiteralDocumentationInline literal => literal.text,
    HyperlinkDocumentationInline hyperlink =>
      '${hyperlink.label} <${hyperlink.uri}>',
    ManualPageDocumentationInline manual =>
      '${manual.name}(${manual.section.number})',
    CommandDocumentationInline command => command.name,
    FlagDocumentationInline flag => flag.spelling,
    ArgumentDocumentationInline argument => argument.placeholder,
    PathDocumentationInline path => path.path,
    EnvironmentVariableDocumentationInline variable => variable.name,
  };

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

  String _escape(String value) =>
      value.replaceAll('\\', '\\e').replaceAll('"', '\\(dq');

  String _arg(String value) {
    final escaped = _escape(value);
    return value.contains(RegExp(r'\s')) ? '"$escaped"' : escaped;
  }

  String _text(String value) => [
    for (final line in _escape(value).split('\n'))
      line.startsWith('.') || line.startsWith("'") ? '\\&$line' : line,
  ].join('\n');
}
