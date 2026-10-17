import 'package:chalkdart/chalkstrings.dart';
import 'package:mamba/command.dart';
import 'package:mamba/help_formatter.dart';
import 'package:mamba/registry.dart';
import 'package:test/test.dart';

import 'fixtures.dart';

void main() {
  group('command aliases', () {
    test(
      'documents current and deprecated aliases at parent and selected scope',
      () {
        final registry = CommandRegistry.create(
          'tool',
          'Tool.',
          commands: [
            TestGroupCommand(
              'remote',
              [
                TestCommand(
                  'add',
                  'Add.',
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
        final formatter = MambaHelpFormatter(
          presentation: HelpPresentation(color: false),
        );
        expect(
          formatter.format(registry),
          contains('remote (aliases: r, old-remote (deprecated))'),
        );
        final group = formatter.format(registry.descendant(['remote']));
        expect(group, contains('Aliases: r, old-remote (deprecated)'));
        expect(group, contains('add (aliases: a, old-add (deprecated))'));
        final leaf = formatter.format(registry.descendant(['remote', 'add']));
        expect(leaf, contains('tool remote add'));
        expect(leaf, contains('Aliases: a, old-add (deprecated)'));
        final colored = MambaHelpFormatter().format(registry);
        expect(stripAnsi(colored), formatter.format(registry));
      },
    );
  });
  group('help presentation', () {
    test('preserves indented examples and authored blank lines', () {
      final output =
          MambaHelpFormatter(
            presentation: HelpPresentation(color: false, width: 20),
          ).format(
            CommandRegistry.create(
              'tool',
              'A tool.',
              longDescription: 'Example:\n\n    tool --name "two  words"\n\nFollowing prose wraps here.',
            ),
          );
      expect(
        output,
        contains(
          'Example:\n\n    tool --name "two  words"\n\nFollowing prose\nwraps here.',
        ),
      );
    });
    test(
      'color has identical visible layout and ignores global Chalk level',
      () {
        final registry = CommandRegistry.create(
          'tool',
          'A tool.',
          longDescription: 'Alpha beta gamma delta epsilon.',
          pairedOptions: [
            PairedOptions<String>([
              PairStringOption('user'),
              PairStringOption('password'),
            ]),
          ],
        );
        final oldLevel = chalk.level;
        try {
          chalk.level = 0;
          final plain = MambaHelpFormatter(
            presentation: HelpPresentation(color: false, width: 24),
          ).format(registry);
          final colored = MambaHelpFormatter(
            presentation: HelpPresentation(color: true, width: 24),
          ).format(registry);
          expect(colored, contains('\x1b['));
          expect(stripAnsi(colored), plain);
          expect(chalk.level, 0);
          expect(plain, contains('[ --user USER & --password PASSWORD ]'));
        } finally {
          chalk.level = oldLevel;
        }
      },
    );

    test('rejects nonpositive widths and never splits long prose tokens', () {
      expect(() => HelpPresentation(width: 0), throwsArgumentError);
      expect(() => HelpPresentation(width: -10), throwsArgumentError);
      final output =
          MambaHelpFormatter(
            presentation: HelpPresentation(color: false, width: 10),
          ).format(
            CommandRegistry.create(
              'tool',
              'A tool.',
              longDescription: 'https://example.com/a-long-path next',
            ),
          );
      expect(output, contains('https://example.com/a-long-path\nnext'));
    });
    test('wraps prose while preserving grammar and authored structure', () {
      final registry = CommandRegistry.create(
        'tool',
        'A tool.',
        longDescription:
            'Alpha beta gamma delta epsilon.\n\n'
            '- Keep these words together in a readable list.\n'
            '```sh\n  tool --very-long-option-name value\n```',
        options: [
          StringOption(
            'very-long-option-name',
            description: 'Write output to a chosen destination.',
          ),
        ],
      );
      final narrow = MambaHelpFormatter(
        presentation: HelpPresentation(color: false, width: 24),
      ).format(registry);
      final wide = MambaHelpFormatter(
        presentation: HelpPresentation(color: false, width: 100),
      ).format(registry);
      expect(narrow, contains('Alpha beta gamma delta\nepsilon.\n\n'));
      expect(
        narrow,
        contains('- Keep these words\n  together in a readable\n  list.'),
      );
      expect(
        narrow,
        contains('```sh\n  tool --very-long-option-name value\n```'),
      );
      expect(
        narrow,
        contains(
          '[ --very-long-option-name VERY_LONG_OPTION_NAME ]\n  Write output to a\n  chosen destination.',
        ),
      );
      expect(wide, contains('Alpha beta gamma delta epsilon.'));
      expect(
        wide,
        contains(
          '[ --very-long-option-name VERY_LONG_OPTION_NAME ] Write output to a chosen destination.',
        ),
      );
    });
    test('plain help preserves grammar without ANSI fragments', () {
      final formatter = MambaHelpFormatter(
        presentation: HelpPresentation(color: false, width: 80),
      );
      final output = formatter.format(
        CommandRegistry.create(
          'tool',
          'A tool.',
          options: [StringOption.required('output')],
        ),
      );
      expect(output, isNot(contains('\x1b')));
      expect(output, contains('< --output OUTPUT >'));
      expect(formatter.formatIntoRequiredString('value').string, '< value >');
    });
  });
  test('restores styled command and long-description output', () {
    final registry = CommandRegistry.create(
      'tool',
      'Tool command.',
      longDescription: 'A longer description.',
    );

    final lines = MambaHelpFormatter().format(registry).split('\n');

    expect(lines[0], MambaColors.primary("tool  'Tool command.'"));
    expect(lines[1], isEmpty);
    expect(lines[2], MambaColors.mid('-' * 10));
    expect(lines[3], MambaColors.primary('A longer description.'));
    expect(lines[4], MambaColors.mid('-' * 10));
    expect(stripAnsi(lines.join('\n')), contains('Flags'));
    expect('styled'.red, isNot('styled'));
  });

  group('formatted grammar fragments', () {
    test('wraps required and optional values', () {
      expect(RequiredString('value').string, '< value >');
      expect(() => OptionalString('[value]'.red), throwsFormatException);
      expect(
        RequiredString('value'.red),
        FormattedString('< ${'value'.red} >'),
      );
      expect(
        OptionalString('value'.red),
        FormattedString('[ ${'value'.red} ]'),
      );
    });

    test('joins paired, alternative, and selectable members', () {
      expect(
        PairString('--user', ['--password']),
        FormattedString(MambaColors.bright('--user & --password')),
      );
      expect(
        OrString('--json', ['--yaml']),
        FormattedString(MambaColors.mid('--json|--yaml')),
      );
      expect(
        SelectionString('--host', ['--port']),
        FormattedString(MambaColors.mid('--host * --port')),
      );
    });
  });

  test('rejects a required string that would break the usage line', () {
    expect(
      () => MambaHelpFormatter().formatIntoRequiredString('a < b'),
      throwsFormatException,
    );
  });

  test('renders a paired group whose members take choices', () {
    final help = stripAnsi(
      MambaHelpFormatter().format(
        CommandRegistry.create(
          'tool',
          'Tool command.',
          pairedOptions: [
            PairedOptions<_OutputFormat>([
              PairChoiceOption<_OutputFormat>(
                'format',
                choices: _OutputFormat.values,
              ),
            ]),
          ],
        ),
      ),
    );

    expect(help, contains('[ --format (json|yaml) ]'));
  });

  test('turns a camelCase option name into an upper-case placeholder', () {
    final help = stripAnsi(
      MambaHelpFormatter().format(
        CommandRegistry.create(
          'tool',
          'Tool command.',
          options: [IntOption('retryLimit')],
        ),
      ),
    );

    expect(help, contains('RETRY_LIMIT'));
  });

  test('renders current flag and option variants', () {
    final registry = CommandRegistry.create(
      'tool',
      'Tool command.',
      flags: [
        BooleanFlag('color', short: 'c', negatable: true),
        CountFlag('verbose', short: 'V'),
      ],
      options: [
        IntOption.required('count'),
        ChoiceOption.withDefault(
          'format',
          choices: _OutputFormat.values,
          defaultValue: _OutputFormat.json,
        ),
        RepeatableChoiceOption('tag', _Tag.values, short: 't', unique: true),
      ],
    );

    final help = stripAnsi(MambaHelpFormatter().format(registry));

    expect(help, contains('[ -c|--color|--no-color ]'));
    expect(help, contains('[ -V|--verbose ]'));
    expect(help, contains('< --count COUNT >'));
    expect(help, contains('[ --format (json|yaml) ]'));
    expect(help, contains('[ (-t|--tag (release|preview))+ ]'));
  });

  test('renders positional cardinality and variadic arguments', () {
    final registry = CommandRegistry.create(
      'tool',
      'Tool command.',
      mandatoryPositionals: [
        ChoicePositional<_Mode>('mode', choices: _Mode.values),
        RepeatedChoicePositional<_Mode>('modes', choices: _Mode.values, max: 2),
      ],
      discretionaryPositionals: [
        RepeatedStringPositional.optional('files', max: 2),
      ],
      variadic: NormalVariadic(
        description: 'Forward arguments to the child process.',
      ),
    );

    final help = stripAnsi(MambaHelpFormatter().format(registry));

    expect(
      help,
      startsWith(
        'tool < auto|always > < (auto|always){1,2} > '
        '[ files{1,2} ] -- ...',
      ),
    );
    expect(
      help,
      contains('Arguments\n\n-- ... Forward arguments to the child process.'),
    );
  });

  test('renders choice variadics without implying repetition', () {
    final registry = CommandRegistry.create(
      'tool',
      'Tool command.',
      variadic: ChoiceVariadic<_OutputFormat>(choices: _OutputFormat.values),
    );

    final help = stripAnsi(MambaHelpFormatter().format(registry));

    expect(help, startsWith('tool -- (json|yaml)'));
    expect(help, isNot(contains('Arguments')));
  });

  test('renders paired and selected option semantics', () {
    final user = PairStringOption('user');
    final password = PairStringOption('password');
    final json = PairStringOption('json');
    final yaml = PairStringOption('yaml');
    final host = PairStringOption('host');
    final port = PairIntOption('port');
    final registry = CommandRegistry.create(
      'tool',
      'Tool command.',
      pairedOptions: [
        PairedOptions<String>.required([
          user,
          password,
        ], description: 'Login credentials.'),
      ],
      selectedOptions: [
        SelectedOptions<String>(
          [json, yaml],
          description: 'One output format.',
          single: true,
        ),
        SelectedOptions<Object>.required([
          host,
          port,
        ], description: 'At least one endpoint setting.'),
      ],
    );

    final help = stripAnsi(MambaHelpFormatter().format(registry));

    expect(help, contains('< --user USER & --password PASSWORD >'));
    expect(help, contains('Login credentials.'));
    expect(help, contains('[ --json JSON|--yaml YAML ]'));
    expect(help, contains('One output format.'));
    expect(help, contains('< --host HOST * --port PORT >'));
    expect(help, contains('At least one endpoint setting.'));
  });

  group('accessor flags', () {
    test('renders nested, required, and choice leaves', () {
      final registry = CommandRegistry.create(
        'tool',
        'Tool command.',
        accessors: [
          AccessorListOption('server', [
            AccessorStringOption.required('host', description: 'Server host.'),
            AccessorListOption('output', [
              AccessorChoiceOption<_OutputFormat>(
                'format',
                choices: _OutputFormat.values,
                description: 'Output format.',
              ),
            ]),
          ]),
        ],
      );

      final help = stripAnsi(MambaHelpFormatter().format(registry));

      expect(help, contains('Accessor flags'));
      expect(help, contains('< --server.host SERVER_HOST >'));
      expect(help, contains('Server host.'));
      expect(help, contains('[ --server.output.format (json|yaml) ]'));
    });

    test('hides every descendant of a hidden accessor list', () {
      final registry = CommandRegistry.create(
        'tool',
        'Tool command.',
        accessors: [
          AccessorListOption('public', [
            AccessorStringOption('value', description: 'Visible value.'),
          ]),
          AccessorListOption('internal', [
            AccessorListOption('credentials', [
              AccessorStringOption('token', description: 'Secret token.'),
            ]),
          ], hidden: true),
        ],
      );

      final help = stripAnsi(MambaHelpFormatter().format(registry));

      expect(help, contains('--public.value PUBLIC_VALUE'));
      expect(help, isNot(contains('internal')));
      expect(help, isNot(contains('Secret token.')));
    });
  });

  test('omits hidden flags and options', () {
    final registry = CommandRegistry.create(
      'tool',
      'Tool command.',
      flags: [BooleanFlag('debug', description: 'Debug output.', hidden: true)],
      options: [
        StringOption('secret', description: 'Internal value.', hidden: true),
        RepeatableIntOption(
          'internal-port',
          description: 'Internal port.',
          hidden: true,
        ),
      ],
    );

    final help = stripAnsi(MambaHelpFormatter().format(registry));

    expect(help, isNot(contains('debug')));
    expect(help, isNot(contains('secret')));
    expect(help, isNot(contains('internal-port')));
  });

  test('separates every visible section', () {
    final help = stripAnsi(
      MambaHelpFormatter().format(
        CommandRegistry.create(
          'tool',
          'A tool.',
          options: [StringOption('name')],
          commands: [_LeafCommand()],
        ),
      ),
    );

    expect(help, contains('Options\n\n[ --name NAME ]'));
    expect(help, isNot(contains('Options\nCommands')));
  });

  test('renders child commands and separates every visible entry', () {
    final registry = CommandRegistry.create(
      'tool',
      'Tool command.',
      flags: [BooleanFlag('verbose', description: 'Show details.')],
      commands: [
        _HelpCommand('config', 'Configure the tool.'),
        _HelpCommand('run', 'Run the tool.'),
      ],
    );
    final lines = MambaHelpFormatter().format(registry).split('\n');
    final verboseIndex = lines.indexWhere(
      (line) => stripAnsi(line).contains('--verbose'),
    );

    expect(verboseIndex, isNonNegative);
    expect(
      lines[verboseIndex + 1],
      MambaColors.black('_' * stripAnsi(lines[verboseIndex]).length),
    );
    expect(stripAnsi(lines.join('\n')), contains('Commands'));
    expect(stripAnsi(lines.join('\n')), contains('config Configure the tool.'));
    expect(stripAnsi(lines.join('\n')), contains('run Run the tool.'));
  });
}

enum _OutputFormat { json, yaml }

enum _Tag { release, preview }

enum _Mode { auto, always }

final class _LeafCommand extends Command {
  @override
  String get name => 'leaf';

  @override
  String get shortDescription => 'A leaf.';

  @override
  String run(ValueOf valueOf, List<String> args) => '';
}

final class _HelpCommand extends Command {
  new(this.name, this.shortDescription);

  @override
  final String name;

  @override
  final String shortDescription;

  @override
  String run(ValueOf valueOf, List<String> args) => '';
}
