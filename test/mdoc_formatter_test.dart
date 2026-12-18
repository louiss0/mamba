import 'dart:io';

import 'package:mamba/command.dart';
import 'package:mamba/errors.dart';
import 'package:mamba/src/mdoc_formatter.dart';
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
.Nd Deploy a build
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
          '.Dt RIG-CONFIG 5\n.Os\n.Sh NAME\n.Nm rig-config\n.Nd Rig configuration format',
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

      expect(page.contents, contains('.Nd Deployment tools\n.Sh SYNOPSIS'));
      expect(page.contents, isNot(contains('.Nd Deployment tools.')));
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

      final page = MambaMdocPageFormatter().format(registry.toRecord()).single;

      expect(page.contents, isNot(contains('.Ss Command accessor options')));
      expect(
        '.Ss Global accessor options'.allMatches(page.contents),
        hasLength(1),
      );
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

    test(
      'concatenates adjacent semantic inline roles without spurious spaces',
      () {
        final registry = CommandRegistry.create(
          'rig',
          'Deployment tools.',
          authoredPages: const [
            AuthoredManualPage(
              name: 'rig-format',
              section: ManualSection.miscellaneous,
              shortDescription: 'Rig format notes.',
              additionalSections: [
                DocumentationSection.blocks('DETAILS', [
                  DocumentationBlock.paragraph([
                    DocumentationInline.text('prefix'),
                    DocumentationInline.strong('bold'),
                    DocumentationInline.text('suffix'),
                  ]),
                  DocumentationBlock.paragraph([
                    DocumentationInline.strong('bold'),
                    DocumentationInline.text('suffix'),
                  ]),
                  DocumentationBlock.paragraph([
                    DocumentationInline.text('prefix'),
                    DocumentationInline.strong('bold'),
                  ]),
                  DocumentationBlock.paragraph([
                    DocumentationInline.strong('a'),
                    DocumentationInline.text('mid'),
                    DocumentationInline.strong('b'),
                  ]),
                  DocumentationBlock.paragraph([
                    DocumentationInline.strong('bold'),
                    DocumentationInline.text('Ar'),
                  ]),
                  DocumentationBlock.paragraph([
                    DocumentationInline.strong('failed'),
                    DocumentationInline.text('.x'),
                  ]),
                  DocumentationBlock.paragraph([
                    DocumentationInline.text('the '),
                    DocumentationInline.strong('bold'),
                    DocumentationInline.text(' word'),
                  ]),
                ]),
              ],
            ),
          ],
        );

        final pages = MambaMdocPageFormatter().format(registry.toRecord());
        final topic = pages.firstWhere(
          (page) => page.path == 'man7/rig-format.7',
        );

        expect(topic.contents, contains('.No prefix Ns Sy bold Ns suffix\n'));
        expect(topic.contents, contains('.Sy bold Ns suffix\n'));
        expect(topic.contents, contains('.No prefix Ns Sy bold\n'));
        expect(topic.contents, contains('.Sy a Ns mid Ns Sy b\n'));
        expect(topic.contents, contains(r'.Sy bold Ns \&Ar'));
        expect(topic.contents, contains('.Sy failed . Ns x\n'));
        expect(topic.contents, contains('the\n.Sy bold\nword'));
      },
    );

    test('concatenates adjacent lightweight markup roles without spaces', () {
      final registry = CommandRegistry.create(
        'rig',
        'Deployment tools.',
        longDescription: 'Validate *careful*ly in `mode`d detail.',
      );

      final pages = MambaMdocPageFormatter().format(registry.toRecord());
      final root = pages.firstWhere((page) => page.path == 'man1/rig.1');

      expect(root.contents, contains('.Em careful Ns ly'));
      expect(root.contents, contains('.Li mode Ns d'));
    });

    test('renders nested typed lists without redundant paragraph breaks', () {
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
                      DocumentationListItem([
                        DocumentationBlock.paragraph([
                          DocumentationInline.text('Archive the release.'),
                        ]),
                      ]),
                    ]),
                    DocumentationBlock.paragraph([
                      DocumentationInline.text('Review the deployment.'),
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

      final page = MambaMdocPageFormatter()
          .format(registry.toRecord())
          .firstWhere((page) => page.path == 'man1/rig-deploy.1');

      expect(
        page.contents,
        contains(
          '.Sh OPERATIONS\n'
          '.Bl -bullet\n'
          '.It\n'
          'Prepare the deployment.\n'
          '.Pp\n'
          'Confirm the target.\n'
          '.Bd -literal -offset indent\n'
          'rig deploy production\n'
          '.Ed\n'
          '.Bl -bullet\n'
          '.It\n'
          'Check the token scope.\n'
          '.El\n'
          '.Bl -enum\n'
          '.It\n'
          'Record the release.\n'
          '.It\n'
          'Archive the release.\n'
          '.El\n'
          '.Pp\n'
          'Review the deployment.\n'
          '.It\n'
          'Run the deployment.\n'
          '.El\n'
          '.Bl -enum\n'
          '.It\n'
          'Create the release.\n'
          '.It\n'
          'Publish the release.\n'
          '.El\n',
        ),
      );
    });

    test('separates consecutive examples without redundant breaks', () {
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
                description: 'Deploy production.',
              ),
              DocumentationExample(literal: 'rig deploy staging'),
            ],
          ),
        ],
      );

      final page = MambaMdocPageFormatter()
          .format(registry.toRecord())
          .firstWhere((page) => page.path == 'man1/rig-deploy.1');

      expect(
        page.contents,
        contains(
          '.Sh EXAMPLES\n'
          '.Bd -literal -offset indent\n'
          'rig deploy production\n'
          '.Ed\n'
          '.Pp\n'
          'Deploy production.\n'
          '.Bd -literal -offset indent\n'
          'rig deploy staging\n'
          '.Ed\n',
        ),
      );
    });

    test('documents inherited aliases in outer-to-inner segment order', () {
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
                aliases: const [Alias('a'), Alias('old-add', deprecated: true)],
              ),
            ],
            'Manage remotes.',
            longDescription: 'Remote commands.',
            aliases: const [Alias('r'), Alias('old-remote', deprecated: true)],
          ),
        ],
      );

      final page = MambaMdocPageFormatter()
          .format(registry.toRecord())
          .firstWhere((page) => page.path == 'man1/rig-remote-add.1');

      expect(
        page.contents,
        contains(
          'Aliases: remote may be spelled r, old-remote (deprecated); '
          'add may be spelled a, old-add (deprecated).\n',
        ),
      );
    });

    test(
      'documents alias and default-path explanations before authored prose',
      () {
        final registry = CommandRegistry.create(
          'rig',
          'Deployment tools.',
          longDescription: 'Root *long* description.',
          defaultCommandPath: const ['remote'],
          commands: [
            TestGroupCommand(
              'remote',
              [
                TestCommand(
                  'add',
                  'Add a remote.',
                  longDescription: 'Leaf *long* detail.',
                  aliases: const [Alias('a')],
                ),
              ],
              'Manage remotes.',
              longDescription: 'Group *long* detail.',
              defaultSubCommandPath: const ['add'],
            ),
          ],
        );

        final pages = MambaMdocPageFormatter().format(registry.toRecord());
        final root = pages.firstWhere((page) => page.path == 'man1/rig.1');
        final group = pages.firstWhere(
          (page) => page.path == 'man1/rig-remote.1',
        );
        final leaf = pages.firstWhere(
          (page) => page.path == 'man1/rig-remote-add.1',
        );

        expect(
          root.contents,
          contains(
            'Deployment tools.\n'
            '.Pp\n'
            'Default command path: remote.\n'
            '.Pp\n'
            'Root\n'
            '.Em long\n'
            'description.',
          ),
        );
        expect(root.contents, isNot(contains('Aliases:')));
        expect(
          group.contents,
          contains(
            'Manage remotes.\n'
            '.Pp\n'
            'Default command path: add.\n'
            '.Pp\n'
            'Group\n'
            '.Em long\n'
            'detail.',
          ),
        );
        final leafDescription = leaf.contents.indexOf('Aliases:');
        final leafLong = leaf.contents.indexOf('Leaf\n.Em long');
        expect(leafDescription, isNonNegative);
        expect(leafLong, greaterThan(leafDescription));
      },
    );

    test('renders paired and selected groups as synopsis composites', () {
      final registry = CommandRegistry.create(
        'rig',
        'Deployment tools.',
        commands: [_MdocGroupSynopsisCommand()],
      );

      final page = MambaMdocPageFormatter()
          .format(registry.toRecord())
          .firstWhere((page) => page.path == 'man1/rig-group-synopsis.1');

      expect(
        page.contents,
        contains(
          '.Sh SYNOPSIS\n'
          '.Nm rig Cm group-synopsis\n'
          '.Op Li "--opleft OPLEFT --opright OPRIGHT"\n'
          '.Li "--rqleft RQLEFT --rqright RQRIGHT"\n'
          '.Op Li "(--any-a ANY-A|--any-b ANY-B){1,2}"\n'
          '.Li "(--req-a REQ-A|--req-b REQ-B){1,2}"\n'
          '.Op Li "(--one-a ONE-A|--one-b ONE-B)"\n'
          '.Li "(--exact-a EXACT-A|--exact-b EXACT-B)"\n',
        ),
      );
      final synopsis = page.contents.substring(
        page.contents.indexOf('.Sh SYNOPSIS'),
        page.contents.indexOf('.Sh DESCRIPTION'),
      );
      expect(synopsis, isNot(contains('Fl \\-opleft')));
      expect(synopsis, isNot(contains('Fl \\-any-a')));
      expect(synopsis, isNot(contains('Fl \\-exact-b')));
    });

    test('renders option relationships in a scoped options subsection', () {
      final registry = CommandRegistry.create(
        'rig',
        'Deployment tools.',
        commands: [_MdocRelationshipCommand()],
      );

      final page = MambaMdocPageFormatter()
          .format(registry.toRecord())
          .firstWhere((page) => page.path == 'man1/rig-relationships.1');

      expect(
        page.contents,
        contains(
          '.Ss Option relationships\n'
          '.Bl -tag -width Ds\n'
          '.It Fl \\-user , Fl \\-password\n'
          'Login credentials. (required; all members must be supplied together)\n'
          '.It Fl \\-json , Fl \\-yaml\n'
          'One output\n'
          '.Em format .\n'
          '(optional; select at most one member)\n'
          '.It Fl \\-host , Fl \\-port\n'
          'At least one endpoint setting. (required; select one or more members)\n'
          '.It Fl \\-alpha , Fl \\-beta\n'
          'Explicit occurrences cannot be supplied together.\n'
          '.El\n'
          '.Ss Global options',
        ),
      );
      expect(page.contents, isNot(contains('--alpha, --secret')));
      expect(page.contents, isNot(contains('\\-secret')));
    });

    test('omits the relationship subsection without visible relationships', () {
      final registry = CommandRegistry.create(
        'rig',
        'Deployment tools.',
        commands: [
          TestCommand(
            'plain',
            'Plain command.',
            options: [StringOption('output')],
          ),
        ],
        authoredPages: const [
          AuthoredManualPage(
            name: 'rig-format',
            section: ManualSection.miscellaneous,
            shortDescription: 'Rig format notes.',
          ),
        ],
      );

      final pages = MambaMdocPageFormatter().format(registry.toRecord());

      for (final page in pages) {
        expect(page.contents, isNot(contains('Option relationships')));
      }
    });

    test('suppresses groups and conflicts with hidden members', () {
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
        commands: null,
        variadic: null,
        positionals: null,
        flags: null,
        persistentFlags: null,
        options: [
          _manualOption('user', pairedOptions: const ['password']),
          _manualOption(
            'password',
            hidden: true,
            pairedOptions: const ['user'],
          ),
          _manualOption('alpha'),
          _manualOption('beta'),
          _manualOption('secret', hidden: true),
        ],
        persistentOptions: null,
        optionGroups: const [
          (
            required: false,
            single: false,
            description: null,
            members: ['user', 'password'],
          ),
        ],
        accessors: null,
        inputScopes: null,
        conflicts: const {
          'alpha': ['beta', 'secret'],
        },
        defaultCommandPath: null,
      );

      final page = MambaMdocPageFormatter().format(record).single;

      expect(page.contents, isNot(contains('user USER --password')));
      expect(page.contents, isNot(contains('Fl \\-password')));
      expect(page.contents, isNot(contains('Fl \\-user , Fl \\-password')));
      expect(
        page.contents,
        contains(
          '.It Fl \\-alpha , Fl \\-beta\n'
          'Explicit occurrences cannot be supplied together.',
        ),
      );
      expect(page.contents, isNot(contains('secret')));
    });

    test('renders mirrored conflict declarations once', () {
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
        commands: null,
        variadic: null,
        positionals: null,
        flags: null,
        persistentFlags: null,
        options: [_manualOption('alpha'), _manualOption('beta')],
        persistentOptions: null,
        optionGroups: null,
        accessors: null,
        inputScopes: null,
        conflicts: const {
          'beta': ['alpha'],
          'alpha': ['beta'],
        },
        defaultCommandPath: null,
      );

      final page = MambaMdocPageFormatter().format(record).single;

      expect(
        'Explicit occurrences cannot be supplied together.'
            .allMatches(page.contents)
            .length,
        1,
      );
    });

    test('renders scopeless records with flat relationship behavior', () {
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
        commands: null,
        variadic: null,
        positionals: null,
        flags: null,
        persistentFlags: null,
        options: [
          _manualOption('plain'),
          _manualOption('user', pairedOptions: const ['password']),
          _manualOption('password', pairedOptions: const ['user']),
        ],
        persistentOptions: null,
        optionGroups: const [
          (
            required: true,
            single: false,
            description: null,
            members: ['user', 'password'],
          ),
        ],
        accessors: null,
        inputScopes: null,
        conflicts: const <String, List<String>>{},
        defaultCommandPath: null,
      );

      final page = MambaMdocPageFormatter().format(record).single;
      final synopsis = page.contents.substring(
        page.contents.indexOf('.Sh SYNOPSIS'),
        page.contents.indexOf('.Sh DESCRIPTION'),
      );

      expect(synopsis, contains('.Op Fl \\-plain Ar plain'));
      expect(synopsis, contains('.Li "--user USER --password PASSWORD"'));
      expect(synopsis, isNot(contains('Fl \\-user')));
      expect(
        page.contents,
        contains(
          '.It Fl \\-user , Fl \\-password\n'
          '(required; all members must be supplied together)',
        ),
      );
    });

    test('marks repeatable group members with a one-or-more quantifier', () {
      final registry = CommandRegistry.create(
        'rig',
        'Deployment tools.',
        commands: [_MdocRepeatableGroupCommand()],
      );

      final page = MambaMdocPageFormatter()
          .format(registry.toRecord())
          .firstWhere((page) => page.path == 'man1/rig-repeatable-group.1');
      final synopsis = page.contents.substring(
        page.contents.indexOf('.Sh SYNOPSIS'),
        page.contents.indexOf('.Sh DESCRIPTION'),
      );

      expect(
        synopsis,
        contains('.Li "((--tcp TCP)+|--udp UDP)"'),
        reason:
            'single selection: repeating one member is not selecting several',
      );
      expect(
        synopsis,
        contains('.Op Li "((--include INCLUDE)+|(--exclude EXCLUDE)+){1,2}"'),
        reason: 'multi selection: repeatable member inside finite cardinality',
      );
    });

    test('escapes composite relationship notation as macro arguments', () {
      final registry = CommandRegistry.create(
        'rig',
        'Deployment tools.',
        commands: [_MdocEscapedGroupCommand()],
      );

      final page = MambaMdocPageFormatter()
          .format(registry.toRecord())
          .firstWhere((page) => page.path == 'man1/rig-escaped-group.1');

      expect(
        page.contents,
        contains(r'.Op Li "(--fmt (a\e|b|x y|c\etd|q\(dqz|p\e\eq)|--alt ALT)"'),
      );
    });

    test('re-serializes lightweight markup lists as mdoc lists', () {
      final registry = CommandRegistry.create(
        'rig',
        'Deployment tools.',
        commands: [
          TestCommand(
            'deploy',
            'Deploy a build.',
            longDescription: 'Intro paragraph.\n\n- first bullet\n- second bullet\n\n1. first numbered\n2. second numbered',
          ),
        ],
      );

      final page = MambaMdocPageFormatter().format(registry.toRecord()).last;

      expect(
        page.contents,
        contains(
          'Intro paragraph.\n'
          '.Bl -bullet\n'
          '.It\n'
          'first bullet\n'
          '.It\n'
          'second bullet\n'
          '.El\n'
          '.Bl -enum\n'
          '.It\n'
          'first numbered\n'
          '.It\n'
          'second numbered\n'
          '.El',
        ),
      );
      expect(page.contents, isNot(contains('- first bullet')));
    });

    test('re-serializes lightweight literal blocks as mdoc displays', () {
      final registry = CommandRegistry.create(
        'rig',
        'Deployment tools.',
        commands: [
          TestCommand(
            'deploy',
            'Deploy a build.',
            longDescription: 'Before.\n\n    indented literal\n\n```\nfenced literal\n```\n\nAfter.',
          ),
        ],
      );

      final page = MambaMdocPageFormatter().format(registry.toRecord()).last;

      expect(
        page.contents,
        contains(
          'Before.\n'
          '.Bd -literal -offset indent\n'
          'indented literal\n'
          '.Ed\n'
          '.Bd -literal -offset indent\n'
          'fenced literal\n'
          '.Ed\n'
          '.Pp\n'
          'After.',
        ),
      );
    });

    test('separates adjacent lightweight bullet and numbered lists', () {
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

      final page = MambaMdocPageFormatter().format(registry.toRecord()).last;

      expect(
        page.contents,
        contains(
          '.Bl -bullet\n'
          '.It\n'
          'Read the guide.\n'
          '.El\n'
          '.Bl -enum\n'
          '.It\n'
          'Create the token.\n'
          '.El',
        ),
      );
    });

    test('renders inline typography inside lightweight list items', () {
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
                '- Use *careful* `mode` now.\n- See [guide](https://example.com/guide).',
              ),
            ],
          ),
        ],
      );

      final page = MambaMdocPageFormatter().format(registry.toRecord()).last;

      expect(
        page.contents,
        contains(
          '.Bl -bullet\n'
          '.It\n'
          'Use\n'
          '.Em careful\n'
          '.Li mode\n'
          'now.\n'
          '.It\n'
          'See\n'
          '.Lk https://example.com/guide guide .\n'
          '.El',
        ),
      );
    });

    test('re-serializes lightweight blocks in example descriptions', () {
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
                description: 'Steps:\n\n- Build first.\n- Deploy second.',
              ),
            ],
          ),
        ],
      );

      final page = MambaMdocPageFormatter().format(registry.toRecord()).last;

      expect(
        page.contents,
        contains(
          'Steps:\n'
          '.Bl -bullet\n'
          '.It\n'
          'Build first.\n'
          '.It\n'
          'Deploy second.\n'
          '.El',
        ),
      );
    });

    test('generated pages produce no mandoc lint messages', () async {
      final registry = CommandRegistry.create(
        'rig',
        'Deployment tools.',
        longDescription: 'Validate *careful*ly in `mode`d detail.\n\n- first bullet\n- second bullet\n\n    indented literal\n\nAfter.',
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
              StringOption.required('token', description: 'Access token.'),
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
              DocumentationExample(literal: 'rig deploy staging'),
            ],
            additionalSections: const [
              DocumentationSection.blocks('OPERATIONS', [
                DocumentationBlock.bulletList([
                  DocumentationListItem([
                    DocumentationBlock.paragraph([
                      DocumentationInline.text('Prepare the deployment.'),
                    ]),
                    DocumentationBlock.literal('rig deploy production'),
                    DocumentationBlock.numberedList([
                      DocumentationListItem([
                        DocumentationBlock.paragraph([
                          DocumentationInline.text('Record the release.'),
                        ]),
                      ]),
                    ]),
                  ]),
                ]),
              ]),
            ],
            seeAlso: [
              DocumentationReference.manualPage(
                'rig-config',
                ManualSection.fileFormats,
              ),
              DocumentationReference.uri(
                'https://example.com/rig',
                label: 'Rig documentation',
              ),
            ],
          ),
          _MdocGroupSynopsisCommand(),
          _MdocRelationshipCommand(),
        ],
        authoredPages: const [
          AuthoredManualPage(
            name: 'rig-config',
            section: ManualSection.fileFormats,
            shortDescription: 'Rig configuration format.',
            longDescription: 'The configuration format.',
          ),
        ],
      );

      final pages = MambaMdocPageFormatter().format(registry.toRecord());
      final directory = Directory.systemTemp.createTempSync('mamba_mdoc_lint');
      addTearDown(() => directory.deleteSync(recursive: true));
      final messages = <String>[];
      for (final page in pages) {
        final file = File(
          '${directory.path}${Platform.pathSeparator}${page.path.replaceAll('/', '_')}',
        );
        file.writeAsStringSync(page.contents);
        final result = await Process.run('mandoc', ['-T', 'lint', file.path]);
        final output = '${result.stdout}\n${result.stderr}'
            .split('\n')
            .map((line) => line.trim())
            // Cross-references resolve against the system manual database,
            // which cannot know the pages an application ships until the
            // application is installed.
            .where(
              (line) =>
                  line.isNotEmpty &&
                  !line.contains('referenced manual not found'),
            )
            .join('\n');
        if (output.isNotEmpty) {
          messages.add('${page.path}:\n$output');
        }
      }
      expect(messages, isEmpty, reason: messages.join('\n\n'));
    }, skip: _mandocUnavailable ? 'mandoc is not installed' : false);
  });
}

final bool _mandocUnavailable = () {
  try {
    Process.runSync('mandoc', ['-T', 'lint']);
    return false;
  } on ProcessException {
    return true;
  }
}();

final class _MdocGroupSynopsisCommand extends Command {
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

final class _MdocRelationshipCommand extends Command {
  static final credentials = PairedOptions<String>.required([
    PairStringOption('user'),
    PairStringOption('password'),
  ], description: 'Login credentials.');
  static final format = SelectedOptions<String>(
    [PairStringOption('json'), PairStringOption('yaml')],
    description: 'One output *format*.',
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

final class _MdocRepeatableGroupCommand extends Command {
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
  String get name => 'repeatable-group';
  @override
  String get shortDescription => 'Exercise repeatable group members.';
  @override
  String? run(valueOf, args) => null;
}

enum _MdocEscapedChoice implements MambaEnumValue {
  pipe('a|b'),
  spaced('x y'),
  control('c\td'),
  quote('q"z'),
  backslash(r'p\q');

  const new(this.value);

  @override
  final String value;
}

final class _MdocEscapedGroupCommand extends Command {
  static final modes = SelectedOptions<Object>([
    const PairChoiceOption<_MdocEscapedChoice>(
      'fmt',
      choices: _MdocEscapedChoice.values,
    ),
    PairStringOption('alt'),
  ], single: true);

  new() : super(selectedOptions: [modes]);

  @override
  String get name => 'escaped-group';
  @override
  String get shortDescription => 'Exercise escaped group notation.';
  @override
  String? run(valueOf, args) => null;
}

RegistryOption _manualOption(
  String name, {
  bool hidden = false,
  List<String>? pairedOptions,
}) => (
  name: name,
  short: null,
  required: false,
  hidden: hidden,
  description: null,
  valueType: 'string',
  repeatable: null,
  unique: null,
  choices: null,
  defaultValue: null,
  pattern: null,
  min: null,
  max: null,
  step: null,
  pairedOptions: pairedOptions,
  allowedSchemes: null,
  suffixes: null,
);
