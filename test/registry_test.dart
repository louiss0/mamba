import 'package:mamba/prepared_flags.dart';
import 'package:mamba/command.dart';
import 'package:mamba/errors.dart';
import 'package:mamba/help_formatter.dart';
import 'package:mamba/parser.dart';
import 'package:mamba/registry.dart';
import 'package:test/test.dart';

import 'fixtures.dart';

String stripAnsi(String value) =>
    value.replaceAll(RegExp(r'\x1B\[[0-9;]*m'), '');

enum DeploymentFormat { yaml, json }

enum const WireFormat(@override final String value) implements MambaEnumValue {
  jsonLines('json-lines'),
  empty(''),
  spaced('two words'),
  dash('--help'),
  duplicate('json-lines'),
}

/// Expected metadata for a flag exported by a registry.
typedef FlagExpectation = (
  String name, {
  String? short,
  bool? defaultValue,
  bool? negatable,
  bool? hidden,
  String? description,
});

/// Expected metadata for an option exported by a registry.
typedef OptionExpectation = (
  String name, {
  String? short,
  bool? required,
  bool? hidden,
  String? description,
  bool? repeatable,
  List<String>? choices,
  String? choiceDefault,
});

/// Expected metadata for a positional exported by a registry.
typedef PositionalExpectation = (
  String name, {
  bool? required,
  String? description,
});

/// Expected metadata for an accessor and its nested options.
final class AccessorExpectation {
  const new(this.name, {this.description, this.options, this.hidden = false});

  final String name;
  final String? description;
  final List<AccessorExpectation>? options;
  final bool hidden;
}

/// Expected metadata for a command and its nested registry categories.
final class CommandExpectation {
  const new(
    this.name,
    this.description, {
    this.flags,
    this.options,
    this.positionals,
    this.accessors,
    this.commands,
  });

  final String name;
  final String description;
  final List<FlagExpectation>? flags;
  final List<OptionExpectation>? options;
  final List<PositionalExpectation>? positionals;
  final List<AccessorExpectation>? accessors;
  final List<CommandExpectation>? commands;
}

/// Matches exported fields directly, without serializing the record.
Matcher matchRegistry(
  String name,
  String description, {
  List<Alias>? aliases,
  List<FlagExpectation>? flags,
  List<OptionExpectation>? options,
  List<PositionalExpectation>? positionals,
  List<AccessorExpectation>? accessors,
  List<CommandExpectation>? commands,
}) {
  List<Matcher> matchFlags(List<FlagExpectation>? flags) => [
    for (final expected in flags ?? const <FlagExpectation>[])
      isA<RegistryFlag>()
          .having((flag) => flag.name, 'name', expected.$1)
          .having((flag) => flag.short, 'short', expected.short)
          .having((flag) => flag.defaultValue, 'default', expected.defaultValue)
          .having((flag) => flag.negatable, 'negatable', expected.negatable)
          .having((flag) => flag.hidden, 'hidden', expected.hidden)
          .having(
            (flag) => flag.description,
            'description',
            expected.description,
          ),
  ];

  Matcher? matchOptions(List<OptionExpectation>? options) => options == null
      ? null
      : unorderedEquals(
          options.map(
            (expected) => isA<RegistryOption>()
                .having((option) => option.name, 'name', expected.$1)
                .having((option) => option.short, 'short', expected.short)
                .having(
                  (option) => option.required,
                  'required',
                  expected.required,
                )
                .having((option) => option.hidden, 'hidden', expected.hidden)
                .having(
                  (option) => option.description,
                  'description',
                  expected.description,
                )
                .having(
                  (option) => option.repeatable,
                  'repeatable',
                  expected.repeatable,
                )
                .having((option) => option.choices, 'choices', expected.choices)
                .having(
                  (option) => option.defaultValue,
                  'default',
                  expected.choiceDefault,
                ),
          ),
        );

  List<Matcher>? matchPositionals(List<PositionalExpectation>? positionals) =>
      positionals
          ?.map(
            (expected) => isA<RegistryPositional>()
                .having((positional) => positional.name, 'name', expected.$1)
                .having(
                  (positional) => positional.required,
                  'required',
                  expected.required,
                )
                .having(
                  (positional) => positional.description,
                  'description',
                  expected.description,
                ),
          )
          .toList();

  Matcher matchAccessor(AccessorExpectation expected) => isA<RegistryAccessor>()
      .having((accessor) => accessor.name, 'name', expected.name)
      .having(
        (accessor) => accessor.description,
        'description',
        expected.description,
      )
      .having(
        (accessor) => accessor.kind,
        'kind',
        expected.options == null ? 'value' : 'group',
      )
      .having(
        (accessor) => accessor.hidden,
        'hidden',
        expected.options == null ? null : expected.hidden,
      )
      .having(
        (accessor) => accessor.options,
        'options',
        expected.options?.map(matchAccessor).toList(),
      );

  Matcher matchCommand(CommandExpectation expected) => isA<RegistryCommand>()
      .having((command) => command.name, 'name', expected.name)
      .having(
        (command) => command.description,
        'description',
        expected.description,
      )
      .having(
        (command) => command.flags,
        'flags',
        unorderedEquals(matchFlags(expected.flags)),
      )
      .having(
        (command) => command.options,
        'options',
        matchOptions(expected.options),
      )
      .having(
        (command) => command.positionals,
        'positionals',
        expected.positionals == null
            ? isEmpty
            : matchPositionals(expected.positionals),
      )
      .having(
        (command) => command.accessors,
        'accessors',
        expected.accessors?.map(matchAccessor).toList(),
      )
      .having(
        (command) => command.commands,
        'commands',
        expected.commands?.map(matchCommand).toList(),
      );

  return isA<RegistryRecord>()
      .having((registry) => registry.name, 'name', name)
      .having((registry) => registry.description, 'description', description)
      .having(
        (registry) => registry.flags,
        'flags',
        unorderedEquals(matchFlags(flags)),
      )
      .having((registry) => registry.options, 'options', matchOptions(options))
      .having(
        (registry) => registry.positionals,
        'positionals',
        matchPositionals(positionals),
      )
      .having(
        (registry) => registry.accessors,
        'accessors',
        accessors?.map(matchAccessor).toList(),
      )
      .having(
        (registry) => registry.commands,
        'commands',
        commands?.map(matchCommand).toList(),
      );
}

void main() {
  group('authored manual page declaration validity', () {
    test('rejects invalid names and empty descriptions', () {
      for (final page in [
        const AuthoredManualPage(
          name: 'bad/name',
          section: ManualSection.fileFormats,
          shortDescription: 'Configuration.',
        ),
        const AuthoredManualPage(
          name: 'rig-config',
          section: ManualSection.fileFormats,
          shortDescription: ' ',
        ),
        const AuthoredManualPage(
          name: 'rig-config',
          section: ManualSection.fileFormats,
          shortDescription: 'Configuration.',
          longDescription: ' ',
        ),
      ]) {
        expect(
          () => CommandRegistry.create(
            'rig',
            'Deployment tools.',
            authoredPages: [page],
          ),
          throwsA(isA<MambaRegistryError>()),
        );
      }
    });

    test('allows one page name in different manual sections only', () {
      AuthoredManualPage page(ManualSection section) => AuthoredManualPage(
        name: 'rig-config',
        section: section,
        shortDescription: 'Configuration.',
      );

      expect(
        () => CommandRegistry.create(
          'rig',
          'Deployment tools.',
          authoredPages: [
            page(ManualSection.fileFormats),
            page(ManualSection.miscellaneous),
          ],
        ),
        returnsNormally,
      );
      expect(
        () => CommandRegistry.create(
          'rig',
          'Deployment tools.',
          authoredPages: [
            page(ManualSection.fileFormats),
            page(ManualSection.fileFormats),
          ],
        ),
        throwsA(isA<MambaRegistryError>()),
      );
    });

    test('validates nested documentation metadata as page metadata', () {
      expect(
        () => CommandRegistry.create(
          'rig',
          'Deployment tools.',
          authoredPages: const [
            AuthoredManualPage(
              name: 'rig-config',
              section: ManualSection.fileFormats,
              shortDescription: 'Configuration.',
              additionalSections: [
                DocumentationSection('OPTIONS', 'Reserved generated heading.'),
              ],
            ),
          ],
        ),
        throwsA(
          isA<MambaRegistryError>().having(
            (error) => error.message,
            'message',
            contains('duplicates a generated manual section'),
          ),
        ),
      );
    });

    test('snapshots authored manual pages at the application root', () {
      const page = AuthoredManualPage(
        name: 'rig-config',
        section: ManualSection.fileFormats,
        shortDescription: 'Configuration.',
      );

      final record = CommandRegistry.create(
        'rig',
        'Deployment tools.',
        authoredPages: const [page],
      ).toRecord();

      expect(record.authoredPages, hasLength(1));
      expect(identical(record.authoredPages!.single, page), isTrue);
      expect(() => record.authoredPages!.add(page), throwsUnsupportedError);
    });
  });

  test('accessor groups expose no numeric bounds or step', () {
    final record = CommandRegistry.create(
      'probe',
      'Probe.',
      accessors: [
        AccessorListOption('settings', [AccessorIntOption('port')]),
      ],
    ).toRecord();

    final group = record.accessors!.single;
    expect(group.min, isNull);
    expect(group.max, isNull);
    expect(group.step, isNull);
  });

  group('description metadata', () {
    test('snapshots short and long descriptions separately', () {
      final record = CommandRegistry.create(
        'tool',
        'Tool summary.',
        longDescription: 'Detailed tool behavior.',
        commands: [
          TestCommand(
            'run',
            'Run summary.',
            longDescription: 'Detailed run behavior.',
          ),
        ],
      ).toRecord();

      expect(record.shortDescription, 'Tool summary.');
      expect(record.longDescription, 'Detailed tool behavior.');
      expect(record.description, 'Tool summary.\n\nDetailed tool behavior.');
      final command = record.commands!.single;
      expect(command.shortDescription, 'Run summary.');
      expect(command.longDescription, 'Detailed run behavior.');
      expect(command.description, 'Run summary.\n\nDetailed run behavior.');
    });
  });

  group('exit-status documentation metadata', () {
    test('rejects statuses outside the portable process-status range', () {
      for (final status in [-1, 256]) {
        expect(
          () => CommandRegistry.create(
            'tool',
            'Tool command.',
            commands: [
              TestCommand(
                'run',
                'Run command.',
                exitStatuses: [DocumentationExitStatus(status, 'Meaning.')],
              ),
            ],
          ),
          throwsA(isA<MambaRegistryError>()),
        );
      }
    });

    test('rejects empty exit-status descriptions', () {
      for (final description in ['', '   ']) {
        expect(
          () => CommandRegistry.create(
            'tool',
            'Tool command.',
            commands: [
              TestCommand(
                'run',
                'Run command.',
                exitStatuses: [DocumentationExitStatus(2, description)],
              ),
            ],
          ),
          throwsA(isA<MambaRegistryError>()),
        );
      }
    });

    test('rejects duplicate exit statuses within one command', () {
      expect(
        () => CommandRegistry.create(
          'tool',
          'Tool command.',
          commands: [
            TestCommand(
              'run',
              'Run command.',
              exitStatuses: const [
                DocumentationExitStatus(2, 'First meaning.'),
                DocumentationExitStatus(2, 'Second meaning.'),
              ],
            ),
          ],
        ),
        throwsA(isA<MambaRegistryError>()),
      );
    });

    test('snapshots authored exit statuses without propagation', () {
      final record = CommandRegistry.create(
        'tool',
        'Tool command.',
        commands: [
          TestGroupCommand(
            'group',
            [TestCommand('run', 'Run command.')],
            'Group command.',
            exitStatuses: const [DocumentationExitStatus(3, 'Group failure.')],
          ),
        ],
      ).toRecord();

      final group = record.commands!.single;
      final run = group.commands!.single;
      expect(group.exitStatuses!.single.status, 3);
      expect(group.exitStatuses!.single.description, 'Group failure.');
      expect(run.exitStatuses, isNull);
    });
  });

  group('example documentation metadata', () {
    test('rejects empty example literals', () {
      for (final literal in ['', '   ', ' \n ']) {
        expect(
          () => CommandRegistry.create(
            'tool',
            'Tool command.',
            commands: [
              TestCommand(
                'run',
                'Run command.',
                examples: [DocumentationExample(literal: literal)],
              ),
            ],
          ),
          throwsA(isA<MambaRegistryError>()),
        );
      }
    });

    test('rejects empty example descriptions when supplied', () {
      for (final description in ['', '   ']) {
        expect(
          () => CommandRegistry.create(
            'tool',
            'Tool command.',
            commands: [
              TestCommand(
                'run',
                'Run command.',
                examples: [
                  DocumentationExample(
                    literal: 'tool run',
                    description: description,
                  ),
                ],
              ),
            ],
          ),
          throwsA(isA<MambaRegistryError>()),
        );
      }
    });

    test('rejects duplicate example literals at one command scope', () {
      expect(
        () => CommandRegistry.create(
          'tool',
          'Tool command.',
          commands: [
            TestCommand(
              'run',
              'Run command.',
              examples: [
                DocumentationExample(literal: 'tool run'),
                DocumentationExample(
                  literal: 'tool run',
                  description: 'Run with defaults.',
                ),
              ],
            ),
          ],
        ),
        throwsA(isA<MambaRegistryError>()),
      );
    });

    test('snapshots authored examples without propagation', () {
      final record = CommandRegistry.create(
        'tool',
        'Tool command.',
        examples: const [
          DocumentationExample(
            literal: 'tool --help',
            description: 'Show application help.',
          ),
        ],
        commands: [
          TestGroupCommand(
            'group',
            [
              TestCommand(
                'run',
                'Run command.',
                examples: const [
                  DocumentationExample(literal: 'tool group run --fast'),
                ],
              ),
            ],
            'Group command.',
            examples: const [DocumentationExample(literal: 'tool group run')],
          ),
        ],
      ).toRecord();

      final group = record.commands!.single;
      final run = group.commands!.single;
      expect(record.examples!.single.literal, 'tool --help');
      expect(record.examples!.single.description, 'Show application help.');
      expect(group.examples!.single.literal, 'tool group run');
      expect(run.examples!.single.literal, 'tool group run --fast');
      expect(run.examples, hasLength(1));
    });
  });

  group('environment documentation metadata', () {
    test(
      'rejects environment variable names that are not portable shell names',
      () {
        for (final name in [
          '',
          '   ',
          '1TOKEN',
          'RIG-TOKEN',
          'RIG TOKEN',
          'RIG.TOKEN',
        ]) {
          expect(
            () => CommandRegistry.create(
              'tool',
              'Tool command.',
              commands: [
                TestCommand(
                  'run',
                  'Run command.',
                  environmentVariables: [
                    DocumentationEnvironmentVariable(name, 'Deployment token.'),
                  ],
                ),
              ],
            ),
            throwsA(isA<MambaRegistryError>()),
            reason: name,
          );
        }
      },
    );

    test('accepts portable shell environment variable names', () {
      for (final name in ['RIG_TOKEN', '_TOKEN', 'lowercase', 'A1']) {
        expect(
          () => CommandRegistry.create(
            'tool',
            'Tool command.',
            environmentVariables: [
              DocumentationEnvironmentVariable(name, 'Meaning.'),
            ],
          ),
          returnsNormally,
          reason: name,
        );
      }
    });

    test('rejects empty environment variable descriptions', () {
      for (final description in ['', '   ']) {
        expect(
          () => CommandRegistry.create(
            'tool',
            'Tool command.',
            commands: [
              TestCommand(
                'run',
                'Run command.',
                environmentVariables: [
                  DocumentationEnvironmentVariable('RIG_TOKEN', description),
                ],
              ),
            ],
          ),
          throwsA(isA<MambaRegistryError>()),
        );
      }
    });

    test(
      'rejects duplicate environment variables within one command scope',
      () {
        expect(
          () => CommandRegistry.create(
            'tool',
            'Tool command.',
            commands: [
              TestCommand(
                'run',
                'Run command.',
                environmentVariables: const [
                  DocumentationEnvironmentVariable(
                    'RIG_TOKEN',
                    'First meaning.',
                  ),
                  DocumentationEnvironmentVariable(
                    'RIG_TOKEN',
                    'Second meaning.',
                  ),
                ],
              ),
            ],
          ),
          throwsA(isA<MambaRegistryError>()),
        );
      },
    );

    test('rejects redeclaring an inherited environment variable', () {
      expect(
        () => CommandRegistry.create(
          'tool',
          'Tool command.',
          environmentVariables: const [
            DocumentationEnvironmentVariable('RIG_TOKEN', 'Root token.'),
          ],
          commands: [
            TestGroupCommand('remote', [
              TestCommand(
                'add',
                'Add a remote.',
                environmentVariables: const [
                  DocumentationEnvironmentVariable('RIG_TOKEN', 'Child token.'),
                ],
              ),
            ], 'Manage remotes.'),
          ],
        ),
        throwsA(isA<MambaRegistryError>()),
      );
    });

    test('rejects redeclaring a group environment variable in a child', () {
      expect(
        () => CommandRegistry.create(
          'tool',
          'Tool command.',
          commands: [
            TestGroupCommand(
              'remote',
              [
                TestCommand(
                  'add',
                  'Add a remote.',
                  environmentVariables: const [
                    DocumentationEnvironmentVariable(
                      'RIG_TOKEN',
                      'Child token.',
                    ),
                  ],
                ),
              ],
              'Manage remotes.',
              environmentVariables: const [
                DocumentationEnvironmentVariable('RIG_TOKEN', 'Group token.'),
              ],
            ),
          ],
        ),
        throwsA(isA<MambaRegistryError>()),
      );
    });

    test('allows the same environment variable in sibling scopes', () {
      final registry = CommandRegistry.create(
        'tool',
        'Tool command.',
        commands: [
          TestCommand(
            'first',
            'First command.',
            environmentVariables: const [
              DocumentationEnvironmentVariable('RIG_TOKEN', 'First token.'),
            ],
          ),
          TestCommand(
            'second',
            'Second command.',
            environmentVariables: const [
              DocumentationEnvironmentVariable('RIG_TOKEN', 'Second token.'),
            ],
          ),
        ],
      );

      expect(registry.commandRegistries, hasLength(2));
    });

    test('snapshots environment variables as scope-local metadata', () {
      final record = CommandRegistry.create(
        'tool',
        'Tool command.',
        environmentVariables: const [
          DocumentationEnvironmentVariable('RIG_ROOT', 'Root variable.'),
        ],
        commands: [
          TestGroupCommand(
            'remote',
            [
              TestCommand(
                'add',
                'Add a remote.',
                environmentVariables: const [
                  DocumentationEnvironmentVariable(
                    'RIG_LEAF',
                    'Leaf variable.',
                  ),
                ],
              ),
            ],
            'Manage remotes.',
            environmentVariables: const [
              DocumentationEnvironmentVariable('RIG_GROUP', 'Group variable.'),
            ],
          ),
        ],
      ).toRecord();

      final group = record.commands!.single;
      final leaf = group.commands!.single;
      expect(record.environmentVariables!.single.name, 'RIG_ROOT');
      expect(group.environmentVariables!.single.name, 'RIG_GROUP');
      expect(leaf.environmentVariables!.single.name, 'RIG_LEAF');
      expect(leaf.environmentVariables, hasLength(1));
    });
  });

  group('file documentation metadata', () {
    test('rejects empty or multiline documented file paths', () {
      for (final path in ['', '   ', 'a\nb', 'a\rb']) {
        expect(
          () => CommandRegistry.create(
            'tool',
            'Tool command.',
            commands: [
              TestCommand(
                'run',
                'Run command.',
                files: [DocumentationFile(path, 'Configuration file.')],
              ),
            ],
          ),
          throwsA(isA<MambaRegistryError>()),
          reason: path,
        );
      }
    });

    test('rejects empty documented file descriptions', () {
      for (final description in ['', '   ']) {
        expect(
          () => CommandRegistry.create(
            'tool',
            'Tool command.',
            commands: [
              TestCommand(
                'run',
                'Run command.',
                files: [DocumentationFile('config.yaml', description)],
              ),
            ],
          ),
          throwsA(isA<MambaRegistryError>()),
          reason: description,
        );
      }
    });

    test('rejects duplicate file paths within one command scope', () {
      expect(
        () => CommandRegistry.create(
          'tool',
          'Tool command.',
          commands: [
            TestCommand(
              'run',
              'Run command.',
              files: const [
                DocumentationFile('config.yaml', 'User configuration.'),
                DocumentationFile('config.yaml', 'Duplicate configuration.'),
              ],
            ),
          ],
        ),
        throwsA(isA<MambaRegistryError>()),
      );
    });

    test('rejects descendant redeclaration of inherited file paths', () {
      for (final inheritedAtRoot in [true, false]) {
        expect(
          () => CommandRegistry.create(
            'tool',
            'Tool command.',
            files: inheritedAtRoot
                ? const [
                    DocumentationFile(
                      'config.yaml',
                      'User configuration file.',
                    ),
                  ]
                : null,
            commands: [
              TestGroupCommand(
                'admin',
                [
                  TestCommand(
                    'reset',
                    'Reset command.',
                    files: const [
                      DocumentationFile(
                        'config.yaml',
                        'Conflicting configuration file.',
                      ),
                    ],
                  ),
                ],
                'Admin commands.',
                files: inheritedAtRoot
                    ? null
                    : const [
                        DocumentationFile(
                          'config.yaml',
                          'Admin configuration file.',
                        ),
                      ],
              ),
            ],
          ),
          throwsA(isA<MambaRegistryError>()),
          reason: 'inheritedAtRoot: $inheritedAtRoot',
        );
      }
    });
    test('snapshots scope-local file documentation without propagation', () {
      final record = CommandRegistry.create(
        'tool',
        'Tool command.',
        files: const [
          DocumentationFile('root.yaml', 'Root configuration file.'),
        ],
        commands: [
          TestGroupCommand(
            'remote',
            [
              TestCommand(
                'add',
                'Add command.',
                files: const [
                  DocumentationFile('leaf.yaml', 'Leaf configuration file.'),
                ],
              ),
            ],
            'Manage remotes.',
            files: const [
              DocumentationFile('group.yaml', 'Group configuration file.'),
            ],
          ),
        ],
      ).toRecord();

      final group = record.commands!.single;
      final leaf = group.commands!.single;
      expect(record.files!.single.path, 'root.yaml');
      expect(group.files!.single.path, 'group.yaml');
      expect(leaf.files!.single.path, 'leaf.yaml');
      expect(leaf.files, hasLength(1));
    });
  });

  group('reference documentation metadata', () {
    test('rejects non-portable manual page reference names', () {
      for (final name in [
        '',
        '   ',
        'has space',
        'has/slash',
        r'has\slash',
        '.hidden',
      ]) {
        expect(
          () => CommandRegistry.create(
            'tool',
            'Tool command.',
            commands: [
              TestCommand(
                'run',
                'Run command.',
                seeAlso: [
                  DocumentationReference.manualPage(
                    name,
                    ManualSection.userCommands,
                  ),
                ],
              ),
            ],
          ),
          throwsA(isA<MambaRegistryError>()),
          reason: name,
        );
      }
    });

    test('rejects relative or whitespace-containing URI references', () {
      for (final uri in [
        '',
        '   ',
        'relative/path',
        '//example.com/path',
        'https://exa mple.com/path',
      ]) {
        expect(
          () => CommandRegistry.create(
            'tool',
            'Tool command.',
            commands: [
              TestCommand(
                'run',
                'Run command.',
                seeAlso: [DocumentationReference.uri(uri)],
              ),
            ],
          ),
          throwsA(isA<MambaRegistryError>()),
          reason: uri,
        );
      }
    });

    test('rejects empty or multiline URI reference labels', () {
      for (final label in ['', '   ', 'one\ntwo']) {
        expect(
          () => CommandRegistry.create(
            'tool',
            'Tool command.',
            commands: [
              TestCommand(
                'run',
                'Run command.',
                seeAlso: [
                  DocumentationReference.uri(
                    'https://example.com/docs',
                    label: label,
                  ),
                ],
              ),
            ],
          ),
          throwsA(isA<MambaRegistryError>()),
          reason: label,
        );
      }
    });

    test('rejects duplicate references within one command scope', () {
      for (final references in [
        [
          DocumentationReference.manualPage(
            'rig-config',
            ManualSection.fileFormats,
          ),
          DocumentationReference.manualPage(
            'rig-config',
            ManualSection.fileFormats,
          ),
        ],
        [
          DocumentationReference.uri('https://example.com/docs'),
          DocumentationReference.uri(
            'https://example.com/docs',
            label: 'Documentation',
          ),
        ],
      ]) {
        expect(
          () => CommandRegistry.create(
            'tool',
            'Tool command.',
            commands: [TestCommand('run', 'Run command.', seeAlso: references)],
          ),
          throwsA(isA<MambaRegistryError>()),
        );
      }
    });

    test('snapshots scope-local references without propagation', () {
      final record = CommandRegistry.create(
        'tool',
        'Tool command.',
        seeAlso: [
          DocumentationReference.manualPage(
            'tool-config',
            ManualSection.fileFormats,
          ),
        ],
        commands: [
          TestCommand(
            'run',
            'Run command.',
            seeAlso: [
              DocumentationReference.uri(
                'https://example.com/run',
                label: 'Run guide',
              ),
            ],
          ),
        ],
      ).toRecord();

      expect(record.seeAlso, hasLength(1));
      expect(record.commands!.single.seeAlso, hasLength(1));
    });
  });

  group('additional section documentation metadata', () {
    test('rejects empty or multiline section titles', () {
      for (final title in ['', '   ', 'one\ntwo', 'one\rtwo']) {
        expect(
          () => CommandRegistry.create(
            'tool',
            'Tool command.',
            additionalSections: [DocumentationSection(title, 'Body text.')],
          ),
          throwsA(isA<MambaRegistryError>()),
          reason: title,
        );
      }
    });

    test('rejects empty section bodies', () {
      for (final body in ['', '   ', '\n']) {
        expect(
          () => CommandRegistry.create(
            'tool',
            'Tool command.',
            additionalSections: [DocumentationSection('NOTES', body)],
          ),
          throwsA(isA<MambaRegistryError>()),
          reason: body,
        );
      }
    });

    test(
      'rejects additional section titles duplicating generated headings',
      () {
        for (final title in [
          'NAME',
          'SYNOPSIS',
          'DESCRIPTION',
          'COMMANDS',
          'ARGUMENTS',
          'OPTIONS',
          'EXIT STATUS',
          'ENVIRONMENT',
          'FILES',
          'EXAMPLES',
          'SEE ALSO',
          'options',
          ' OPTIONS',
          'options ',
        ]) {
          expect(
            () => CommandRegistry.create(
              'tool',
              'Tool command.',
              additionalSections: [DocumentationSection(title, 'Body text.')],
            ),
            throwsA(isA<MambaRegistryError>()),
            reason: title,
          );
        }
      },
    );

    test('rejects control line whitespace in additional section titles', () {
      for (final control in [11, 12, 0x85, 0x2028, 0x2029]) {
        final title = 'one${String.fromCharCode(control)}two';
        expect(
          () => CommandRegistry.create(
            'tool',
            'Tool command.',
            additionalSections: [DocumentationSection(title, 'Body text.')],
          ),
          throwsA(isA<MambaRegistryError>()),
          reason: 'U+${control.toRadixString(16)}',
        );
      }
    });

    test('rejects duplicate section titles within one command scope', () {
      expect(
        () => CommandRegistry.create(
          'tool',
          'Tool command.',
          commands: [
            TestCommand(
              'run',
              'Run command.',
              additionalSections: const [
                DocumentationSection('NOTES', 'First note.'),
                DocumentationSection('NOTES', 'Second note.'),
              ],
            ),
          ],
        ),
        throwsA(isA<MambaRegistryError>()),
      );
    });

    test('rejects invalid typed documentation content', () {
      final invalidSections = <DocumentationSection>[
        const DocumentationSection.blocks('NOTES', []),
        const DocumentationSection.blocks('NOTES', [
          DocumentationBlock.paragraph([]),
        ]),
        const DocumentationSection.blocks('NOTES', [
          DocumentationBlock.paragraph([DocumentationInline.text(' ')]),
        ]),
        const DocumentationSection.blocks('NOTES', [
          DocumentationBlock.paragraph([
            DocumentationInline.command('one\ntwo'),
          ]),
        ]),
        const DocumentationSection.blocks('NOTES', [
          DocumentationBlock.paragraph([
            DocumentationInline.environmentVariable('1BAD'),
          ]),
        ]),
        const DocumentationSection.blocks('NOTES', [
          DocumentationBlock.paragraph([
            DocumentationInline.manualPage(
              'bad/name',
              ManualSection.userCommands,
            ),
          ]),
        ]),
        const DocumentationSection.blocks('NOTES', [
          DocumentationBlock.paragraph([
            DocumentationInline.hyperlink('Guide', 'not absolute'),
          ]),
        ]),
        const DocumentationSection.blocks('NOTES', [
          DocumentationBlock.literal(' '),
        ]),
        const DocumentationSection.blocks('NOTES', [
          DocumentationBlock.bulletList([]),
        ]),
        const DocumentationSection.blocks('NOTES', [
          DocumentationBlock.numberedList([]),
        ]),
        const DocumentationSection.blocks('NOTES', [
          DocumentationBlock.bulletList([DocumentationListItem([])]),
        ]),
        const DocumentationSection.blocks('NOTES', [
          DocumentationBlock.numberedList([
            DocumentationListItem([
              DocumentationBlock.bulletList([
                DocumentationListItem([DocumentationBlock.literal(' ')]),
              ]),
            ]),
          ]),
        ]),
      ];

      for (final section in invalidSections) {
        expect(
          () => CommandRegistry.create(
            'tool',
            'Tool command.',
            additionalSections: [section],
          ),
          throwsA(isA<MambaRegistryError>()),
          reason: section.title,
        );
      }
    });

    test('rejects cyclic typed documentation blocks', () {
      final itemBlocks = <DocumentationBlock>[];
      final cyclic = DocumentationBlock.bulletList([
        DocumentationListItem(itemBlocks),
      ]);
      itemBlocks.add(cyclic);

      expect(
        () => CommandRegistry.create(
          'tool',
          'Tool command.',
          additionalSections: [
            DocumentationSection.blocks('NOTES', [cyclic]),
          ],
        ),
        throwsA(isA<MambaRegistryError>()),
      );
    });

    test('snapshots typed documentation blocks and inline roles', () {
      const section = DocumentationSection.blocks('AUTHENTICATION', [
        DocumentationBlock.paragraph([
          DocumentationInline.text('Use '),
          DocumentationInline.emphasis('careful '),
          DocumentationInline.strong('--token'),
          DocumentationInline.literal('secret'),
          DocumentationInline.hyperlink('Guide', 'https://example.com/guide'),
          DocumentationInline.manualPage(
            'rig-config',
            ManualSection.fileFormats,
          ),
          DocumentationInline.command('rig deploy'),
          DocumentationInline.flag('--token'),
          DocumentationInline.argument('TARGET'),
          DocumentationInline.path('rig.yaml'),
          DocumentationInline.environmentVariable('RIG_TOKEN'),
        ]),
        DocumentationBlock.literal('rig deploy --token secret'),
        DocumentationBlock.bulletList([
          DocumentationListItem([
            DocumentationBlock.paragraph([DocumentationInline.text('Prepare')]),
            DocumentationBlock.numberedList([
              DocumentationListItem([
                DocumentationBlock.paragraph([
                  DocumentationInline.text('Nested step'),
                ]),
              ]),
            ]),
          ]),
        ]),
      ]);

      final record = CommandRegistry.create(
        'tool',
        'Tool command.',
        additionalSections: const [section],
      ).toRecord();

      expect(identical(record.additionalSections!.single, section), isTrue);
    });

    test(
      'snapshots scope-local sections in authored order without propagation',
      () {
        final record = CommandRegistry.create(
          'tool',
          'Tool command.',
          additionalSections: const [
            DocumentationSection('ROOT NOTES', 'Root note.'),
          ],
          commands: [
            TestCommand(
              'run',
              'Run command.',
              additionalSections: const [
                DocumentationSection('AUTHENTICATION', 'Authentication note.'),
                DocumentationSection('BUGS', 'Bug note.'),
              ],
            ),
          ],
        ).toRecord();

        expect(record.additionalSections, hasLength(1));
        expect(
          record.commands!.single.additionalSections!.map(
            (section) => section.title,
          ),
          ['AUTHENTICATION', 'BUGS'],
        );
      },
    );
  });

  group('version metadata', () {
    test('snapshots a semantic application version', () {
      final record = CommandRegistry.create(
        'tool',
        'Tool.',
        version: '1.2.3-beta.1+build.4',
      ).toRecord();

      expect(record.version, '1.2.3-beta.1+build.4');
    });

    test('rejects versions that are not semantic versions', () {
      for (final version in ['1.2', '01.0.0', '1.0.0-alpha..beta']) {
        expect(
          () => CommandRegistry.create('tool', 'Tool.', version: version),
          throwsA(isA<MambaRegistryError>()),
        );
      }
    });
  });

  group('input provenance metadata', () {
    test('scopes global, inherited, and command inputs by declaring path', () {
      final record = CommandRegistry.create(
        'tool',
        'Tool.',
        flags: [BooleanFlag('verbose')],
        options: [StringOption('config')],
        accessors: [
          AccessorListOption('server', [AccessorStringOption('host')]),
        ],
        commands: [
          TestGroupCommand(
            'group',
            [
              TestCommand(
                'run',
                'Run.',
                flags: [BooleanFlag('force')],
                options: [StringOption('format')],
              ),
            ],
            'Group.',
            flags: [BooleanFlag('group-local')],
            propagatedFlags: [BooleanFlag('shared')],
            propagatedOptions: [StringOption('profile')],
          ),
        ],
      ).toRecord();
      final run = record.commands!.single.commands!.single;

      expect(run.inputScopes!.map((scope) => scope.path), [
        <String>[],
        ['group'],
        ['group', 'run'],
      ]);
      final root = run.inputScopes![0];
      final group = run.inputScopes![1];
      final local = run.inputScopes![2];
      expect(root.name, 'tool');
      expect(root.flags!.map((input) => input.name), ['verbose']);
      expect(root.options!.map((input) => input.name), ['config']);
      expect(root.accessors!.single.name, 'server');
      expect(group.flags!.map((input) => input.name), ['shared']);
      expect(group.options!.map((input) => input.name), ['profile']);
      expect(
        group.flags!.map((input) => input.name),
        isNot(contains('group-local')),
      );
      expect(local.flags!.map((input) => input.name), ['force']);
      expect(local.options!.map((input) => input.name), ['format']);
    });

    test('keeps compatible overrides in their declaring input scope', () {
      final record = CommandRegistry.create(
        'tool',
        'Tool.',
        flags: [BooleanFlag('color', description: 'Global color behavior.')],
        commands: [
          TestCommand(
            'run',
            'Run.',
            flags: [BooleanFlag('color', description: 'Run-specific color.')],
          ),
        ],
      ).toRecord();
      final run = record.commands!.single;

      final root = run.inputScopes!.singleWhere((scope) => scope.path.isEmpty);
      expect(root.flags!.single.description, 'Run-specific color.');
      expect(
        run.inputScopes!.where((scope) => scope.path.join(' ') == 'run'),
        isEmpty,
      );
    });
  });

  group('numeric positional registration', () {
    test('invalid numeric defaults, bounds, steps, and capacities fail', () {
      final invalidPositionals = <DiscretionaryPositional<Object?>>[
        IntPositional.withDefault(
          'n',
          defaultValue: 3,
          range: (min: 0, max: 2),
        ),
        DoublePositional.withDefault('n', defaultValue: double.nan),
        DoublePositional.withDefault('n', defaultValue: double.infinity),
        DoublePositional.withDefault(
          'n',
          defaultValue: 0.25,
          range: (min: 0, max: 1),
          step: 0.5,
        ),
        DoublePositional.optional('n', range: (min: 2, max: 1)),
        DoublePositional.optional('n', range: (min: 0, max: double.infinity)),
        DoublePositional.optional('n', step: 0.5),
        DoublePositional.optional('n', range: (min: 0, max: 1), step: 0),
        DoublePositional.optional(
          'n',
          range: (min: 0, max: 1),
          step: double.nan,
        ),
        RepeatedIntPositional.optional('n', max: 0),
        RepeatedDoublePositional.optional('n', max: -1),
        RepeatedIntPositional.withDefault('n', max: 1, defaultValue: [1, 2]),
        RepeatedIntPositional.withDefault(
          'n',
          max: 2,
          unique: true,
          defaultValue: [1, 1],
        ),
        RepeatedDoublePositional.withDefault(
          'n',
          max: 2,
          unique: true,
          defaultValue: [1, 1],
        ),
        RepeatedDoublePositional.withDefault(
          'n',
          max: 2,
          defaultValue: [double.infinity],
        ),
        RepeatedDoublePositional.withDefault(
          'n',
          max: 2,
          defaultValue: [1.5],
          range: (min: 0, max: 1),
        ),
        RepeatedDoublePositional.withDefault(
          'n',
          max: 2,
          defaultValue: [0.25],
          range: (min: 0, max: 1),
          step: 0.5,
        ),
      ];

      for (final positional in invalidPositionals) {
        expect(
          () => CommandRegistry.create(
            'tool',
            'Tool.',
            discretionaryPositionals: [positional],
          ),
          throwsA(isA<MambaRegistryError>()),
          reason: '${positional.runtimeType}',
        );
      }
    });

    test(
      'paired and selected digit aliases conflict with numeric positionals',
      () {
        for (final selected in [false, true]) {
          expect(
            () => CommandRegistry.create(
              'tool',
              'Tool.',
              discretionaryPositionals: [
                RepeatedDoublePositional.optional('ratios', max: 2),
              ],
              pairedOptions: selected
                  ? null
                  : [
                      PairedOptions<int>([
                        const PairIntOption('one', short: '1'),
                        const PairIntOption('two'),
                      ]),
                    ],
              selectedOptions: selected
                  ? [
                      SelectedOptions<int>([
                        const PairIntOption('one', short: '1'),
                        const PairIntOption('two'),
                      ]),
                    ]
                  : null,
            ),
            throwsA(isA<MambaRegistryError>()),
          );
        }
      },
    );

    test(
      'snapshots keep numeric bounds and steps separate from token maxima',
      () {
        final positional = RepeatedDoublePositional.withDefault(
          'ratios',
          max: 3,
          range: (min: -1, max: 1),
          step: 0.5,
          unique: true,
          defaultValue: [-0.5, 0.5],
        );
        final record = CommandRegistry.create(
          'tool',
          'Tool.',
          commands: [
            TestCommand(
              'read',
              'Read.',
              discretionaryPositionals: [positional],
            ),
          ],
        ).toRecord().commands!.single.positionals!.single;
        expect(record.valueType, 'double');
        expect(record.range, (min: -1.0, max: 1.0));
        expect(record.step, 0.5);
        expect(record.max, 3);
        expect(record.required, false);
        expect(record.repeatable, true);
        expect(record.unique, true);
        expect(record.defaultValue, '-0.5,0.5');
      },
    );

    test(
      'digit aliases conflict only in applicable numeric positional scopes',
      () {
        for (final input in <InputDefinition>[
          const BooleanFlag('digit', short: '1'),
          const IntOption('digit', short: '1'),
        ]) {
          expect(
            () => CommandRegistry.create(
              'tool',
              'Tool.',
              flags: input is Flag ? [input] : null,
              options: input is Option ? [input] : null,
              mandatoryPositionals: [const IntPositional('count')],
            ),
            throwsA(isA<MambaRegistryError>()),
          );
        }
        expect(
          () => CommandRegistry.create(
            'tool',
            'Tool.',
            commands: [
              TestGroupCommand(
                'group',
                [
                  TestCommand(
                    'run',
                    'Run.',
                    mandatoryPositionals: [const DoublePositional('ratio')],
                  ),
                ],
                'Group.',
                propagatedFlags: [const BooleanFlag('digit', short: '2')],
              ),
            ],
          ),
          throwsA(isA<MambaRegistryError>()),
        );
        expect(
          () => CommandRegistry.create(
            'tool',
            'Tool.',
            commands: [
              TestGroupCommand(
                'group',
                [
                  TestCommand(
                    'run',
                    'Run.',
                    flags: [const BooleanFlag('letter', short: 'x')],
                    mandatoryPositionals: [const DoublePositional('ratio')],
                  ),
                ],
                'Group.',
                flags: [const BooleanFlag('digit', short: '2')],
              ),
              TestCommand(
                'other',
                'Other.',
                flags: [const BooleanFlag('digit', short: '3')],
              ),
            ],
          ),
          returnsNormally,
        );
      },
    );
  });

  group('command resolution metadata', () {
    test('snapshots selected token paths and resolution collections', () {
      final registry = CommandRegistry.create(
        'tool',
        'Tool.',
        commands: [
          TestCommand(
            'run',
            'Run.',
            aliases: const [Alias('old', deprecated: true)],
          ),
        ],
      );
      const alias = Alias('old', deprecated: true);
      final path = ['tool', 'run'];
      final token = SelectedCommandToken(0, 'old', path, alias: alias);
      final tokens = [token];
      final indices = {0};
      final relative = ['run'];
      final resolution = CommandResolution(
        registry: registry.descendant(['run']),
        path: relative,
        tokenIndices: indices,
        selectedTokens: tokens,
      );
      path.clear();
      tokens.clear();
      indices.clear();
      relative.clear();
      expect(resolution.path, ['run']);
      expect(resolution.tokenIndices, {0});
      expect(resolution.selectedTokens.single.commandPath, ['tool', 'run']);
      expect(resolution.selectedTokens.single.alias, same(alias));
      expect(() => resolution.path.clear(), throwsUnsupportedError);
      expect(() => resolution.tokenIndices.clear(), throwsUnsupportedError);
      expect(() => resolution.selectedTokens.clear(), throwsUnsupportedError);
      expect(() => token.commandPath.clear(), throwsUnsupportedError);
    });
  });
  group('shared short-alias classification', () {
    test('rejects collisions across flags, options, and paired members', () {
      for (final (flagShort, optionShort, pairShort) in [
        ('x', 'x', 'p'),
        ('x', 'o', 'x'),
        ('f', 'x', 'x'),
      ]) {
        expect(
          () => CommandRegistry.create(
            'tool',
            'Tool.',
            flags: [BooleanFlag('force', short: flagShort)],
            options: [StringOption('output', short: optionShort)],
            pairedOptions: [
              PairedOptions<String>([
                PairStringOption('host', short: pairShort),
                PairStringOption('user', short: 'u'),
              ]),
            ],
          ),
          throwsA(isA<MambaRegistryError>()),
          reason: '$flagShort/$optionShort/$pairShort',
        );
      }
    });
  });
  group('negatable flag declarations', () {
    test(
      'literal negative names and unavailable parent locals remain legal',
      () {
        final literal = BooleanFlag('no-cache');
        final registry = CommandRegistry.create(
          'tool',
          'Tool.',
          commands: [
            TestGroupCommand(
              'group',
              [
                TestCommand('run', 'Run.', flags: [literal]),
              ],
              'Group.',
              flags: [BooleanFlag('cache')],
            ),
          ],
        );
        expect(
          registry
              .commandRegistries
              .single
              .commandRegistries
              .single
              .applicableFlags,
          [literal],
        );
        expect(
          () => CommandRegistry.create(
            'tool',
            'Tool.',
            flags: [literal],
            conflicts: {
              'no-cache': ['quiet'],
            },
            options: [StringOption('quiet')],
          ),
          returnsNormally,
        );
      },
    );

    test('opposite pairs are rejected in propagated effective scopes', () {
      expect(
        () => CommandRegistry.create(
          'tool',
          'Tool.',
          commands: [
            TestGroupCommand(
              'group',
              [
                TestCommand('run', 'Run.', flags: [BooleanFlag('no-cache')]),
              ],
              'Group.',
              propagatedFlags: [BooleanFlag('cache')],
            ),
          ],
        ),
        throwsA(isA<MambaRegistryError>()),
      );
    });
    test(
      'generated negative conflict endpoints explain automatic exclusion',
      () {
        for (final graph in [
          {
            'no-cache': ['quiet'],
          },
          {
            'quiet': ['no-cache'],
          },
        ]) {
          expect(
            () => CommandRegistry.create(
              'tool',
              'Tool.',
              flags: [
                BooleanFlag('cache', negatable: true),
                BooleanFlag('quiet'),
              ],
              conflicts: graph,
            ),
            throwsA(
              isA<MambaRegistryError>().having(
                (error) => error.message,
                'guidance',
                contains('automatic'),
              ),
            ),
          );
        }
      },
    );
    test('rejects separately declared opposite flags without negation', () {
      expect(
        () => CommandRegistry.create(
          'tool',
          'Tool.',
          flags: [BooleanFlag('cache'), BooleanFlag('no-cache')],
        ),
        throwsA(
          isA<MambaRegistryError>().having(
            (error) => error.message,
            'guidance',
            contains('single positive boolean'),
          ),
        ),
      );
    });
  });
  group('whole-value regex defaults', () {
    test(
      'defaults and explicit values share alternative and lazy semantics',
      () {
        for (final regex in [RegExp('a|ab'), RegExp('a.*?')]) {
          final scalar = StringOption.withDefault(
            'scalar',
            defaultValue: 'ab',
            regex: regex,
          );
          final repeated = RepeatableStringOption.withDefault(
            'repeated',
            defaultValue: ['ab'],
            regex: regex,
          );
          final leaf = AccessorStringOption.withDefault(
            'leaf',
            defaultValue: 'ab',
            regex: regex,
          );
          final registry = CommandRegistry.create(
            'tool',
            'Tool.',
            options: [scalar, repeated],
            accessors: [
              AccessorListOption('config', [leaf]),
            ],
          );
          for (final args in <List<String>>[
            [],
            ['--scalar=ab', '--repeated=ab', '--config.leaf=ab'],
          ]) {
            final values = Parser(registry).parse(args).$2;
            expect(values(scalar), 'ab');
            expect(values(repeated), ['ab']);
            expect(values(leaf), 'ab');
          }
        }
      },
    );

    test('default regexes preserve flags and reject trailing line content', () {
      final regex = RegExp(
        r'^a.*?😀$',
        caseSensitive: false,
        multiLine: true,
        dotAll: true,
        unicode: true,
      );
      final accepted = StringOption.withDefault(
        'value',
        regex: regex,
        defaultValue: 'A\n😀',
      );
      expect(
        CommandRegistry.create('tool', 'Tool.', options: [accepted]),
        isA<CommandRegistry>(),
      );
      for (final value in ['xA\n😀', 'A\n😀\n', 'A\n😀\nextra']) {
        expect(
          () => CommandRegistry.create(
            'tool',
            'Tool.',
            options: [
              StringOption.withDefault(
                'value',
                regex: regex,
                defaultValue: value,
              ),
            ],
          ),
          throwsA(isA<MambaRegistryError>()),
        );
      }
    });
  });
  group('Regex metadata and defaults', () {
    test('path snapshots expose the same regex data used by Parser', () {
      const path = PathOption('path');
      const file = FilePathOption('file');
      const folder = FolderPathOption('folder');
      const positional = FilePathPositional('input');
      final record = CommandRegistry.create(
        'tool',
        'Tool.',
        commands: [
          TestCommand(
            'read',
            'Read.',
            options: [path, file, folder],
            mandatoryPositionals: [positional],
          ),
        ],
      ).toRecord().commands!.single;
      expect(record.options!.map((input) => input.pattern), [
        path.regex.pattern,
        file.regex.pattern,
        folder.regex.pattern,
      ]);
      expect(record.positionals!.single.pattern, positional.regex.pattern);
      expect(record.options!.map((input) => input.valueType), [
        'path',
        'file',
        'folder',
      ]);
    });

    test('invalid regex-backed defaults still fail before parsing', () {
      for (final input in <InputDefinition>[
        PathOption.withDefault('input', defaultValue: r'C:\NUL'),
        FilePathOption.withDefault('input', defaultValue: 'folder/'),
        FolderPathOption.withDefault(
          'input',
          defaultValue: 'missing-separator',
        ),
        RepeatablePathOption.withDefault(
          'input',
          defaultValue: ['valid', r'C:\NUL'],
        ),
        RepeatableFilePathOption.withDefault(
          'input',
          defaultValue: ['valid.txt', 'folder/'],
        ),
        RepeatableFolderPathOption.withDefault(
          'input',
          defaultValue: ['valid/', 'missing-separator'],
        ),
        FilePathPositional.withDefault('input', defaultValue: 'folder/'),
        FolderPathPositional.withDefault(
          'input',
          defaultValue: 'missing-separator',
        ),
        RepeatedFilePathPositional.withDefault(
          'input',
          max: 2,
          defaultValue: ['valid.txt', 'folder/'],
        ),
        RepeatedFolderPathPositional.withDefault(
          'input',
          max: 2,
          defaultValue: ['valid/', 'missing-separator'],
        ),
        StringOption.withDefault(
          'input',
          defaultValue: 'valid1',
          regex: RegExp(r'[a-z]+'),
        ),
        RepeatableStringOption.withDefault(
          'input',
          defaultValue: ['valid', 'valid1'],
          regex: RegExp(r'[a-z]+'),
        ),
        AccessorStringOption.withDefault(
          'input',
          defaultValue: 'valid1',
          regex: RegExp(r'[a-z]+'),
        ),
      ]) {
        expect(
          () => CommandRegistry.create(
            'tool',
            'Tool.',
            options: [if (input is Option<Object?>) input],
            discretionaryPositionals: [
              if (input is DiscretionaryPositional<Object?>) input,
            ],
            accessors: [
              if (input is AccessorPrimitiveOption<Object?>)
                AccessorListOption('config', [input]),
            ],
          ),
          throwsA(
            isA<MambaRegistryError>().having(
              (error) => error.toString(),
              'diagnostic',
              contains(
                input is PathValidated
                    ? 'Default path is invalid'
                    : 'Default value is invalid',
              ),
            ),
          ),
          reason: '${input.runtimeType} must be validated at registration',
        );
      }
    });
  });

  group('URL scheme declarations', () {
    test(
      'snapshots expose immutable restrictions without changing caller lists',
      () {
        final schemes = ['HtTpS', 'custom+v1'];
        final input = UrlOption('endpoint', allowedSchemes: schemes);
        final registry = CommandRegistry.create(
          'app',
          'App.',
          options: [input, const UrlOption('any')],
          commands: [
            TestCommand(
              'read',
              'Read.',
              mandatoryPositionals: [
                RepeatedUrlPositional('urls', allowedSchemes: schemes),
              ],
            ),
          ],
        );
        final snapshot = registry.toRecord();
        expect(schemes, ['HtTpS', 'custom+v1']);
        schemes.clear();
        final option = snapshot.options!.first;
        final positional = snapshot.commands!.single.positionals!.single;
        expect(option.allowedSchemes, ['HtTpS', 'custom+v1']);
        expect(positional.allowedSchemes, ['HtTpS', 'custom+v1']);
        expect(snapshot.options!.last.allowedSchemes, isNull);
        expect(() => option.allowedSchemes!.clear(), throwsUnsupportedError);
        expect(
          () => positional.allowedSchemes!.clear(),
          throwsUnsupportedError,
        );
      },
    );
    test(
      'already parsed defaults must satisfy restrictions in every family',
      () {
        final allowed = UrlValue.parse('HTTPS://node/path');
        final rejected = UrlValue.parse('ftp://node/?q=fixture-private');
        for (final url in [allowed, rejected]) {
          for (final input in <InputDefinition>[
            UrlOption.withDefault(
              'input',
              defaultValue: url,
              allowedSchemes: ['https'],
            ),
            RepeatableUrlOption.withDefault(
              'input',
              defaultValue: [allowed, url],
              allowedSchemes: ['https'],
            ),
            UrlPositional.withDefault(
              'input',
              defaultValue: url,
              allowedSchemes: ['https'],
            ),
            RepeatedUrlPositional.withDefault(
              'input',
              max: 2,
              defaultValue: [allowed, url],
              allowedSchemes: ['https'],
            ),
          ]) {
            CommandRegistry create() => CommandRegistry.create(
              'app',
              'App.',
              options: [if (input is Option<Object?>) input],
              discretionaryPositionals: [
                if (input is DiscretionaryPositional<Object?>) input,
              ],
            );
            expect(
              create,
              url == allowed
                  ? returnsNormally
                  : throwsA(
                      isA<MambaRegistryError>().having(
                        (error) => error.toString(),
                        'safe default error',
                        isNot(contains('fixture-private')),
                      ),
                    ),
            );
          }
        }
      },
    );
    test(
      'every family rejects empty or malformed allowlists at registration',
      () {
        final url = UrlValue.parse('https://node');
        for (final schemes in <List<String>>[
          [],
          [''],
          ['https://'],
          ['1http'],
          ['http:'],
          ['https\n'],
          [' https'],
          ['a_b'],
        ]) {
          for (final input in <InputDefinition>[
            UrlOption('input', allowedSchemes: schemes),
            UrlOption.required('input', allowedSchemes: schemes),
            UrlOption.withDefault(
              'input',
              defaultValue: url,
              allowedSchemes: schemes,
            ),
            RepeatableUrlOption('input', allowedSchemes: schemes),
            RepeatableUrlOption.required('input', allowedSchemes: schemes),
            RepeatableUrlOption.withDefault(
              'input',
              defaultValue: [url],
              allowedSchemes: schemes,
            ),
            UrlPositional('input', allowedSchemes: schemes),
            UrlPositional.optional('input', allowedSchemes: schemes),
            UrlPositional.withDefault(
              'input',
              defaultValue: url,
              allowedSchemes: schemes,
            ),
            RepeatedUrlPositional('input', allowedSchemes: schemes),
            RepeatedUrlPositional.optional('input', allowedSchemes: schemes),
            RepeatedUrlPositional.withDefault(
              'input',
              defaultValue: [url],
              allowedSchemes: schemes,
            ),
          ]) {
            expect(
              () => CommandRegistry.create(
                'app',
                'App.',
                options: [if (input is Option<Object?>) input],
                mandatoryPositionals: [
                  if (input is MandatoryPositional<Object?>) input,
                ],
                discretionaryPositionals: [
                  if (input is DiscretionaryPositional<Object?>) input,
                ],
              ),
              throwsA(isA<MambaRegistryError>()),
              reason: '${input.runtimeType}: $schemes',
            );
          }
        }
      },
    );
  });

  group('File default acceptance', () {
    test('suffix restrictions validate every defaulted file family', () {
      for (final input in <InputDefinition>[
        FilePathOption.withDefault(
          'input',
          defaultValue: 'a.TXT',
          suffixes: ['.txt'],
        ),
        RepeatableFilePathOption.withDefault(
          'input',
          defaultValue: ['a.txt', 'b.md'],
          suffixes: ['.txt'],
        ),
        FilePathPositional.withDefault(
          'input',
          defaultValue: 'README',
          suffixes: ['.txt'],
        ),
        RepeatedFilePathPositional.withDefault(
          'input',
          defaultValue: ['a.txt', 'b.md'],
          suffixes: ['.txt'],
        ),
      ]) {
        expect(
          () => CommandRegistry.create(
            'app',
            'App.',
            options: [if (input is Option<Object?>) input],
            discretionaryPositionals: [
              if (input is DiscretionaryPositional<Object?>) input,
            ],
          ),
          throwsA(isA<MambaRegistryError>()),
        );
      }
    });
    test(
      'unconstrained extensionless defaults register in every file family',
      () {
        expect(
          () => CommandRegistry.create(
            'app',
            'App.',
            options: [
              FilePathOption.withDefault('file', defaultValue: 'README'),
              RepeatableFilePathOption.withDefault(
                'files',
                defaultValue: ['.env'],
              ),
            ],
            discretionaryPositionals: [
              FilePathPositional.withDefault('input', defaultValue: 'README'),
              RepeatedFilePathPositional.withDefault(
                'inputs',
                defaultValue: ['.env'],
              ),
            ],
          ),
          returnsNormally,
        );
      },
    );
  });

  group('Typed positional and suffix metadata', () {
    test('all six file option forms retain immutable suffixes', () {
      final suffixes = ['.txt', '.tar.gz'];
      final record = CommandRegistry.create(
        'tool',
        'Tool.',
        options: [
          FilePathOption('optional-file', suffixes: suffixes),
          FilePathOption.required('required-file', suffixes: suffixes),
          FilePathOption.withDefault(
            'default-file',
            defaultValue: 'a.txt',
            suffixes: suffixes,
          ),
          RepeatableFilePathOption('optional-files', suffixes: suffixes),
          RepeatableFilePathOption.required(
            'required-files',
            suffixes: suffixes,
          ),
          RepeatableFilePathOption.withDefault(
            'default-files',
            defaultValue: ['a.txt'],
            suffixes: suffixes,
          ),
        ],
      ).toRecord();
      suffixes.clear();
      for (final option in record.options!) {
        expect(option.valueType, 'file');
        expect(option.suffixes, ['.txt', '.tar.gz']);
        expect(() => option.suffixes!.clear(), throwsUnsupportedError);
      }
    });
    test('typed positional metadata and URL defaults are secret-safe', () {
      final record = CommandRegistry.create(
        'tool',
        'Tool.',
        commands: [
          TestCommand(
            'read',
            'Read.',
            mandatoryPositionals: [
              RepeatedFilePathPositional(
                'files',
                max: 2,
                unique: true,
                suffixes: ['.txt'],
              ),
            ],
            discretionaryPositionals: [
              FolderPathPositional.optional('folder'),
              UrlPositional.withDefault(
                'url',
                defaultValue: UrlValue.parse(
                  'https://example.com/?q=fixture-private',
                ),
              ),
              RepeatedUrlPositional.withDefault(
                'urls',
                max: 2,
                defaultValue: [UrlValue.parse('https://example.com')],
              ),
            ],
          ),
        ],
      ).toRecord();
      final inputs = record.commands!.single.positionals!;
      expect(inputs.map((input) => input.valueType), [
        'file',
        'folder',
        'url',
        'url',
      ]);
      expect(inputs.first.suffixes, ['.txt']);
      expect(inputs.first.unique, isTrue);
      expect(inputs.first.max, 2);
      expect(inputs[2].defaultValue, '[URL]');
      expect(inputs[3].defaultValue, '[URL]');
      expect(record.toString(), isNot(contains('fixture-private')));
    });
    test(
      'const file suffixes are validated at registration, not construction',
      () {
        const input = FilePathOption('input', suffixes: ['txt']);
        expect(input.suffixes, ['txt']);
        expect(
          () => CommandRegistry.create('tool', 'Tool.', options: [input]),
          throwsA(
            isA<MambaRegistryError>().having(
              (error) => error.toString(),
              'diagnostic',
              contains('leading dot'),
            ),
          ),
        );
      },
    );
    test('rejects invalid defaults, cardinality, uniqueness, and unsafe suffix macros', () {
      final url = UrlValue.parse('https://example.com');
      for (final input in <DiscretionaryPositional<Object?>>[
        FilePathPositional.withDefault('input', defaultValue: 'folder/'),
        FolderPathPositional.withDefault('input', defaultValue: 'file.txt'),
        RepeatedFilePathPositional.withDefault(
          'input',
          max: 2,
          unique: true,
          defaultValue: ['a.txt', 'a.txt'],
        ),
        RepeatedFolderPathPositional.withDefault(
          'input',
          max: 2,
          unique: true,
          defaultValue: ['a/', 'a/'],
        ),
        RepeatedUrlPositional.withDefault(
          'input',
          max: 2,
          unique: true,
          defaultValue: [url, url],
        ),
        RepeatedUrlPositional.withDefault(
          'input',
          max: 1,
          defaultValue: [url, url],
        ),
        FilePathPositional.optional('input', suffixes: ['.txt], .md']),
      ]) {
        expect(
          () => CommandRegistry.create(
            'tool',
            'Tool.',
            discretionaryPositionals: [input],
          ),
          throwsA(isA<MambaRegistryError>()),
        );
      }
      for (final suffix in [
        '',
        '.',
        'txt',
        'go.mod',
        r'$files',
        '.txt, .md',
        '.txt)',
        '.a/b',
        '.a b',
        '.txt\n',
      ]) {
        for (final input in <InputDefinition>[
          FilePathOption('input', suffixes: [suffix]),
          FilePathOption.required('input', suffixes: [suffix]),
          FilePathOption.withDefault(
            'input',
            defaultValue: 'a.txt',
            suffixes: [suffix],
          ),
          RepeatableFilePathOption('input', suffixes: [suffix]),
          RepeatableFilePathOption.required('input', suffixes: [suffix]),
          RepeatableFilePathOption.withDefault(
            'input',
            defaultValue: ['a.txt'],
            suffixes: [suffix],
          ),
          FilePathPositional('input', suffixes: [suffix]),
          FilePathPositional.optional('input', suffixes: [suffix]),
          FilePathPositional.withDefault(
            'input',
            defaultValue: 'a.txt',
            suffixes: [suffix],
          ),
          RepeatedFilePathPositional('input', suffixes: [suffix]),
          RepeatedFilePathPositional.optional('input', suffixes: [suffix]),
          RepeatedFilePathPositional.withDefault(
            'input',
            defaultValue: ['a.txt'],
            suffixes: [suffix],
          ),
        ]) {
          expect(
            () => CommandRegistry.create(
              'tool',
              'Tool.',
              options: [if (input is Option<Object?>) input],
              mandatoryPositionals: [
                if (input is MandatoryPositional<Object?>) input,
              ],
              discretionaryPositionals: [
                if (input is DiscretionaryPositional<Object?>) input,
              ],
            ),
            throwsA(
              isA<MambaRegistryError>().having(
                (error) => error.toString(),
                'diagnostic',
                contains('leading dot'),
              ),
            ),
            reason: '${input.runtimeType} must reject suffix "$suffix"',
          );
        }
      }
    });
  });
  test('accessor overrides cannot omit retained ancestor paths', () {
    expect(
      () => CommandRegistry.create(
        'app',
        'App.',
        accessors: [
          AccessorListOption('settings', [AccessorStringOption('label')]),
        ],
        commands: [
          TestCommand(
            'run',
            'Run.',
            accessors: [AccessorListOption('settings', [])],
          ),
        ],
      ),
      throwsA(isA<MambaRegistryError>()),
    );
  });
  test('one accessor leaf cannot own distinct effective paths', () {
    final leaf = AccessorStringOption('label');
    expect(
      () => CommandRegistry.create(
        'app',
        'App.',
        accessors: [
          AccessorListOption('global', [leaf]),
        ],
        commands: [
          TestCommand(
            'run',
            'Run.',
            accessors: [
              AccessorListOption('local', [leaf]),
            ],
          ),
        ],
      ),
      throwsA(isA<MambaRegistryError>()),
    );
  });
  test(
    'variadic choices and unique defaults reject repeated offered values',
    () {
      for (final choices in [
        <DeploymentFormat>[],
        [DeploymentFormat.yaml, DeploymentFormat.yaml],
      ]) {
        expect(
          () => CommandRegistry.create(
            'app',
            'App.',
            variadic: ChoiceVariadic(choices: choices),
          ),
          throwsA(isA<MambaRegistryError>()),
        );
      }
      expect(
        () => CommandRegistry.create(
          'app',
          'App.',
          options: [
            RepeatableChoiceOption.withDefault(
              'format',
              DeploymentFormat.values,
              defaultValue: [DeploymentFormat.yaml, DeploymentFormat.yaml],
              unique: true,
            ),
          ],
        ),
        throwsA(isA<MambaRegistryError>()),
      );
    },
  );
  test('accessor containers do not require their optional leaves', () {
    final record = CommandRegistry.create(
      'app',
      'App.',
      accessors: [
        AccessorListOption('settings', [AccessorStringOption('label')]),
      ],
    ).toRecord();
    expect(record.accessors!.single.required, isFalse);
    expect(record.accessors!.single.options!.single.required, isFalse);
  });
  test(
    'effective cross-kind and generated spellings have exactly one owner',
    () {
      for (final child in [
        TestCommand('run', 'Run.', options: [StringOption('cache')]),
        TestCommand('run', 'Run.', flags: [BooleanFlag('no-cache')]),
      ]) {
        expect(
          () => CommandRegistry.create(
            'app',
            'Application.',
            flags: [BooleanFlag('cache', negatable: true)],
            commands: [child],
          ),
          throwsA(isA<MambaRegistryError>()),
        );
      }
      expect(
        () => CommandRegistry.create(
          'app',
          'Application.',
          options: [StringOption('label')],
          commands: [
            TestCommand('run', 'Run.', options: [IntOption('label')]),
          ],
        ),
        throwsA(isA<MambaRegistryError>()),
      );
    },
  );
  test('enum-owned exact spellings retain typed values and reject offered duplicates', () {
    final format = ChoiceOption(
      'format',
      choices: WireFormat.values.take(4).toList(),
    );
    final registry = CommandRegistry.create('app', 'App.', options: [format]);
    for (final choice in WireFormat.values.take(4)) {
      expect(
        Parser(registry).parse(['--format=${choice.value}']).$2(format),
        same(choice),
      );
    }
    expect(
      () => Parser(registry).parse(['--format=jsonLines']),
      throwsA(isA<MambaParseException>()),
    );
    expect(registry.toRecord().options!.single.choices, [
      'json-lines',
      '',
      'two words',
      '--help',
    ]);
    for (final choices in [
      [WireFormat.jsonLines, WireFormat.duplicate],
      [WireFormat.empty, WireFormat.empty],
    ]) {
      expect(
        () => CommandRegistry.create(
          'app',
          'App.',
          options: [ChoiceOption('format', choices: choices)],
        ),
        throwsA(isA<MambaRegistryError>()),
      );
    }
    expect(
      () => CommandRegistry.create(
        'app',
        'App.',
        options: [
          ChoiceOption('format', choices: [WireFormat.duplicate]),
        ],
      ),
      returnsNormally,
    );
  });
  test('numeric declarations reject nonfinite domains and inert steps', () {
    for (final option in <Option<Object?>>[
      DoubleOption('ratio', step: 0.25),
      DoubleOption('ratio', range: (min: 0, max: null), step: 0.25),
      DoubleOption('ratio', range: (min: 0, max: double.infinity), step: 0.25),
      DoubleOption('ratio', range: (min: double.nan, max: 1)),
      DoubleOption('ratio', range: (min: 0, max: 1), step: double.nan),
      DoubleOption('ratio', range: (min: 0, max: 1), step: double.infinity),
      DoubleOption.withDefault('ratio', defaultValue: double.nan),
      RepeatableDoubleOption.withDefault(
        'ratio',
        defaultValue: [double.negativeInfinity],
      ),
    ]) {
      expect(
        () => CommandRegistry.create('app', 'Application.', options: [option]),
        throwsA(isA<MambaRegistryError>()),
      );
    }
    expect(
      () => CommandRegistry.create(
        'app',
        'Application.',
        options: [
          DoubleOption.withDefault(
            'ratio',
            defaultValue: -0.5,
            range: (min: -1, max: 0),
            step: 0.25,
          ),
        ],
      ),
      returnsNormally,
    );
  });
  group('MambaHelpFormatter', () {
    test('renders commands, usage, flags, and options', () {
      final help = stripAnsi(
        MambaHelpFormatter().format(
          CommandRegistry.create(
            'tool',
            'Tool.',
            commands: [TestCommand('run', 'Run the tool.')],
            mandatoryPositionals: [NormalPositional('source')],
            discretionaryPositionals: [
              NormalPositional.optional('destination'),
            ],
            flags: [
              BooleanFlag('verbose', short: 'V', description: 'Show details.'),
              BooleanFlag('internal', hidden: true),
            ],
            options: [
              StringOption('output', short: 'o', description: 'Output path.'),
              StringOption('format'),
              StringOption('secret', hidden: true),
            ],
          ),
        ),
      );

      expect(help, startsWith("tool < source > [ destination ]  'Tool.'"));
      expect(help, contains('Commands\n\nrun Run the tool.'));
      expect(help, contains('Flags'));
      expect(help, contains('[ -h|--help ] Show this help message.'));
      expect(help, contains('[ -V|--verbose ] Show details.'));
      expect(help, contains('Options'));
      expect(help, contains('[ -o|--output OUTPUT ] Output path.'));
      expect(help, contains('[ --format FORMAT ]'));
      expect(help, isNot(contains('internal')));
      expect(help, isNot(contains('secret')));
    });

    test('renders paired option groups', () {
      final host = PairStringOption('host');
      final port = PairStringOption('port');
      final pair = PairedOptions<String>([host, port]);
      final help = stripAnsi(
        MambaHelpFormatter().format(
          CommandRegistry.create('tool', 'Tool.', pairedOptions: [pair]),
        ),
      );

      expect(help, contains('--host HOST & --port PORT'));
    });

    test('renders selected option members as a list', () {
      final json = PairStringOption('json');
      final text = PairStringOption('text');
      final output = SelectedOptions<String>([json, text]);
      final help = stripAnsi(
        MambaHelpFormatter().format(
          CommandRegistry.create('tool', 'Tool.', selectedOptions: [output]),
        ),
      );

      expect(help, contains('--json JSON * --text TEXT'));
    });
  });

  group('CommandRegistry', () {
    group('registers conflicts!', () {
      AccessorListOption nestedAccessor(int depth, {bool required = false}) {
        AccessorOption child = required
            ? AccessorStringOption.required('value')
            : AccessorStringOption('value');
        for (var level = 1; level < depth; level++) {
          child = AccessorListOption('level', [child]);
        }
        return child as AccessorListOption;
      }

      CommandRegistry register(Map<String, List<String>> conflicts) =>
          CommandRegistry.create(
            'tool',
            'Tool command.',
            flags: [BooleanFlag('enabled')],
            options: [StringOption('output')],
            accessors: [
              AccessorListOption('profile', [
                AccessorListOption('contact', [AccessorStringOption('email')]),
              ]),
            ],
            conflicts: conflicts,
          );

      test('accepts distinct relationships with shared endpoints', () {
        const graph = {
          'enabled': ['output', 'profile.contact.email'],
          'output': ['profile.contact.email'],
        };

        expect(register(graph).conflicts, graph);
      });

      test('rejects self-conflicts at registration', () {
        for (final name in ['enabled', 'output', 'profile.contact.email']) {
          expect(
            () => register({
              name: [name],
            }),
            throwsA(
              isA<MambaRegistryError>().having(
                (error) => error.message,
                'message',
                allOf(contains(name), contains('itself')),
              ),
            ),
          );
        }
      });

      test('rejects duplicate targets within a source list', () {
        expect(
          () => register(const {
            'enabled': ['output', 'profile.contact.email', 'output'],
          }),
          throwsA(
            isA<MambaRegistryError>().having(
              (error) => error.message,
              'message',
              allOf(
                contains('enabled'),
                contains('output'),
                contains('2'),
                contains('repeated'),
              ),
            ),
          ),
        );
      });

      test('rejects redundant reverse declarations in the same map', () {
        for (final graph in [
          const {
            'enabled': ['output', 'profile.contact.email'],
            'output': ['enabled'],
          },
          const {
            'output': ['profile.contact.email'],
            'profile.contact.email': ['output'],
          },
        ]) {
          expect(
            () => register(graph),
            throwsA(
              isA<MambaRegistryError>().having(
                (error) => error.message,
                'message',
                allOf(
                  contains(graph.keys.last),
                  contains(graph.values.last.single),
                  contains('repeated'),
                ),
              ),
            ),
          );
        }
      });

      test('normalizes inherited pairs repeated in a separate author map', () {
        for (final childGraph in [
          const {
            'enabled': ['output'],
          },
          const {
            'output': ['enabled'],
          },
        ]) {
          final registry = CommandRegistry.create(
            'tool',
            'Tool command.',
            flags: [BooleanFlag('enabled')],
            options: [StringOption('output')],
            conflicts: const {
              'enabled': ['output'],
            },
            commands: [
              TestCommand(
                'run',
                'Run command.',
                flags: [BooleanFlag('enabled')],
                options: [StringOption('output')],
                conflicts: childGraph,
              ),
            ],
          );

          expect(registry.commandRegistries.single.conflicts, {
            'enabled': ['output'],
          });
          expect(registry.toRecord().commands!.single.conflicts, {
            'enabled': ['output'],
          });
        }
      });

      test('validates each command and group author map eagerly', () {
        for (final graph in [
          const {
            'enabled': ['enabled'],
          },
          const {
            'enabled': ['output', 'output'],
          },
          const {
            'enabled': ['output'],
            'output': ['enabled'],
          },
        ]) {
          for (final command in <Command>[
            TestCommand('run', 'Run command.', conflicts: graph),
            TestGroupCommand(
              'group',
              [TestCommand('run', 'Run command.')],
              'Group command.',
              conflicts: graph,
            ),
          ]) {
            expect(
              () => CommandRegistry.create(
                'tool',
                'Tool command.',
                flags: [BooleanFlag('enabled')],
                options: [StringOption('output')],
                commands: [command],
              ),
              throwsA(isA<MambaRegistryError>()),
            );
          }
        }
      });

      test('inherits by identity without reviving parent-local endpoints', () {
        final registry = CommandRegistry.create(
          'tool',
          'Tool command.',
          options: [StringOption('remote')],
          commands: [
            TestGroupCommand(
              'group',
              [
                TestCommand(
                  'run',
                  'Run command.',
                  flags: [BooleanFlag('shared')],
                  options: [StringOption('local')],
                ),
              ],
              'Group command.',
              propagatedFlags: [BooleanFlag('shared')],
              options: [StringOption('local')],
              conflicts: const {
                'shared': ['remote', 'local'],
              },
            ),
          ],
        );
        final group = registry.commandRegistries.single;
        expect(group.conflicts, {
          'shared': ['remote', 'local'],
        });
        expect(group.commandRegistries.single.conflicts, {
          'shared': ['remote'],
        });
      });

      test('leaves caller maps and lists unchanged during validation', () {
        final targets = ['profile.contact.email', 'output'];
        final graph = {'enabled': targets};
        final registry = register(graph);
        expect(graph, {
          'enabled': ['profile.contact.email', 'output'],
        });
        expect(graph['enabled'], same(targets));
        expect(registry.conflicts, {
          'enabled': ['profile.contact.email', 'output'],
        });
        expect(() => registry.conflicts.clear(), throwsUnsupportedError);
        expect(
          () => registry.conflicts['enabled']!.clear(),
          throwsUnsupportedError,
        );
      });

      test('names an invalid conflict key', () {
        expect(
          () => register({
            'missing': ['enabled'],
          }),
          throwsA(
            isA<MambaRegistryError>().having(
              (error) => error.message,
              'message',
              contains('missing'),
            ),
          ),
        );
      });

      test('names the key, index, and value of an invalid conflict member', () {
        expect(
          () => register({
            'enabled': ['output', 'missing'],
          }),
          throwsA(
            isA<MambaRegistryError>().having(
              (error) => error.message,
              'message',
              allOf(contains('enabled'), contains('1'), contains('missing')),
            ),
          ),
        );
      });

      test('rejects non-leaf and reserved control endpoints', () {
        for (final name in ['profile', 'profile.contact', 'help', 'version']) {
          for (final graph in [
            {
              name: ['enabled'],
            },
            {
              'enabled': [name],
            },
          ]) {
            expect(
              () => register(graph),
              throwsA(
                isA<MambaRegistryError>().having(
                  (error) => error.message,
                  'message',
                  contains(name),
                ),
              ),
            );
          }
        }
      });

      test('rejects references to inapplicable parent-local inputs', () {
        expect(
          () => CommandRegistry.create(
            'tool',
            'Tool command.',
            commands: [
              TestGroupCommand(
                'group',
                [
                  TestCommand(
                    'run',
                    'Run command.',
                    flags: [BooleanFlag('enabled')],
                    conflicts: const {
                      'enabled': ['local'],
                    },
                  ),
                ],
                'Group command.',
                options: [StringOption('local')],
              ),
            ],
          ),
          throwsA(
            isA<MambaRegistryError>().having(
              (error) => error.message,
              'message',
              contains('local'),
            ),
          ),
        );
      });

      test('rejects conflicts with members of a required paired group', () {
        expect(
          () => CommandRegistry.create(
            'tool',
            'Tool command.',
            flags: [BooleanFlag('enabled')],
            pairedOptions: [
              PairedOptions<String>.required([
                PairStringOption('host'),
                PairStringOption('port'),
              ]),
            ],
            conflicts: const {
              'enabled': ['host'],
            },
          ),
          throwsA(
            isA<MambaRegistryError>().having(
              (error) => error.message,
              'message',
              contains('conflicts with required input --host'),
            ),
          ),
        );
      });

      group('rejects required inputs as keys or members', () {
        final cases = [
          (
            flags: <Flag<Object?>>[BooleanFlag('enabled')],
            options: <Option<Object?>>[StringOption.required('output')],
            conflicts: <String, List<String>>{
              'output': ['enabled'],
            },
            requiredName: 'output',
            optionalName: 'enabled',
          ),
          (
            flags: <Flag<Object?>>[BooleanFlag('enabled')],
            options: <Option<Object?>>[StringOption.required('output')],
            conflicts: <String, List<String>>{
              'enabled': ['output'],
            },
            requiredName: 'output',
            optionalName: 'enabled',
          ),
        ];

        for (final testCase in cases) {
          test("rejects ${testCase.requiredName} as a key or member", () {
            expect(
              () => CommandRegistry.create(
                'tool',
                'Tool command.',
                flags: testCase.flags,
                options: testCase.options,
                conflicts: testCase.conflicts,
              ),
              throwsA(
                isA<MambaRegistryError>().having(
                  (error) => error.message,
                  'message',
                  allOf(
                    contains(testCase.requiredName),
                    contains(testCase.optionalName),
                  ),
                ),
              ),
            );
          });
        }
      });

      test('rechecks requiredness after inherited endpoint overrides', () {
        for (final graph in [
          const {
            'enabled': ['output'],
          },
          const {
            'output': ['enabled'],
          },
        ]) {
          expect(
            () => CommandRegistry.create(
              'tool',
              'Tool command.',
              flags: [BooleanFlag('enabled')],
              options: [
                StringOption.withDefault('output', defaultValue: 'text'),
              ],
              conflicts: graph,
              commands: [
                TestCommand(
                  'run',
                  'Run command.',
                  options: [StringOption.required('output')],
                ),
              ],
            ),
            throwsA(
              isA<MambaRegistryError>().having(
                (error) => error.message,
                'message',
                contains('conflicts with required input --output'),
              ),
            ),
          );
        }
      });

      test('rejects two required inputs that conflict', () {
        expect(
          () => CommandRegistry.create(
            'tool',
            'Tool command.',
            options: [
              StringOption.required('source'),
              StringOption.required('output'),
            ],
            conflicts: {
              'source': ['output'],
            },
          ),
          throwsA(
            isA<MambaRegistryError>().having(
              (error) => error.message,
              'message',
              'Inputs --source and --output are both required but cannot be used together.',
            ),
          ),
        );
      });

      group('finds required accessor keys', () {
        for (var depth = 2; depth <= 10; depth++) {
          final path = [...List.filled(depth - 1, 'level'), 'value'].join('.');

          test('$depth segments', () {
            expect(
              () => CommandRegistry.create(
                'tool',
                'Tool command.',
                flags: [BooleanFlag('enabled')],
                accessors: [nestedAccessor(depth, required: true)],
                conflicts: {
                  path: ['enabled'],
                },
              ),
              throwsA(
                isA<MambaRegistryError>().having(
                  (error) => error.message,
                  'message',
                  allOf(contains(path), contains('enabled')),
                ),
              ),
            );
          });
        }
      });
    });

    group("toRecord", () {
      test(
        'preserves paired groups and choice metadata in immutable records',
        () {
          final registry = CommandRegistry.create(
            'tool',
            'Tool command.',
            pairedOptions: [
              PairedOptions<Object>.required([
                PairStringOption('username'),
                PairIntOption('port'),
              ], description: 'Credential pair.'),
            ],
            commands: [
              TestCommand(
                'run',
                'Run command.',
                aliases: const [Alias('r')],
                options: [
                  ChoiceOption.withDefault(
                    'format',
                    choices: DeploymentFormat.values,
                    defaultValue: DeploymentFormat.json,
                  ),
                ],
                mandatoryPositionals: [
                  ChoicePositional('source', choices: DeploymentFormat.values),
                ],
                variadic: ChoiceVariadic(choices: DeploymentFormat.values),
                accessors: [
                  AccessorListOption('settings', [
                    AccessorStringOption('path'),
                  ]),
                ],
              ),
            ],
          );
          final record = registry.toRecord();
          final group = record.optionGroups!.single;
          expect(group.required, isTrue);
          expect(group.description, 'Credential pair.');
          expect(group.members, ['username', 'port']);
          expect(record.options!.first.pairedOptions, ['username', 'port']);
          expect(() => group.members.clear(), throwsUnsupportedError);
          final child = record.commands!.single;
          final direct = registry.commandRegistries.single.toRecord();
          expect(child.aliases, const [Alias('r')]);
          expect(child.options!.single.name, direct.options!.single.name);
          expect(child.options!.single.choices, ['yaml', 'json']);
          expect(child.options!.single.defaultValue, 'json');
          expect(
            child.positionals!.single.name,
            direct.positionals!.single.name,
          );
          expect(child.variadic!.choices, direct.variadic!.choices);
          expect(child.accessors!.single.options!.single.name, 'path');
          expect(() => child.aliases!.clear(), throwsUnsupportedError);
          expect(
            () => child.options!.single.choices!.clear(),
            throwsUnsupportedError,
          );
          expect(() => child.positionals!.clear(), throwsUnsupportedError);
          expect(
            () => child.variadic!.choices!.clear(),
            throwsUnsupportedError,
          );
          expect(
            () => child.accessors!.single.options!.clear(),
            throwsUnsupportedError,
          );
        },
      );

      test('validates choices in accessor branches', () {
        expect(
          () => CommandRegistry.create(
            'tool',
            'Tool command.',
            accessors: [
              AccessorListOption('server', [
                AccessorChoiceOption<DeploymentFormat>(
                  'format',
                  choices: const [],
                ),
              ]),
            ],
          ),
          throwsA(isA<MambaRegistryError>()),
        );
      });

      test('infers propagation from manually supplied persistent inputs', () {
        final command = RegistryCommand(
          name: 'group',
          description: 'Group command.',
          shortDescription: 'Group command.',
          persistentFlags: const [
            (
              name: 'shared',
              short: null,
              defaultValue: false,
              negatable: false,
              hidden: false,
              description: null,
            ),
          ],
        );

        expect(command.propagatesInputs, isTrue);
      });

      test('publishes inherited inputs on descendant records', () {
        final configuration = AccessorListOption('config', [
          AccessorStringOption('host'),
        ]);
        final record = CommandRegistry.create(
          'tool',
          'Tool command.',
          accessors: [configuration],
          commands: [
            TestGroupCommand(
              'group',
              [TestCommand('run', 'Run command.')],
              'Group command.',
              flags: [BooleanFlag('local')],
              propagatedFlags: [BooleanFlag('shared')],
              options: [StringOption('local-path')],
              propagatedOptions: [StringOption('shared-path')],
            ),
          ],
        ).toRecord();
        final group = record.commands!.single;
        final run = group.commands!.single;
        expect(group.flags!.map((flag) => flag.name), ['shared', 'local']);
        expect(group.options!.map((option) => option.name), [
          'shared-path',
          'local-path',
        ]);
        expect(group.persistentFlags, isNull);
        expect(group.persistentOptions, isNull);
        expect(group.propagatesInputs, isTrue);
        expect(run.propagatesInputs, isFalse);
        expect(group.isGroup, isTrue);
        expect(run.isGroup, isFalse);
        expect(group.accessors!.single.name, 'config');
        expect(run.flags!.map((flag) => flag.name), ['shared']);
        expect(run.options!.single.name, 'shared-path');
        expect(run.accessors!.single.name, 'config');
      });

      test('lets command accessors override a global accessor root', () {
        final record = CommandRegistry.create(
          'tool',
          'Tool command.',
          accessors: [
            AccessorListOption('config', [AccessorStringOption('host')]),
          ],
          commands: [
            TestCommand(
              'run',
              'Run command.',
              accessors: [
                AccessorListOption('config', [
                  AccessorStringOption('host'),
                  AccessorIntOption('port'),
                ]),
              ],
            ),
          ],
        ).toRecord();

        final accessor = record.commands!.single.accessors!.single;
        expect(accessor.name, 'config');
        expect(accessor.options!.map((option) => option.name), [
          'host',
          'port',
        ]);
      });

      test("exports a record from the inputs", () {
        final color = BooleanFlag('color', negatable: true);
        final verbose = CountFlag('verbose');
        final name = StringOption('name', regex: RegExp(r'\S+'));
        final tag = RepeatableStringOption('tag');
        final source = NormalPositional('source');
        final target = NormalPositional.optional('target');

        final profile = AccessorListOption('user', [
          AccessorStringOption('profile'),
        ]);

        final registry = CommandRegistry.create(
          'tool',
          'Tool command.',
          flags: [color, verbose],
          options: [name, tag],
          accessors: [profile],
          mandatoryPositionals: [source],
          discretionaryPositionals: [target],
        );

        expect(
          registry.toRecord(),
          matchRegistry(
            'tool',
            'Tool command.',

            flags: [
              (
                'color',
                short: null,
                defaultValue: false,
                negatable: true,
                hidden: false,
                description: null,
              ),
              (
                'verbose',
                short: null,
                defaultValue: null,
                negatable: null,
                hidden: false,
                description: null,
              ),
            ],

            options: [
              (
                'name',
                short: null,
                required: false,
                hidden: false,
                description: null,
                repeatable: null,
                choices: null,
                choiceDefault: null,
              ),
              (
                'tag',
                short: null,
                required: false,
                hidden: false,
                description: null,
                repeatable: true,
                choices: null,
                choiceDefault: null,
              ),
            ],

            positionals: [
              ('source', required: true, description: null),
              ('target', required: false, description: null),
            ],

            accessors: [
              AccessorExpectation(
                'user',
                description: null,
                options: [AccessorExpectation('profile', description: null)],
              ),
            ],
            aliases: null,
          ),
        );
      });

      test(
        "When a long description is added it's added to the description",
        () {
          final registry = CommandRegistry.create(
            'tool',
            'Tool command.',
            longDescription: "This is a tool meant to be used to make ",
          );

          expect(
            registry.toRecord(),
            matchRegistry(
              'tool',

              'Tool command.\n\nThis is a tool meant to be used to make ',
              aliases: null,
              flags: null,
              options: null,
              positionals: null,
              accessors: null,
            ),
          );
        },
      );

      test("exports commands as an ordered list of typed descriptions", () {
        final registry = CommandRegistry.create(
          'git',
          'Save snapshots of your code and be able to send them anywhere',
          commands: [
            TestCommand('add', 'Add a file to the staging area'),
            TestCommand('commit', 'Take a snapshot of your code'),
            TestGroupCommand("worktree", [
              TestCommand(
                'add',
                'Make a new work tree',
                mandatoryPositionals: [
                  NormalPositional(
                    'path',
                    description: 'The path to the work tree',
                  ),
                ],
                discretionaryPositionals: [
                  NormalPositional.optional(
                    "commit-ish",
                    description:
                        "Choosse a commit to use to scaffold the worktree",
                  ),
                ],
              ),
              TestCommand('commit', 'Take a snapshot of your code'),
            ], "Place your code in separate repo that can be merged"),
          ],
        );

        expect(
          registry.toRecord(),
          matchRegistry(
            'git',

            'Save snapshots of your code and be able to send them anywhere',
            aliases: null,
            flags: null,
            options: null,
            positionals: null,
            accessors: null,

            commands: [
              CommandExpectation(
                'add',
                'Add a file to the staging area',
                flags: null,
                options: null,
                positionals: null,
                accessors: null,
                commands: null,
              ),
              CommandExpectation(
                'commit',
                'Take a snapshot of your code',
                flags: null,
                options: null,
                positionals: null,
                accessors: null,
                commands: null,
              ),
              CommandExpectation(
                'worktree',
                'Place your code in separate repo that can be merged',
                flags: null,
                options: null,
                positionals: null,
                accessors: null,
                commands: [
                  CommandExpectation(
                    'add',
                    'Make a new work tree',
                    flags: null,
                    options: null,
                    positionals: [
                      (
                        'path',
                        required: true,
                        description: 'The path to the work tree',
                      ),
                      (
                        'commit-ish',
                        required: false,
                        description:
                            "Choosse a commit to use to scaffold the worktree",
                      ),
                    ],
                    accessors: null,
                    commands: null,
                  ),
                  CommandExpectation(
                    'commit',
                    'Take a snapshot of your code',
                    flags: null,
                    options: null,
                    positionals: null,
                    accessors: null,
                    commands: null,
                  ),
                ],
              ),
            ],
          ),
        );
      });

      test("Adds commands recursively", () {
        final registry = CommandRegistry.create(
          'tool',
          'Tool command.',
          commands: [
            TestCommand('sub', 'Sub command.'),
            TestGroupCommand('one', [
              TestGroupCommand('two', [
                TestGroupCommand('three', [
                  TestGroupCommand('four', [
                    TestGroupCommand('five', [
                      TestCommand('sub', 'Sub command.'),
                    ], 'Group five.'),
                  ], 'Group four.'),
                ], 'Group three.'),
              ], 'Group two.'),
            ], 'Group one.'),
          ],
        );

        expect(
          registry.toRecord(),
          matchRegistry(
            'tool',
            'Tool command.',
            aliases: null,
            flags: null,
            options: null,
            positionals: null,
            accessors: null,

            commands: [
              CommandExpectation(
                'sub',
                'Sub command.',
                flags: null,
                options: null,
                positionals: null,
                accessors: null,
                commands: null,
              ),
              CommandExpectation(
                'one',
                'Group one.',
                flags: null,
                options: null,
                positionals: null,
                accessors: null,
                commands: [
                  CommandExpectation(
                    'two',
                    'Group two.',
                    flags: null,
                    options: null,
                    positionals: null,
                    accessors: null,
                    commands: [
                      CommandExpectation(
                        'three',
                        'Group three.',
                        flags: null,
                        options: null,
                        positionals: null,
                        accessors: null,
                        commands: [
                          CommandExpectation(
                            'four',
                            'Group four.',
                            flags: null,
                            options: null,
                            positionals: null,
                            accessors: null,
                            commands: [
                              CommandExpectation(
                                'five',
                                'Group five.',
                                flags: null,
                                options: null,
                                positionals: null,
                                accessors: null,
                                commands: [
                                  CommandExpectation(
                                    'sub',
                                    'Sub command.',
                                    flags: null,
                                    options: null,
                                    positionals: null,
                                    accessors: null,
                                    commands: null,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        );
      });

      test("Map's accessors properly", () {
        final registry = CommandRegistry.create(
          'git',
          'Create a new Git repository.',
          commands: [
            TestCommand(
              'config',
              'Configure Git.',
              accessors: [
                AccessorListOption('branch', [
                  AccessorListOption('main', [
                    AccessorStringOption(
                      'remote',
                      description: 'The remote to fetch from or push to.',
                    ),
                    AccessorStringOption(
                      'merge',
                      description: 'The upstream branch to merge.',
                    ),
                    AccessorStringOption(
                      'rebase',
                      description:
                          'Whether to rebase instead of merge when pulling.',
                    ),
                  ]),
                ]),
                AccessorListOption('remote', [
                  AccessorListOption('origin', [
                    AccessorStringOption(
                      'url',
                      description: 'The URL of a remote repository.',
                    ),
                    AccessorStringOption(
                      'pushurl',
                      description: 'The push URL of a remote repository.',
                    ),
                    AccessorStringOption(
                      'fetch',
                      description: 'The default set of refspecs for fetch.',
                    ),
                  ]),
                ]),
              ],
            ),
          ],
        );

        final record = registry.toRecord();

        expect(
          record,
          matchRegistry(
            'git',
            'Create a new Git repository.',
            aliases: null,
            flags: null,
            options: null,
            positionals: null,
            accessors: null,

            commands: [
              CommandExpectation(
                'config',
                'Configure Git.',
                flags: null,
                options: null,
                positionals: null,
                accessors: [
                  AccessorExpectation(
                    'branch',
                    description: null,
                    options: [
                      AccessorExpectation(
                        'main',
                        description: null,
                        options: [
                          AccessorExpectation(
                            'remote',
                            description: 'The remote to fetch from or push to.',
                          ),
                          AccessorExpectation(
                            'merge',
                            description: 'The upstream branch to merge.',
                          ),
                          AccessorExpectation(
                            'rebase',
                            description: 'Whether to rebase instead of merge when pulling.',
                          ),
                        ],
                      ),
                    ],
                  ),
                  AccessorExpectation(
                    'remote',
                    description: null,
                    options: [
                      AccessorExpectation(
                        'origin',
                        description: null,
                        options: [
                          AccessorExpectation(
                            'url',
                            description: 'The URL of a remote repository.',
                          ),
                          AccessorExpectation(
                            'pushurl',
                            description: 'The push URL of a remote repository.',
                          ),
                          AccessorExpectation(
                            'fetch',
                            description:
                                'The default set of refspecs for fetch.',
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
                commands: null,
              ),
            ],
          ),
        );
      });

      test('exports options properly', () {
        final registry = CommandRegistry.create(
          'curl',
          'Do HTTP Requests',
          options: [
            StringOption.required(
              'url',
              short: 'u',
              description: 'URL(s) to work with.',
              regex: RegExp(r'\S+'),
            ),
            IntOption('retry', description: 'Retry on transient problems.'),
            DoubleOption(
              'max-time',
              short: 'm',
              description: 'Maximum time allowed for a transfer.',
            ),
            RepeatableStringOption(
              'header',
              short: 'H',
              description: 'Pass custom headers to the server.',
            ),
            RepeatableStringOption(
              'data',
              short: 'd',
              description: 'HTTP POST data.',
            ),
          ],
        );

        expect(
          registry.toRecord(),
          matchRegistry(
            'curl',
            'Do HTTP Requests',

            options: [
              (
                'url',
                short: 'u',
                required: true,
                hidden: false,
                description: 'URL(s) to work with.',
                repeatable: null,
                choices: null,
                choiceDefault: null,
              ),
              (
                'retry',
                short: null,
                required: false,
                hidden: false,
                description: 'Retry on transient problems.',
                repeatable: null,
                choices: null,
                choiceDefault: null,
              ),
              (
                'max-time',
                short: 'm',
                required: false,
                hidden: false,
                description: 'Maximum time allowed for a transfer.',
                repeatable: null,
                choices: null,
                choiceDefault: null,
              ),
              (
                'header',
                short: 'H',
                required: false,
                hidden: false,
                description: 'Pass custom headers to the server.',
                repeatable: true,
                choices: null,
                choiceDefault: null,
              ),
              (
                'data',
                short: 'd',
                required: false,
                hidden: false,
                description: 'HTTP POST data.',
                repeatable: true,
                choices: null,
                choiceDefault: null,
              ),
            ],
            aliases: null,
            flags: null,
            positionals: null,
            accessors: null,
          ),
        );
      });

      test("exports flags properly", () {
        final registry = CommandRegistry.create(
          'rsync',
          'Synchronize files and directories.',
          flags: [
            CountFlag(
              'verbose',
              short: 'V',
              description: 'Increase verbosity.',
            ),
            CountFlag(
              'quiet',
              short: 'q',
              description: 'Suppress non-error messages.',
            ),
            BooleanFlag(
              'dry-run',
              short: 'n',
              description: 'Perform a trial run with no changes made.',
            ),
            BooleanFlag(
              'archive',
              short: 'a',
              description: 'Enable archive mode.',
            ),
          ],
        );

        expect(
          registry.toRecord(),
          matchRegistry(
            'rsync',
            'Synchronize files and directories.',

            flags: [
              (
                'verbose',
                short: 'V',
                defaultValue: null,
                negatable: null,
                hidden: false,
                description: 'Increase verbosity.',
              ),
              (
                'quiet',
                short: 'q',
                defaultValue: null,
                negatable: null,
                hidden: false,
                description: 'Suppress non-error messages.',
              ),
              (
                'dry-run',
                short: 'n',
                defaultValue: false,
                negatable: false,
                hidden: false,
                description: 'Perform a trial run with no changes made.',
              ),
              (
                'archive',
                short: 'a',
                defaultValue: false,
                negatable: false,
                hidden: false,
                description: 'Enable archive mode.',
              ),
            ],
            aliases: null,
            options: null,
            positionals: null,
            accessors: null,
          ),
        );
      });

      test("exports positionals properly", () {
        final registry = CommandRegistry.create(
          'docker',
          'Manage containers.',
          commands: [
            TestCommand(
              'run',
              'Create and run a new container from an image.',
              mandatoryPositionals: [
                NormalPositional('image', description: 'The image to run.'),
              ],
              discretionaryPositionals: [
                NormalPositional.optional(
                  'command',
                  description: 'The command to run.',
                ),
                NormalPositional.optional(
                  'arguments',
                  description: 'Arguments for the command.',
                ),
              ],
            ),
            TestCommand(
              'exec',
              'Execute a command in a running container.',
              mandatoryPositionals: [
                NormalPositional(
                  'container',
                  description: 'The running container.',
                ),
                NormalPositional(
                  'command',
                  description: 'The command to execute.',
                ),
              ],
              discretionaryPositionals: [
                NormalPositional.optional(
                  'arguments',
                  description: 'Arguments for the command.',
                ),
              ],
            ),
            TestCommand(
              'cp',
              'Copy files between a container and the local filesystem.',
              mandatoryPositionals: [
                NormalPositional(
                  'source-path',
                  description: 'The source path.',
                ),
                NormalPositional(
                  'destination-path',
                  description: 'The destination path.',
                ),
              ],
            ),
            TestCommand(
              'rename',
              'Rename a container.',
              mandatoryPositionals: [
                NormalPositional(
                  'container',
                  description: 'The container to rename.',
                ),
                NormalPositional(
                  'new-name',
                  description: 'The new container name.',
                ),
              ],
            ),
            TestCommand(
              'commit',
              "Create a new image from a container's changes.",
              mandatoryPositionals: [
                NormalPositional(
                  'container',
                  description: 'The container to commit.',
                ),
              ],
              discretionaryPositionals: [
                NormalPositional.optional(
                  'repository',
                  description: 'The target repository.',
                ),
              ],
            ),
          ],
        );

        expect(
          registry.toRecord(),
          matchRegistry(
            'docker',
            'Manage containers.',
            aliases: null,
            flags: null,
            options: null,
            positionals: null,
            accessors: null,

            commands: [
              CommandExpectation(
                'run',
                'Create and run a new container from an image.',
                flags: null,
                options: null,
                positionals: [
                  ('image', required: true, description: 'The image to run.'),
                  (
                    'command',
                    required: false,
                    description: 'The command to run.',
                  ),
                  (
                    'arguments',
                    required: false,
                    description: 'Arguments for the command.',
                  ),
                ],
                accessors: null,
                commands: null,
              ),
              CommandExpectation(
                'exec',
                'Execute a command in a running container.',
                flags: null,
                options: null,
                positionals: [
                  (
                    'container',
                    required: true,
                    description: 'The running container.',
                  ),
                  (
                    'command',
                    required: true,
                    description: 'The command to execute.',
                  ),
                  (
                    'arguments',
                    required: false,
                    description: 'Arguments for the command.',
                  ),
                ],
                accessors: null,
                commands: null,
              ),
              CommandExpectation(
                'cp',
                'Copy files between a container and the local filesystem.',
                flags: null,
                options: null,
                positionals: [
                  (
                    'source-path',
                    required: true,
                    description: 'The source path.',
                  ),
                  (
                    'destination-path',
                    required: true,
                    description: 'The destination path.',
                  ),
                ],
                accessors: null,
                commands: null,
              ),
              CommandExpectation(
                'rename',
                'Rename a container.',
                flags: null,
                options: null,
                positionals: [
                  (
                    'container',
                    required: true,
                    description: 'The container to rename.',
                  ),
                  (
                    'new-name',
                    required: true,
                    description: 'The new container name.',
                  ),
                ],
                accessors: null,
                commands: null,
              ),
              CommandExpectation(
                'commit',
                "Create a new image from a container's changes.",
                flags: null,
                options: null,
                positionals: [
                  (
                    'container',
                    required: true,
                    description: 'The container to commit.',
                  ),
                  (
                    'repository',
                    required: false,
                    description: 'The target repository.',
                  ),
                ],
                accessors: null,
                commands: null,
              ),
            ],
          ),
        );
      });

      test("exports nested commands with flags and options correctly", () {
        final registry = CommandRegistry.create(
          'git',
          'Track and manage source code.',
          commands: [
            TestGroupCommand('remote', [
              TestCommand(
                'add',
                'Add a tracked repository.',
                mandatoryPositionals: [
                  NormalPositional('name', description: 'The remote name.'),
                  NormalPositional('url', description: 'The remote URL.'),
                ],
                flags: [
                  BooleanFlag(
                    'fetch',
                    short: 'f',
                    description: 'Fetch the remote after adding it.',
                  ),
                  BooleanFlag(
                    'tags',
                    description: 'Import every tag from the remote.',
                    negatable: true,
                  ),
                ],
                options: [
                  RepeatableStringOption(
                    'track',
                    short: 't',
                    description: 'A branch to track.',
                  ),
                  StringOption(
                    'master',
                    short: 'm',
                    description: 'The remote default branch.',
                    regex: RegExp(r'\S+'),
                  ),
                  StringOption(
                    'mirror',
                    description: 'The mirror direction.',
                    regex: RegExp(r'\S+'),
                  ),
                ],
              ),
            ], 'Manage tracked repositories.'),
            TestGroupCommand('worktree', [
              TestCommand(
                'add',
                'Create a linked working tree.',
                mandatoryPositionals: [
                  NormalPositional('path', description: 'The worktree path.'),
                ],
                discretionaryPositionals: [
                  NormalPositional.optional(
                    'commit-ish',
                    description: 'The revision to check out.',
                  ),
                ],
                flags: [
                  CountFlag(
                    'force',
                    short: 'f',
                    description: 'Override worktree safety checks.',
                  ),
                  BooleanFlag(
                    'detach',
                    short: 'd',
                    description: 'Detach HEAD in the new worktree.',
                  ),
                ],
                options: [
                  StringOption(
                    'new-branch',
                    short: 'b',
                    description: 'The branch to create.',
                    regex: RegExp(r'\S+'),
                  ),
                  StringOption(
                    'reason',
                    description: 'Why the worktree is locked.',
                    regex: RegExp(r'\S+'),
                  ),
                ],
              ),
            ], 'Manage linked working trees.'),
            TestGroupCommand('stash', [
              TestCommand(
                'push',
                'Stash changes in the working directory.',
                discretionaryPositionals: [
                  NormalPositional.optional(
                    'pathspec',
                    description: 'A path to stash.',
                  ),
                ],
                flags: [
                  BooleanFlag(
                    'patch',
                    short: 'p',
                    description: 'Select changes interactively.',
                  ),
                  BooleanFlag(
                    'include-untracked',
                    short: 'u',
                    description: 'Include untracked files.',
                  ),
                ],
                options: [
                  StringOption(
                    'message',
                    short: 'm',
                    description: 'The stash message.',
                    regex: RegExp(r'\S+'),
                  ),
                ],
              ),
            ], 'Stash working directory changes.'),
          ],
        );

        expect(
          registry.toRecord(),
          matchRegistry(
            'git',
            'Track and manage source code.',
            aliases: null,
            flags: null,
            options: null,
            positionals: null,
            accessors: null,

            commands: [
              CommandExpectation(
                'remote',
                'Manage tracked repositories.',
                flags: null,
                options: null,
                positionals: null,
                accessors: null,
                commands: [
                  CommandExpectation(
                    'add',
                    'Add a tracked repository.',
                    flags: [
                      (
                        'fetch',
                        short: 'f',
                        defaultValue: false,
                        negatable: false,
                        hidden: false,
                        description: 'Fetch the remote after adding it.',
                      ),
                      (
                        'tags',
                        short: null,
                        defaultValue: false,
                        negatable: true,
                        hidden: false,
                        description: 'Import every tag from the remote.',
                      ),
                    ],
                    options: [
                      (
                        'track',
                        short: 't',
                        required: false,
                        hidden: false,
                        description: 'A branch to track.',
                        repeatable: true,
                        choices: null,
                        choiceDefault: null,
                      ),
                      (
                        'master',
                        short: 'm',
                        required: false,
                        hidden: false,
                        description: 'The remote default branch.',
                        repeatable: null,
                        choices: null,
                        choiceDefault: null,
                      ),
                      (
                        'mirror',
                        short: null,
                        required: false,
                        hidden: false,
                        description: 'The mirror direction.',
                        repeatable: null,
                        choices: null,
                        choiceDefault: null,
                      ),
                    ],
                    positionals: [
                      ('name', required: true, description: 'The remote name.'),
                      ('url', required: true, description: 'The remote URL.'),
                    ],
                    accessors: null,
                    commands: null,
                  ),
                ],
              ),
              CommandExpectation(
                'worktree',
                'Manage linked working trees.',
                flags: null,
                options: null,
                positionals: null,
                accessors: null,
                commands: [
                  CommandExpectation(
                    'add',
                    'Create a linked working tree.',
                    flags: [
                      (
                        'force',
                        short: 'f',
                        defaultValue: null,
                        negatable: null,
                        hidden: false,
                        description: 'Override worktree safety checks.',
                      ),
                      (
                        'detach',
                        short: 'd',
                        defaultValue: false,
                        negatable: false,
                        hidden: false,
                        description: 'Detach HEAD in the new worktree.',
                      ),
                    ],
                    options: [
                      (
                        'new-branch',
                        short: 'b',
                        required: false,
                        hidden: false,
                        description: 'The branch to create.',
                        repeatable: null,
                        choices: null,
                        choiceDefault: null,
                      ),
                      (
                        'reason',
                        short: null,
                        required: false,
                        hidden: false,
                        description: 'Why the worktree is locked.',
                        repeatable: null,
                        choices: null,
                        choiceDefault: null,
                      ),
                    ],
                    positionals: [
                      (
                        'path',
                        required: true,
                        description: 'The worktree path.',
                      ),
                      (
                        'commit-ish',
                        required: false,
                        description: 'The revision to check out.',
                      ),
                    ],
                    accessors: null,
                    commands: null,
                  ),
                ],
              ),
              CommandExpectation(
                'stash',
                'Stash working directory changes.',
                flags: null,
                options: null,
                positionals: null,
                accessors: null,
                commands: [
                  CommandExpectation(
                    'push',
                    'Stash changes in the working directory.',
                    flags: [
                      (
                        'patch',
                        short: 'p',
                        defaultValue: false,
                        negatable: false,
                        hidden: false,
                        description: 'Select changes interactively.',
                      ),
                      (
                        'include-untracked',
                        short: 'u',
                        defaultValue: false,
                        negatable: false,
                        hidden: false,
                        description: 'Include untracked files.',
                      ),
                    ],
                    options: [
                      (
                        'message',
                        short: 'm',
                        required: false,
                        hidden: false,
                        description: 'The stash message.',
                        repeatable: null,
                        choices: null,
                        choiceDefault: null,
                      ),
                    ],
                    positionals: [
                      (
                        'pathspec',
                        required: false,
                        description: 'A path to stash.',
                      ),
                    ],
                    accessors: null,
                    commands: null,
                  ),
                ],
              ),
            ],
          ),
        );
      });

      group("exports paired options properly", () {
        test('exports command aliases and hidden inputs for a release CLI', () {
          final registry = CommandRegistry.create(
            'release',
            'Publish a release.',
            flags: [BooleanFlag('dry-run', hidden: true)],
            options: [
              StringOption('token', hidden: true, regex: RegExp(r'\S+')),
            ],
            accessors: [
              AccessorListOption('internal', [
                AccessorStringOption('trace-id'),
              ], hidden: true),
            ],
            commands: [
              TestCommand(
                'publish',
                'Publish the release.',
                aliases: const [Alias('push')],
              ),
            ],
          );

          final exported = registry.toRecord();

          expect(exported.commands!.single.aliases, const [Alias('push')]);
          expect(
            exported.flags!.singleWhere((flag) => flag.name == 'dry-run'),
            (
              name: 'dry-run',
              short: null,
              defaultValue: false,
              negatable: false,
              hidden: true,
              description: null,
            ),
          );
          final option = exported.options!.single;
          expect(option.name, 'token');
          expect(option.short, isNull);
          expect(option.required, isFalse);
          expect(option.hidden, isTrue);
          expect(option.description, isNull);
          final accessor = exported.accessors!.single;
          expect(accessor.name, 'internal');
          expect(accessor.kind, 'group');
          expect(accessor.hidden, isTrue);
          expect(accessor.description, isNull);
          final leaf = accessor.options!.single;
          expect(leaf.name, 'trace-id');
          expect(leaf.kind, 'value');
          expect(leaf.valueType, 'string');
          expect(leaf.description, isNull);
        });
      });
    });

    test('indexes list-defined inputs by their names', () {
      final color = BooleanFlag('color');
      final verbose = CountFlag('verbose');
      final name = StringOption('name', regex: RegExp(r'\S+'));
      final tag = RepeatableStringOption('tag');
      final source = NormalPositional('source');
      final target = NormalPositional.optional('target');
      final profile = AccessorListOption('user', [
        AccessorStringOption('profile'),
      ]);

      final registry = CommandRegistry.create(
        'tool',
        'Tool command.',
        flags: [color, verbose],
        options: [name, tag],
        accessors: [profile],
        mandatoryPositionals: [source],
        discretionaryPositionals: [target],
      );

      expect(registry.flags, [color, verbose]);
      expect(registry.applicableFlags, [color, verbose]);
      expect(registry.options, [name, tag]);
      expect(registry.mandatoryPositionals, [source]);
      expect(registry.discretionaryPositionals, [target]);
      expect(registry.accessors, [profile]);
    });

    group('Variadic', () {
      test('holds the variadic input under variadic', () {
        final extra = NormalVariadic();

        final registry = CommandRegistry.create(
          'tool',
          'Tool command.',
          variadic: extra,
        );

        expect(registry.variadic, same(extra));
      });

      test('accepts a variadic without any registered positionals', () {
        final extra = NormalVariadic();

        final registry = CommandRegistry.create(
          'tool',
          'Tool command.',
          variadic: extra,
        );

        expect(registry.mandatoryPositionals, isEmpty);
        expect(registry.discretionaryPositionals, isEmpty);
        expect(registry.toRecord().variadic, isNotNull);
      });

      test('holds a nested command variadic under its registry', () {
        final formats = ChoiceVariadic<DeploymentFormat>(
          choices: DeploymentFormat.values,
        );

        final registry = CommandRegistry.create(
          'tool',
          'Tool command.',
          commands: [TestCommand('run', 'Run the tool.', variadic: formats)],
        );

        expect(registry.variadic, isNull);
        expect(registry.commandRegistries.single.variadic, same(formats));
      });

      test('exports the variadic input as variadic in toRecord', () {
        final extra = NormalVariadic(description: 'Everything that follows.');

        final registry = CommandRegistry.create(
          'tool',
          'Tool command.',
          variadic: extra,
        );

        expect(registry.toRecord().variadic, isNotNull);
      });

      test('exports choice variadic members and defaults in toRecord', () {
        final formats = ChoiceVariadic<DeploymentFormat>(
          description: 'Output formats.',
          choices: DeploymentFormat.values,
        );

        final registry = CommandRegistry.create(
          'tool',
          'Tool command.',
          variadic: formats,
        );

        expect(registry.toRecord().variadic, isNotNull);
      });

      test('keeps dash variadics separate from ordinary positionals', () {
        final positional = NormalPositional('extra');
        final variadic = NormalVariadic();

        final registry = CommandRegistry.create(
          'tool',
          'Tool command.',
          mandatoryPositionals: [positional],
          variadic: variadic,
        );

        expect(registry.mandatoryPositionals, [positional]);
        expect(registry.variadic, same(variadic));
      });
    });

    test('paired choice options do not expose defaults', () {
      final registry = CommandRegistry.create(
        'tool',
        'Tool command.',
        pairedOptions: [
          PairedOptions<Object>([
            PairChoiceOption('json', choices: DeploymentFormat.values),
            PairChoiceOption('yaml', choices: DeploymentFormat.values),
          ]),
        ],
      );

      expect(registry.pairedOptionGroups, isNotEmpty);
    });

    test('rejects option groups without members', () {
      expect(
        () => CommandRegistry.create(
          'tool',
          'Tool command.',
          pairedOptions: [PairedOptions<Object>([])],
        ),
        throwsA(isA<MambaRegistryError>()),
      );
    });

    test('rejects duplicate names across standalone groups', () {
      expect(
        () => CommandRegistry.create(
          'tool',
          'Tool command.',
          pairedOptions: [
            PairedOptions<Object>([PairStringOption('username')]),
            PairedOptions<Object>([PairStringOption('username')]),
          ],
        ),
        throwsA(isA<MambaRegistryError>()),
      );
    });

    test('creates registries for list-defined child commands', () {
      final registry = CommandRegistry.create(
        'tool',
        'Tool command.',
        commands: [
          TestCommand(
            'config',
            'Configure the tool.',
            accessors: [
              AccessorListOption('server', [AccessorIntOption('port')]),
            ],
          ),
        ],
      );

      final config = registry.commandRegistries.single;
      expect(config.name, 'config');
      expect(config.accessors.single.options.single.name, 'port');
    });

    group('global flags', () {
      test('nearer flags override inherited flags with the same name', () {
        final inheritedColor = BooleanFlag('color', short: 'c');
        final localColor = BooleanFlag('color', short: 'x');
        final registry = CommandRegistry.create(
          'tool',
          'Tool command.',
          flags: [inheritedColor],
          commands: [
            TestGroupCommand('config', [
              TestCommand('get', 'Get configuration.', flags: [localColor]),
            ], 'Configure.'),
          ],
        );

        final get = registry.commandRegistries.single.commandRegistries.single;
        expect(get.applicableFlags, [localColor]);
      });

      test('parses help after selecting the command path', () {
        final verbose = CountFlag('verbose', short: 'V');
        final registry = CommandRegistry.create(
          'tool',
          'Tool command.',
          flags: [verbose],
          commands: [TestGroupCommand('config', [], 'Configure the tool.')],
        );

        final commandHelp = Parser(registry).parse(['config', '--help']);
        expect(commandHelp.$1, ['config']);
        expect(commandHelp.$2(verbose), 0);
        expect(commandHelp.$3, isEmpty);
        expect(commandHelp.help, isTrue);
        expect(Parser(registry).parse(['--', '--help']).$3, ['--help']);

        final bundledHelp = Parser(registry)
            .parse(['--verbose', 'config', '-h']);
        expect(bundledHelp.$1, ['config']);
        expect(bundledHelp.$2(verbose), 1);
        expect(bundledHelp.$3, isEmpty);
      });

      test('resolves help after a registered option and its value', () {
        final registry = CommandRegistry.create(
          'tool',
          'Tool command.',
          commands: [
            TestCommand(
              'config',
              'Configure the tool.',
              options: [StringOption('file', regex: RegExp(r'\S+'))],
            ),
          ],
        );

        expect(
          Parser(registry).registryForArguments([
            'config',
            '--file',
            'settings.json',
            '--help',
          ]).name,
          'config',
        );
      });
    });

    test('descendant registries keep only local inputs', () {
      final globalFlag = BooleanFlag('dry-run');
      final globalOption = IntOption('retries');
      final registry = CommandRegistry.create(
        'tool',
        'Tool command.',
        flags: [globalFlag],
        options: [globalOption],
        commands: [
          TestGroupCommand('config', [
            TestCommand('get', 'Get configuration.'),
          ], 'Configure.'),
        ],
      );

      final group = registry.commandRegistries.single;
      final child = group.commandRegistries.single;

      expect(group.flags, isEmpty);
      expect(group.options, isEmpty);
      expect(child.flags, isEmpty);
      expect(child.options, isEmpty);
    });

    test('the parser resolves inherited inputs for a group from the root', () {
      final inheritedFlag = BooleanFlag('color', negatable: true);
      final inheritedOption = IntOption('retries');
      final localFlag = BooleanFlag('verbose');
      final localOption = IntOption('jobs');
      final registry = CommandRegistry.create(
        'tool',
        'Tool command.',
        commands: [
          TestGroupCommand(
            'config',
            [
              TestCommand(
                'get',
                'Get configuration.',
                flags: [localFlag],
                options: [localOption],
              ),
            ],
            'Configure.',
            propagatedFlags: [inheritedFlag],
            propagatedOptions: [inheritedOption],
          ),
        ],
      );

      final valueOf = Parser(registry)
          .parse(['config', '--no-color', 'get', '--retries', '2'])
          .$2;

      expect(valueOf(inheritedFlag), isFalse);
      expect(valueOf(localFlag), isFalse);
      expect(valueOf(inheritedOption), 2);
      expect(valueOf(localOption), isNull);
    });

    test('nearer published inputs override root inputs at descendants', () {
      final rootProfile = StringOption('profile');
      final groupProfile = StringOption('profile', regex: RegExp(r'\S+'));
      final registry = CommandRegistry.create(
        'tool',
        'Tool command.',
        options: [rootProfile],
        commands: [
          TestGroupCommand(
            'config',
            [TestCommand('get', 'Get configuration.')],
            'Configure.',
            propagatedOptions: [groupProfile],
          ),
        ],
      );

      final valueOf = Parser(registry)
          .parse(['config', 'get', '--profile', 'development'])
          .$2;
      expect(valueOf(groupProfile), 'development');
      expect(valueOf(rootProfile), 'development');
    });
    test('only group commands register child commands', () {
      final registry = CommandRegistry.create(
        'tool',
        'Tool command.',
        commands: [
          TestGroupCommand(
            'config',
            [TestCommand('get', 'Get configuration.')],
            'Configure.',
            flags: [BooleanFlag('color')],
            options: [IntOption('retries')],
          ),
        ],
      );

      final group = registry.commandRegistries.single;
      final child = group.commandRegistries.single;
      expect(group.flags.map((flag) => flag.name), contains('color'));
      expect(group.options.map((option) => option.name), contains('retries'));
      expect(child.flags, isEmpty);
      expect(child.options, isEmpty);
    });

    test('rejects invalid command and description boundaries', () {
      for (final name in ['', '_', '-', 'tool!']) {
        expect(
          () => CommandRegistry.create(name, 'Tool command.'),
          throwsA(isA<MambaRegistryError>()),
        );
      }
      expect(
        () => CommandRegistry.create('tool', ''),
        throwsA(isA<MambaRegistryError>()),
      );
      expect(() => CommandRegistry.create('tool', 'x' * 151), returnsNormally);
    });

    test('accepts shared letter-led hyphen and underscore names', () {
      final registry = CommandRegistry.create(
        'build_release-candidate',
        'Tool command.',
        flags: [
          BooleanFlag('dry_run-candidate', short: 'V'),
          BooleanFlag('dry-run'),
          BooleanFlag('dry-run2'),
        ],
        options: [
          IntOption('retry_limit', short: 'r'),
          IntOption('back-off'),
        ],
      );

      expect(registry.name, 'build_release-candidate');
      expect(registry.flags.map((flag) => flag.name), [
        'dry_run-candidate',
        'dry-run',
        'dry-run2',
      ]);
      expect(registry.options.map((option) => option.name), [
        'retry_limit',
        'back-off',
      ]);
    });

    test('rejects input names outside the shared letter-led word form', () {
      for (final name in ['2fast', 'dry__run', 'verbose!']) {
        expect(
          () => CommandRegistry.create(
            'tool',
            'Tool command.',
            flags: [BooleanFlag(name)],
          ),
          throwsA(isA<MambaRegistryError>()),
        );
        expect(
          () => CommandRegistry.create(
            'tool',
            'Tool command.',
            options: [IntOption(name)],
          ),
          throwsA(isA<MambaRegistryError>()),
        );
      }
    });

    test('accepts digit short aliases and rejects symbols', () {
      expect(
        () => CommandRegistry.create(
          'tool',
          'Tool command.',
          flags: [BooleanFlag('verbose', short: '2')],
        ),
        returnsNormally,
      );
      expect(
        () => CommandRegistry.create(
          'tool',
          'Tool command.',
          options: [IntOption('retry', short: '-')],
        ),
        throwsA(isA<MambaRegistryError>()),
      );
    });

    test('rejects invalid named input symbols', () {
      expect(
        () => CommandRegistry.create(
          'tool',
          'Tool command.',
          options: [StringOption('bad!', regex: RegExp(r'.+'))],
        ),
        throwsA(isA<MambaRegistryError>()),
      );
    });

    test('rejects duplicate command names', () {
      expect(
        () => CommandRegistry.create(
          'tool',
          'Tool command.',
          commands: [
            TestCommand('config', 'Configure.'),
            TestCommand('config', 'Configure again.'),
          ],
        ),
        throwsA(isA<MambaRegistryError>()),
      );
    });

    test('rejects conflicting flag and option names', () {
      expect(
        () => CommandRegistry.create(
          'tool',
          'Tool command.',
          flags: [BooleanFlag('verbose')],
          options: [IntOption('verbose')],
        ),
        throwsA(isA<MambaRegistryError>()),
      );
    });

    test('rejects conflicting short aliases', () {
      expect(
        () => CommandRegistry.create(
          'tool',
          'Tool command.',
          flags: [BooleanFlag('verbose', short: 'V')],
          options: [IntOption('count', short: 'V')],
        ),
        throwsA(isA<MambaRegistryError>()),
      );
    });

    test('rejects declarations that collide with the built-in help flag', () {
      for (final input in [
        BooleanFlag('help'),
        BooleanFlag('verbose', short: 'h'),
        IntOption('help', short: 'H'),
      ]) {
        expect(
          () => CommandRegistry.create(
            'tool',
            'Tool command.',
            flags: input is Flag ? [input] : null,
            options: input is Option ? [input] : null,
          ),
          throwsA(isA<MambaRegistryError>()),
        );
      }
    });

    test('rejects invalid and duplicate list definitions', () {
      expect(
        () => CommandRegistry.create('bad name', 'Tool command.'),
        throwsA(isA<MambaRegistryError>()),
      );
      expect(
        () => CommandRegistry.create(
          'tool',
          'Tool command.',
          flags: [BooleanFlag('verbose'), BooleanFlag('verbose')],
        ),
        throwsA(isA<MambaRegistryError>()),
      );
      expect(
        () => CommandRegistry.create(
          'tool',
          'Tool command.',
          options: [
            StringOption('name', regex: RegExp(r'\S+')),
            RepeatableStringOption('name'),
          ],
        ),
        throwsA(isA<MambaRegistryError>()),
      );
      expect(
        () => CommandRegistry.create(
          'tool',
          'Tool command.',
          accessors: [
            AccessorListOption('remote', [
              AccessorStringOption('url'),
              AccessorStringOption('url'),
            ]),
          ],
        ),
        throwsA(isA<MambaRegistryError>()),
      );
    });
  });

  group('numeric range metadata', () {
    test('rejects invalid accessor domains and defaults before invocation', () {
      for (final leaf in <AccessorOption>[
        const AccessorIntOption('value', range: (min: 3, max: 1)),
        AccessorIntOption.required('value', range: (min: 3, max: 1)),
        AccessorIntOption.withDefault(
          'value',
          defaultValue: 0,
          range: (min: 1, max: 3),
        ),
        const AccessorDoubleOption('value', range: (min: double.nan, max: 1)),
        AccessorDoubleOption.required(
          'value',
          range: (min: 0, max: double.infinity),
        ),
        AccessorDoubleOption.withDefault(
          'value',
          defaultValue: double.infinity,
        ),
        const AccessorDoubleOption('value', step: 0.25),
        AccessorDoubleOption.required(
          'value',
          range: (min: 0, max: null),
          step: 0.25,
        ),
        const AccessorDoubleOption(
          'value',
          range: (min: 0, max: 1),
          step: -0.1,
        ),
        AccessorDoubleOption.withDefault(
          'value',
          defaultValue: 0.3,
          range: (min: 0, max: 1),
          step: 0.25,
        ),
        AccessorDoubleOption.withDefault(
          'value',
          defaultValue: 2,
          range: (min: 0, max: 1),
        ),
      ]) {
        expect(
          () => CommandRegistry.create(
            'tool',
            'Tool.',
            accessors: [
              AccessorListOption('config', [
                AccessorListOption('nested', [leaf]),
              ]),
            ],
          ),
          throwsA(isA<MambaRegistryError>()),
          reason: '${leaf.runtimeType}',
        );
      }
    });

    test('numeric families publish the same constraints they enforce', () {
      final record = CommandRegistry.create(
        'tool',
        'Tool.',
        options: [
          const IntOption('integer', range: (min: 1, max: 3)),
          IntOption.required('required-integer', range: (min: 1, max: 3)),
          IntOption.withDefault(
            'default-integer',
            defaultValue: 2,
            range: (min: 1, max: 3),
          ),
          const RepeatableIntOption('integers', range: (min: 1, max: 3)),
          RepeatableIntOption.required(
            'required-integers',
            range: (min: 1, max: 3),
          ),
          RepeatableIntOption.withDefault(
            'default-integers',
            defaultValue: [2],
            range: (min: 1, max: 3),
          ),
          const DoubleOption('decimal', range: (min: 0, max: 1), step: 0.25),
          DoubleOption.required(
            'required-decimal',
            range: (min: 0, max: 1),
            step: 0.25,
          ),
          DoubleOption.withDefault(
            'default-decimal',
            defaultValue: 0.5,
            range: (min: 0, max: 1),
            step: 0.25,
          ),
          const RepeatableDoubleOption(
            'decimals',
            range: (min: 0, max: 1),
            step: 0.25,
          ),
          RepeatableDoubleOption.required(
            'required-decimals',
            range: (min: 0, max: 1),
            step: 0.25,
          ),
          RepeatableDoubleOption.withDefault(
            'default-decimals',
            defaultValue: [0.5],
            range: (min: 0, max: 1),
            step: 0.25,
          ),
        ],
        pairedOptions: [
          PairedOptions<Object>([
            const PairIntOption('pair-integer', range: (min: 1, max: 3)),
            const PairDoubleOption(
              'pair-decimal',
              range: (min: 0, max: 1),
              step: 0.25,
            ),
            const RepeatablePairIntOption(
              'pair-integers',
              range: (min: 1, max: 3),
            ),
            const RepeatablePairDoubleOption(
              'pair-decimals',
              range: (min: 0, max: 1),
              step: 0.25,
            ),
          ]),
        ],
      ).toRecord();
      final options = record.options!;
      expect(
        options.take(6).map((option) => (option.min, option.max, option.step)),
        everyElement((1, 3, null)),
      );
      expect(
        options
            .skip(6)
            .take(6)
            .map((option) => (option.min, option.max, option.step)),
        everyElement((0.0, 1.0, 0.25)),
      );
      expect(
        options.skip(12).map((option) => (option.min, option.max, option.step)),
        [(1, 3, null), (0.0, 1.0, 0.25), (1, 3, null), (0.0, 1.0, 0.25)],
      );
      expect(options.take(6).map((option) => option.repeatable), [
        null,
        null,
        null,
        true,
        true,
        true,
      ]);
      expect(options.take(6).map((option) => option.required), [
        false,
        true,
        false,
        false,
        true,
        false,
      ]);
    });

    test(
      'accessor snapshots retain enforced bounds and steps at every leaf',
      () {
        final record = CommandRegistry.create(
          'tool',
          'Tool.',
          accessors: [
            AccessorListOption('config', [
              const AccessorIntOption('optional', range: (min: 1, max: null)),
              AccessorIntOption.required(
                'required',
                range: (min: null, max: 4),
              ),
              AccessorIntOption.withDefault(
                'defaulted',
                defaultValue: 2,
                range: (min: 1, max: 3),
              ),
              AccessorListOption('decimal', [
                const AccessorDoubleOption(
                  'optional',
                  range: (min: 0.1, max: 0.8),
                  step: 0.2,
                ),
                AccessorDoubleOption.required(
                  'required',
                  range: (min: 0, max: 1),
                  step: 0.25,
                ),
                AccessorDoubleOption.withDefault(
                  'defaulted',
                  defaultValue: 0.5,
                  range: (min: 0, max: 1),
                  step: 0.5,
                ),
                const AccessorDoubleOption('unbounded'),
              ]),
            ]),
          ],
        ).toRecord();
        final leaves = record.accessors!.single.options!;
        expect(leaves.take(3).map((leaf) => (leaf.min, leaf.max, leaf.step)), [
          (1, null, null),
          (null, 4, null),
          (1, 3, null),
        ]);
        final decimals = leaves.last.options!;
        expect(decimals.map((leaf) => (leaf.min, leaf.max, leaf.step)), [
          (0.1, 0.8, 0.2),
          (0.0, 1.0, 0.25),
          (0.0, 1.0, 0.5),
          (null, null, null),
        ]);
        expect(decimals.map((leaf) => leaf.required), [
          false,
          true,
          false,
          false,
        ]);
        expect(decimals[2].defaultValue, '0.5');
      },
    );
  });

  group('command resolution metadata', () {
    group('resolution errors', () {
      test('describes groups without subcommands', () {
        final error = MambaCommandNotFoundException('run', ['tool'], []);

        expect(
          error.message,
          'Command run was not found under tool. This command has no subcommands.',
        );
      });

      test('lists available subcommands', () {
        final error = MambaCommandNotFoundException(
          'missing',
          ['tool', 'config'],
          ['get', 'set'],
        );

        expect(
          error.message,
          'Command missing was not found under tool config. Available commands: get, set',
        );
      });
    });

    test('canonicalizes aliases and requires an executable destination', () {
      final registry = CommandRegistry.create(
        'tool',
        'Tool command.',
        commands: [
          TestGroupCommand(
            'config',
            [
              TestCommand(
                'get',
                'Get configuration.',
                aliases: const [Alias('read')],
              ),
            ],
            'Configure the tool.',
            aliases: const [Alias('cfg')],
          ),
        ],
      );

      expect(registry.canonicalCommandPath(['cfg', 'read']), ['config', 'get']);
      expect(
        registry.commandRegistries.single.commandRegistries.single.fullPath,
        ['tool', 'config', 'get'],
      );
      expect(
        () => registry.canonicalCommandPath([]),
        throwsA(isA<MambaRegistryError>()),
      );
      expect(
        () => registry.canonicalCommandPath(['missing']),
        throwsA(isA<MambaRegistryError>()),
      );
      expect(
        () => registry.canonicalCommandPath(['config']),
        throwsA(isA<MambaRegistryError>()),
      );
    });

    test('reports token lengths for every registered input shape', () {
      final color = BooleanFlag('color', short: 'c', negatable: true);
      final verbose = CountFlag('verbose', short: 'V');
      final file = StringOption('file', short: 'f');
      final port = PairIntOption('port', short: 'p');
      final registry = CommandRegistry.create(
        'tool',
        'Tool command.',
        flags: [color, verbose],
        options: [file],
        pairedOptions: [
          PairedOptions<Object>([port]),
        ],
        accessors: [
          AccessorListOption('server', [AccessorStringOption('host')]),
        ],
      );

      expect(Parser.registeredInputTokenLength(registry, '--file'), 2);
      expect(Parser.registeredInputTokenLength(registry, '--file=value'), 1);
      expect(Parser.registeredInputTokenLength(registry, '-f'), 2);
      expect(Parser.registeredInputTokenLength(registry, '--port'), 2);
      expect(Parser.registeredInputTokenLength(registry, '-p'), 2);
      expect(Parser.registeredInputTokenLength(registry, '--server.host'), 2);
      expect(Parser.registeredInputTokenLength(registry, '--color'), 1);
      expect(Parser.registeredInputTokenLength(registry, '--no-color'), 1);
      expect(Parser.registeredInputTokenLength(registry, '-cV'), 1);
      expect(Parser.registeredInputTokenLength(registry, '--missing'), isNull);
      expect(Parser.registeredInputTokenLength(registry, '-x'), isNull);
    });

    test('exports typed defaults and positional cardinality', () {
      final record = CommandRegistry.create(
        'tool',
        'Tool command.',
        options: [
          StringOption.withDefault('label', defaultValue: 'stable'),
          IntOption.withDefault('port', defaultValue: 80),
          RepeatableChoiceOption.withDefault<DeploymentFormat>(
            'format',
            DeploymentFormat.values,
            defaultValue: [DeploymentFormat.yaml, DeploymentFormat.json],
          ),
        ],
        commands: [
          TestCommand(
            'run',
            'Run the tool.',
            discretionaryPositionals: [
              ChoicePositional.withDefault(
                'output',
                choices: DeploymentFormat.values,
                defaultValue: DeploymentFormat.yaml,
              ),
              RepeatedChoicePositional.withDefault<DeploymentFormat>(
                'targets',
                choices: DeploymentFormat.values,
                defaultValue: [DeploymentFormat.json],
                max: 2,
              ),
              RepeatedStringPositional.optional('files', max: 3),
            ],
            accessors: [
              AccessorListOption('settings', [
                AccessorStringOption.withDefault(
                  'scheme',
                  defaultValue: 'https',
                ),
                AccessorIntOption.withDefault('attempts', defaultValue: 3),
                AccessorDoubleOption.withDefault('scale', defaultValue: 1.5),
                AccessorChoiceOption.withDefault<DeploymentFormat>(
                  'format',
                  choices: DeploymentFormat.values,
                  defaultValue: DeploymentFormat.json,
                ),
              ]),
            ],
          ),
        ],
      ).toRecord();

      expect(record.options!.map((option) => option.defaultValue), [
        'stable',
        '80',
        'yaml,json',
      ]);
      final run = record.commands!.single;
      expect(run.positionals!.map((input) => input.defaultValue), [
        'yaml',
        'json',
        null,
      ]);
      expect(run.positionals!.map((input) => input.max), [null, 2, 3]);
      expect(
        run.accessors!.single.options!.map((input) => input.defaultValue),
        ['https', '3', '1.5', 'json'],
      );
    });

    test('exposes accessor groups and values as typed variants', () {
      final group = RegistryAccessor.group(
        name: 'config',
        hidden: false,
        options: [RegistryAccessor.value(name: 'host', valueType: 'string')],
      );
      expect(group, isA<RegistryAccessorGroup>());
      expect(
        (group as RegistryAccessorGroup).options.single,
        isA<RegistryAccessorValue>(),
      );
      expect(
        (group.options.single as RegistryAccessorValue).valueKind,
        RegistryValueKind.string,
      );
    });

    test('classifies required and defaulted accessor primitives', () {
      final registry = CommandRegistry.create(
        'tool',
        'Tool.',
        accessors: [
          AccessorListOption('config', [
            AccessorStringOption.required('host'),
            AccessorIntOption.withDefault('port', defaultValue: 80),
            AccessorDoubleOption.required('scale'),
          ]),
        ],
      );
      expect(
        registry.toRecord().accessors!.single.options!.map(
          (child) => child.valueType,
        ),
        ['string', 'int', 'double'],
      );
    });

    test('rejects invalid defaults, numeric ranges, and steps', () {
      final invalidDefinitions = <Option<Object?>>[
        IntOption('count', range: (min: 2, max: 1)),
        DoubleOption('ratio', step: 0),
        DoubleOption.withDefault(
          'ratio',
          defaultValue: 0.3,
          range: (min: 0, max: 1),
          step: 0.25,
        ),
        StringOption.withDefault(
          'label',
          defaultValue: '123abc',
          regex: RegExp(r'[a-z]+'),
        ),
        StringOption.withDefault(
          'label',
          defaultValue: 'letters',
          regex: RegExp(r'^\d+$'),
        ),
        IntOption.withDefault(
          'port',
          defaultValue: 0,
          range: (min: 1, max: 10),
        ),
        ChoiceOption.withDefault(
          'format',
          choices: [DeploymentFormat.yaml],
          defaultValue: DeploymentFormat.json,
        ),
        RepeatableChoiceOption.withDefault<DeploymentFormat>(
          'formats',
          [DeploymentFormat.yaml],
          defaultValue: [DeploymentFormat.json],
        ),
      ];

      for (final definition in invalidDefinitions) {
        expect(
          () => CommandRegistry.create(
            'tool',
            'Tool command.',
            options: [definition],
          ),
          throwsA(isA<MambaRegistryError>()),
        );
      }
    });
  });

  group('processes aliases correctly', () {
    for (final deprecated in [false, true]) {
      test(
        'validates the complete command-name grammar (deprecated: $deprecated)',
        () {
          for (final name in [
            '',
            '2fast',
            'a-2b',
            'a_2b',
            'dry__run',
            'dry--run',
            'dry-_run',
            '-run',
            'run-',
            'run_',
            '--help',
            '-h',
            'verbose!',
            'café',
            'run now',
            'run\n',
          ]) {
            expect(
              () => CommandRegistry.create(
                'tool',
                'Tool.',
                commands: [
                  TestCommand(
                    'run',
                    'Run.',
                    aliases: [Alias(name, deprecated: deprecated)],
                  ),
                ],
              ),
              throwsA(isA<MambaRegistryError>()),
              reason: 'Invalid alias: ${name.replaceAll('\n', r'\n')}',
            );
          }
          final registry = CommandRegistry.create(
            'tool',
            'Tool.',
            commands: [
              TestCommand(
                'run',
                'Run.',
                aliases: [
                  for (final name in [
                    'r',
                    'Run2',
                    'foo-bar',
                    'foo_bar',
                    'a1-b2_C3',
                  ])
                    Alias(name, deprecated: deprecated),
                ],
              ),
            ],
          );
          for (final name in ['r', 'Run2', 'foo-bar', 'foo_bar', 'a1-b2_C3']) {
            expect(Parser(registry).resolveCommandPath([name]).path, ['run']);
          }
        },
      );

      test(
        'rejects spelling collisions independent of metadata (deprecated: $deprecated)',
        () {
          final alias = Alias('shared', deprecated: deprecated);
          final other = Alias('shared', deprecated: !deprecated);
          for (final commands in <List<Command>>[
            [
              TestCommand('run', 'Run.', aliases: [alias, other]),
            ],
            [
              TestCommand('shared', 'Shared.', aliases: [alias]),
            ],
            [
              TestCommand('run', 'Run.', aliases: [alias]),
              TestCommand('shared', 'Shared.'),
            ],
            [
              TestCommand('shared', 'Shared.'),
              TestCommand('run', 'Run.', aliases: [alias]),
            ],
            [
              TestCommand('run', 'Run.', aliases: [alias]),
              TestCommand('other', 'Other.', aliases: [other]),
            ],
          ]) {
            expect(
              () => CommandRegistry.create(
                'tool',
                'Tool.',
                commands: [TestGroupCommand('group', commands, 'Group.')],
              ),
              throwsA(isA<MambaRegistryError>()),
            );
          }
        },
      );
    }

    test('allows the same alias in separate sibling scopes', () {
      final registry = CommandRegistry.create(
        'tool',
        'Tool.',
        commands: [
          TestGroupCommand('one', [
            TestCommand(
              'first',
              'First.',
              aliases: const [Alias('old', deprecated: true)],
            ),
          ], 'One.'),
          TestGroupCommand('two', [
            TestCommand('second', 'Second.', aliases: const [Alias('old')]),
          ], 'Two.'),
        ],
      );
      expect(Parser(registry).resolveCommandPath(['one', 'old']).path, [
        'one',
        'first',
      ]);
      expect(Parser(registry).resolveCommandPath(['two', 'old']).path, [
        'two',
        'second',
      ]);
    });

    test('snapshots retain immutable typed alias metadata independently of source lists', () {
      final aliases = [const Alias('old-run', deprecated: true)];
      final registry = CommandRegistry.create(
        'tool',
        'Tool.',
        commands: [TestCommand('run', 'Run.', aliases: aliases)],
      );
      final snapshot = registry.toRecord();
      aliases.clear();
      final retained = snapshot.commands!.single.aliases!;
      expect(retained.single.name, 'old-run');
      expect(retained.single.deprecated, isTrue);
      expect(() => retained.clear(), throwsUnsupportedError);
    });

    test('indexes command aliases by alias and command name', () {
      final registry = CommandRegistry.create(
        'tool',
        'Tool command.',
        commands: [
          TestCommand(
            'checkout',
            'Checkout.',
            aliases: const [Alias('co'), Alias('check', deprecated: true)],
          ),
        ],
      );

      expect(registry.commandRegistries.single.commandAliases, const [
        Alias('co'),
        Alias('check', deprecated: true),
      ]);
      expect(Parser(registry).registryForArguments(['co']).name, 'checkout');
      expect(Parser(registry).resolveCommandPath(['check']).path, ['checkout']);
      expect(
        registry.toRecord().commands!.single.aliases!.last.deprecated,
        isTrue,
      );
    });

    test('rejects duplicate aliases on one command', () {
      expect(
        () => CommandRegistry.create(
          'tool',
          'Tool command.',
          commands: [
            TestCommand(
              'checkout',
              'Checkout.',
              aliases: const [Alias('co'), Alias('co')],
            ),
          ],
        ),
        throwsA(
          isA<MambaRegistryError>().having(
            (error) => error.message,
            'message',
            contains('Alias co for checkout is registered twice.'),
          ),
        ),
      );
    });

    test('rejects an alias already registered by another command', () {
      expect(
        () => CommandRegistry.create(
          'tool',
          'Tool command.',
          commands: [
            TestCommand('checkout', 'Checkout.', aliases: const [Alias('co')]),
            TestCommand('config', 'Configure.', aliases: const [Alias('co')]),
          ],
        ),
        throwsA(
          isA<MambaRegistryError>().having(
            (error) => error.message,
            'message',
            contains('Alias co for config is registered twice.'),
          ),
        ),
      );
    });

    test('rejects an alias equal to its command name', () {
      expect(
        () => CommandRegistry.create(
          'tool',
          'Tool command.',
          commands: [
            TestCommand(
              'checkout',
              'Checkout.',
              aliases: const [Alias('checkout')],
            ),
          ],
        ),
        throwsA(
          isA<MambaRegistryError>().having(
            (error) => error.message,
            'message',
            contains('Alias checkout for checkout is registered twice.'),
          ),
        ),
      );
    });

    test('accepts an explicitly empty alias list', () {
      final registry = CommandRegistry.create(
        'tool',
        'Tool command.',
        commands: [TestCommand('checkout', 'Checkout.', aliases: const [])],
      );

      expect(registry.commandRegistries.single.commandAliases, isEmpty);
    });

    test('rejects aliases that cannot be command tokens', () {
      for (final alias in ['', '--help', '-h']) {
        expect(
          () => CommandRegistry.create(
            'tool',
            'Tool command.',
            commands: [
              TestCommand('checkout', 'Checkout.', aliases: [Alias(alias)]),
            ],
          ),
          throwsA(isA<MambaRegistryError>()),
        );
      }
    });

    for (final depth in [1, 2, 3, 4, 5]) {
      for (final violation in _AliasViolation.values.where(
        (violation) => violation != _AliasViolation.empty,
      )) {
        test('rejects $violation at depth $depth', () {
          final invalidCommand = _nestedCommandWithAliasViolation(
            depth,
            violation,
          );

          expect(
            () => CommandRegistry.create(
              'tool',
              'Tool command.',
              commands: [invalidCommand],
            ).toRecord(),
            throwsA(isA<MambaRegistryError>()),
          );
        });
      }
    }
  });

  group('framework consistency fixes', () {
    test('direct registry creation retains caller-owned configuration', () {
      final commands = <Command>[TestCommand('initial', 'Initial.')];
      final flags = <Flag<Object?>>[BooleanFlag('visible')];
      final registry = CommandRegistry.create(
        'tool',
        'Tool command.',
        flags: flags,
        commands: commands,
      );
      expect(identical(registry.commands, commands), isTrue);
      expect(identical(registry.flags, flags), isTrue);
      expect(registry.commandRegistries, hasLength(1));
      expect(registry.flags.map((flag) => flag.name), ['visible']);
    });

    test('cardinality overrides must preserve the inherited output shape', () {
      expect(
        () => CommandRegistry.create(
          'tool',
          'Tool command.',
          options: [RepeatableStringOption('profile')],
          commands: [
            TestCommand(
              'run',
              'Run command.',
              options: [StringOption('profile')],
            ),
          ],
        ),
        throwsA(isA<MambaRegistryError>()),
      );
    });
  });

  group('declaration validity', () {
    test('rejects a command whose name is outside the shared name form', () {
      expect(
        () => CommandRegistry.create(
          'tool',
          'Tool command.',
          commands: [TestCommand('bad!', 'Broken name.')],
        ).commandRegistries,
        throwsA(
          isA<MambaRegistryError>().having(
            (error) => error.message,
            'message',
            contains('Command name "bad!"'),
          ),
        ),
      );
    });

    test('walks a full path back to the registry that owns it', () {
      final registry = CommandRegistry.create(
        'tool',
        'Tool command.',
        commands: [
          TestGroupCommand('group', [
            TestCommand('run', 'Run command.'),
          ], 'Group command.'),
        ],
      );

      expect(
        registry.registryForPath(['tool', 'group', 'run']),
        registry.commandRegistries.single.commandRegistries.single,
      );
      expect(
        () => registry.registryForPath(['group', 'run']),
        throwsArgumentError,
      );
    });

    test(
      'rejects a propagated input that clashes with a local short alias',
      () {
        expect(
          () => CommandRegistry.create(
            'tool',
            'Tool command.',
            commands: [
              TestGroupCommand(
                'group',
                [TestCommand('run', 'Run command.')],
                'Group command.',
                propagatedFlags: [BooleanFlag('inherited', short: 'x')],
                flags: [BooleanFlag('local', short: 'x')],
              ),
            ],
          ).commandRegistries,
          throwsA(
            isA<MambaRegistryError>().having(
              (error) => error.message,
              'message',
              contains('Short alias -x is used by both'),
            ),
          ),
        );
      },
    );

    test('names the accessor kinds the registry understands', () {
      expect(
        () => RegistryAccessor.value(
          name: 'size',
          valueType: 'quantity',
          description: null,
        ),
        throwsArgumentError,
      );
      expect(
        RegistryAccessor.group(
          name: 'config',
          hidden: false,
          options: const [],
        ).valueType,
        isNull,
        reason: 'a group holds leaves rather than one value type',
      );
      final group = RegistryAccessor.group(
        name: 'config',
        hidden: false,
        options: const [],
      );
      expect(group.choices, isNull);
      expect(group.defaultValue, isNull);
      expect(group.pattern, isNull);
    });

    test(
      'resolved conflict snapshots stay separate from retained configuration',
      () {
        final members = ['quiet'];
        final registry = CommandRegistry.create(
          'tool',
          'Tool command.',
          commands: [
            TestCommand(
              'run',
              'Run command.',
              flags: [BooleanFlag('verbose'), BooleanFlag('quiet')],
              conflicts: {'verbose': members},
            ),
          ],
        ).commandRegistries.single;
        members.add('injected');

        expect(registry.conflicts['verbose'], ['quiet']);
      },
    );

    test('rejects a repeated positional that can hold no values', () {
      expect(
        () => CommandRegistry.create(
          'tool',
          'Tool.',
          mandatoryPositionals: [
            const RepeatedStringPositional('tags', max: 0),
          ],
        ),
        throwsA(isA<MambaRegistryError>()),
      );
      expect(
        () => CommandRegistry.create(
          'tool',
          'Tool.',
          discretionaryPositionals: [
            RepeatedStringPositional.optional('tags', max: 0),
          ],
        ),
        throwsA(isA<MambaRegistryError>()),
      );
      expect(
        () => CommandRegistry.create(
          'tool',
          'Tool.',
          discretionaryPositionals: [
            RepeatedChoicePositional.withDefault(
              'formats',
              choices: DeploymentFormat.values,
              defaultValue: const <DeploymentFormat>[],
              max: 0,
            ),
          ],
        ),
        throwsA(isA<MambaRegistryError>()),
      );
    });

    test('rejects a repeated positional default longer than its capacity', () {
      expect(
        () => CommandRegistry.create(
          'tool',
          'Tool command.',
          discretionaryPositionals: [
            RepeatedChoicePositional.withDefault(
              'formats',
              choices: DeploymentFormat.values,
              defaultValue: DeploymentFormat.values,
              max: 1,
            ),
          ],
        ),
        throwsA(isA<MambaRegistryError>()),
      );
    });

    test('rejects an accessor leaf name outside the shared name form', () {
      expect(
        () => CommandRegistry.create(
          'tool',
          'Tool command.',
          accessors: [
            AccessorListOption('config', [
              AccessorListOption('bad.name', [AccessorStringOption('value')]),
            ]),
          ],
        ).applicableAccessors,
        throwsA(isA<MambaRegistryError>()),
      );
    });

    test('rejects a declaration claiming a reserved spelling', () {
      expect(
        () => CommandRegistry.create(
          'tool',
          'Tool command.',
          flags: [BooleanFlag('help')],
        ),
        throwsA(isA<MambaRegistryError>()),
      );
      expect(
        () => CommandRegistry.create(
          'tool',
          'Tool command.',
          flags: [BooleanFlag('force', short: 'h')],
        ),
        throwsA(isA<MambaRegistryError>()),
      );
      expect(
        () => CommandRegistry.create(
          'tool',
          'Tool command.',
          options: [IntOption('version')],
        ),
        throwsA(isA<MambaRegistryError>()),
      );
      expect(
        () => CommandRegistry.create(
          'tool',
          'Tool command.',
          options: [StringOption('output', short: 'v')],
        ),
        throwsA(isA<MambaRegistryError>()),
      );
    });

    test('rejects reserved controls in descendants and accessor roots', () {
      for (final short in ['h', 'v']) {
        expect(
          () => CommandRegistry.create(
            'tool',
            'Tool.',
            commands: [
              TestGroupCommand(
                'group',
                [TestCommand('run', 'Run.')],
                'Group.',
                propagatedFlags: [CountFlag('debug', short: short)],
              ),
            ],
          ),
          throwsA(isA<MambaRegistryError>()),
        );
      }
      for (final name in ['help', 'version']) {
        expect(
          () => CommandRegistry.create(
            'tool',
            'Tool.',
            accessors: [
              AccessorListOption(name, [AccessorStringOption('value')]),
            ],
          ),
          throwsA(isA<MambaRegistryError>()),
        );
      }
    });

    test('accepts prepared flag declarations', () {
      expect(
        () => CommandRegistry.create(
          'tool',
          'Tool command.',
          flags: [MambaPreparedFlags.verbose, MambaPreparedFlags.dryRun],
        ),
        returnsNormally,
      );
    });

    test(
      'rejects two applicable inputs answering to the same short spelling',
      () {
        expect(
          () => CommandRegistry.create(
            'tool',
            'Tool command.',
            commands: [
              TestGroupCommand(
                'group',
                [
                  TestCommand(
                    'run',
                    'Run command.',
                    flags: [BooleanFlag('local', short: 'x')],
                  ),
                ],
                'Group command.',
                propagatedFlags: [BooleanFlag('inherited', short: 'x')],
              ),
            ],
          ).commandRegistries.single.commandRegistries,
          throwsA(isA<MambaRegistryError>()),
        );
      },
    );

    test(
      'keeps a local declaration that overrides a propagated one by name',
      () {
        final registry = CommandRegistry.create(
          'tool',
          'Tool command.',
          commands: [
            TestGroupCommand(
              'group',
              [
                TestCommand(
                  'run',
                  'Run command.',
                  flags: [BooleanFlag('inherited', short: 'l')],
                ),
              ],
              'Group command.',
              propagatedFlags: [BooleanFlag('inherited', short: 'i')],
            ),
          ],
        ).commandRegistries.single.commandRegistries.single;

        expect(
          registry.applicableFlags.where((flag) => flag.name == 'inherited'),
          hasLength(1),
        );
        expect(
          registry.applicableFlags
              .singleWhere((flag) => flag.name == 'inherited')
              .short,
          'l',
        );
      },
    );

    test('rejects invalid propagated input declarations', () {
      expect(
        () => CommandRegistry.create(
          'tool',
          'Tool command.',
          commands: [
            TestGroupCommand(
              'group',
              [TestCommand('run', 'Run command.')],
              'Group command.',
              propagatedFlags: [BooleanFlag('bad!')],
            ),
          ],
        ).commandRegistries,
        throwsA(isA<MambaRegistryError>()),
      );
      expect(
        () => CommandRegistry.create(
          'tool',
          'Tool command.',
          commands: [
            TestGroupCommand(
              'group',
              [TestCommand('run', 'Run command.')],
              'Group command.',
              propagatedOptions: [IntOption('count', range: (min: 10, max: 1))],
            ),
          ],
        ).commandRegistries,
        throwsA(isA<MambaRegistryError>()),
      );
    });
  });
}

const _groupNames = ['one', 'two', 'three', 'four', 'five'];

enum _AliasViolation {
  duplicateOnCommand,
  duplicateAcrossCommands,
  sameAsCommand,
  empty,
}

Command _nestedCommandWithAliasViolation(int depth, _AliasViolation violation) {
  final groupNames = _groupNames.take(depth).toList();
  final command = switch (violation) {
    _AliasViolation.duplicateAcrossCommands => TestGroupCommand(
      groupNames.last,
      [
        TestCommand('first', 'First.', aliases: const [Alias('shared')]),
        TestCommand('second', 'Second.', aliases: const [Alias('shared')]),
      ],
      'Group.',
      aliases: [Alias('group-alias-${groupNames.last}')],
    ),
    _AliasViolation.duplicateOnCommand => TestGroupCommand(
      groupNames.last,
      [
        TestCommand(
          'leaf',
          'Leaf.',
          aliases: const [Alias('leaf-alias'), Alias('leaf-alias')],
        ),
      ],
      'Group.',
      aliases: [Alias('group-alias-${groupNames.last}')],
    ),
    _AliasViolation.sameAsCommand => TestGroupCommand(
      groupNames.last,
      [
        TestCommand('leaf', 'Leaf.', aliases: const [Alias('leaf')]),
      ],
      'Group.',
      aliases: [Alias('group-alias-${groupNames.last}')],
    ),
    _AliasViolation.empty => TestGroupCommand(
      groupNames.last,
      [TestCommand('leaf', 'Leaf.', aliases: const [])],
      'Group.',
      aliases: [Alias('group-alias-${groupNames.last}')],
    ),
  };

  var nested = command;
  for (var index = depth - 2; index >= 0; index--) {
    nested = TestGroupCommand(
      groupNames[index],
      [nested],
      'Group.',
      aliases: [Alias('group-alias-${groupNames[index]}')],
    );
  }
  return nested;
}
