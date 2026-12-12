import 'dart:io';

import 'package:mamba/command.dart';
import 'package:mamba/manual_formatter.dart';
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
  multiline('one\ntwo');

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

void main() {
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
.BR -- ...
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
.BR -- ...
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

    test('uses precise descriptions instead of legacy combined text', () {
      final generated = CommandRegistry.create(
        'rig',
        'Deployment tools.',
        longDescription: 'Long detail.',
      ).toRecord();
      final record = (
        name: generated.name,
        version: generated.version,
        description: 'Legacy combined text.',
        shortDescription: generated.shortDescription,
        longDescription: generated.longDescription,
        commands: generated.commands,
        variadic: generated.variadic,
        positionals: generated.positionals,
        flags: generated.flags,
        persistentFlags: generated.persistentFlags,
        options: generated.options,
        persistentOptions: generated.persistentOptions,
        optionGroups: generated.optionGroups,
        accessors: generated.accessors,
        inputScopes: generated.inputScopes,
        conflicts: generated.conflicts,
        defaultCommandPath: generated.defaultCommandPath,
      );

      final page = MambaManPageFormatter().format(record).single;

      expect(page.contents, contains('Deployment tools.\n.PP\nLong detail.'));
      expect(page.contents, isNot(contains('Legacy combined text.')));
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
.BR -- ...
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
Source path.
.TP
.RB [ TARGET ]
Target path.
.TP
.BR -- ...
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
Deployment target.
.TP
.BR -- ...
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
Optional labels.
.TP
.BR -- ...
Forwarded arguments.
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
Archive format.
.TP
.BR -- (tar|zip)
Trailing format override.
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

    test('escapes exact choice spellings in synopsis macro arguments', () {
      final registry = CommandRegistry.create(
        'rig',
        'Deployment tools.',
        commands: [_EscapedChoiceCommand()],
      );

      final page = MambaManPageFormatter().format(registry.toRecord()).last;

      expect(page.contents, contains(r'.I "(a\e|b|two words|one\entwo)"'));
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
.RB [ -- ]
.RI [ ... ]
.SH DESCRIPTION
Run deployments.
.SH ARGUMENTS
.TP
.BR -- ...
Trailing arguments passed after --.
.SH OPTIONS
.SS Command options
.TP
.B "-f, --force"
Force deployment.
.TP
.BI --format FORMAT
Output format.
.SS Inherited from rig group
.TP
.B --shared
Share group state.
.TP
.BI --profile PROFILE
Deployment profile.
.SS Command accessor options
.TP
.BI --endpoint.url URL
Endpoint URL.
.SS Global accessor options
.TP
.BI --server.host HOST
Server host.
.SS Global options
.TP
.B --verbose
Verbose output.
.TP
.BI --config CONFIG
Configuration file.
.TP
.B "-h, --help"
Show this help message.
.TP
.B "-v, --version"
Show the application version.
''');
      expect(page.contents, isNot(contains('secret-')));
      expect(page.contents, isNot(contains('vault')));
      expect(page.contents, isNot(contains('Hidden accessor.')));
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
.BR -- ...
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

    test('generated pages parse as man documents with Pandoc', () {
      final pandoc = _pandocCommand();
      final registry = CommandRegistry.create(
        'rig',
        'Deployment tools.',
        flags: [BooleanFlag('verbose')],
        options: [StringOption('config')],
        accessors: [
          AccessorListOption('server', [AccessorStringOption('host')]),
        ],
        commands: [
          _DeployCommand(),
          _CopyCommand(),
          _PackCommand(),
          _EscapedChoiceCommand(),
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
        expect('${result.stdout}', contains('NAME'));
      }
    }, skip: _pandocCommand() == null ? 'Pandoc unavailable' : false);
  });
}
