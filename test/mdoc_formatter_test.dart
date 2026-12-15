import 'package:mamba/command.dart';
import 'package:mamba/errors.dart';
import 'package:mamba/mdoc_formatter.dart';
import 'package:mamba/registry.dart';
import 'package:test/test.dart';

import 'fixtures.dart';

enum _ContractTag { release, preview }

void main() {
  group('MambaMdocPageFormatter', () {
    test('renders the initial semantic mdoc subset for a leaf command', () {
      final registry = CommandRegistry.create(
        'rig',
        'Deployment tools.',
        version: '1.2.0',
        commands: [
          TestCommand(
            'deploy',
            'Deploy a build.',
            longDescription: 'Deploy using *careful* validation.',
            mandatoryPositionals: const [
              NormalPositional('target', description: 'Target environment.'),
            ],
            flags: const [
              BooleanFlag(
                'verbose',
                short: 'V',
                description: 'Verbose output.',
              ),
            ],
            options: [
              StringOption('output', short: 'o', description: 'Output file.'),
            ],
            exitStatuses: const [
              DocumentationExitStatus(2, 'The deployment backend *failed*.'),
            ],
            environmentVariables: const [
              DocumentationEnvironmentVariable(
                'RIG_TOKEN',
                'Deployment **token**.',
              ),
            ],
            files: const [
              DocumentationFile('rig.yaml', 'Rig `configuration`.'),
            ],
            examples: const [
              DocumentationExample(
                literal: 'rig deploy production',
                description: 'Deploy production.',
              ),
            ],
            seeAlso: [
              DocumentationReference.manualPage(
                'rig-config',
                ManualSection.fileFormats,
              ),
            ],
          ),
        ],
      );

      final page = MambaMdocPageFormatter()
          .format(registry.toRecord())
          .firstWhere((page) => page.path == 'man1/rig-deploy.1');

      expect(page.contents, r'''
.Dd $Mdocdate$
.Dt RIG-DEPLOY 1
.Os rig 1.2.0
.Sh NAME
.Nm rig-deploy
.Nd Deploy a build.
.Sh SYNOPSIS
.Nm rig Cm deploy
.Op Fl \-verbose
.Op Fl \-output Ar output
.Op Fl \-help
.Op Fl \-version
.Ar target
.Op Cm --
.Op Ar args ...
.Sh DESCRIPTION
Deploy a build.
.Pp
Deploy using
.Em careful
validation.
.Sh ARGUMENTS
.Bl -tag -width Ds
.It Ar target
Target environment. (string; required; scalar)
.It Cm -- Ar args ...
Trailing arguments passed after --.
.El
.Sh OPTIONS
.Ss Command options
.Bl -tag -width Ds
.It Fl V , Fl \-verbose
Verbose output. (boolean; optional; scalar; default: false)
.It Fl o , Fl \-output Ar output
Output file. (string; optional; scalar)
.El
.Ss Global options
.Bl -tag -width Ds
.It Fl h , Fl \-help
Show this help message.
.It Fl v , Fl \-version
Show the application version.
.El
.Sh EXIT STATUS
.Bl -tag -width Ds
.It Li 0
Successful completion.
.It Li 1
Command-line parsing or validation failed.
.It Li 2
The deployment backend
.Em failed .
.El
.Sh ENVIRONMENT
.Bl -tag -width Ds
.It Ev RIG_TOKEN
Deployment
.Sy token .
.El
.Sh FILES
.Bl -tag -width Ds
.It Pa rig.yaml
Rig
.Li configuration .
.El
.Sh EXAMPLES
.Bd -literal -offset indent
rig deploy production
.Ed
.Pp
Deploy production.
.Sh SEE ALSO
.Xr rig-config 5
''');
    });

    test('renders authored topic pages in their declared section', () {
      final registry = CommandRegistry.create(
        'rig',
        'Deployment tools.',
        authoredPages: const [
          AuthoredManualPage(
            name: 'rig-config',
            section: ManualSection.fileFormats,
            shortDescription: 'Rig configuration format.',
            seeAlso: [
              DocumentationReference.uri(
                'https://example.com/rig',
                label: 'Rig documentation',
              ),
              DocumentationReference.uri('https://example.com/specification'),
            ],
          ),
        ],
      );

      final page = MambaMdocPageFormatter()
          .format(registry.toRecord())
          .firstWhere((page) => page.path == 'man5/rig-config.5');

      expect(
        page.contents,
        contains(
          '.Dt RIG-CONFIG 5\n.Os\n.Sh NAME\n.Nm rig-config\n.Nd Rig configuration format.',
        ),
      );
      expect(
        page.contents,
        contains(
          '.Sh SEE ALSO\n.Lk https://example.com/rig "Rig documentation"\n.Pp\n.Lk https://example.com/specification\n',
        ),
      );
      expect(page.contents, isNot(contains('.Sh SYNOPSIS')));
      expect(page.contents, isNot(contains('.Sh ARGUMENTS')));
      expect(page.contents, isNot(contains('.Sh OPTIONS')));
    });

    test(
      'renders useful groups, inherited documentation, and typed sections',
      () {
        final registry = CommandRegistry.create(
          'rig',
          'Deployment tools.',
          environmentVariables: const [
            DocumentationEnvironmentVariable('RIG_HOME', 'Rig home directory.'),
          ],
          files: const [DocumentationFile('rig.yaml', 'Rig configuration.')],
          commands: [
            TestGroupCommand(
              'remote',
              [
                TestCommand(
                  'add',
                  'Add a remote.',
                  aliases: const [
                    Alias('create'),
                    Alias('plus', deprecated: true),
                  ],
                ),
              ],
              'Manage remotes.',
              longDescription: 'Remote commands.',
            ),
          ],
          authoredPages: const [
            AuthoredManualPage(
              name: 'rig-format',
              section: ManualSection.miscellaneous,
              shortDescription: 'Rig format notes.',
              additionalSections: [
                DocumentationSection.blocks('DETAILS', [
                  DocumentationBlock.paragraph([
                    DocumentationInline.text('Use '),
                    DocumentationInline.command('rig'),
                    DocumentationInline.text(' with '),
                    DocumentationInline.flag('--token'),
                    DocumentationInline.text(', '),
                    DocumentationInline.argument('target'),
                    DocumentationInline.text(', '),
                    DocumentationInline.path('rig.yaml'),
                    DocumentationInline.text(', '),
                    DocumentationInline.environmentVariable('RIG_TOKEN'),
                    DocumentationInline.text(', '),
                    DocumentationInline.literal('literal'),
                    DocumentationInline.text(', '),
                    DocumentationInline.emphasis('emphasis'),
                    DocumentationInline.text(', '),
                    DocumentationInline.strong('strong'),
                    DocumentationInline.text(', '),
                    DocumentationInline.hyperlink(
                      'guide',
                      'https://example.com/guide',
                    ),
                    DocumentationInline.text(', '),
                    DocumentationInline.manualPage(
                      'rig-config',
                      ManualSection.fileFormats,
                    ),
                    DocumentationInline.text('.'),
                  ]),
                  DocumentationBlock.literal('literal block'),
                  DocumentationBlock.bulletList([
                    DocumentationListItem([
                      DocumentationBlock.paragraph([
                        DocumentationInline.text('bullet'),
                      ]),
                    ]),
                  ]),
                  DocumentationBlock.numberedList([
                    DocumentationListItem([
                      DocumentationBlock.paragraph([
                        DocumentationInline.text('numbered'),
                      ]),
                    ]),
                  ]),
                ]),
              ],
            ),
          ],
        );

        final pages = MambaMdocPageFormatter().format(registry.toRecord());
        final group = pages.firstWhere(
          (page) => page.path == 'man1/rig-remote.1',
        );
        final leaf = pages.firstWhere(
          (page) => page.path == 'man1/rig-remote-add.1',
        );
        final topic = pages.firstWhere(
          (page) => page.path == 'man7/rig-format.7',
        );

        expect(
          group.contents,
          contains(
            '.Nm rig Cm remote\n.Op Fl \\-help\n.Op Fl \\-version\n.Op Ar command\n.Op Ar args ...',
          ),
        );
        expect(group.contents, contains('.Sh COMMANDS\n.Bl -tag -width Ds'));
        expect(
          group.contents,
          contains(
            '.It Cm add\nAdd a remote. Aliases: create, plus (deprecated).',
          ),
        );
        expect(group.contents, isNot(contains('.Sh ARGUMENTS')));
        expect(leaf.contents, contains('.It Ev RIG_HOME'));
        expect(leaf.contents, contains('.It Pa rig.yaml'));
        expect(
          topic.contents,
          contains('.Bd -literal -offset indent\nliteral block\n.Ed'),
        );
        expect(topic.contents, contains('.Bl -bullet'));
        expect(topic.contents, contains('.Bl -enum'));
        expect(topic.contents, contains('.Xr rig-config 5'));
        expect(topic.contents, contains('.Lk https://example.com/guide guide'));
      },
    );

    test('uses only the first short-description line in NAME', () {
      final registry = CommandRegistry.create(
        'rig',
        'Deployment tools.\nAdditional root prose.',
      );

      final page = MambaMdocPageFormatter().format(registry.toRecord()).single;

      expect(page.contents, contains('.Nd Deployment tools.\n'));
      expect(
        page.contents,
        isNot(contains('.Nd Deployment tools.\nAdditional root prose.')),
      );
    });

    test('renders supplied publication metadata', () {
      final registry = CommandRegistry.create('rig', 'Deployment tools.');

      final page = MambaMdocPageFormatter(
        date: '2026-01-02',
        source: 'rig custom',
      ).format(registry.toRecord()).single;

      expect(
        page.contents,
        startsWith('.Dd 2026-01-02\n.Dt RIG 1\n.Os rig custom\n'),
      );
    });

    test('rejects multiline publication metadata', () {
      final registry = CommandRegistry.create('rig', 'Deployment tools.');

      expect(
        () =>
            MambaMdocPageFormatter(date: '2026-01-01\nbad')
                .format(registry.toRecord()),
        throwsArgumentError,
      );
      expect(
        () =>
            MambaMdocPageFormatter(source: 'rig\n1.0.0')
                .format(registry.toRecord()),
        throwsArgumentError,
      );
    });

    test('rejects duplicate generated page paths', () {
      final registry = CommandRegistry.create(
        'rig',
        'Deployment tools.',
        authoredPages: const [
          AuthoredManualPage(
            name: 'rig',
            section: ManualSection.userCommands,
            shortDescription: 'Duplicate root page.',
          ),
        ],
      );

      expect(
        () => MambaMdocPageFormatter().format(registry.toRecord()),
        throwsA(isA<MambaRegistryError>()),
      );
    });

    test(
      'escapes roff input and quotes whitespace-containing macro arguments',
      () {
        final registry = CommandRegistry.create(
          'rig',
          'Deployment tools.',
          commands: [
            TestCommand(
              'deploy',
              'Deploy a build.',
              longDescription: '.ded \\macros "must" remain text.',
              files: const [
                DocumentationFile('my config.yaml', 'Configuration file.'),
              ],
              additionalSections: const [
                DocumentationSection('DEEP NOTES', 'Notes.'),
              ],
            ),
          ],
        );

        final page = MambaMdocPageFormatter().format(registry.toRecord()).last;

        expect(
          page.contents,
          contains(r'\&.ded \emacros \(dqmust\(dq remain text.'),
        );
        expect(page.contents, contains('.It Pa "my config.yaml"'));
        expect(page.contents, contains('.Sh "DEEP NOTES"'));
      },
    );

    test('renders optional positionals and accessor leaves', () {
      final registry = CommandRegistry.create(
        'rig',
        'Deployment tools.',
        commands: [
          TestCommand(
            'inspect',
            'Inspect a target.',
            discretionaryPositionals: [
              NormalPositional.optional('target'),
              RepeatedStringPositional.optional('inputs', max: 2),
            ],
            options: [StringOption.required('config')],
            accessors: [
              AccessorListOption('server', [
                AccessorStringOption.required(
                  'host',
                  description: 'Server host.',
                ),
              ]),
            ],
          ),
          TestGroupCommand(
            'documented',
            [TestCommand('child', 'Child command.')],
            'Documented group.',
            additionalSections: const [
              DocumentationSection('NOTES', 'Group notes.'),
            ],
          ),
        ],
      );

      final pages = MambaMdocPageFormatter().format(registry.toRecord());
      final leaf = pages.firstWhere(
        (page) => page.path == 'man1/rig-inspect.1',
      );

      expect(leaf.contents, contains('.Op Ar target'));
      expect(
        leaf.contents,
        contains('(string; optional; repeated; 0..2 values)'),
      );
      expect(leaf.contents, contains('\n.Fl \\-config Ar config\n'));
      expect(leaf.contents, contains('\n.Fl \\-server.host Ar host\n'));
      expect(leaf.contents, contains('.It Fl \\-server.host Ar host'));
      expect(pages.any((page) => page.path == 'man1/rig-documented.1'), isTrue);
    });

    test('suppresses hidden inputs', () {
      final registry = CommandRegistry.create(
        'rig',
        'Deployment tools.',
        commands: [
          TestCommand(
            'deploy',
            'Deploy a build.',
            flags: const [BooleanFlag('secret', hidden: true)],
            options: [StringOption('hidden-option', hidden: true)],
            accessors: [
              AccessorListOption('secret-server', [
                AccessorStringOption('host'),
              ], hidden: true),
            ],
          ),
        ],
      );

      final page = MambaMdocPageFormatter().format(registry.toRecord()).last;

      expect(page.contents, isNot(contains('secret')));
      expect(page.contents, isNot(contains('hidden-option')));
      expect(page.contents, contains('.It Fl h , Fl \\-help'));
    });

    test('renders input contract details as plain text', () {
      final registry = CommandRegistry.create(
        'rig',
        'Deployment tools.',
        commands: [
          TestCommand(
            'deploy',
            'Deploy a build.',
            options: [
              IntOption.withDefault(
                'count',
                defaultValue: 2,
                range: (min: 1, max: 4),
              ),
              DoubleOption('ratio', range: (min: 0.0, max: 1.0), step: 0.25),
              RepeatableChoiceOption('tag', _ContractTag.values, unique: true),
              RepeatableFilePathOption('archive', suffixes: const ['.tar.gz']),
              UrlOption.withDefault(
                'endpoint',
                allowedSchemes: const ['https'],
                defaultValue: UrlValue.parse('https://example.com/private'),
              ),
            ],
          ),
        ],
      );

      final page = MambaMdocPageFormatter().format(registry.toRecord()).last;

      expect(page.contents, contains('range: 1..4'));
      expect(page.contents, contains('step: 0.25'));
      expect(page.contents, contains('unique'));
      expect(page.contents, contains('choices: release, preview'));
      expect(page.contents, contains('suffixes: .tar.gz'));
      expect(page.contents, contains('schemes: https'));
      expect(page.contents, contains('default: 2'));
      expect(page.contents, contains('default: [URL]'));
    });

    test('renders scoped input provenance in OPTIONS subsections', () {
      final registry = CommandRegistry.create(
        'rig',
        'Deployment tools.',
        flags: [BooleanFlag('verbose', description: 'Verbose output.')],
        options: [StringOption('config', description: 'Configuration file.')],
        accessors: [
          AccessorListOption('server', [
            AccessorStringOption('host', description: 'Server host.'),
          ]),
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
                ],
                options: [
                  StringOption('format', description: 'Output format.'),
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

      final page = MambaMdocPageFormatter().format(registry.toRecord()).last;

      expect(page.contents, contains('.Sh OPTIONS\n.Ss Command options\n'));
      expect(page.contents, contains('.It Fl f , Fl \\-force'));
      expect(
        page.contents,
        contains('.Ss Inherited from rig group\n.Bl -tag -width Ds'),
      );
      expect(page.contents, contains('.It Fl \\-shared'));
      expect(page.contents, contains('.Ss Command accessor options\n'));
      expect(page.contents, contains('.It Fl \\-endpoint.url Ar url'));
      expect(page.contents, contains('.Ss Global accessor options\n'));
      expect(page.contents, contains('.It Fl \\-server.host Ar host'));
      expect(page.contents, contains('.Ss Global options\n'));
      expect(page.contents, contains('.It Fl h , Fl \\-help'));
      expect(page.contents, contains('.It Fl v , Fl \\-version'));
    });

    test('renders records without input scopes as command options', () {
      final RegistryRecord record = (
        name: 'rig',
        version: null,
        description: 'Deployment tools.',
        shortDescription: 'Deployment tools.',
        longDescription: null,
        exitStatuses: null,
        examples: null,
        environmentVariables: null,
        files: null,
        seeAlso: null,
        additionalSections: null,
        authoredPages: null,
        commands: [
          RegistryCommand(
            name: 'run',
            description: 'Run deployments.',
            shortDescription: 'Run deployments.',
            flags: [
              (
                name: 'force',
                short: null,
                defaultValue: false,
                negatable: null,
                hidden: false,
                description: 'Force deployment.',
              ),
            ],
            isGroup: false,
          ),
        ],
        variadic: null,
        positionals: null,
        flags: null,
        persistentFlags: null,
        options: null,
        persistentOptions: null,
        optionGroups: null,
        accessors: null,
        inputScopes: null,
        conflicts: const <String, List<String>>{},
        defaultCommandPath: null,
      );

      final leaf = MambaMdocPageFormatter()
          .format(record)
          .firstWhere((page) => page.path == 'man1/rig-run.1');

      expect(leaf.contents, contains('.Ss Command options\n'));
      expect(leaf.contents, contains('.It Fl \\-force'));
    });

    test('renders lightweight and typed inline typography semantically', () {
      final registry = CommandRegistry.create(
        'rig',
        'Deployment tools.',
        longDescription: 'Use *careful* `mode` everywhere.',
        commands: [
          TestCommand(
            'deploy',
            'Deploy a build.',
            options: [
              StringOption(
                'output',
                description: 'Write with *care* using `mode`; see [guide](https://example.com/guide).',
              ),
            ],
          ),
        ],
        authoredPages: const [
          AuthoredManualPage(
            name: 'rig-format',
            section: ManualSection.miscellaneous,
            shortDescription: 'Rig format notes.',
            additionalSections: [
              DocumentationSection.blocks('DETAILS', [
                DocumentationBlock.paragraph([
                  DocumentationInline.text('Use '),
                  DocumentationInline.command('rig'),
                  DocumentationInline.text(' with '),
                  DocumentationInline.flag('--token'),
                  DocumentationInline.text(' or '),
                  DocumentationInline.flag('-q'),
                  DocumentationInline.text(', '),
                  DocumentationInline.argument('target'),
                  DocumentationInline.text(' and '),
                  DocumentationInline.argument('Ar'),
                  DocumentationInline.text(', '),
                  DocumentationInline.path('rig.yaml'),
                  DocumentationInline.text(', '),
                  DocumentationInline.path('.'),
                  DocumentationInline.text(', '),
                  DocumentationInline.environmentVariable('RIG_TOKEN'),
                  DocumentationInline.text(', '),
                  DocumentationInline.literal('literal'),
                  DocumentationInline.text(', '),
                  DocumentationInline.emphasis('emphasis'),
                  DocumentationInline.text(', '),
                  DocumentationInline.strong('strong'),
                  DocumentationInline.text(', '),
                  DocumentationInline.hyperlink(
                    'guide',
                    'https://example.com/guide',
                  ),
                  DocumentationInline.text(', '),
                  DocumentationInline.manualPage(
                    'rig-config',
                    ManualSection.fileFormats,
                  ),
                  DocumentationInline.text('.'),
                ]),
              ]),
            ],
          ),
        ],
      );

      final pages = MambaMdocPageFormatter().format(registry.toRecord());
      final root = pages.firstWhere((page) => page.path == 'man1/rig.1');
      final leaf = pages.firstWhere((page) => page.path == 'man1/rig-deploy.1');
      final topic = pages.firstWhere(
        (page) => page.path == 'man7/rig-format.7',
      );

      expect(root.contents, contains('.Em careful'));
      expect(root.contents, contains('.Li mode'));
      expect(leaf.contents, contains('.Em care'));
      expect(leaf.contents, contains('.Li mode'));
      expect(leaf.contents, contains('.Lk https://example.com/guide guide'));
      expect(topic.contents, contains('.Cm rig'));
      expect(topic.contents, contains('.Fl \\-token'));
      expect(topic.contents, contains('.Fl q'));
      expect(topic.contents, contains('.Ar target'));
      expect(topic.contents, contains(r'.Ar \&Ar'));
      expect(topic.contents, contains('.Pa rig.yaml'));
      expect(topic.contents, contains(r'.Pa \&.'));
      expect(topic.contents, contains('.Ev RIG_TOKEN'));
      expect(topic.contents, contains('.Li literal'));
      expect(topic.contents, contains('.Em emphasis'));
      expect(topic.contents, contains('.Sy strong'));
      expect(topic.contents, contains('.Lk https://example.com/guide guide'));
      expect(topic.contents, contains('.Xr rig-config 5'));
    });
  });
}
