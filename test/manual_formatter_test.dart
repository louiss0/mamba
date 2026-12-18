import 'dart:io';

import 'package:mamba/command.dart';
import 'package:mamba/errors.dart';
import 'package:mamba/src/manual_formatter.dart';
import 'package:mamba/registry.dart';
import 'package:test/test.dart';

import 'fixtures.dart';
import 'shell_support.dart';

final class _DeployCommand extends Command {
  @override
  String get name => 'deploy';
  @override
  String get shortDescription => 'Deploy a build.';
  @override
  String? run(valueOf, args) => null;
}

final class _ExitCommand extends Command {
  new()
    : super(
        exitStatuses: const [
          DocumentationExitStatus(2, 'The deployment backend failed.'),
          DocumentationExitStatus(0, 'Deployment finished.'),
        ],
      );

  @override
  String get name => 'deploy';
  @override
  String get shortDescription => 'Deploy a build.';
  @override
  String? run(valueOf, args) => null;
}

final class _AliasCommand extends Command {
  new()
    : super(
        aliases: const [Alias('dep'), Alias('old-deploy', deprecated: true)],
        longDescription: 'Long deployment detail.',
      );

  @override
  String get name => 'deploy';
  @override
  String get shortDescription => 'Deploy a build.';
  @override
  String? run(valueOf, args) => null;
}

final class _DocumentedGroupCommand extends GroupCommand {
  new()
    : super([
        TestCommand(
          'add',
          'Add a remote.',
          aliases: const [Alias('a'), Alias('old-add', deprecated: true)],
        ),
      ], longDescription: 'Remote commands manage deployment targets.');

  @override
  String get name => 'remote';
  @override
  String get shortDescription => 'Manage remotes.';
}

final class _CopyCommand extends Command {
  new()
    : super(
        mandatoryPositionals: const [
          NormalPositional('source', description: 'Source path.'),
        ],
        discretionaryPositionals: [
          NormalPositional.optional('target', description: 'Target path.'),
        ],
      );

  @override
  String get name => 'copy';
  @override
  String get shortDescription => 'Copy a file.';
  @override
  String? run(valueOf, args) => null;
}

final class _DetailedCommand extends Command {
  new()
    : super(
        longDescription: 'First detail paragraph.\n\nSecond detail paragraph.',
      );

  @override
  String get name => 'detailed';
  @override
  String get shortDescription => 'Deploy a detailed build.';
  @override
  String? run(valueOf, args) => null;
}

final class _PackCommand extends Command {
  new()
    : super(
        discretionaryPositionals: [
          RepeatedStringPositional.optional(
            'labels',
            max: 2,
            description: 'Optional labels.',
          ),
        ],
        variadic: NormalVariadic(description: 'Forwarded arguments.'),
      );

  @override
  String get name => 'pack';
  @override
  String get shortDescription => 'Pack artifacts.';
  @override
  String? run(valueOf, args) => null;
}

enum _ArchiveFormat { tar, zip }

enum _ContractTag { release, preview }

final class _ContractCommand extends Command {
  new()
    : super(
        flags: [
          BooleanFlag(
            'color',
            short: 'c',
            negatable: true,
            description: 'Color output.',
          ),
          CountFlag(
            'verbosity',
            short: 'V',
            description: 'Increase verbosity.',
          ),
        ],
        options: [
          IntOption.withDefault(
            'count',
            defaultValue: 2,
            range: (min: 1, max: 4),
            description: 'Retry count.',
          ),
          DoubleOption(
            'ratio',
            range: (min: 0.0, max: 1.0),
            step: 0.25,
            description: 'Scaling ratio.',
          ),
          RepeatableChoiceOption(
            'tag',
            _ContractTag.values,
            unique: true,
            description: 'Tags to apply.',
          ),
          RepeatableFilePathOption(
            'archive',
            suffixes: const ['.tar.gz'],
            unique: true,
            description: 'Archives to upload.',
          ),
          StringOption.withDefault(
            'empty',
            defaultValue: '',
            description: 'Empty fallback.',
          ),
          UrlOption.withDefault(
            'endpoint',
            allowedSchemes: const ['https'],
            defaultValue: UrlValue.parse('https://example.com/private-path'),
            description: 'Upload endpoint.',
          ),
        ],
        accessors: [
          AccessorListOption('server', [
            AccessorStringOption.required('host', description: 'Server host.'),
            AccessorIntOption.withDefault(
              'port',
              defaultValue: 8080,
              range: (min: 1, max: 65535),
              description: 'Server port.',
            ),
          ]),
        ],
      );

  @override
  String get name => 'contract';
  @override
  String get shortDescription => 'Exercise input contracts.';
  @override
  String? run(valueOf, args) => null;
}

final class _SynopsisCommand extends Command {
  new()
    : super(
        flags: [
          BooleanFlag('color', negatable: true, description: 'Color output.'),
          CountFlag(
            'verbosity',
            short: 'V',
            description: 'Increase verbosity.',
          ),
          BooleanFlag('secret', hidden: true),
        ],
        options: [
          StringOption.required('output', description: 'Output file.'),
          IntOption('count', description: 'Retry count.'),
          RepeatableChoiceOption(
            'tag',
            _ContractTag.values,
            description: 'Tags to apply.',
          ),
          RepeatableStringOption.required(
            'include',
            description: 'Paths to include.',
          ),
          StringOption('hidden-option', hidden: true),
        ],
      );

  @override
  String get name => 'synopsis';
  @override
  String get shortDescription => 'Exercise named-input synopsis.';
  @override
  String? run(valueOf, args) => null;
}

final class _GroupSynopsisCommand extends Command {
  static final optionalPair = PairedOptions<String>([
    PairStringOption('opleft'),
    PairStringOption('opright'),
  ]);
  static final requiredPair = PairedOptions<String>.required([
    PairStringOption('rqleft'),
    PairStringOption('rqright'),
  ]);
  static final optionalAny = SelectedOptions<String>([
    PairStringOption('any-a'),
    PairStringOption('any-b'),
  ]);
  static final requiredAny = SelectedOptions<String>.required([
    PairStringOption('req-a'),
    PairStringOption('req-b'),
  ]);
  static final optionalOne = SelectedOptions<String>([
    PairStringOption('one-a'),
    PairStringOption('one-b'),
  ], single: true);
  static final requiredOne = SelectedOptions<String>.required([
    PairStringOption('exact-a'),
    PairStringOption('exact-b'),
  ], single: true);

  new()
    : super(
        pairedOptions: [optionalPair, requiredPair],
        selectedOptions: [optionalAny, requiredAny, optionalOne, requiredOne],
      );

  @override
  String get name => 'group-synopsis';
  @override
  String get shortDescription => 'Exercise grouped synopsis.';
  @override
  String? run(valueOf, args) => null;
}

final class _RepeatableGroupSynopsisCommand extends Command {
  static final protocol = SelectedOptions<Object>.required([
    RepeatablePairIntOption('tcp', range: (min: 1, max: 65535)),
    const PairIntOption('udp', range: (min: 1, max: 65535)),
  ], single: true);
  static final paths = SelectedOptions<List<String>>([
    RepeatablePairStringOption('include'),
    RepeatablePairStringOption('exclude'),
  ]);

  new() : super(selectedOptions: [protocol, paths]);

  @override
  String get name => 'repeatable-group-synopsis';
  @override
  String get shortDescription => 'Exercise repeatable grouped synopsis.';
  @override
  String? run(valueOf, args) => null;
}

final class _AccessorSynopsisCommand extends Command {
  new()
    : super(
        accessors: [
          AccessorListOption('server', [
            AccessorStringOption.required('host', description: 'Server host.'),
            AccessorIntOption.withDefault(
              'port',
              defaultValue: 8080,
              description: 'Server port.',
            ),
            AccessorChoiceOption<_ContractTag>(
              'mode',
              choices: _ContractTag.values,
              description: 'Server mode.',
            ),
            AccessorListOption('tls', [
              AccessorStringOption('certificate', description: 'Certificate.'),
            ]),
          ]),
          AccessorListOption('private', [
            AccessorStringOption('token'),
          ], hidden: true),
        ],
      );

  @override
  String get name => 'accessor-synopsis';
  @override
  String get shortDescription => 'Exercise accessor synopsis.';
  @override
  String? run(valueOf, args) => null;
}

final class _ArgumentContractCommand extends Command {
  new()
    : super(
        mandatoryPositionals: [
          IntPositional(
            'count',
            range: (min: 1, max: 4),
            description: 'Retry count.',
          ),
        ],
        discretionaryPositionals: [
          DoublePositional.optional(
            'ratio',
            range: (min: 0.0, max: 1.0),
            step: 0.25,
            description: 'Scaling ratio.',
          ),
          FilePathPositional.optional(
            'archive',
            suffixes: const ['.tar.gz'],
            description: 'Archive to upload.',
          ),
          UrlPositional.optional(
            'endpoint',
            allowedSchemes: const ['https'],
            description: 'Upload endpoint.',
          ),
          RepeatedIntPositional.optional(
            'ports',
            max: 3,
            range: (min: 1, max: 65535),
            unique: true,
            description: 'Ports to open.',
          ),
        ],
      );

  @override
  String get name => 'argument-contracts';
  @override
  String get shortDescription => 'Exercise positional contracts.';
  @override
  String? run(valueOf, args) => null;
}

final class _RelationshipCommand extends Command {
  static final credentials = PairedOptions<String>.required([
    PairStringOption('user'),
    PairStringOption('password'),
  ], description: 'Login credentials.');
  static final format = SelectedOptions<String>(
    [PairStringOption('json'), PairStringOption('yaml')],
    description: 'One output format.',
    single: true,
  );
  static final endpoint = SelectedOptions<Object>.required([
    PairStringOption('host'),
    PairIntOption('port'),
  ], description: 'At least one endpoint setting.');

  new()
    : super(
        options: [
          StringOption('alpha', description: 'First mode.'),
          StringOption('beta', description: 'Second mode.'),
          StringOption('secret', hidden: true),
        ],
        conflicts: const {
          'alpha': ['beta', 'secret'],
        },
        pairedOptions: [credentials],
        selectedOptions: [format, endpoint],
      );

  @override
  String get name => 'relationships';
  @override
  String get shortDescription => 'Exercise input relationships.';
  @override
  String? run(valueOf, args) => null;
}

final class _ChooseCommand extends Command {
  new()
    : super(
        mandatoryPositionals: const [
          ChoicePositional<_ArchiveFormat>(
            'format',
            description: 'Archive format.',
            choices: _ArchiveFormat.values,
          ),
        ],
        variadic: const ChoiceVariadic<_ArchiveFormat>(
          description: 'Trailing format override.',
          choices: _ArchiveFormat.values,
        ),
      );

  @override
  String get name => 'choose';
  @override
  String get shortDescription => 'Choose a format.';
  @override
  String? run(valueOf, args) => null;
}

enum _EscapedChoice implements MambaEnumValue {
  pipe('a|b'),
  spaced('two words'),
  multiline('one\ntwo'),
  braces('a{1,2}'),
  brackets('[x]'),
  plus('a+b'),
  comma('a,b');

  const new(this.value);

  @override
  final String value;
}

enum _ControlEscapedChoice implements MambaEnumValue {
  carriage('a\rb'),
  tab('a\tb'),
  bell('a\x07b'),
  del('a\x7fb'),
  backslash(r'a\b');

  const new(this.value);

  @override
  final String value;
}

final class _EscapedChoiceCommand extends Command {
  new()
    : super(
        mandatoryPositionals: const [
          ChoicePositional<_EscapedChoice>(
            'choice',
            description: 'Escaped choice.',
            choices: _EscapedChoice.values,
          ),
        ],
      );

  @override
  String get name => 'escaped';
  @override
  String get shortDescription => 'Choose escaped values.';
  @override
  String? run(valueOf, args) => null;
}

final class _PunctuationCommand extends Command {
  @override
  String get name => 'punctuation';
  @override
  String get shortDescription => r'.dotfile behavior uses \ paths.';
  @override
  String? run(valueOf, args) => null;
}

String? _pandocCommand() {
  final onPath = shellOnPath('pandoc');
  if (onPath != null) return onPath;
  if (!Platform.isWindows) return null;
  final localAppData = Platform.environment['LOCALAPPDATA'];
  if (localAppData == null) return null;
  final userInstall = File('$localAppData\\Pandoc\\pandoc.exe');
  return userInstall.existsSync() ? userInstall.path : null;
}

RegistryRecord _copyRegistryRecord(
  RegistryRecord record, {
  String? description,
  bool includeInputScopes = true,
}) {
  return (
    name: record.name,
    version: record.version,
    description: description ?? record.description,
    shortDescription: record.shortDescription,
    longDescription: record.longDescription,
    exitStatuses: record.exitStatuses,
    examples: record.examples,
    environmentVariables: record.environmentVariables,
    files: record.files,
    seeAlso: record.seeAlso,
    additionalSections: record.additionalSections,
    authoredPages: record.authoredPages,
    commands: record.commands,
    variadic: record.variadic,
    positionals: record.positionals,
    flags: record.flags,
    persistentFlags: record.persistentFlags,
    options: record.options,
    persistentOptions: record.persistentOptions,
    optionGroups: record.optionGroups,
    accessors: record.accessors,
    inputScopes: includeInputScopes ? record.inputScopes : null,
    conflicts: record.conflicts,
    defaultCommandPath: record.defaultCommandPath,
  );
}

void main() {
  test('generates an authored topic page in its manual section', () {
    final registry = CommandRegistry.create(
      'rig',
      'Deployment tools.',
      authoredPages: const [
        AuthoredManualPage(
          name: 'rig-config',
          section: ManualSection.fileFormats,
          shortDescription: 'Rig configuration format.',
        ),
      ],
    );

    final pages = MambaManPageFormatter().format(registry.toRecord());

    final page = pages.singleWhere((page) => page.path == 'man5/rig-config.5');
    expect(page.contents, r'''
.TH RIG-CONFIG 5
.SH NAME
rig-config \- Rig configuration format.
.SH DESCRIPTION
Rig configuration format.
''');
  });

  test('renders authored page metadata without command sections', () {
    final registry = CommandRegistry.create(
      'rig',
      'Deployment tools.',
      authoredPages: [
        AuthoredManualPage(
          name: 'rig-config',
          section: ManualSection.fileFormats,
          shortDescription: 'Rig configuration format.',
          longDescription: 'Detailed configuration rules.',
          environmentVariables: const [
            DocumentationEnvironmentVariable('RIG_CONFIG', 'Config override.'),
          ],
          files: const [
            DocumentationFile('rig.yaml', 'Main configuration file.'),
          ],
          examples: const [
            DocumentationExample(
              literal: 'deploy:\n  target: production',
              description: 'A production deployment entry.',
            ),
          ],
          additionalSections: const [
            DocumentationSection('SCHEMA', 'Use **strict** YAML.'),
          ],
          seeAlso: [
            DocumentationReference.manualPage(
              'rig',
              ManualSection.userCommands,
            ),
          ],
        ),
      ],
    );

    final page = MambaManPageFormatter()
        .format(registry.toRecord())
        .singleWhere((page) => page.path == 'man5/rig-config.5');

    for (final expected in [
      '.SH DESCRIPTION',
      'Detailed configuration rules.',
      '.SH ENVIRONMENT',
      'RIG_CONFIG',
      '.SH FILES',
      'rig.yaml',
      '.SH EXAMPLES',
      'deploy:',
      '.SH SCHEMA',
      '.SH SEE ALSO',
      '.BR rig (1)',
    ]) {
      expect(page.contents, contains(expected));
    }
    expect(page.contents, isNot(contains('.SH SYNOPSIS')));
    expect(page.contents, isNot(contains('.SH OPTIONS')));
    expect(page.contents, isNot(contains('.SH EXIT STATUS')));
    expect(
      page.contents.indexOf('.SH ENVIRONMENT'),
      lessThan(page.contents.indexOf('.SH FILES')),
    );
    expect(
      page.contents.indexOf('.SH EXAMPLES'),
      lessThan(page.contents.indexOf('.SH SCHEMA')),
    );
    expect(
      page.contents.indexOf('.SH SCHEMA'),
      lessThan(page.contents.indexOf('.SH SEE ALSO')),
    );
  });

  test('rejects authored page identity collisions with generated pages', () {
    final registry = CommandRegistry.create(
      'rig',
      'Deployment tools.',
      commands: [TestCommand('config', 'Configure rig.')],
      authoredPages: const [
        AuthoredManualPage(
          name: 'rig-config',
          section: ManualSection.userCommands,
          shortDescription: 'Configuration topic.',
        ),
      ],
    );

    expect(
      () => MambaManPageFormatter().format(registry.toRecord()),
      throwsA(
        isA<MambaRegistryError>().having(
          (error) => error.message,
          'message',
          contains('man1/rig-config.1'),
        ),
      ),
    );
  });

  test(
    'allows a generated command name and authored topic in different sections',
    () {
      final registry = CommandRegistry.create(
        'rig',
        'Deployment tools.',
        commands: [TestCommand('config', 'Configure rig.')],
        authoredPages: const [
          AuthoredManualPage(
            name: 'rig-config',
            section: ManualSection.fileFormats,
            shortDescription: 'Configuration format.',
          ),
        ],
      );

      final paths = MambaManPageFormatter()
          .format(registry.toRecord())
          .map((page) => page.path)
          .toSet();

      expect(paths, contains('man1/rig-config.1'));
      expect(paths, contains('man5/rig-config.5'));
    },
  );

  test('continues an indented literal block across a blank line', () {
    final registry = CommandRegistry.create(
      'rig',
      'Deployment tools.',
      commands: [
        TestCommand(
          'run',
          'Run.',
          additionalSections: const [
            DocumentationSection('DETAILS', '    first\n\n    second'),
          ],
        ),
      ],
    );

    final page = MambaManPageFormatter().format(registry.toRecord()).last;

    expect(page.contents, contains('.nf\nfirst\n\nsecond\n.fi'));
  });

  test('degrades an unclosed trailing emphasis delimiter to text', () {
    final registry = CommandRegistry.create(
      'rig',
      'Deployment tools.',
      commands: [
        TestCommand(
          'run',
          'Run.',
          additionalSections: const [
            DocumentationSection('DETAILS', 'Before **bold*'),
          ],
        ),
      ],
    );

    final page = MambaManPageFormatter().format(registry.toRecord()).last;

    expect(page.contents, contains('Before **bold*'));
  });

  test('renders a short option label in an option entry', () {
    final registry = CommandRegistry.create(
      'rig',
      'Deployment tools.',
      commands: [
        TestCommand(
          'run',
          'Run.',
          options: [
            StringOption('output', short: 'o', description: 'Output file.'),
          ],
        ),
      ],
    );

    final page = MambaManPageFormatter().format(registry.toRecord()).last;

    expect(page.contents, contains('.BI "-o, --output" " OUTPUT"'));
  });

  test('rejects line breaks in publication metadata', () {
    final registry = CommandRegistry.create('rig', 'Deployment tools.');

    expect(
      () =>
          MambaManPageFormatter(date: '2025-01-02\n')
              .format(registry.toRecord()),
      throwsA(
        isA<ArgumentError>().having(
          (error) => error.message,
          'message',
          contains('must be single-line'),
        ),
      ),
    );
  });

  group('MambaManPageFormatter', () {
    test('generates root and leaf manual pages', () {
      final registry = CommandRegistry.create(
        'rig',
        'Deployment tools.',
        commands: [_DeployCommand()],
      );

      final pages = MambaManPageFormatter().format(registry.toRecord());

      expect(pages.map((page) => page.path), [
        'man1/rig.1',
        'man1/rig-deploy.1',
      ]);
      expect(pages.first.contents, '''
.TH RIG 1
.SH NAME
rig \\- Deployment tools.
.SH SYNOPSIS
.B rig
.RB [ -- ]
.RI [ ... ]
.SH DESCRIPTION
Deployment tools.
.SH ARGUMENTS
.TP
.BR -- " ..."
Trailing arguments passed after --.
.SH OPTIONS
.SS Global options
.TP
.B "-h, --help"
Show this help message.
.TP
.B "-v, --version"
Show the application version.
''');
      expect(pages.last.contents, '''
.TH RIG-DEPLOY 1
.SH NAME
rig-deploy \\- Deploy a build.
.SH SYNOPSIS
.B rig deploy
.RB [ -- ]
.RI [ ... ]
.SH DESCRIPTION
Deploy a build.
.SH ARGUMENTS
.TP
.BR -- " ..."
Trailing arguments passed after --.
.SH OPTIONS
.SS Global options
.TP
.B "-h, --help"
Show this help message.
.TP
.B "-v, --version"
Show the application version.
.SH EXIT STATUS
.TP
.B 0
Successful completion.
.TP
.B 1
Command-line parsing or validation failed.
''');
    });

    test('rejects hyphenated manual page-name collisions', () {
      final registry = CommandRegistry.create(
        'rig',
        'Deployment tools.',
        commands: [
          TestCommand('remote-add', 'Add remotely.'),
          TestGroupCommand('remote', [
            TestCommand('add', 'Add a remote.'),
          ], 'Manage remotes.'),
        ],
      );

      expect(
        () => MambaManPageFormatter().format(registry.toRecord()),
        throwsA(isA<MambaRegistryError>()),
      );
    });

    test('uses precise descriptions instead of legacy combined text', () {
      final generated = CommandRegistry.create(
        'rig',
        'Deployment tools.',
        longDescription: 'Long detail.',
      ).toRecord();
      final record = _copyRegistryRecord(
        generated,
        description: 'Legacy combined text.',
      );

      final page = MambaManPageFormatter().format(record).single;

      expect(page.contents, contains('Deployment tools.\n.PP\nLong detail.'));
      expect(page.contents, isNot(contains('Legacy combined text.')));
    });

    test('documents command aliases in the description', () {
      final registry = CommandRegistry.create(
        'rig',
        'Deployment tools.',
        commands: [_AliasCommand()],
      );

      final page = MambaManPageFormatter().format(registry.toRecord()).last;

      expect(
        page.contents,
        contains(
          '.SH DESCRIPTION\n'
          'Deploy a build.\n'
          '.PP\n'
          'Aliases: deploy may be spelled dep, old-deploy (deprecated).\n'
          '.PP\n'
          'Long deployment detail.\n',
        ),
      );
    });

    test(
      'documents inherited command-path aliases without expanding spellings',
      () {
        final registry = CommandRegistry.create(
          'rig',
          'Deployment tools.',
          commands: [
            TestGroupCommand(
              'remote',
              [
                TestCommand(
                  'add',
                  'Add a remote.',
                  aliases: const [
                    Alias('a'),
                    Alias('old-add', deprecated: true),
                  ],
                ),
              ],
              'Manage remotes.',
              aliases: const [
                Alias('r'),
                Alias('old-remote', deprecated: true),
              ],
            ),
          ],
        );

        final page = MambaManPageFormatter().format(registry.toRecord()).last;

        expect(
          page.contents,
          contains(
            'Aliases: remote may be spelled r, old-remote (deprecated); '
            'add may be spelled a, old-add (deprecated).\n',
          ),
        );
      },
    );

    test('emits a useful group page with child command documentation', () {
      final registry = CommandRegistry.create(
        'rig',
        'Deployment tools.',
        commands: [_DocumentedGroupCommand()],
      );

      final pages = MambaManPageFormatter().format(registry.toRecord());
      final groupPage = pages.firstWhere(
        (page) => page.path == 'man1/rig-remote.1',
      );

      expect(groupPage.contents, contains('.RI [ COMMAND ]'));
      expect(groupPage.contents, contains('.RI [ ARGS... ]'));
      expect(
        groupPage.contents,
        contains(
          '.SH COMMANDS\n'
          '.TP\n'
          '.B "add (aliases: a, old-add (deprecated))"\n'
          'Add a remote.\n',
        ),
      );
      expect(groupPage.contents, isNot(contains('.SH ARGUMENTS')));
      expect(groupPage.contents, isNot(contains('.RB [ -- ]')));
      expect(groupPage.contents, isNot(contains('.SH EXIT STATUS')));
    });

    test('emits a group page when the group has a default child path', () {
      final registry = CommandRegistry.create(
        'rig',
        'Deployment tools.',
        commands: [
          TestGroupCommand(
            'remote',
            [TestCommand('add', 'Add a remote.')],
            'Manage remotes.',
            defaultSubCommandPath: const ['add'],
          ),
        ],
      );

      final pages = MambaManPageFormatter().format(registry.toRecord());
      final groupPage = pages.firstWhere(
        (page) => page.path == 'man1/rig-remote.1',
      );

      expect(groupPage.contents, contains('Default command path: add.\n'));
    });

    test('documents the root default command path on the root page', () {
      final registry = CommandRegistry.create(
        'rig',
        'Deployment tools.',
        defaultCommandPath: const ['remote'],
        commands: [
          TestGroupCommand('remote', [
            TestCommand('add', 'Add a remote.'),
          ], 'Manage remotes.'),
        ],
      );

      final pages = MambaManPageFormatter().format(registry.toRecord());
      final rootPage = pages.firstWhere((page) => page.path == 'man1/rig.1');
      final leafPage = pages.firstWhere(
        (page) => page.path == 'man1/rig-remote-add.1',
      );

      expect(rootPage.contents, contains('Default command path: remote.\n'));
      expect(leafPage.contents, isNot(contains('Default command path')));
    });

    test('omits pages for purely organizational groups', () {
      final registry = CommandRegistry.create(
        'rig',
        'Deployment tools.',
        commands: [
          TestGroupCommand('remote', [
            TestCommand('add', 'Add a remote.'),
          ], 'Manage remotes.'),
        ],
      );

      final paths = MambaManPageFormatter()
          .format(registry.toRecord())
          .map((page) => page.path);

      expect(paths, isNot(contains('man1/rig-remote.1')));
      expect(paths, contains('man1/rig-remote-add.1'));
    });

    test('omits purely organizational empty groups instead of treating them as leaves', () {
      final registry = CommandRegistry.create(
        'rig',
        'Deployment tools.',
        commands: [TestGroupCommand('empty', const [], 'Empty group.')],
      );

      final paths = MambaManPageFormatter()
          .format(registry.toRecord())
          .map((page) => page.path);

      expect(paths, isNot(contains('man1/rig-empty.1')));
    });

    test(
      'does not treat non-propagated group inputs as useful by themselves',
      () {
        final registry = CommandRegistry.create(
          'rig',
          'Deployment tools.',
          commands: [
            TestGroupCommand(
              'remote',
              [TestCommand('add', 'Add a remote.')],
              'Manage remotes.',
              flags: [BooleanFlag('verbose')],
            ),
          ],
        );

        final paths = MambaManPageFormatter()
            .format(registry.toRecord())
            .map((page) => page.path);

        expect(paths, isNot(contains('man1/rig-remote.1')));
      },
    );

    test('emits a group page when the group declares propagated inputs', () {
      final registry = CommandRegistry.create(
        'rig',
        'Deployment tools.',
        commands: [
          TestGroupCommand(
            'remote',
            [TestCommand('add', 'Add a remote.')],
            'Manage remotes.',
            propagatedFlags: [BooleanFlag('verbose')],
          ),
        ],
      );

      final pages = MambaManPageFormatter().format(registry.toRecord());
      final groupPage = pages.firstWhere(
        (page) => page.path == 'man1/rig-remote.1',
      );

      expect(groupPage.contents, contains('.SS Group options\n'));
    });

    test(
      'attributes propagated-input usefulness only to the declaring group',
      () {
        final registry = CommandRegistry.create(
          'rig',
          'Deployment tools.',
          commands: [
            TestGroupCommand(
              'remote',
              [
                TestGroupCommand('nested', [
                  TestCommand('add', 'Add a remote.'),
                ], 'Nested remotes.'),
              ],
              'Manage remotes.',
              propagatedFlags: [BooleanFlag('verbose')],
            ),
          ],
        );

        final paths = MambaManPageFormatter()
            .format(registry.toRecord())
            .map((page) => page.path);

        expect(paths, contains('man1/rig-remote.1'));
        expect(paths, isNot(contains('man1/rig-remote-nested.1')));
        expect(paths, contains('man1/rig-remote-nested-add.1'));
      },
    );

    test('documents automatic exit statuses on executable leaf pages only', () {
      final registry = CommandRegistry.create(
        'rig',
        'Deployment tools.',
        commands: [_DeployCommand()],
      );

      final pages = MambaManPageFormatter().format(registry.toRecord());

      expect(pages.first.contents, isNot(contains('.SH EXIT STATUS')));
      expect(
        pages.last.contents,
        contains(
          '.SH EXIT STATUS\n'
          '.TP\n'
          '.B 0\n'
          'Successful completion.\n'
          '.TP\n'
          '.B 1\n'
          'Command-line parsing or validation failed.\n',
        ),
      );
    });

    test('merges authored exit statuses with automatic entries', () {
      final registry = CommandRegistry.create(
        'rig',
        'Deployment tools.',
        commands: [_ExitCommand()],
      );

      final page = MambaManPageFormatter().format(registry.toRecord()).last;

      expect(
        page.contents,
        contains(
          '.SH EXIT STATUS\n'
          '.TP\n'
          '.B 0\n'
          'Deployment finished.\n'
          '.TP\n'
          '.B 1\n'
          'Command-line parsing or validation failed.\n'
          '.TP\n'
          '.B 2\n'
          'The deployment backend failed.\n',
        ),
      );
    });

    test('renders authored exit statuses on the root page', () {
      final registry = CommandRegistry.create(
        'rig',
        'Deployment tools.',
        exitStatuses: const [
          DocumentationExitStatus(64, 'The configuration is invalid.'),
        ],
        commands: [_DeployCommand()],
      );

      final page = MambaManPageFormatter().format(registry.toRecord()).first;

      expect(
        page.contents,
        contains(
          '.SH EXIT STATUS\n'
          '.TP\n'
          '.B 64\n'
          'The configuration is invalid.\n',
        ),
      );
      expect(page.contents, isNot(contains('Successful completion.')));
    });

    test(
      'renders manual metadata descriptions as inline lightweight markup',
      () {
        final registry = CommandRegistry.create(
          'rig',
          'Deployment tools.',
          commands: [
            TestCommand(
              'deploy',
              'Deploy a build.',
              exitStatuses: const [
                DocumentationExitStatus(2, 'The deployment backend *failed*.'),
              ],
              environmentVariables: const [
                DocumentationEnvironmentVariable(
                  'RIG_TOKEN',
                  'Token used when `--token` is absent.',
                ),
              ],
              files: const [
                DocumentationFile(
                  'rig.yaml',
                  '.critical **before** startup; see [layout](https://example.com/layout).',
                ),
              ],
            ),
          ],
        );

        final page = MambaManPageFormatter()
            .format(registry.toRecord())
            .firstWhere((page) => page.path == 'man1/rig-deploy.1');

        expect(
          page.contents,
          contains('.B 2\nThe deployment backend \\fIfailed\\fR.'),
        );
        expect(
          page.contents,
          contains(
            '.B RIG_TOKEN\nToken used when \\f(CR--token\\fR is absent.',
          ),
        );
        expect(
          page.contents,
          contains(
            '.B rig.yaml\n\\&.critical \\fBbefore\\fR startup; see layout <https://example.com/layout>.',
          ),
        );
      },
    );

    test('renders input descriptions as inline lightweight markup', () {
      final registry = CommandRegistry.create(
        'rig',
        'Deployment tools.',
        commands: [
          TestCommand(
            'deploy',
            'Deploy a build.',
            mandatoryPositionals: const [
              NormalPositional(
                'target',
                description: 'Deploy the *target* environment.',
              ),
            ],
            variadic: NormalVariadic(description: 'Forward `extra` arguments.'),
            flags: const [
              BooleanFlag('color', description: 'Use `--color` output.'),
            ],
            options: [
              StringOption.withDefault(
                'mode',
                defaultValue: '*plain*',
                description: '.critical **mode** selection.',
              ),
            ],
            pairedOptions: [
              PairedOptions<String>([
                PairStringOption('user'),
                PairStringOption('password'),
              ], description: 'Credentials for *remote* access.'),
            ],
            accessors: [
              AccessorListOption('endpoint', [
                AccessorStringOption('url', description: 'Endpoint *URL*.'),
              ]),
            ],
          ),
        ],
      );

      final page = MambaManPageFormatter()
          .format(registry.toRecord())
          .firstWhere((page) => page.path == 'man1/rig-deploy.1');

      expect(
        page.contents,
        contains(
          'Deploy the \\fItarget\\fR environment. (string; required; scalar)',
        ),
      );
      expect(page.contents, contains('Forward \\f(CRextra\\fR arguments.'));
      expect(
        page.contents,
        contains(
          'Use \\f(CR--color\\fR output. (boolean; optional; scalar; default: false)',
        ),
      );
      expect(
        page.contents,
        contains(
          '\\&.critical \\fBmode\\fR selection. (string; optional; scalar; default: *plain*)',
        ),
      );
      expect(
        page.contents,
        contains('Endpoint \\fIURL\\fR. (string; optional; scalar)'),
      );
      expect(
        page.contents,
        contains(
          'Credentials for \\fIremote\\fR access. (optional; all members must be supplied together)',
        ),
      );
    });

    test('renders inherited environment variables in root-to-leaf order', () {
      final registry = CommandRegistry.create(
        'rig',
        'Deployment tools.',
        environmentVariables: const [
          DocumentationEnvironmentVariable('RIG_ROOT', 'Root configuration.'),
        ],
        commands: [
          TestGroupCommand(
            'remote',
            [
              TestCommand(
                'add',
                'Add a remote.',
                environmentVariables: const [
                  DocumentationEnvironmentVariable('RIG_LEAF', 'Leaf token.'),
                ],
              ),
            ],
            'Manage remotes.',
            environmentVariables: const [
              DocumentationEnvironmentVariable('RIG_GROUP', 'Group endpoint.'),
            ],
          ),
        ],
      );

      final pages = MambaManPageFormatter().format(registry.toRecord());
      final rootPage = pages.firstWhere((page) => page.path == 'man1/rig.1');
      final leafPage = pages.firstWhere(
        (page) => page.path == 'man1/rig-remote-add.1',
      );

      expect(rootPage.contents, contains('.SH ENVIRONMENT'));
      expect(rootPage.contents, contains('RIG_ROOT'));
      expect(rootPage.contents, isNot(contains('RIG_GROUP')));
      expect(leafPage.contents, contains('.SH ENVIRONMENT'));
      for (final name in ['RIG_ROOT', 'RIG_GROUP', 'RIG_LEAF']) {
        expect(leafPage.contents, contains(name));
      }
      expect(
        leafPage.contents.indexOf('RIG_ROOT'),
        lessThan(leafPage.contents.indexOf('RIG_GROUP')),
      );
      expect(
        leafPage.contents.indexOf('RIG_GROUP'),
        lessThan(leafPage.contents.indexOf('RIG_LEAF')),
      );
      expect(
        leafPage.contents,
        contains('''
.SH ENVIRONMENT
.TP
.B RIG_ROOT
Root configuration.
.TP
.B RIG_GROUP
Group endpoint.
.TP
.B RIG_LEAF
Leaf token.
'''),
      );
      expect(
        leafPage.contents.indexOf('.SH EXIT STATUS'),
        lessThan(leafPage.contents.indexOf('.SH ENVIRONMENT')),
      );
    });

    test('authored environment variables make a group page useful', () {
      final registry = CommandRegistry.create(
        'rig',
        'Deployment tools.',
        environmentVariables: const [
          DocumentationEnvironmentVariable('RIG_ROOT', 'Root configuration.'),
        ],
        commands: [
          TestGroupCommand(
            'remote',
            [TestCommand('add', 'Add a remote.')],
            'Manage remotes.',
            environmentVariables: const [
              DocumentationEnvironmentVariable('RIG_GROUP', 'Group endpoint.'),
            ],
          ),
        ],
      );

      final pages = MambaManPageFormatter().format(registry.toRecord());
      final groupPage = pages.firstWhere(
        (page) => page.path == 'man1/rig-remote.1',
      );

      expect(groupPage.contents, contains('.SH ENVIRONMENT'));
      expect(groupPage.contents, contains('RIG_ROOT'));
      expect(groupPage.contents, contains('RIG_GROUP'));
    });

    test(
      'inherited environment variables alone do not make a group useful',
      () {
        final registry = CommandRegistry.create(
          'rig',
          'Deployment tools.',
          environmentVariables: const [
            DocumentationEnvironmentVariable('RIG_ROOT', 'Root configuration.'),
          ],
          commands: [
            TestGroupCommand('remote', [
              TestCommand('add', 'Add a remote.'),
            ], 'Manage remotes.'),
          ],
        );

        final paths = MambaManPageFormatter()
            .format(registry.toRecord())
            .map((page) => page.path);

        expect(paths, isNot(contains('man1/rig-remote.1')));
        expect(paths, contains('man1/rig-remote-add.1'));
        final leafPage = MambaManPageFormatter()
            .format(registry.toRecord())
            .firstWhere((page) => page.path == 'man1/rig-remote-add.1');
        expect(leafPage.contents, contains('.SH ENVIRONMENT'));
        expect(leafPage.contents, contains('.B RIG_ROOT'));
      },
    );

    test('renders inherited files in root-to-leaf order', () {
      final registry = CommandRegistry.create(
        'rig',
        'Deployment tools.',
        files: const [
          DocumentationFile('root.yaml', 'Root configuration file.'),
        ],
        commands: [
          TestGroupCommand(
            'remote',
            [
              TestCommand(
                'add',
                'Add a remote.',
                files: const [
                  DocumentationFile('leaf.yaml', 'Leaf cache file.'),
                ],
              ),
            ],
            'Manage remotes.',
            files: const [
              DocumentationFile('group.yaml', 'Group endpoint file.'),
            ],
          ),
        ],
      );

      final pages = MambaManPageFormatter().format(registry.toRecord());
      final rootPage = pages.firstWhere((page) => page.path == 'man1/rig.1');
      final leafPage = pages.firstWhere(
        (page) => page.path == 'man1/rig-remote-add.1',
      );

      expect(rootPage.contents, contains('.SH FILES'));
      expect(rootPage.contents, contains('root.yaml'));
      expect(rootPage.contents, isNot(contains('group.yaml')));
      expect(leafPage.contents, contains('.SH FILES'));
      for (final path in ['root.yaml', 'group.yaml', 'leaf.yaml']) {
        expect(leafPage.contents, contains(path));
      }
      expect(
        leafPage.contents.indexOf('root.yaml'),
        lessThan(leafPage.contents.indexOf('group.yaml')),
      );
      expect(
        leafPage.contents.indexOf('group.yaml'),
        lessThan(leafPage.contents.indexOf('leaf.yaml')),
      );
      expect(
        leafPage.contents,
        contains('''
.SH FILES
.TP
.B root.yaml
Root configuration file.
.TP
.B group.yaml
Group endpoint file.
.TP
.B leaf.yaml
Leaf cache file.
'''),
      );
      expect(
        leafPage.contents.indexOf('.SH ENVIRONMENT'),
        lessThan(leafPage.contents.indexOf('.SH FILES')),
      );
    });

    test('escapes documented file paths in roff macro arguments', () {
      final registry = CommandRegistry.create(
        'rig',
        'Deployment tools.',
        files: const [
          DocumentationFile(r'C:\rig.yaml', 'Windows configuration file.'),
          DocumentationFile('my config.yaml', 'Spaced configuration file.'),
        ],
      );

      final page = MambaManPageFormatter().format(registry.toRecord()).first;

      expect(page.contents, contains(r'.B C:\erig.yaml'));
      expect(page.contents, contains('.B "my config.yaml"'));
    });

    test('authored files make a group page useful', () {
      final registry = CommandRegistry.create(
        'rig',
        'Deployment tools.',
        files: const [
          DocumentationFile('root.yaml', 'Root configuration file.'),
        ],
        commands: [
          TestGroupCommand(
            'remote',
            [TestCommand('add', 'Add a remote.')],
            'Manage remotes.',
            files: const [
              DocumentationFile('group.yaml', 'Group endpoint file.'),
            ],
          ),
        ],
      );

      final pages = MambaManPageFormatter().format(registry.toRecord());
      final groupPage = pages.firstWhere(
        (page) => page.path == 'man1/rig-remote.1',
      );

      expect(groupPage.contents, contains('.SH FILES'));
      expect(groupPage.contents, contains('root.yaml'));
      expect(groupPage.contents, contains('group.yaml'));
    });

    test('inherited files alone do not make a group useful', () {
      final registry = CommandRegistry.create(
        'rig',
        'Deployment tools.',
        files: const [
          DocumentationFile('root.yaml', 'Root configuration file.'),
        ],
        commands: [
          TestGroupCommand('remote', [
            TestCommand('add', 'Add a remote.'),
          ], 'Manage remotes.'),
        ],
      );

      final paths = MambaManPageFormatter()
          .format(registry.toRecord())
          .map((page) => page.path);

      expect(paths, isNot(contains('man1/rig-remote.1')));
      expect(paths, contains('man1/rig-remote-add.1'));
      final leafPage = MambaManPageFormatter()
          .format(registry.toRecord())
          .firstWhere((page) => page.path == 'man1/rig-remote-add.1');
      expect(leafPage.contents, contains('.SH FILES'));
      expect(leafPage.contents, contains('.B root.yaml'));
    });

    test('renders scope-local references without propagation', () {
      final registry = CommandRegistry.create(
        'rig',
        'Deployment tools.',
        seeAlso: [
          DocumentationReference.manualPage(
            'rig-config',
            ManualSection.fileFormats,
          ),
        ],
        commands: [
          TestCommand(
            'deploy',
            'Deploy a build.',
            seeAlso: [
              DocumentationReference.uri(
                'https://example.com/deploy',
                label: 'Deployment guide',
              ),
            ],
          ),
        ],
      );

      final pages = MambaManPageFormatter().format(registry.toRecord());
      final rootPage = pages.firstWhere((page) => page.path == 'man1/rig.1');
      final leafPage = pages.firstWhere(
        (page) => page.path == 'man1/rig-deploy.1',
      );

      expect(
        rootPage.contents,
        contains('''
.SH SEE ALSO
.BR rig-config (5)
'''),
      );
      expect(rootPage.contents, isNot(contains('https://example.com/deploy')));
      expect(
        leafPage.contents,
        contains('''
.SH SEE ALSO
Deployment guide: https://example.com/deploy
'''),
      );
      expect(leafPage.contents, isNot(contains('rig-config')));
    });

    test('references make a group page useful and render after examples', () {
      final registry = CommandRegistry.create(
        'rig',
        'Deployment tools.',
        commands: [
          TestGroupCommand(
            'remote',
            [TestCommand('add', 'Add a remote.')],
            'Manage remotes.',
            examples: const [
              DocumentationExample(literal: 'rig remote add origin'),
            ],
            seeAlso: [
              DocumentationReference.uri('https://example.com/remotes'),
            ],
          ),
        ],
      );

      final groupPage = MambaManPageFormatter()
          .format(registry.toRecord())
          .firstWhere((page) => page.path == 'man1/rig-remote.1');

      expect(groupPage.contents, contains('.SH SEE ALSO'));
      expect(groupPage.contents, contains('https://example.com/remotes'));
      expect(
        groupPage.contents.indexOf('.SH EXAMPLES'),
        lessThan(groupPage.contents.indexOf('.SH SEE ALSO')),
      );
    });

    test(
      'renders additional sections with lightweight markup before see also',
      () {
        final registry = CommandRegistry.create(
          'rig',
          'Deployment tools.',
          commands: [
            TestCommand(
              'deploy',
              'Deploy a build.',
              examples: const [DocumentationExample(literal: 'rig deploy')],
              additionalSections: const [
                DocumentationSection(
                  'AUTHENTICATION',
                  'Use `--token` **carefully** and *never* share it.\n\n'
                      '- Read the deployment guide.\n'
                      '- Store the token securely.\n\n'
                      '1. Create the token.\n'
                      '2. Deploy the application.\n\n'
                      '```\n'
                      'rig deploy --token secret\n'
                      '```',
                ),
                DocumentationSection(
                  'REPORTING BUGS',
                  'See [the issue tracker](https://example.com/issues).\n\n'
                      '    literal indented text',
                ),
              ],
              seeAlso: [
                DocumentationReference.uri('https://example.com/deploy'),
              ],
            ),
          ],
        );

        final page = MambaManPageFormatter()
            .format(registry.toRecord())
            .firstWhere((page) => page.path == 'man1/rig-deploy.1');

        expect(
          page.contents,
          contains(r'''
.SH AUTHENTICATION
Use \f(CR--token\fR \fBcarefully\fR and \fInever\fR share it.
.PP
.IP \[bu] 2
Read the deployment guide.
.IP \[bu] 2
Store the token securely.
.PP
.IP 1. 4
Create the token.
.IP 2. 4
Deploy the application.
.PP
.RS 4
.nf
rig deploy --token secret
.fi
.RE
.SH "REPORTING BUGS"
See the issue tracker <https://example.com/issues>.
.PP
.RS 4
.nf
literal indented text
.fi
.RE
.SH SEE ALSO
'''),
        );
        expect(
          page.contents.indexOf('.SH EXAMPLES'),
          lessThan(page.contents.indexOf('.SH AUTHENTICATION')),
        );
        expect(
          page.contents.indexOf('.SH "REPORTING BUGS"'),
          lessThan(page.contents.indexOf('.SH SEE ALSO')),
        );
      },
    );

    test('renders typed semantic blocks and inline roles', () {
      final registry = CommandRegistry.create(
        'rig',
        'Deployment tools.',
        commands: [
          TestCommand(
            'deploy',
            'Deploy a build.',
            additionalSections: const [
              DocumentationSection.blocks('AUTHENTICATION', [
                DocumentationBlock.paragraph([
                  DocumentationInline.text('Use '),
                  DocumentationInline.flag('--token'),
                  DocumentationInline.text(' with '),
                  DocumentationInline.environmentVariable('RIG_TOKEN'),
                  DocumentationInline.text(' and see '),
                  DocumentationInline.manualPage(
                    'rig-config',
                    ManualSection.fileFormats,
                  ),
                  DocumentationInline.text('. Read '),
                  DocumentationInline.path('rig.yaml'),
                  DocumentationInline.text(' before running '),
                  DocumentationInline.command('rig deploy'),
                  DocumentationInline.text(' with '),
                  DocumentationInline.argument('TARGET'),
                  DocumentationInline.text('. Use '),
                  DocumentationInline.emphasis('caution'),
                  DocumentationInline.text(' and '),
                  DocumentationInline.strong('never'),
                  DocumentationInline.text(' expose '),
                  DocumentationInline.literal('secret'),
                  DocumentationInline.text('; read the '),
                  DocumentationInline.hyperlink(
                    'deployment guide',
                    'https://example.com/deploy',
                  ),
                  DocumentationInline.text('.'),
                ]),
                DocumentationBlock.literal('rig deploy --token secret'),
              ]),
            ],
          ),
        ],
      );

      final page = MambaManPageFormatter()
          .format(registry.toRecord())
          .firstWhere((page) => page.path == 'man1/rig-deploy.1');

      expect(
        page.contents,
        contains(r'''
.SH AUTHENTICATION
Use \fB--token\fR with \fBRIG_TOKEN\fR and see \fBrig-config\fR(5). Read \fIrig.yaml\fR before running \fBrig deploy\fR with \fITARGET\fR. Use \fIcaution\fR and \fBnever\fR expose \f(CRsecret\fR; read the deployment guide <https://example.com/deploy>.
.PP
.RS 4
.nf
rig deploy --token secret
.fi
.RE
'''),
      );
    });

    test('renders typed lists with item blocks and nested lists', () {
      final registry = CommandRegistry.create(
        'rig',
        'Deployment tools.',
        commands: [
          TestCommand(
            'deploy',
            'Deploy a build.',
            additionalSections: const [
              DocumentationSection.blocks('OPERATIONS', [
                DocumentationBlock.bulletList([
                  DocumentationListItem([
                    DocumentationBlock.paragraph([
                      DocumentationInline.text('Prepare the deployment.'),
                    ]),
                    DocumentationBlock.paragraph([
                      DocumentationInline.text('Confirm the target.'),
                    ]),
                    DocumentationBlock.literal('rig deploy production'),
                    DocumentationBlock.bulletList([
                      DocumentationListItem([
                        DocumentationBlock.paragraph([
                          DocumentationInline.text('Check the token scope.'),
                        ]),
                      ]),
                    ]),
                    DocumentationBlock.numberedList([
                      DocumentationListItem([
                        DocumentationBlock.paragraph([
                          DocumentationInline.text('Record the release.'),
                        ]),
                      ]),
                    ]),
                  ]),
                  DocumentationListItem([
                    DocumentationBlock.paragraph([
                      DocumentationInline.text('Run the deployment.'),
                    ]),
                  ]),
                ]),
                DocumentationBlock.numberedList([
                  DocumentationListItem([
                    DocumentationBlock.paragraph([
                      DocumentationInline.text('Create the release.'),
                    ]),
                  ]),
                  DocumentationListItem([
                    DocumentationBlock.paragraph([
                      DocumentationInline.text('Publish the release.'),
                    ]),
                  ]),
                ]),
              ]),
            ],
          ),
        ],
      );

      final page = MambaManPageFormatter()
          .format(registry.toRecord())
          .firstWhere((page) => page.path == 'man1/rig-deploy.1');

      expect(
        page.contents,
        contains(r'''
.SH OPERATIONS
.IP \[bu] 2
Prepare the deployment.
.sp
Confirm the target.
.sp
.RS 4
.nf
rig deploy production
.fi
.RE
.sp
.RS 2
.IP \[bu] 2
Check the token scope.
.RE
.sp
.RS 2
.IP 1. 4
Record the release.
.RE
.IP \[bu] 2
Run the deployment.
.PP
.IP 1. 4
Create the release.
.IP 2. 4
Publish the release.
'''),
      );
    });

    test('separates adjacent bullet and numbered lists', () {
      final registry = CommandRegistry.create(
        'rig',
        'Deployment tools.',
        commands: [
          TestCommand(
            'deploy',
            'Deploy a build.',
            additionalSections: const [
              DocumentationSection(
                'NOTES',
                '- Read the guide.\n1. Create the token.',
              ),
            ],
          ),
        ],
      );

      final page = MambaManPageFormatter()
          .format(registry.toRecord())
          .firstWhere((page) => page.path == 'man1/rig-deploy.1');

      expect(
        page.contents,
        contains(
          '.IP \\[bu] 2\n'
          'Read the guide.\n'
          '.PP\n'
          '.IP 1. 4\n'
          'Create the token.',
        ),
      );
    });

    test(
      'additional sections make a group page useful without propagating',
      () {
        final registry = CommandRegistry.create(
          'rig',
          'Deployment tools.',
          commands: [
            TestGroupCommand(
              'remote',
              [TestCommand('add', 'Add a remote.')],
              'Manage remotes.',
              additionalSections: const [
                DocumentationSection('NOTES', 'Group-only note.'),
              ],
            ),
          ],
        );

        final pages = MambaManPageFormatter().format(registry.toRecord());
        final groupPage = pages.firstWhere(
          (page) => page.path == 'man1/rig-remote.1',
        );
        final leafPage = pages.firstWhere(
          (page) => page.path == 'man1/rig-remote-add.1',
        );

        expect(groupPage.contents, contains('.SH NOTES\nGroup-only note.'));
        expect(leafPage.contents, isNot(contains('.SH NOTES')));
      },
    );

    test('interleaved lightweight markup delimiters degrade to plain text', () {
      final registry = CommandRegistry.create(
        'rig',
        'Deployment tools.',
        commands: [
          TestCommand(
            'deploy',
            'Deploy a build.',
            additionalSections: const [
              DocumentationSection(
                'NOTES',
                '**a*b** stays plain.\n'
                    '***bold*** stays plain.\n'
                    '[**bad**](link with spaces) stays plain.',
              ),
            ],
          ),
        ],
      );

      final page = MambaManPageFormatter()
          .format(registry.toRecord())
          .firstWhere((page) => page.path == 'man1/rig-deploy.1');

      expect(page.contents, contains('**a*b** stays plain.'));
      expect(page.contents, contains('***bold*** stays plain.'));
      expect(
        page.contents,
        contains('[**bad**](link with spaces) stays plain.'),
      );
      expect(page.contents, isNot(contains(r'\fBbad\fR')));
    });

    test('unclosed literal fences degrade to plain text', () {
      final registry = CommandRegistry.create(
        'rig',
        'Deployment tools.',
        commands: [
          TestCommand(
            'deploy',
            'Deploy a build.',
            additionalSections: const [
              DocumentationSection(
                'NOTES',
                'Before the fence.\n```\nunterminated literal',
              ),
            ],
          ),
        ],
      );

      final page = MambaManPageFormatter()
          .format(registry.toRecord())
          .firstWhere((page) => page.path == 'man1/rig-deploy.1');

      expect(
        page.contents,
        contains('Before the fence.\n.PP\n```\nunterminated literal'),
      );
    });

    test('balances hyperlink target parentheses', () {
      final registry = CommandRegistry.create(
        'rig',
        'Deployment tools.',
        commands: [
          TestCommand(
            'deploy',
            'Deploy a build.',
            additionalSections: const [
              DocumentationSection(
                'NOTES',
                'See [the guide](https://example.com/a(b)).\n'
                    '[bad](https://example.com/a(b) stays plain.',
              ),
            ],
          ),
        ],
      );

      final page = MambaManPageFormatter()
          .format(registry.toRecord())
          .firstWhere((page) => page.path == 'man1/rig-deploy.1');

      expect(
        page.contents,
        contains('See the guide <https://example.com/a(b)>.'),
      );
      expect(
        page.contents,
        contains('[bad](https://example.com/a(b) stays plain.'),
      );
    });

    test('ambiguous lightweight markup degrades to plain text', () {
      final registry = CommandRegistry.create(
        'rig',
        'Deployment tools.',
        commands: [
          TestCommand(
            'deploy',
            'Deploy a build.',
            additionalSections: const [
              DocumentationSection(
                'NOTES',
                'This **is not closed and [bad](link with spaces) stays plain.',
              ),
            ],
          ),
        ],
      );

      final page = MambaManPageFormatter()
          .format(registry.toRecord())
          .firstWhere((page) => page.path == 'man1/rig-deploy.1');

      expect(
        page.contents,
        contains(
          'This **is not closed and [bad](link with spaces) stays plain.',
        ),
      );
    });

    test('renders authored examples after exit status', () {
      final registry = CommandRegistry.create(
        'rig',
        'Deployment tools.',
        commands: [
          TestCommand(
            'deploy',
            'Deploy a build.',
            examples: const [
              DocumentationExample(
                literal: 'rig deploy production --format json',
                description: 'Deploy production and emit JSON.',
              ),
            ],
          ),
        ],
      );

      final page = MambaManPageFormatter().format(registry.toRecord()).last;

      expect(
        page.contents,
        contains(
          '.SH EXAMPLES\n'
          '.PP\n'
          '.RS 4\n'
          '.nf\n'
          'rig deploy production --format json\n'
          '.fi\n'
          '.RE\n'
          '.PP\n'
          'Deploy production and emit JSON.\n',
        ),
      );
      expect(
        page.contents.indexOf('.SH EXIT STATUS'),
        lessThan(page.contents.indexOf('.SH EXAMPLES')),
      );
    });

    test('renders example descriptions as lightweight markup', () {
      final registry = CommandRegistry.create(
        'rig',
        'Deployment tools.',
        commands: [
          TestCommand(
            'deploy',
            'Deploy a build.',
            examples: const [
              DocumentationExample(
                literal: 'rig deploy production',
                description:
                    'Run *carefully*.\n\n'
                    '- Prepare the target.\n'
                    '- Verify the token.',
              ),
            ],
          ),
        ],
      );

      final page = MambaManPageFormatter()
          .format(registry.toRecord())
          .firstWhere((page) => page.path == 'man1/rig-deploy.1');

      expect(
        page.contents,
        contains(r'''
.RE
.PP
Run \fIcarefully\fR.
.PP
.IP \[bu] 2
Prepare the target.
.IP \[bu] 2
Verify the token.
'''),
      );
    });

    test('preserves multiline examples and escapes roff control input', () {
      final registry = CommandRegistry.create(
        'rig',
        'Deployment tools.',
        commands: [
          TestCommand(
            'deploy',
            'Deploy a build.',
            examples: const [
              DocumentationExample(
                literal: '.rig deploy \\ production\n  --format json',
              ),
            ],
          ),
        ],
      );

      final page = MambaManPageFormatter().format(registry.toRecord()).last;

      expect(
        page.contents,
        contains(
          '.nf\n'
          '\\&.rig deploy \\e production\n'
          '  --format json\n'
          '.fi\n',
        ),
      );
    });

    test('authored examples make a group page useful', () {
      final registry = CommandRegistry.create(
        'rig',
        'Deployment tools.',
        commands: [
          TestGroupCommand(
            'remote',
            [TestCommand('add', 'Add a remote.')],
            'Manage remotes.',
            examples: const [
              DocumentationExample(literal: 'rig remote add origin'),
            ],
          ),
        ],
      );

      final pages = MambaManPageFormatter().format(registry.toRecord());
      final groupPage = pages.firstWhere(
        (page) => page.path == 'man1/rig-remote.1',
      );

      expect(groupPage.contents, contains('.SH EXAMPLES\n'));
      expect(groupPage.contents, contains('rig remote add origin'));
      expect(groupPage.contents, isNot(contains('.SH EXIT STATUS')));
    });

    test('authored exit statuses make a group page useful', () {
      final registry = CommandRegistry.create(
        'rig',
        'Deployment tools.',
        commands: [
          TestGroupCommand(
            'remote',
            [TestCommand('add', 'Add a remote.')],
            'Manage remotes.',
            exitStatuses: const [
              DocumentationExitStatus(2, 'Remote resolution failed.'),
            ],
          ),
        ],
      );

      final pages = MambaManPageFormatter().format(registry.toRecord());
      final groupPage = pages.firstWhere(
        (page) => page.path == 'man1/rig-remote.1',
      );

      expect(
        groupPage.contents,
        contains(
          '.SH EXIT STATUS\n'
          '.TP\n'
          '.B 2\n'
          'Remote resolution failed.\n',
        ),
      );
      expect(groupPage.contents, isNot(contains('Successful completion.')));
    });

    test('renders long descriptions as lightweight markup', () {
      final registry = CommandRegistry.create(
        'rig',
        'Deployment tools.',
        commands: [
          TestCommand(
            'deploy',
            'Deploy a *careful* build.',
            longDescription:
                'Use *careful* deployment.\n\n'
                '- Prepare the target.\n'
                '- Verify the token.\n\n'
                '    rig deploy production\n\n'
                'See the [guide](https://example.com/guide).',
          ),
        ],
      );

      final page = MambaManPageFormatter()
          .format(registry.toRecord())
          .firstWhere((page) => page.path == 'man1/rig-deploy.1');

      expect(
        page.contents,
        contains(r'''
.SH DESCRIPTION
Deploy a *careful* build.
.PP
Use \fIcareful\fR deployment.
.PP
.IP \[bu] 2
Prepare the target.
.IP \[bu] 2
Verify the token.
.PP
.RS 4
.nf
rig deploy production
.fi
.RE
.PP
See the guide <https://example.com/guide>.
'''),
      );
    });

    test('renders root long descriptions as lightweight markup', () {
      final registry = CommandRegistry.create(
        'rig',
        'Deployment tools.',
        longDescription: 'Use **careful** deployment automation.',
      );

      final page = MambaManPageFormatter().format(registry.toRecord()).first;

      expect(
        page.contents,
        contains(
          'Deployment tools.\n.PP\nUse \\fBcareful\\fR deployment automation.',
        ),
      );
    });

    test('renders useful group long descriptions as lightweight markup', () {
      final registry = CommandRegistry.create(
        'rig',
        'Deployment tools.',
        commands: [
          TestGroupCommand(
            'remote',
            [TestCommand('add', 'Add a remote.')],
            'Manage remotes.',
            longDescription: 'Use *careful* remote management.',
          ),
        ],
      );

      final page = MambaManPageFormatter()
          .format(registry.toRecord())
          .firstWhere((page) => page.path == 'man1/rig-remote.1');

      expect(
        page.contents,
        contains(
          'Manage remotes.\n.PP\nUse \\fIcareful\\fR remote management.',
        ),
      );
    });

    test('renders authored page long descriptions as lightweight markup', () {
      final registry = CommandRegistry.create(
        'rig',
        'Deployment tools.',
        authoredPages: const [
          AuthoredManualPage(
            name: 'rig-config',
            section: ManualSection.fileFormats,
            shortDescription: 'Rig configuration format.',
            longDescription: 'Use `token` for the deployment credential.',
          ),
        ],
      );

      final page = MambaManPageFormatter()
          .format(registry.toRecord())
          .firstWhere((page) => page.path == 'man5/rig-config.5');

      expect(
        page.contents,
        contains(
          'Rig configuration format.\n.PP\nUse \\f(CRtoken\\fR for the deployment credential.',
        ),
      );
    });

    test('renders long descriptions as man paragraphs', () {
      final registry = CommandRegistry.create(
        'rig',
        'Deployment tools.',
        commands: [_DetailedCommand()],
      );

      final page = MambaManPageFormatter().format(registry.toRecord()).last;

      expect(page.contents, '''
.TH RIG-DETAILED 1
.SH NAME
rig-detailed \\- Deploy a detailed build.
.SH SYNOPSIS
.B rig detailed
.RB [ -- ]
.RI [ ... ]
.SH DESCRIPTION
Deploy a detailed build.
.PP
First detail paragraph.
.PP
Second detail paragraph.
.SH ARGUMENTS
.TP
.BR -- " ..."
Trailing arguments passed after --.
.SH OPTIONS
.SS Global options
.TP
.B "-h, --help"
Show this help message.
.TP
.B "-v, --version"
Show the application version.
.SH EXIT STATUS
.TP
.B 0
Successful completion.
.TP
.B 1
Command-line parsing or validation failed.
''');
    });

    test('derives source metadata from the application version', () {
      final registry = CommandRegistry.create(
        'rig',
        'Deployment tools.',
        version: '1.4.0',
        commands: [_DeployCommand()],
      );

      final pages = MambaManPageFormatter().format(registry.toRecord());

      expect(pages.first.contents, startsWith('.TH RIG 1 "" "rig 1.4.0"\n'));
      expect(
        pages.last.contents,
        startsWith('.TH RIG-DEPLOY 1 "" "rig 1.4.0"\n'),
      );
    });

    test(
      'renders positional arguments in the synopsis and arguments section',
      () {
        final registry = CommandRegistry.create(
          'rig',
          'Deployment tools.',
          commands: [_CopyCommand()],
        );

        final page = MambaManPageFormatter().format(registry.toRecord()).last;

        expect(page.contents, '''
.TH RIG-COPY 1
.SH NAME
rig-copy \\- Copy a file.
.SH SYNOPSIS
.B rig copy
.I SOURCE
.RI [ TARGET ]
.RB [ -- ]
.RI [ ... ]
.SH DESCRIPTION
Copy a file.
.SH ARGUMENTS
.TP
.B SOURCE
Source path. (string; required; scalar)
.TP
.RB [ TARGET ]
Target path. (string; optional; scalar)
.TP
.BR -- " ..."
Trailing arguments passed after --.
.SH OPTIONS
.SS Global options
.TP
.B "-h, --help"
Show this help message.
.TP
.B "-v, --version"
Show the application version.
.SH EXIT STATUS
.TP
.B 0
Successful completion.
.TP
.B 1
Command-line parsing or validation failed.
''');
      },
    );

    test('documents root positionals and undeclared trailing arguments', () {
      final registry = CommandRegistry.create(
        'rig',
        'Deployment tools.',
        mandatoryPositionals: const [
          NormalPositional('target', description: 'Deployment target.'),
        ],
      );

      final page = MambaManPageFormatter().format(registry.toRecord()).single;

      expect(page.contents, '''
.TH RIG 1
.SH NAME
rig \\- Deployment tools.
.SH SYNOPSIS
.B rig
.I TARGET
.RB [ -- ]
.RI [ ... ]
.SH DESCRIPTION
Deployment tools.
.SH ARGUMENTS
.TP
.B TARGET
Deployment target. (string; required; scalar)
.TP
.BR -- " ..."
Trailing arguments passed after --.
.SH OPTIONS
.SS Global options
.TP
.B "-h, --help"
Show this help message.
.TP
.B "-v, --version"
Show the application version.
''');
    });

    test('renders repeated and trailing arguments accurately', () {
      final registry = CommandRegistry.create(
        'rig',
        'Deployment tools.',
        commands: [_PackCommand()],
      );

      final page = MambaManPageFormatter().format(registry.toRecord()).last;

      expect(page.contents, '''
.TH RIG-PACK 1
.SH NAME
rig-pack \\- Pack artifacts.
.SH SYNOPSIS
.B rig pack
.RI [ LABELS{0,2} ]
.RB [ -- ]
.RI [ ... ]
.SH DESCRIPTION
Pack artifacts.
.SH ARGUMENTS
.TP
.RB [ LABELS{0,2} ]
Optional labels. (string; optional; repeated; 0..2 values)
.TP
.BR -- " ..."
Forwarded arguments.
.SH OPTIONS
.SS Global options
.TP
.B "-h, --help"
Show this help message.
.TP
.B "-v, --version"
Show the application version.
.SH EXIT STATUS
.TP
.B 0
Successful completion.
.TP
.B 1
Command-line parsing or validation failed.
''');
    });

    test('renders exact choice positional and trailing values', () {
      final registry = CommandRegistry.create(
        'rig',
        'Deployment tools.',
        commands: [_ChooseCommand()],
      );

      final page = MambaManPageFormatter().format(registry.toRecord()).last;

      expect(page.contents, '''
.TH RIG-CHOOSE 1
.SH NAME
rig-choose \\- Choose a format.
.SH SYNOPSIS
.B rig choose
.I (tar|zip)
.RB [ -- ]
.RI [ (tar|zip) ]
.SH DESCRIPTION
Choose a format.
.SH ARGUMENTS
.TP
.B (tar|zip)
Archive format. (choice; required; scalar; choices: tar, zip)
.TP
.BR -- " (tar|zip)"
Trailing format override.
.SH OPTIONS
.SS Global options
.TP
.B "-h, --help"
Show this help message.
.TP
.B "-v, --version"
Show the application version.
.SH EXIT STATUS
.TP
.B 0
Successful completion.
.TP
.B 1
Command-line parsing or validation failed.
''');
    });

    test('escapes exact choice spellings in synopsis macro arguments', () {
      final registry = CommandRegistry.create(
        'rig',
        'Deployment tools.',
        commands: [_EscapedChoiceCommand()],
      );

      final page = MambaManPageFormatter().format(registry.toRecord()).last;

      expect(
        page.contents,
        contains(
          r'.I "(a\e|b|two words|one\entwo|a\e{1\e,2\e}|\e[x\e]|a\e+b|a\e,b)"',
        ),
      );
    });

    test('escapes control characters and backslashes in choice spellings', () {
      final registry = CommandRegistry.create(
        'rig',
        'Deployment tools.',
        commands: [
          TestCommand(
            'run',
            'Run.',
            mandatoryPositionals: const [
              ChoicePositional<_ControlEscapedChoice>(
                'choice',
                choices: _ControlEscapedChoice.values,
              ),
            ],
          ),
        ],
      );

      final page = MambaManPageFormatter().format(registry.toRecord()).last;

      expect(
        page.contents,
        contains(r'.I (a\erb|a\etb|a\eu0007b|a\eu007fb|a\e\eb)'),
      );
    });

    test('renders visible options in scoped subsections', () {
      final registry = CommandRegistry.create(
        'rig',
        'Deployment tools.',
        flags: [BooleanFlag('verbose', description: 'Verbose output.')],
        options: [StringOption('config', description: 'Configuration file.')],
        accessors: [
          AccessorListOption('server', [
            AccessorStringOption('host', description: 'Server host.'),
          ]),
          AccessorListOption('vault', [
            AccessorStringOption('token', description: 'Hidden accessor.'),
          ], hidden: true),
        ],
        commands: [
          TestGroupCommand(
            'group',
            [
              TestCommand(
                'run',
                'Run deployments.',
                flags: [
                  BooleanFlag(
                    'force',
                    short: 'f',
                    description: 'Force deployment.',
                  ),
                  BooleanFlag(
                    'secret-flag',
                    hidden: true,
                    description: 'Hidden flag.',
                  ),
                ],
                options: [
                  StringOption('format', description: 'Output format.'),
                  StringOption(
                    'secret-option',
                    hidden: true,
                    description: 'Hidden option.',
                  ),
                ],
                accessors: [
                  AccessorListOption('endpoint', [
                    AccessorStringOption('url', description: 'Endpoint URL.'),
                  ]),
                ],
              ),
            ],
            'Deployment group.',
            propagatedFlags: [
              BooleanFlag('shared', description: 'Share group state.'),
            ],
            propagatedOptions: [
              StringOption('profile', description: 'Deployment profile.'),
            ],
          ),
        ],
      );

      final page = MambaManPageFormatter().format(registry.toRecord()).last;

      expect(page.contents, '''
.TH RIG-GROUP-RUN 1
.SH NAME
rig-group-run \\- Run deployments.
.SH SYNOPSIS
.B rig group run
.RI [ --force ]
.RI [ --shared ]
.RI [ --verbose ]
.RI [ --format " FORMAT" ]
.RI [ --profile " PROFILE" ]
.RI [ --config " CONFIG" ]
.RI [ --endpoint.url " URL" ]
.RI [ --server.host " HOST" ]
.RB [ -- ]
.RI [ ... ]
.SH DESCRIPTION
Run deployments.
.SH ARGUMENTS
.TP
.BR -- " ..."
Trailing arguments passed after --.
.SH OPTIONS
.SS Command options
.TP
.B "-f, --force"
Force deployment. (boolean; optional; scalar; default: false)
.TP
.BI --format " FORMAT"
Output format. (string; optional; scalar)
.SS Inherited from rig group
.TP
.B --shared
Share group state. (boolean; optional; scalar; default: false)
.TP
.BI --profile " PROFILE"
Deployment profile. (string; optional; scalar)
.SS Command accessor options
.TP
.BI --endpoint.url " URL"
Endpoint URL. (string; optional; scalar)
.SS Global accessor options
.TP
.BI --server.host " HOST"
Server host. (string; optional; scalar)
.SS Global options
.TP
.B --verbose
Verbose output. (boolean; optional; scalar; default: false)
.TP
.BI --config " CONFIG"
Configuration file. (string; optional; scalar)
.TP
.B "-h, --help"
Show this help message.
.TP
.B "-v, --version"
Show the application version.
.SH EXIT STATUS
.TP
.B 0
Successful completion.
.TP
.B 1
Command-line parsing or validation failed.
''');
      expect(page.contents, isNot(contains('secret-')));
      expect(page.contents, isNot(contains('vault')));
      expect(page.contents, isNot(contains('Hidden accessor.')));
    });

    test('renders root accessors only as global accessor options', () {
      final registry = CommandRegistry.create(
        'rig',
        'Deployment tools.',
        accessors: [
          AccessorListOption('server', [
            AccessorStringOption('host', description: 'Server host.'),
          ]),
        ],
      );

      final page = MambaManPageFormatter().format(registry.toRecord()).single;

      expect(page.contents, isNot(contains('.SS Command accessor options')));
      expect(
        '.SS Global accessor options'.allMatches(page.contents),
        hasLength(1),
      );
    });

    test('renders input value contracts in option entries', () {
      final registry = CommandRegistry.create(
        'rig',
        'Deployment tools.',
        commands: [_ContractCommand()],
      );

      final page = MambaManPageFormatter().format(registry.toRecord()).last;

      expect(
        page.contents,
        contains('Color output. (boolean; optional; scalar; default: false)'),
      );
      expect(
        page.contents,
        contains('Increase verbosity. (count; optional; scalar; default: 0)'),
      );
      expect(
        page.contents,
        contains(
          'Retry count. (integer; optional; scalar; range: 1..4; default: 2)',
        ),
      );
      expect(
        page.contents,
        contains(
          'Scaling ratio. (decimal; optional; scalar; '
          'range: 0.0..1.0; step: 0.25)',
        ),
      );
      expect(
        page.contents,
        contains(
          'Tags to apply. (choice; optional; repeated; unique; '
          'choices: release, preview)',
        ),
      );
      expect(
        page.contents,
        contains(
          'Archives to upload. (file; optional; repeated; unique; '
          'suffixes: .tar.gz)',
        ),
      );
      expect(
        page.contents,
        contains('Empty fallback. (string; optional; scalar; default: "")'),
      );
      expect(
        page.contents,
        contains(
          'Upload endpoint. (hosted URL; optional; scalar; schemes: https; '
          'default: [URL])',
        ),
      );
      expect(page.contents, isNot(contains('private-path')));
      expect(
        page.contents,
        contains('Server host. (string; required; scalar)'),
      );
      expect(
        page.contents,
        contains(
          'Server port. (integer; optional; scalar; range: 1..65535; '
          'default: 8080)',
        ),
      );
    });

    test('retains flat input order for scopeless snapshots', () {
      final generated = CommandRegistry.create(
        'rig',
        'Deployment tools.',
        flags: [BooleanFlag('zulu'), BooleanFlag('alpha')],
        options: [StringOption('zed'), StringOption('alpha-option')],
      ).toRecord();
      final record = _copyRegistryRecord(generated, includeInputScopes: false);

      final page = MambaManPageFormatter().format(record).single;

      expect(
        page.contents,
        contains(
          '.B rig\n'
          '.RI [ --zulu ]\n'
          '.RI [ --alpha ]\n'
          '.RI [ --zed " ZED" ]\n'
          '.RI [ --alpha-option " ALPHA-OPTION" ]\n',
        ),
      );
      expect(
        page.contents.indexOf('.B --zulu'),
        lessThan(page.contents.indexOf('.B --alpha')),
      );
      expect(
        page.contents.indexOf('.BI --zed'),
        lessThan(page.contents.indexOf('.BI --alpha-option')),
      );
    });

    test('renders ordinary named inputs in the synopsis', () {
      final registry = CommandRegistry.create(
        'rig',
        'Deployment tools.',
        commands: [_SynopsisCommand()],
      );

      final page = MambaManPageFormatter().format(registry.toRecord()).last;

      expect(
        page.contents,
        contains(
          '.SH SYNOPSIS\n'
          '.B rig synopsis\n'
          '.RI [ --color|--no-color ]\n'
          '.RI [ (--verbosity)+ ]\n'
          '.BI --output " OUTPUT"\n'
          '.RI [ --count " COUNT" ]\n'
          '.RI [ "(--tag (release|preview))+" ]\n'
          '.B "(--include INCLUDE)+"\n'
          '.RB [ -- ]\n'
          '.RI [ ... ]\n',
        ),
      );
      expect(page.contents, isNot(contains('secret')));
      expect(page.contents, isNot(contains('hidden-option')));
    });

    test('renders grouped named inputs in the synopsis', () {
      final registry = CommandRegistry.create(
        'rig',
        'Deployment tools.',
        commands: [_GroupSynopsisCommand()],
      );

      final page = MambaManPageFormatter().format(registry.toRecord()).last;

      expect(
        page.contents,
        contains(
          '.SH SYNOPSIS\n'
          '.B rig group-synopsis\n'
          '.RI [ "--opleft OPLEFT --opright OPRIGHT" ]\n'
          '.B "--rqleft RQLEFT --rqright RQRIGHT"\n'
          '.RI [ "(--any-a ANY-A|--any-b ANY-B){1,2}" ]\n'
          '.B "(--req-a REQ-A|--req-b REQ-B){1,2}"\n'
          '.RI [ "(--one-a ONE-A|--one-b ONE-B)" ]\n'
          '.B "(--exact-a EXACT-A|--exact-b EXACT-B)"\n'
          '.RB [ -- ]\n'
          '.RI [ ... ]\n',
        ),
      );
    });

    test('marks repeatable group members with a one-or-more quantifier', () {
      final registry = CommandRegistry.create(
        'rig',
        'Deployment tools.',
        commands: [_RepeatableGroupSynopsisCommand()],
      );

      final page = MambaManPageFormatter().format(registry.toRecord()).last;

      expect(
        page.contents,
        contains(
          '.B "((--tcp TCP)+|--udp UDP)"\n'
          '.RI [ "((--include INCLUDE)+|(--exclude EXCLUDE)+){1,2}" ]\n',
        ),
      );
    });

    test('renders accessor inputs in the synopsis', () {
      final registry = CommandRegistry.create(
        'rig',
        'Deployment tools.',
        commands: [_AccessorSynopsisCommand()],
      );

      final page = MambaManPageFormatter().format(registry.toRecord()).last;

      expect(
        page.contents,
        contains(
          '.SH SYNOPSIS\n'
          '.B rig accessor-synopsis\n'
          '.BI --server.host " HOST"\n'
          '.RI [ --server.port " PORT" ]\n'
          '.RI [ "--server.mode (release|preview)" ]\n'
          '.RI [ --server.tls.certificate " CERTIFICATE" ]\n'
          '.RB [ -- ]\n'
          '.RI [ ... ]\n',
        ),
      );
      expect(page.contents, isNot(contains('private.token')));
    });

    test('renders positional value contracts in argument entries', () {
      final registry = CommandRegistry.create(
        'rig',
        'Deployment tools.',
        commands: [_ArgumentContractCommand()],
      );

      final page = MambaManPageFormatter().format(registry.toRecord()).last;

      expect(
        page.contents,
        contains('Retry count. (integer; required; scalar; range: 1..4)'),
      );
      expect(
        page.contents,
        contains(
          'Scaling ratio. (decimal; optional; scalar; '
          'range: 0.0..1.0; step: 0.25)',
        ),
      );
      expect(
        page.contents,
        contains(
          'Archive to upload. (file; optional; scalar; suffixes: .tar.gz)',
        ),
      );
      expect(
        page.contents,
        contains(
          'Upload endpoint. (hosted URL; optional; scalar; schemes: https)',
        ),
      );
      expect(
        page.contents,
        contains(
          'Ports to open. (integer; optional; repeated; 0..3 values; unique; '
          'range: 1..65535)',
        ),
      );
    });

    test('renders option relationships in a scoped options subsection', () {
      final registry = CommandRegistry.create(
        'rig',
        'Deployment tools.',
        commands: [_RelationshipCommand()],
      );

      final page = MambaManPageFormatter().format(registry.toRecord()).last;

      expect(
        page.contents,
        contains(
          '.SS Option relationships\n'
          '.TP\n'
          '.B "--user, --password"\n'
          'Login credentials. (required; all members must be supplied together)\n'
          '.TP\n'
          '.B "--json, --yaml"\n'
          'One output format. (optional; select at most one member)\n'
          '.TP\n'
          '.B "--host, --port"\n'
          'At least one endpoint setting. (required; select one or more members)\n'
          '.TP\n'
          '.B "--alpha, --beta"\n'
          'Explicit occurrences cannot be supplied together.\n',
        ),
      );
      expect(page.contents, isNot(contains('--alpha, --secret')));
      expect(page.contents, isNot(contains('--secret')));
    });

    test('renders configured publication metadata in the title heading', () {
      final registry = CommandRegistry.create(
        'rig',
        'Deployment tools.',
        commands: [_DeployCommand()],
      );

      final pages = MambaManPageFormatter(
        date: '2025-01-02',
        source: 'rig 1.4.0',
        manualTitle: 'Rig Manual',
      ).format(registry.toRecord());

      expect(
        pages.first.contents,
        startsWith('.TH RIG 1 "2025-01-02" "rig 1.4.0" "Rig Manual"\n'),
      );
      expect(
        pages.last.contents,
        startsWith('.TH RIG-DEPLOY 1 "2025-01-02" "rig 1.4.0" "Rig Manual"\n'),
      );
    });

    test('escapes roff control text in descriptions', () {
      final registry = CommandRegistry.create(
        'rig',
        'Deployment tools.',
        commands: [_PunctuationCommand()],
      );

      final page = MambaManPageFormatter().format(registry.toRecord()).last;

      expect(page.contents, r'''
.TH RIG-PUNCTUATION 1
.SH NAME
rig-punctuation \- .dotfile behavior uses \e paths.
.SH SYNOPSIS
.B rig punctuation
.RB [ -- ]
.RI [ ... ]
.SH DESCRIPTION
\&.dotfile behavior uses \e paths.
.SH ARGUMENTS
.TP
.BR -- " ..."
Trailing arguments passed after --.
.SH OPTIONS
.SS Global options
.TP
.B "-h, --help"
Show this help message.
.TP
.B "-v, --version"
Show the application version.
.SH EXIT STATUS
.TP
.B 0
Successful completion.
.TP
.B 1
Command-line parsing or validation failed.
''');
    });

    test('generated pages parse as man documents with Pandoc', () {
      final pandoc = _pandocCommand();
      final registry = CommandRegistry.create(
        'rig',
        'Deployment tools.',
        environmentVariables: const [
          DocumentationEnvironmentVariable(
            'RIG_CONFIG',
            'Configuration *file*.',
          ),
        ],
        files: const [
          DocumentationFile('rig.yaml', 'Rig `configuration` file.'),
        ],
        seeAlso: [
          DocumentationReference.manualPage(
            'rig-config',
            ManualSection.fileFormats,
          ),
        ],
        authoredPages: const [
          AuthoredManualPage(
            name: 'rig-config',
            section: ManualSection.fileFormats,
            shortDescription: 'Rig configuration format.',
            additionalSections: [
              DocumentationSection('SCHEMA', 'Use **strict** YAML.'),
            ],
          ),
        ],
        flags: [BooleanFlag('verbose')],
        options: [StringOption('config')],
        commands: [
          _AliasCommand(),
          _DocumentedGroupCommand(),
          _CopyCommand(),
          _PackCommand(),
          _EscapedChoiceCommand(),
          _ContractCommand(),
          _ArgumentContractCommand(),
          _RelationshipCommand(),
          _GroupSynopsisCommand(),
          _AccessorSynopsisCommand(),
          _SynopsisCommand(),
          TestCommand(
            'exampled',
            'Demonstrate examples.',
            examples: const [
              DocumentationExample(
                literal: 'rig exampled --fast',
                description: 'Run the example **quickly**.',
              ),
            ],
            seeAlso: [
              DocumentationReference.manualPage(
                'rig-config',
                ManualSection.fileFormats,
              ),
            ],
            additionalSections: const [
              DocumentationSection(
                'AUTHENTICATION',
                'Use `--token` **carefully**.\n\n'
                    '- Read the guide.\n\n'
                    '```\n'
                    'rig exampled --token secret\n'
                    '```',
              ),
              DocumentationSection.blocks('TYPED SEMANTICS', [
                DocumentationBlock.paragraph([
                  DocumentationInline.text('Use '),
                  DocumentationInline.flag('--token'),
                  DocumentationInline.text(' with '),
                  DocumentationInline.environmentVariable('RIG_TOKEN'),
                  DocumentationInline.text('.'),
                ]),
                DocumentationBlock.bulletList([
                  DocumentationListItem([
                    DocumentationBlock.paragraph([
                      DocumentationInline.text('Prepare the deployment.'),
                    ]),
                    DocumentationBlock.bulletList([
                      DocumentationListItem([
                        DocumentationBlock.paragraph([
                          DocumentationInline.text('Check the token scope.'),
                        ]),
                      ]),
                    ]),
                  ]),
                ]),
              ]),
            ],
          ),
        ],
      );
      final pages = MambaManPageFormatter().format(registry.toRecord());
      final directory = tempDirectory('mamba_manual_pandoc_');

      for (final page in pages) {
        final file = File('${directory.path}/${page.path}')
          ..parent.createSync(recursive: true)
          ..writeAsStringSync(page.contents);
        final result = Process.runSync(pandoc!, [
          '--from=man',
          '--to=plain',
          file.path,
        ]);
        printOnFailure('pandoc stderr:\n${result.stderr}');
        expect(result.exitCode, 0);
        final plain = '${result.stdout}';
        expect(plain, contains('NAME'));
        if (page.path == 'man5/rig-config.5') {
          expect(plain, contains('SCHEMA'));
          expect(plain, contains('strict'));
        }
        if (page.path == 'man1/rig-synopsis.1') {
          expect(plain, contains('--output OUTPUT'));
          expect(plain, contains('[--count COUNT]'));
          expect(plain, isNot(contains('--outputOUTPUT')));
        }
        if (page.path == 'man1/rig-exampled.1') {
          expect(plain, contains('EXAMPLES'));
          expect(plain, contains('rig exampled --fast'));
          expect(plain, contains('ENVIRONMENT'));
          expect(plain, contains('RIG_CONFIG'));
          expect(plain, contains('Configuration file.'));
          expect(plain, contains('quickly'));
          expect(plain, contains('FILES'));
          expect(plain, contains('rig.yaml'));
          expect(plain, contains('SEE ALSO'));
          expect(plain, contains('rig-config(5)'));
          expect(plain, contains('AUTHENTICATION'));
          expect(plain, contains('carefully'));
          expect(plain, contains('TYPED SEMANTICS'));
          expect(plain, contains('RIG_TOKEN'));
          expect(plain, contains('Prepare the deployment.'));
          expect(plain, contains('Check the token scope.'));
          final environmentIndex = plain.indexOf('ENVIRONMENT');
          final filesIndex = plain.indexOf('FILES');
          final examplesIndex = plain.indexOf('EXAMPLES');
          final additionalIndex = plain.indexOf('AUTHENTICATION');
          final seeAlsoIndex = plain.indexOf('SEE ALSO');
          expect(environmentIndex, lessThan(filesIndex));
          expect(filesIndex, lessThan(examplesIndex));
          expect(examplesIndex, lessThan(additionalIndex));
          expect(additionalIndex, lessThan(seeAlsoIndex));
        }
      }
    }, skip: _pandocCommand() == null ? 'Pandoc unavailable' : false);
  });
}
