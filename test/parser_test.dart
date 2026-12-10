import 'package:mamba/prepared_flags.dart';
import 'package:mamba/command.dart';
import 'package:mamba/errors.dart';
import 'package:mamba/parser.dart';
import 'package:mamba/registry.dart';
import 'package:test/test.dart';

import 'fixtures.dart' show TestCommand, TestGroupCommand;

enum Format { text, json }

enum DiagnosticFormat implements MambaEnumValue {
  sourceText('plain-text'),
  sourceJson('wire-json');

  const new(this.value);

  @override
  final String value;
}

Parser parser({
  List<Flag<Object?>>? flags,
  List<Option<Object?>>? options,
  List<MandatoryPositional<Object?>>? mandatory,
  List<DiscretionaryPositional<Object?>>? discretionary,
  List<AccessorListOption>? accessors,
  List<PairedOptionsDefinition>? paired,
  List<SelectedOptions>? selectedOptions,
  Map<String, List<String>>? conflicts,
  Variadic? variadic,
  List<Command>? commands,
}) => Parser(
  CommandRegistry.create(
    'tool',
    'Test tool.',
    flags: flags,
    options: options,
    mandatoryPositionals: mandatory,
    discretionaryPositionals: discretionary,
    accessors: accessors,
    pairedOptions: paired,
    selectedOptions: selectedOptions,
    conflicts: conflicts,
    variadic: variadic,
    commands: commands,
  ),
);

final _buildFile = NormalPositional('file');

final _trace = BooleanFlag('trace', short: 't');
final _force = BooleanFlag('force', short: 'f');
final _quiet = BooleanFlag('quiet', short: 'q', hidden: true);
final _level = CountFlag('level', short: 'l');
final _output = StringOption('output', short: 'o');
final _plain = StringOption('plain');
final _tags = RepeatableStringOption('tag');
final _pair = PairedOptions<String>([
  PairStringOption('host'),
  PairStringOption('port'),
]);
final _selected = SelectedOptions<String>([
  PairStringOption('format'),
  PairStringOption('output-file'),
]);
final _database = AccessorListOption('database', [AccessorStringOption('dsn')]);

final class _BuildCommand extends Command {
  new()
    : super(
        aliases: const [Alias('bld'), Alias('co')],
        mandatoryPositionals: [_buildFile],
      );

  @override
  String get name => 'build';

  @override
  String get shortDescription => 'Build the project.';

  @override
  String run(ValueOf valueOf, List<String> args) => '';
}

final class _BuildAllCommand extends Command {
  @override
  String get name => 'build-all';

  @override
  String get shortDescription => 'Build every package.';

  @override
  String run(ValueOf valueOf, List<String> args) => '';
}

final class _AddCommand extends Command {
  @override
  String get name => 'add';

  @override
  String get shortDescription => 'Add a remote.';

  @override
  String run(ValueOf valueOf, List<String> args) => '';
}

final class _RemoteGroup extends GroupCommand {
  new() : super([_AddCommand()]);

  @override
  String get name => 'remote';

  @override
  String get shortDescription => 'Manage remotes.';
}

final class _GitGroup extends GroupCommand {
  new() : super([_RemoteGroup()]);

  @override
  String get name => 'git';

  @override
  String get shortDescription => 'Manage source changes.';
}

/// Reads the message a parse of [args] is rejected with.
String rejectionOf(List<String> args) {
  try {
    parser(commands: [_BuildCommand(), _BuildAllCommand(), _GitGroup()])
        .parse(args);
  } on MambaParseException catch (error) {
    return error.message;
  }
  fail('${args.join(' ')} was accepted but should have been rejected.');
}

void main() {
  group('input diagnostics', () {
    test('nested conversion and regex failures identify dotted leaves', () {
      final port = AccessorIntOption('port');
      final ratio = AccessorDoubleOption('ratio', range: (min: 0, max: 1));
      final label = AccessorStringOption('label', regex: RegExp('[a-z]+'));
      final format = AccessorChoiceOption(
        'format',
        choices: DiagnosticFormat.values,
      );
      final subject = parser(
        accessors: [
          AccessorListOption('server', [
            AccessorListOption('connection', [port, ratio, label, format]),
          ]),
        ],
      );
      for (final entry in {
        'port': 'not-a-number',
        'ratio': '2',
        'label': '123',
        'format': 'unknown',
      }.entries) {
        expect(
          () => subject.parse([
            '--server.connection.${entry.key}=${entry.value}',
          ]),
          throwsA(
            isA<MambaParseException>().having(
              (error) => error.message,
              'message',
              contains('--server.connection.${entry.key}'),
            ),
          ),
        );
      }
    });

    test(
      'short and repeated numeric conversions use their long input identity',
      () {
        final count = IntOption('count', short: 'c');
        final ratios = RepeatableDoubleOption('ratio');
        for (final argv in [
          ['-c=bad'],
          ['--ratio=bad'],
        ]) {
          expect(
            () => parser(options: [count, ratios]).parse(argv),
            throwsA(
              isA<MambaParseException>().having(
                (error) => error.message,
                'message',
                allOf(
                  contains(argv.first.startsWith('-c') ? '--count' : '--ratio'),
                  isNot(contains('bad')),
                ),
              ),
            ),
          );
        }
      },
    );

    test(
      'positional choices identify the positional rather than an option',
      () {
        final format = ChoicePositional(
          'format',
          choices: DiagnosticFormat.values,
        );
        expect(
          () => parser(mandatory: [format]).parse(['unknown']),
          throwsA(
            isA<MambaParseException>().having(
              (error) => error.message,
              'message',
              'Invalid choice for format. Choose from: plain-text, wire-json.',
            ),
          ),
        );
      },
    );

    test(
      'trailing choices offer declared spellings without echoing rejected text',
      () {
        expect(
          () =>
              parser(variadic: ChoiceVariadic(choices: DiagnosticFormat.values))
                  .parse(['--', 'private-rejected-value']),
          throwsA(
            isA<MambaParseException>().having(
              (error) => error.message,
              'message',
              'Invalid choice for trailing argument. Choose from: plain-text, wire-json.',
            ),
          ),
        );
      },
    );

    test('grouped and repeated choices offer only their offered spellings', () {
      final repeated = RepeatableChoiceOption(
        'format',
        DiagnosticFormat.values,
      );
      final grouped = PairChoiceOption(
        'format',
        choices: DiagnosticFormat.values,
      );
      final subjects = [
        parser(options: [repeated]),
        parser(
          paired: [
            PairedOptions([grouped]),
          ],
        ),
        parser(
          selectedOptions: [
            SelectedOptions([grouped]),
          ],
        ),
      ];
      for (final subject in subjects) {
        expect(
          () => subject.parse(['--format=sourceJson']),
          throwsA(
            isA<MambaParseException>().having(
              (error) => error.message,
              'message',
              'Invalid choice for --format. Choose from: plain-text, wire-json.',
            ),
          ),
        );
      }
    });

    test('invalid choices offer exact declared enum spellings', () {
      final format = ChoiceOption('format', choices: DiagnosticFormat.values);
      expect(
        () => parser(options: [format]).parse(['--format=sourceText']),
        throwsA(
          isA<MambaParseException>().having(
            (error) => error.message,
            'message',
            'Invalid choice for --format. Choose from: plain-text, wire-json.',
          ),
        ),
      );
    });
  });

  group('pre-group propagated inputs', () {
    test(
      'sibling arities are ambiguous independently of validation and order',
      () {
        final left = TestGroupCommand(
          'left',
          [],
          'Left.',
          propagatedFlags: [BooleanFlag('input', short: 'i')],
          mandatoryPositionals: [
            NormalPositional('word', regex: RegExp('never')),
          ],
        );
        final right = TestGroupCommand(
          'right',
          [],
          'Right.',
          propagatedOptions: [IntOption('input', short: 'i')],
        );
        for (final commands in [
          [left, right],
          [right, left],
        ]) {
          final subject = parser(commands: commands);
          for (final spelling in ['--input', '-i']) {
            expect(
              () => subject.parse([spelling, 'left', 'right']),
              throwsA(
                isA<MambaParseException>().having(
                  (error) => error.message,
                  'guidance',
                  contains('Name the group first'),
                ),
              ),
            );
          }
          expect(
            subject.resolveCommandPath(['left', '--input', 'anything']).path,
            ['left'],
          );
        }
      },
    );

    test('selected aliases preserve value tokens and diagnostic metadata', () {
      final label = StringOption('label');
      final subject = parser(
        commands: [
          TestGroupCommand(
            'group',
            [
              TestCommand(
                'run',
                'Run.',
                aliases: const [Alias('old-run', deprecated: true)],
              ),
            ],
            'Group.',
            aliases: const [Alias('old-group', deprecated: true)],
            propagatedOptions: [label],
          ),
        ],
      );
      final argv = ['--label', 'old-group', 'old-group', 'old-run'];
      final resolution = subject.resolveCommandPath(argv);
      expect(resolution.path, ['group', 'run']);
      expect(resolution.tokenIndices, {2, 3});
      expect(resolution.valueTokenIndices, {1});
      expect(resolution.selectedTokens.map((token) => token.spelling), [
        'old-group',
        'old-run',
      ]);
      expect(
        resolution.selectedTokens.map((token) => token.alias?.deprecated),
        [true, true],
      );
      expect(
        resolution.tokenIndices.intersection(resolution.valueTokenIndices),
        isEmpty,
      );
      expect(() => resolution.valueTokenIndices.add(2), throwsUnsupportedError);
      expect(subject.parse(argv).$2(label), 'old-group');
      expect(
        () => subject.parse(['--label', 'old-group']),
        throwsA(isA<MambaParseException>()),
      );
    });

    test('leading propagated flag and negative numeric positionals retain ownership', () {
      final trace = BooleanFlag('trace');
      const count = IntPositional('count');
      const ratio = DoublePositional('ratio');
      final subject = parser(
        commands: [
          TestGroupCommand(
            'group',
            [
              TestCommand('run', 'Run.', mandatoryPositionals: [count, ratio]),
            ],
            'Group.',
            propagatedFlags: [trace],
          ),
        ],
      );
      final result = subject.parse(['--trace', 'group', 'run', '-7', '-0.25']);
      expect(result.$1, ['group', 'run']);
      expect(result.$2(trace), isTrue);
      expect(result.$2(count), -7);
      expect(result.$2(ratio), -0.25);
    });

    test('numeric structure selects groups without consulting ranges', () {
      for (final minimum in [-10, 10]) {
        final subject = parser(
          commands: [
            TestGroupCommand(
              'left',
              [],
              'Left.',
              propagatedFlags: [BooleanFlag('input')],
            ),
            TestGroupCommand(
              'right',
              [],
              'Right.',
              propagatedOptions: [
                IntOption('input', range: (min: minimum, max: minimum + 1)),
              ],
            ),
          ],
        );
        expect(subject.resolveCommandPath(['--input', 'left', 'right']).path, [
          'right',
        ]);
      }
    });
  });

  group('command-first local inputs', () {
    test('ancestor locals never apply to descendants but root and propagated inputs do', () {
      final local = BooleanFlag('local');
      final shared = StringOption('shared');
      final root = BooleanFlag('global');
      final subject = parser(
        flags: [root],
        commands: [
          TestGroupCommand(
            'group',
            [
              TestCommand('run', 'Run.', aliases: const [Alias('r')]),
            ],
            'Group.',
            flags: [local],
            propagatedOptions: [shared],
          ),
        ],
      );
      for (final argv in [
        ['group', '--local', 'run'],
        ['group', 'run', '--local'],
      ]) {
        expect(() => subject.parse(argv), throwsA(isA<MambaParseException>()));
      }
      final result = subject.parse([
        '--global',
        'group',
        '--shared',
        'run',
        'r',
      ]);
      expect(result.$1, ['group', 'run']);
      expect(result.$2(shared), 'run');
      expect(result.$2(root), isTrue);
      expect(subject.parse(['group', '--help', 'run']).$1, ['group']);
      expect(subject.parse(['group', '--', 'run', '--local']).$1, ['group']);
    });

    test(
      'failed numeric validation cannot transfer an owned value to a command',
      () {
        final number = IntOption('number');
        final subject = parser(
          options: [number],
          commands: [TestCommand('run', 'Run.')],
        );
        expect(subject.registryForArguments(['--number', 'run']).name, 'tool');
        expect(
          () => subject.parse(['--number', 'run']),
          throwsA(isA<MambaParseException>()),
        );
      },
    );
    test('future leaf inputs cannot precede their explicit command or own it as a value', () {
      final label = StringOption('label', short: 's');
      final subject = parser(
        commands: [
          TestCommand('run', 'Run.', options: [label]),
        ],
      );
      for (final argv in [
        ['--label=value', 'run'],
        ['--label', 'run'],
        ['-s', 'run'],
      ]) {
        expect(
          () => subject.parse(argv),
          throwsA(isA<MambaParseException>()),
          reason: '$argv',
        );
      }
      expect(subject.parse(['run', '--label', 'value']).$2(label), 'value');
    });
  });
  group('consistent separate option values', () {
    test('final bundled options own separate command-shaped values', () {
      final value = StringOption('value', short: 's');
      final subject = parser(
        flags: [_trace, _level],
        options: [value],
        commands: [_BuildAllCommand()],
      );
      final result = subject.parse(['-tls', 'build-all']);
      expect(result.$1, isEmpty);
      expect(result.$2(value), 'build-all');
      expect(result.$2(_trace), isTrue);
      expect(result.$2(_level), 1);
    });
    test(
      'recognized spellings bundles and controls require literal equals supply',
      () {
        final value = StringOption('value', short: 's');
        final cache = BooleanFlag('cache', short: 'c', negatable: true);
        final subject = parser(options: [value], flags: [cache, _trace]);
        for (final token in [
          '--cache',
          '--no-cache',
          '-ct',
          '-ch',
          '--help',
          '--version',
          '-h',
          '-v',
          '--',
          '--value=other',
        ]) {
          expect(
            () => subject.parse(['--value', token]),
            throwsA(isA<MambaParseException>()),
            reason: token,
          );
          expect(subject.parse(['--value=$token']).$2(value), token);
        }
        expect(subject.parse(['-tcs=a=b']).$2(value), 'a=b');
        expect(subject.parse(['-tcs=']).$2(value), '');
      },
    );

    test('unrecognized dash-leading strings are values, not controls', () {
      final value = StringOption('value', short: 's');
      final subject = parser(options: [value]);
      expect(subject.parse(['--value', '-whatever']).$2(value), '-whatever');
      expect(subject.parse(['-s', '--unknown=x=y']).$2(value), '--unknown=x=y');
    });
  });

  group('shared supply characterization', () {
    test(
      'resolution and parsing preserve command-shaped values and first equals',
      () {
        final label = StringOption('label', short: 's');
        final subject = parser(
          options: [label],
          commands: [TestCommand('command', 'A command.')],
        );
        final separate = subject.parse(['--label', 'command']);
        expect(separate.$1, isEmpty);
        expect(separate.$2(label), 'command');
        expect(subject.parse(['-s=a=b']).$2(label), 'a=b');
        expect(subject.parse(['--label=']).$2(label), '');
      },
    );

    test(
      'flags counts accessors negatives controls and delimiter keep ownership',
      () {
        final count = CountFlag('count', short: 'c');
        final cache = BooleanFlag('cache', short: 'C', negatable: true);
        final number = IntOption('number', short: 'n');
        final leaf = AccessorStringOption('leaf');
        final subject = parser(
          flags: [count, cache],
          options: [number],
          accessors: [
            AccessorListOption('config', [leaf]),
          ],
        );
        // Exercise both polarities separately: explicit opposites now conflict.
        expect(subject.parse(['-ccC']).$2(cache), isTrue);
        expect(
          () => subject.parse(['-ccC', '--no-cache']),
          throwsA(isA<MambaParseException>()),
        );
        final result = subject.parse([
          '-cc',
          '--no-cache',
          '-n',
          '-12',
          '--config.leaf=a=b',
          '--',
          '--help',
        ]);
        expect(result.$2(count), 2);
        expect(result.$2(cache), isFalse);
        expect(result.$2(number), -12);
        expect(result.$2(leaf), 'a=b');
        expect(result.$3, ['--help']);
        expect(result.help, isFalse);
        expect(subject.parse(['-ch']).help, isTrue);
      },
    );

    test('compact supply and options before the final bundle member remain rejected', () {
      final subject = parser(flags: [_trace], options: [_output]);
      expect(
        () => subject.parse(['-ot', 'value']),
        throwsA(isA<MambaParseException>()),
      );
      expect(
        () => subject.parse(['-ovalue']),
        throwsA(isA<MambaParseException>()),
      );
      expect(subject.parse(['-to=value']).$2(_output), 'value');
    });
  });
  group('negatable flag occurrences', () {
    test(
      'literal negative flag is true and generates no additional spelling',
      () {
        final literal = BooleanFlag('no-cache');
        final p = parser(flags: [literal]);
        expect(p.parse(['--no-cache']).$2(literal), isTrue);
        expect(
          () => p.parse(['--no-no-cache']),
          throwsA(isA<MambaParseException>()),
        );
      },
    );

    test('repeated polarities and defaults do not conflict', () {
      final cache = BooleanFlag(
        'cache',
        short: 'c',
        negatable: true,
        defaultValue: true,
      );
      final p = parser(flags: [cache]);
      expect(p.parse([]).$2(cache), isTrue);
      expect(p.parse(['--no-cache', '--no-cache']).$2(cache), isFalse);
      expect(p.parse(['--cache', '-cc']).$2(cache), isTrue);
    });

    test(
      'ordinary conflicts apply to either explicit polarity, not defaults',
      () {
        final cache = BooleanFlag('cache', negatable: true, defaultValue: true);
        final quiet = BooleanFlag('quiet');
        final graph = {
          'cache': ['quiet'],
        };
        final p = parser(flags: [cache, quiet], conflicts: graph);
        expect(p.parse(['--quiet']).$2(cache), isTrue);
        for (final polarity in ['--cache', '--no-cache']) {
          expect(
            () => p.parse([polarity, '--quiet']),
            throwsA(isA<MambaParseException>()),
          );
        }
        expect(graph, {
          'cache': ['quiet'],
        });
      },
    );

    test('propagated overrides enforce polarity and retain handle values', () {
      final parent = BooleanFlag('cache', short: 'c', negatable: true);
      final child = BooleanFlag('cache', short: 'k', negatable: true);
      final p = parser(
        commands: [
          TestGroupCommand(
            'group',
            [
              TestCommand('run', 'Run.', flags: [child]),
            ],
            'Group.',
            propagatedFlags: [parent],
          ),
        ],
      );
      final result = p.parse(['group', 'run', '--no-cache']);
      expect(result.$2(parent), isFalse);
      expect(result.$2(child), isFalse);
      expect(
        () => p.parse(['group', '--cache', 'run', '--no-cache']),
        throwsA(isA<MambaParseException>()),
      );
      expect(
        () => p.parse(['group', 'run', '--no-cache', '-k']),
        throwsA(isA<MambaParseException>()),
      );
    });
    test(
      'opposite explicit polarities conflict including aliases and bundles',
      () {
        final cache = BooleanFlag('cache', short: 'c', negatable: true);
        final p = parser(
          flags: [
            cache,
            BooleanFlag('quiet', short: 'q'),
          ],
        );
        for (final args in [
          ['--cache', '--no-cache'],
          ['--no-cache', '--cache'],
          ['-c', '--no-cache'],
          ['--no-cache', '-qc'],
        ]) {
          expect(
            () => p.parse(args),
            throwsA(
              isA<MambaParseException>().having(
                (error) => error.message,
                'polarity conflict',
                contains('conflicts'),
              ),
            ),
            reason: '$args',
          );
        }
      },
    );
  });
  group('whole-value regex validation', () {
    test(
      'whole-value alternatives apply to every regex-bearing input seam',
      () {
        final regex = RegExp('a|ab');
        final repeated = RepeatableStringOption('repeated', regex: regex);
        final leaf = AccessorStringOption('leaf', regex: regex);
        final pair = PairedOptions([PairStringOption('pair', regex: regex)]);
        final selected = SelectedOptions([
          PairStringOption('selected', regex: regex),
        ]);
        final positional = RepeatedStringPositional('values', regex: regex);
        final result =
            parser(
              options: [repeated],
              accessors: [
                AccessorListOption('config', [leaf]),
              ],
              paired: [pair],
              selectedOptions: [selected],
              mandatory: [positional],
              variadic: NormalVariadic(regex: regex),
            ).parse([
              '--repeated=ab',
              '--config.leaf=ab',
              '--pair=ab',
              '--selected=ab',
              'ab',
              '--',
              'ab',
            ]);
        expect(result.$2(repeated), ['ab']);
        expect(result.$2(leaf), 'ab');
        expect(result.$2(pair)['pair'], 'ab');
        expect(result.$2(selected)['selected'], 'ab');
        expect(result.$2(positional), ['ab']);
        expect(result.$3, ['ab']);
      },
    );

    test('preserves all flags without accepting partial newline matches', () {
      final input = StringOption(
        'value',
        regex: RegExp(
          r'^a.*?😀$',
          caseSensitive: false,
          multiLine: true,
          dotAll: true,
          unicode: true,
        ),
      );
      final subject = parser(options: [input]);
      expect(subject.parse(['--value=A\n😀']).$2(input), 'A\n😀');
      for (final value in ['xA\n😀', 'A\n😀\n', 'A\n😀\nextra']) {
        expect(
          () => subject.parse(['--value=$value']),
          throwsA(isA<MambaParseException>()),
        );
      }
    });

    test(
      'rejects unmatched prefixes and suffixes without reallocating tokens',
      () {
        final first = RepeatedStringPositional(
          'first',
          max: 2,
          regex: RegExp('a|ab'),
        );
        final last = NormalPositional('last');
        for (final value in ['xab', 'abx', 'ab\n']) {
          expect(
            () => parser(mandatory: [first, last]).parse([value, 'ab']),
            throwsA(isA<MambaParseException>()),
          );
        }
      },
    );
    test('lazy expressions can expand to match the complete value', () {
      final label = StringOption('label', regex: RegExp('a+?'));
      expect(parser(options: [label]).parse(['--label=aaa']).$2(label), 'aaa');
    });

    test('alternatives can match the complete explicitly supplied value', () {
      final label = StringOption('label', regex: RegExp('a|ab'));
      expect(parser(options: [label]).parse(['--label=ab']).$2(label), 'ab');
    });
  });
  group('Regex-driven validation', () {
    final regex = RegExp(r'[a-z]+', caseSensitive: false);
    const invalid = ['', 'valid1', '\nvalid', 'valid\n'];

    test('all scalar and repeated string option forms match whole values', () {
      for (final input in <Option<Object?>>[
        StringOption('value', regex: regex),
        StringOption.required('value', regex: regex),
        StringOption.withDefault('value', regex: regex, defaultValue: 'valid'),
        RepeatableStringOption('value', regex: regex),
        RepeatableStringOption.required('value', regex: regex),
        RepeatableStringOption.withDefault(
          'value',
          regex: regex,
          defaultValue: ['valid'],
        ),
      ]) {
        final subject = parser(options: [input]);
        final stored = subject.parse(['--value=VALID']).$2(input);
        expect(stored is List ? stored.single : stored, 'VALID');
        for (final value in invalid) {
          expect(
            () => subject.parse(['--value=$value']),
            throwsA(isA<MambaParseException>()),
            reason: '${input.runtimeType} must match the entire supplied value',
          );
        }
      }
    });

    test('accessor leaves use the same regex check in all three forms', () {
      for (final input in <AccessorPrimitiveOption<Object?>>[
        AccessorStringOption('value', regex: regex),
        AccessorStringOption.required('value', regex: regex),
        AccessorStringOption.withDefault(
          'value',
          regex: regex,
          defaultValue: 'valid',
        ),
      ]) {
        final subject = parser(
          accessors: [
            AccessorListOption('config', [input]),
          ],
        );
        expect(subject.parse(['--config.value=VALID']).$2(input), 'VALID');
        for (final value in invalid) {
          expect(
            () => subject.parse(['--config.value=$value']),
            throwsA(isA<MambaParseException>()),
          );
        }
      }
    });

    test('paired, repeated-pair, and selected members use regex metadata', () {
      final pair = PairedOptions([PairStringOption('pair', regex: regex)]);
      final repeated = PairedOptions([
        RepeatablePairStringOption('repeat', regex: regex),
      ]);
      final selected = SelectedOptions([
        PairStringOption('selected', regex: regex),
      ]);
      final subject = parser(
        paired: [pair, repeated],
        selectedOptions: [selected],
      );
      final values = subject.parse([
        '--pair=VALID',
        '--repeat=VALID',
        '--selected=VALID',
      ]).$2;
      expect(values(pair)['pair'], 'VALID');
      expect(values(repeated)['repeat'], ['VALID']);
      expect(values(selected)['selected'], 'VALID');
      for (final name in ['pair', 'repeat', 'selected']) {
        for (final value in invalid) {
          expect(
            () => subject.parse(['--$name=$value']),
            throwsA(isA<MambaParseException>()),
          );
        }
      }
    });

    test('scalar and repeated positionals check complete regex matches', () {
      for (final input in <Positional<Object?>>[
        NormalPositional('value', regex: regex),
        NormalPositional.optional('value', regex: regex),
        RepeatedStringPositional('value', regex: regex),
        RepeatedStringPositional.optional('value', regex: regex),
      ]) {
        final subject = parser(
          mandatory: [if (input is MandatoryPositional<Object?>) input],
          discretionary: [if (input is DiscretionaryPositional<Object?>) input],
        );
        final stored = subject.parse(['VALID']).$2(input);
        expect(stored is List ? stored.single : stored, 'VALID');
        for (final value in invalid) {
          expect(
            () => subject.parse([value]),
            throwsA(isA<MambaParseException>()),
          );
        }
      }
    });

    test(
      'multiline regex flags cannot turn substring matches into whole values',
      () {
        final pattern = RegExp(
          r'^valid$',
          multiLine: true,
          caseSensitive: false,
        );
        final input = StringOption('value', regex: pattern);
        final subject = parser(
          options: [input],
          variadic: NormalVariadic(regex: pattern),
        );
        final result = subject.parse(['--value=VALID', '--', 'VALID']);
        expect(result.$2(input), 'VALID');
        expect(result.$3, ['VALID']);
        for (final value in ['valid\nextra', 'extra\nvalid', 'valid\n']) {
          expect(
            () => subject.parse(['--value=$value']),
            throwsA(isA<MambaParseException>()),
          );
          expect(
            () => subject.parse(['--', value]),
            throwsA(isA<MambaParseException>()),
          );
        }
      },
    );

    test(
      'path regexes retain dialect, device, UNC-root and separator rules',
      () {
        const input = FilePathOption('file');
        final subject = parser(options: [input]);
        for (final value in [
          'report.json',
          '/tmp/report.\n',
          r'/tmp/literal\NUL.txt',
          r'./literal\NUL.txt',
          r'\\?\C:\NUL.txt',
          r'\\?\C:\name. ',
          r'\\?\unc\server\share\file.txt',
          r'\/server/share/file.txt',
        ]) {
          expect(subject.parse(['--file=$value']).$2(input), value);
        }
        for (final value in [
          '',
          '.',
          '..',
          'report.txt/',
          'a\u0000.txt',
          r'C:\NUL.txt',
          r'C:\COM¹ .txt',
          r'\\server\share.txt',
          r'\\?\UNC\server\share.txt',
          r'\\?\C:\folder\\file.txt',
          r'\\.\PhysicalDrive0.txt',
        ]) {
          expect(
            () => subject.parse(['--file=$value']),
            throwsA(isA<MambaParseException>()),
          );
        }
        const folder = FolderPathOption('folder');
        final folders = parser(options: [folder]);
        expect(
          folders.parse(['--folder', r'C:\folder\']).$2(folder),
          r'C:\folder\',
        );
        expect(
          () => folders.parse(['--folder', r'/tmp/literal\']),
          throwsA(isA<MambaParseException>()),
        );
      },
    );
  });

  group('URL scheme restrictions', () {
    test(
      'restriction preserves exact-original uniqueness and frozen URL lists',
      () {
        const urls = RepeatableUrlOption(
          'urls',
          unique: true,
          allowedSchemes: ['https'],
        );
        final subject = parser(options: [urls]);
        final result = subject
            .parse(['--urls=HTTPS://node/path', '--urls=https://node/path'])
            .$2(urls)!;
        expect(result.map((url) => url.original), [
          'HTTPS://node/path',
          'https://node/path',
        ]);
        expect(() => result.clear(), throwsUnsupportedError);
        expect(
          () => subject.parse([
            '--urls=https://node/path',
            '--urls=https://node/path',
          ]),
          throwsA(isA<MambaParseException>()),
        );
      },
    );
    test('every URL family applies the same optional allowlist', () {
      final fallback = UrlValue.parse('custom+v1://node/default');
      for (final input in <InputDefinition>[
        UrlOption.required('input', allowedSchemes: ['custom+v1']),
        UrlOption.withDefault(
          'input',
          defaultValue: fallback,
          allowedSchemes: ['custom+v1'],
        ),
        const RepeatableUrlOption('input', allowedSchemes: ['custom+v1']),
        RepeatableUrlOption.required('input', allowedSchemes: ['custom+v1']),
        RepeatableUrlOption.withDefault(
          'input',
          defaultValue: [fallback],
          allowedSchemes: ['custom+v1'],
        ),
        const UrlPositional('input', allowedSchemes: ['custom+v1']),
        UrlPositional.required('input', allowedSchemes: ['custom+v1']),
        UrlPositional.optional('input', allowedSchemes: ['custom+v1']),
        UrlPositional.withDefault(
          'input',
          defaultValue: fallback,
          allowedSchemes: ['custom+v1'],
        ),
        const RepeatedUrlPositional('input', allowedSchemes: ['custom+v1']),
        RepeatedUrlPositional.required('input', allowedSchemes: ['custom+v1']),
        RepeatedUrlPositional.optional('input', allowedSchemes: ['custom+v1']),
        RepeatedUrlPositional.withDefault(
          'input',
          defaultValue: [fallback],
          allowedSchemes: ['custom+v1'],
        ),
      ]) {
        final subject = parser(
          options: [if (input is Option<Object?>) input],
          mandatory: [if (input is MandatoryPositional<Object?>) input],
          discretionary: [if (input is DiscretionaryPositional<Object?>) input],
        );
        List<String> tokens(String text) => [
          input is Option ? '--input=$text' : text,
        ];
        final result = subject.parse(tokens('CUSTOM+v1://node/path')).$2;
        final value = result(input as ParsedValue<Object?>);
        final url = value is List
            ? value.single as UrlValue
            : value as UrlValue;
        expect(url.original, 'CUSTOM+v1://node/path');
        expect(
          () => subject.parse(tokens('https://node/path')),
          throwsA(isA<MambaParseException>()),
          reason: '${input.runtimeType}',
        );
      }
    });
    test(
      'scalar URLs restrict schemes case-insensitively without exposing values',
      () {
        const url = UrlOption(
          'endpoint',
          allowedSchemes: ['HtTpS', 'custom+v1'],
        );
        final subject = parser(options: [url]);
        for (final value in ['HTTPS://localhost/a', 'custom+v1://node/path']) {
          expect(subject.parse(['--endpoint=$value']).$2(url)?.original, value);
        }
        expect(
          () => subject.parse(['--endpoint=ftp://host/?q=fixture-private']),
          throwsA(
            isA<MambaParseException>().having(
              (error) => error.message,
              'safe diagnostic',
              allOf(contains('--endpoint'), isNot(contains('fixture-private'))),
            ),
          ),
        );
      },
    );
  });

  group('File acceptance', () {
    test('all file forms enforce literal case-sensitive suffixes', () {
      final inputs = <InputDefinition>[
        const FilePathOption('input', suffixes: ['.tar.gz']),
        FilePathOption.required('input', suffixes: ['.tar.gz']),
        FilePathOption.withDefault(
          'input',
          defaultValue: 'a.tar.gz',
          suffixes: ['.tar.gz'],
        ),
        const RepeatableFilePathOption('input', suffixes: ['.tar.gz']),
        RepeatableFilePathOption.required('input', suffixes: ['.tar.gz']),
        RepeatableFilePathOption.withDefault(
          'input',
          defaultValue: ['a.tar.gz'],
          suffixes: ['.tar.gz'],
        ),
        const FilePathPositional('input', suffixes: ['.tar.gz']),
        FilePathPositional.optional('input', suffixes: ['.tar.gz']),
        FilePathPositional.withDefault(
          'input',
          defaultValue: 'a.tar.gz',
          suffixes: ['.tar.gz'],
        ),
        const RepeatedFilePathPositional('input', suffixes: ['.tar.gz']),
        RepeatedFilePathPositional.optional('input', suffixes: ['.tar.gz']),
        RepeatedFilePathPositional.withDefault(
          'input',
          defaultValue: ['a.tar.gz'],
          suffixes: ['.tar.gz'],
        ),
      ];
      for (final input in inputs) {
        final subject = parser(
          options: [if (input is Option<Object?>) input],
          mandatory: [if (input is MandatoryPositional<Object?>) input],
          discretionary: [if (input is DiscretionaryPositional<Object?>) input],
        );
        List<String> tokens(String text) => [
          input is Option ? '--input=$text' : text,
        ];
        for (final value in ['archive.tar.gz', r'C:\tmp\archive.tar.gz']) {
          expect(() => subject.parse(tokens(value)), returnsNormally);
        }
        for (final value in [
          'archive.gz',
          'archive.TAR.GZ',
          'README',
          'a.tar.gz/',
        ]) {
          expect(
            () => subject.parse(tokens(value)),
            throwsA(isA<MambaParseException>()),
            reason: '${input.runtimeType}: $value',
          );
        }
      }
    });
    test('unconstrained files preserve extensionless and dot filenames', () {
      const file = FilePathOption('file');
      const positional = FilePathPositional('input');
      for (final value in ['README', '.env', '/tmp/README', r'C:\tmp\README']) {
        expect(
          parser(options: [file]).parse(['--file=$value']).$2(file),
          value,
        );
        expect(
          parser(mandatory: [positional]).parse([value]).$2(positional),
          value,
        );
      }
      for (final value in [
        '',
        '.',
        '..',
        '/',
        'folder/',
        r'C:\',
        r'\\server\share',
      ]) {
        expect(
          () => parser(options: [file]).parse(['--file=$value']),
          throwsA(isA<MambaParseException>()),
        );
      }
    });
  });

  group('Numeric positional allocation', () {
    test('repeated integer ranges apply to every assigned value', () {
      final required = RepeatedIntPositional.required(
        'values',
        max: 3,
        range: (min: -2, max: 2),
      );
      final optional = RepeatedIntPositional.optional(
        'values',
        max: 3,
        range: (min: -2, max: 2),
      );
      final defaulted = RepeatedIntPositional.withDefault(
        'values',
        max: 3,
        defaultValue: [1],
        range: (min: -2, max: 2),
      );
      expect(
        parser(mandatory: [required]).parse(['-2', '0', '2']).$2(required),
        [-2, 0, 2],
      );
      expect(parser(discretionary: [optional]).parse([]).$2(optional), isNull);
      expect(parser(discretionary: [defaulted]).parse([]).$2(defaulted), [1]);
      for (final input in [required, optional, defaulted]) {
        final subject = parser(
          mandatory: [if (input is MandatoryPositional<Object?>) input],
          discretionary: [if (input is DiscretionaryPositional<Object?>) input],
        );
        for (final args in [
          ['3'],
          ['0', '3'],
        ]) {
          expect(
            () => subject.parse(args),
            throwsA(isA<MambaParseException>()),
            reason: '${input.runtimeType}: $args',
          );
        }
      }
    });

    test('repeated double ranges and anchored steps validate each value', () {
      final required = RepeatedDoublePositional.required(
        'values',
        max: 3,
        range: (min: -1, max: 1),
        step: 0.5,
      );
      final optional = RepeatedDoublePositional.optional(
        'values',
        max: 3,
        range: (min: -1, max: 1),
        step: 0.5,
      );
      final defaulted = RepeatedDoublePositional.withDefault(
        'values',
        max: 3,
        defaultValue: [0.5],
        range: (min: -1, max: 1),
        step: 0.5,
      );
      expect(
        parser(mandatory: [required]).parse(['-0.5', '0.5', '1']).$2(required),
        [-0.5, 0.5, 1.0],
      );
      expect(parser(discretionary: [optional]).parse([]).$2(optional), isNull);
      expect(parser(discretionary: [defaulted]).parse([]).$2(defaulted), [0.5]);
      for (final input in [required, optional, defaulted]) {
        final subject = parser(
          mandatory: [if (input is MandatoryPositional<Object?>) input],
          discretionary: [if (input is DiscretionaryPositional<Object?>) input],
        );
        for (final args in [
          ['-1.5'],
          ['0.25'],
          ['0', '1.5'],
        ]) {
          expect(
            () => subject.parse(args),
            throwsA(isA<MambaParseException>()),
            reason: '${input.runtimeType}: $args',
          );
        }
      }
    });

    test('range does not reallocate assigned repeated numeric values', () {
      const values = RepeatedDoublePositional(
        'values',
        max: 3,
        range: (min: -1, max: 1),
        step: 0.5,
      );
      const tail = NormalPositional('tail');
      final subject = parser(mandatory: [values, tail]);
      final result = subject.parse(['-0.5', '0.5', 'end']);
      expect(result.$2(values), [-0.5, 0.5]);
      expect(result.$2(tail), 'end');
      for (final args in [
        ['-2', 'end'],
        ['0.25', 'end'],
        ['text', '0.5', 'end'],
      ]) {
        expect(
          () => subject.parse(args),
          throwsA(isA<MambaParseException>()),
          reason: '$args',
        );
      }
    });

    test('negative integer and double positionals are lexical values', () {
      const count = IntPositional('count');
      const ratio = DoublePositional('ratio');
      final subject = parser(mandatory: [count, ratio]);
      final result = subject.parse(['-12', '-0.25']);
      expect(result.$2(count), -12);
      expect(result.$2(ratio), -0.25);
      for (final malformed in ['-file.txt', '-1e2', '-0x10', '-.5', '-2.']) {
        expect(
          () => subject.parse([malformed, '1']),
          throwsA(isA<MambaParseException>()),
          reason: malformed,
        );
      }
    });

    test('structural lookahead is independent of range validation', () {
      for (final range in [(min: -10, max: 10), (min: 20, max: 30)]) {
        final trace = BooleanFlag('trace');
        final count = IntPositional('count', range: range);
        final subject = parser(
          commands: [
            TestGroupCommand(
              'group',
              [
                TestCommand('run', 'Run.', mandatoryPositionals: [count]),
              ],
              'Group.',
              propagatedFlags: [trace],
            ),
          ],
        );
        final argv = ['--trace', 'group', 'run', '-7'];
        expect(subject.resolveCommandPath(argv).path, ['group', 'run']);
        if (range.min <= -7) {
          final result = subject.parse(argv);
          expect(result.$1, ['group', 'run']);
          expect(result.$2(trace), isTrue);
          expect(result.$2(count), -7);
        } else {
          expect(
            () => subject.parse(argv),
            throwsA(isA<MambaParseException>()),
          );
        }
      }
    });
  });

  group('Typed positional allocation', () {
    test(
      'reserves following required tokens and keeps trailing args separate',
      () {
        final files = RepeatedFilePathPositional('files', max: 3);
        final url = UrlPositional('url');
        final input = parser(mandatory: [files, url]);
        final result = input.parse([
          'a.txt',
          'b.txt',
          'https://example.com',
          '--',
          'forward.txt',
        ]);
        final List<String> values = result.$2(files);
        final UrlValue endpoint = result.$2(url);
        expect(values, ['a.txt', 'b.txt']);
        expect(endpoint.original, 'https://example.com');
        expect(
          () => input.parse(['a.txt', '--', 'https://example.com']),
          throwsA(isA<MambaParseException>()),
        );
      },
    );
    test(
      'does not use suffixes to discover a repeated positional boundary',
      () {
        final files = RepeatedFilePathPositional(
          'files',
          max: 2,
          suffixes: ['.txt'],
        );
        final folder = FolderPathPositional('folder');
        final input = parser(mandatory: [files, folder]);
        expect(input.parse(['a.txt', 'b.txt', 'output/']).$2(files), [
          'a.txt',
          'b.txt',
        ]);
        expect(
          () => input.parse(['a.json', 'b.txt', 'output/']),
          throwsA(isA<MambaParseException>()),
        );
        expect(
          () => input.parse(['output/', 'a.txt']),
          throwsA(isA<MambaParseException>()),
        );
      },
    );
    test('URLs retain exact equality and secret-safe duplicate errors', () {
      final urls = RepeatedUrlPositional('urls', max: 3, unique: true);
      final input = parser(mandatory: [urls]);
      const first = 'https://example.com/?q=fixture-private';
      const distinct = 'https://EXAMPLE.com/?q=fixture-private';
      expect(input.parse([first, distinct]).$2(urls).length, 2);
      expect(
        () => input.parse([first, first]),
        throwsA(
          isA<MambaParseException>().having(
            (error) => error.message,
            'message',
            isNot(contains('fixture-private')),
          ),
        ),
      );
    });
  });
  test('overflowing numeric step arithmetic reports an ordinary validation failure', () {
    final option = DoubleOption(
      'ratio',
      range: (min: -1e308, max: 1e308),
      step: 1e308,
    );
    final registry = CommandRegistry.create('app', 'App.', options: [option]);
    final maximum = '1${''.padLeft(308, '0')}.0';
    expect(
      () => Parser(registry).parse(['--ratio=$maximum']),
      throwsA(isA<MambaParseException>()),
    );
    expect(Parser(registry).parse(['--ratio=0']).$2(option), 0.0);
  });
  group('typed parsed inputs', () {
    test('returns values through their declaration identities', () {
      final name = StringOption('name');
      final count = IntOption('count');
      final mode = ChoiceOption<Format>('format', choices: Format.values);
      final formats = RepeatableChoiceOption<Format>('formats', Format.values);
      final source = ChoicePositional<Format>('source', choices: Format.values);
      final valueOf =
          parser(
            options: [name, count, mode, formats],
            mandatory: [source],
          ).parse([
            'json',
            '--name',
            'Ada',
            '--count',
            '2',
            '--format',
            'text',
            '--formats',
            'json',
            '--formats=text',
          ]).$2;
      expect(valueOf(name), 'Ada');
      expect(valueOf(count), 2);
      expect(valueOf(mode), Format.text);
      expect(valueOf(formats), [Format.json, Format.text]);
      expect(valueOf(source), Format.json);
    });
    test('keeps same-typed inputs separate and omitted values null', () {
      final first = StringOption('first');
      final second = StringOption('second');
      final valueOf = parser(options: [first, second])
          .parse(['--first', 'one'])
          .$2;
      expect(valueOf(first), 'one');
      expect(valueOf(second), isNull);
    });
  });

  test('parses version -v without registering a version flag', () {
    final result = parser().parse(['-v']);
    expect(result.version, isTrue);
    expect(result.help, isFalse);
  });

  test(
    'recognizes built-in flags at every scope without registry declarations',
    () {
      final registry = CommandRegistry.create(
        'tool',
        'Tool.',
        commands: [_BuildCommand(), _GitGroup()],
      );
      final subject = Parser(registry);
      expect(registry.applicableFlags, isEmpty);
      expect(registry.toRecord().flags, isEmpty);
      for (final path in [
        <String>[],
        ['build'],
        ['git', 'remote', 'add'],
      ]) {
        for (final (token, help, version) in [
          ('--help', true, false),
          ('-h', true, false),
          ('--version', false, true),
          ('-v', false, true),
          ('-hv', true, true),
          ('-vh', true, true),
        ]) {
          final result = subject.parse([...path, token]);
          expect(result.$1, path);
          expect(result.help, help);
          expect(result.version, version);
        }
      }
      expect(registry.applicableFlags, isEmpty);
    },
  );

  test('keeps prepared verbosity -V separate from built-in version -v', () {
    final verbose = MambaPreparedFlags.verbose;
    final subject = parser(flags: [verbose]);
    final verbosity = subject.parse(['-VV']);
    expect(verbosity.$2(verbose), 2);
    expect(verbosity.version, isFalse);
    final version = subject.parse(['-v']);
    expect(version.version, isTrue);
    expect(version.$2(verbose), 0);
    final bundled = subject.parse(['-Vv']);
    expect(bundled.version, isTrue);
    expect(bundled.$2(verbose), 1);
    expect(() => parser().parse(['-V']), throwsA(isA<MambaParseException>()));
  });

  test('rejects values attached to built-in flags', () {
    for (final token in [
      '--help=true',
      '--version=true',
      '-h=true',
      '-v=true',
    ]) {
      expect(
        () => parser().parse([token]),
        throwsA(isA<MambaParseException>()),
      );
    }
  });

  test('separate values retain numeric signs but never swallow controls', () {
    final label = StringOption('label');
    final count = IntOption('count');
    final subject = parser(options: [label, count]);
    expect(subject.parse(['--count', '-2']).$2(count), -2);
    expect(subject.parse(['--label', '-']).$2(label), '-');
    for (final token in ['--help', '--version', '-v', '--']) {
      expect(
        () => subject.parse(['--label', token]),
        throwsA(isA<MambaParseException>()),
      );
    }
    expect(subject.parse(['--label=-v']).$2(label), '-v');
  });

  group('prepared flags coexist with built-in flags', () {
    final registry = CommandRegistry.create(
      'tool',
      'Test tool.',
      flags: [MambaPreparedFlags.dryRun, MambaPreparedFlags.verbose],
    );
    final subject = Parser(registry);

    test('returns built-in help as a parser control', () {
      expect(subject.parse(['--help']).help, isTrue);
    });

    test('returns prepared dry-run through its declaration', () {
      final valueOf = subject.parse(['--dry-run']).$2;

      expect(valueOf(MambaPreparedFlags.dryRun), isTrue);
    });

    test('returns prepared verbosity through its declaration', () {
      final valueOf = subject.parse(['--verbose', '--verbose']).$2;

      expect(valueOf(MambaPreparedFlags.verbose), 2);
    });

    test('returns built-in version as a parser control', () {
      expect(subject.parse(['--version']).version, isTrue);
    });
  });

  group('explicit-occurrence conflict graphs', () {
    test(
      'checks every edge of a shared-endpoint graph in either token order',
      () {
        final subject = parser(
          flags: [BooleanFlag('enabled')],
          options: [StringOption('output')],
          accessors: [
            AccessorListOption('profile', [AccessorStringOption('name')]),
          ],
          conflicts: const {
            'enabled': ['output', 'profile.name'],
            'output': ['profile.name'],
          },
        );
        const enabled = '--enabled';
        const output = '--output=text';
        const name = '--profile.name=Ada';
        for (final args in [
          [enabled, output],
          [output, enabled],
          [enabled, name],
          [name, enabled],
          [output, name],
          [name, output],
        ]) {
          expect(
            () => subject.parse(args),
            throwsA(isA<MambaParseException>()),
          );
        }
        for (final token in [enabled, output, name]) {
          expect(() => subject.parse([token]), returnsNormally);
        }
      },
    );

    test('ignores defaults but rejects both token orders of a single pair', () {
      final output = StringOption.withDefault('output', defaultValue: 'text');
      final cache = BooleanFlag('cache', defaultValue: true, negatable: true);
      final subject = parser(
        flags: [cache],
        options: [output],
        conflicts: const {
          'output': ['cache'],
        },
      );

      for (final args in [
        <String>[],
        ['--no-cache'],
        ['--output=text'],
      ]) {
        final inputs = subject.parse(args).$2;
        expect(inputs(output), 'text');
        expect(inputs(cache), !args.contains('--no-cache'));
      }
      for (final args in [
        ['--no-cache', '--output=text'],
        ['--output=text', '--no-cache'],
      ]) {
        expect(() => subject.parse(args), throwsA(isA<MambaParseException>()));
      }
    });
  });

  group('identity-inherited conflicts', () {
    test('keeps dotted leaf edges through compatible accessor overrides', () {
      final oldToken = AccessorStringOption.withDefault(
        'token',
        defaultValue: 'old',
      );
      final token = AccessorStringOption.withDefault(
        'token',
        defaultValue: 'new',
      );
      final subject = parser(
        flags: [BooleanFlag('replace')],
        accessors: [
          AccessorListOption('config', [oldToken]),
        ],
        conflicts: const {
          'replace': ['config.token'],
        },
        commands: [
          TestCommand(
            'run',
            'Run command.',
            accessors: [
              AccessorListOption('config', [token]),
            ],
          ),
        ],
      );
      final inputs = subject.parse(['run', '--replace']).$2;
      expect(inputs(oldToken), 'new');
      expect(inputs(token), 'new');
      for (final args in [
        ['run', '--replace', '--config.token=new'],
        ['run', '--config.token=new', '--replace'],
      ]) {
        expect(() => subject.parse(args), throwsA(isA<MambaParseException>()));
      }
    });

    test('preserves compatible overrides but not unrelated local names', () {
      final shared = BooleanFlag('shared');
      final replacement = BooleanFlag('shared');
      final subject = parser(
        options: [StringOption('remote')],
        commands: [
          TestGroupCommand(
            'group',
            [
              TestCommand(
                'run',
                'Run command.',
                flags: [replacement],
                options: [StringOption('local')],
                conflicts: const {
                  'remote': ['shared'],
                },
              ),
            ],
            'Group command.',
            propagatedFlags: [shared],
            options: [StringOption('local')],
            conflicts: const {
              'shared': ['remote', 'local'],
            },
          ),
        ],
      );
      final inputs = subject.parse([
        'group',
        'run',
        '--shared',
        '--local=x',
      ]).$2;
      expect(inputs(shared), isTrue);
      expect(inputs(replacement), isTrue);
      expect(
        () => subject.parse(['group', 'run', '--shared', '--remote=x']),
        throwsA(isA<MambaParseException>()),
      );
      expect(
        () => subject.parse(['group', '--shared', '--local=x']),
        throwsA(isA<MambaParseException>()),
      );
    });
  });

  group("rejects conflict's", () {
    Parser namedInputParser(Map<String, List<String>> conflicts) => parser(
      flags: [BooleanFlag('enabled'), CountFlag('verbose')],
      options: [
        StringOption('text'),
        IntOption('number'),
        DoubleOption('ratio'),
        ChoiceOption<Format>('format', choices: Format.values),
        RepeatableStringOption('tags'),
        RepeatableIntOption('retries'),
        RepeatableDoubleOption('weights'),
        RepeatableChoiceOption<Format>('formats', Format.values),
      ],
      paired: [
        PairedOptions<Object>([
          PairStringOption('host'),
          PairIntOption('port'),
        ]),
      ],
      selectedOptions: [
        SelectedOptions<Object>([
          PairStringOption('output'),
          PairIntOption('limit'),
        ]),
      ],
      conflicts: conflicts,
    );

    group('named inputs', () {
      final cases =
          <
            ({
              String description,
              Map<String, List<String>> conflicts,
              List<String> arguments,
            })
          >[
            (
              description: 'flags',
              conflicts: {
                'enabled': ['verbose'],
              },
              arguments: ['--enabled', '--verbose'],
            ),
            (
              description: 'scalar options',
              conflicts: {
                'text': ['number'],
              },
              arguments: ['--text', 'value', '--number', '1'],
            ),
            (
              description: 'numeric and choice options',
              conflicts: {
                'ratio': ['format'],
              },
              arguments: ['--ratio', '1.5', '--format', 'json'],
            ),
            (
              description: 'repeatable options',
              conflicts: {
                'tags': ['retries'],
              },
              arguments: ['--tags', 'one', '--retries', '2'],
            ),
            (
              description: 'repeatable numeric and choice options',
              conflicts: {
                'weights': ['formats'],
              },
              arguments: ['--weights', '1.5', '--formats', 'text'],
            ),
            (
              description: 'paired options',
              conflicts: {
                'host': ['port'],
              },
              arguments: ['--host', 'localhost', '--port', '8080'],
            ),
            (
              description: 'selected options',
              conflicts: {
                'output': ['limit'],
              },
              arguments: ['--output', 'stdout', '--limit', '10'],
            ),
          ];

      for (final testCase in cases) {
        test('rejects ${testCase.description}', () {
          expect(
            () =>
                namedInputParser(testCase.conflicts).parse(testCase.arguments),
            throwsA(isA<MambaParseException>()),
          );
        });
      }
    });

    Parser accessorParser(Map<String, List<String>> conflicts) => parser(
      accessors: [
        AccessorListOption('profile', [
          AccessorStringOption('name'),
          AccessorListOption('contact', [AccessorStringOption('email')]),
        ]),
        AccessorListOption('deployment', [
          AccessorListOption('release', [
            AccessorListOption('channel', [AccessorStringOption('name')]),
          ]),
        ]),
        AccessorListOption('telemetry', [
          AccessorListOption('exporter', [
            AccessorListOption('otlp', [
              AccessorListOption('authentication', [
                AccessorStringOption('token'),
              ]),
            ]),
          ]),
        ]),
      ],
      conflicts: conflicts,
    );

    group('accessor inputs', () {
      final cases =
          <
            ({
              String description,
              Map<String, List<String>> conflicts,
              List<String> arguments,
            })
          >[
            (
              description: 'a one-dot key',
              conflicts: {
                'profile.name': ['profile.contact.email'],
              },
              arguments: [
                '--profile.name',
                'Ada',
                '--profile.contact.email',
                'ada@example.com',
              ],
            ),
            (
              description: 'a two-dot key',
              conflicts: {
                'profile.contact.email': ['deployment.release.channel.name'],
              },
              arguments: [
                '--profile.contact.email',
                'ada@example.com',
                '--deployment.release.channel.name',
                'stable',
              ],
            ),
            (
              description: 'a three-dot key',
              conflicts: {
                'deployment.release.channel.name': [
                  'telemetry.exporter.otlp.authentication.token',
                ],
              },
              arguments: [
                '--deployment.release.channel.name',
                'stable',
                '--telemetry.exporter.otlp.authentication.token',
                'secret',
              ],
            ),
            (
              description: 'a four-dot key',
              conflicts: {
                'telemetry.exporter.otlp.authentication.token': [
                  'profile.name',
                ],
              },
              arguments: [
                '--telemetry.exporter.otlp.authentication.token',
                'secret',
                '--profile.name',
                'Ada',
              ],
            ),
            (
              description: 'a one-dot list value',
              conflicts: {
                'telemetry.exporter.otlp.authentication.token': [
                  'profile.name',
                ],
              },
              arguments: [
                '--telemetry.exporter.otlp.authentication.token',
                'secret',
                '--profile.name',
                'Ada',
              ],
            ),
            (
              description: 'a two-dot list value',
              conflicts: {
                'profile.name': ['profile.contact.email'],
              },
              arguments: [
                '--profile.name',
                'Ada',
                '--profile.contact.email',
                'ada@example.com',
              ],
            ),
            (
              description: 'a three-dot list value',
              conflicts: {
                'profile.name': ['deployment.release.channel.name'],
              },
              arguments: [
                '--profile.name',
                'Ada',
                '--deployment.release.channel.name',
                'stable',
              ],
            ),
            (
              description: 'a four-dot list value',
              conflicts: {
                'profile.name': [
                  'telemetry.exporter.otlp.authentication.token',
                ],
              },
              arguments: [
                '--profile.name',
                'Ada',
                '--telemetry.exporter.otlp.authentication.token',
                'secret',
              ],
            ),
          ];

      for (final testCase in cases) {
        test('rejects ${testCase.description}', () {
          expect(
            () => accessorParser(testCase.conflicts).parse(testCase.arguments),
            throwsA(isA<MambaParseException>()),
          );
        });
      }
    });
  });

  group('repeatable choices', () {
    test('preserves duplicates unless unique is enabled', () {
      final mode = RepeatableChoiceOption<Format>('format', Format.values);
      expect(
        parser(options: [mode])
            .parse(['--format', 'json', '--format=json'])
            .$2(mode),
        [Format.json, Format.json],
      );
    });

    test('rejects duplicate enum members for all option spellings', () {
      for (final args in [
        ['--format', 'json', '--format', 'json'],
        ['-f', 'json', '-f', 'json'],
        ['--format=json', '--format=json'],
      ]) {
        final mode = RepeatableChoiceOption<Format>(
          'format',
          Format.values,
          short: 'f',
          unique: true,
        );
        expect(
          () => parser(options: [mode]).parse(args),
          throwsA(
            isA<MambaParseException>().having(
              (error) => error.message,
              'message',
              contains('json was provided more than once'),
            ),
          ),
        );
      }
    });

    test('exports unique only when enabled', () {
      final enabled = RepeatableChoiceOption<Format>(
        'format',
        Format.values,
        unique: true,
      );
      final disabled = RepeatableChoiceOption<Format>('other', Format.values);
      final record = CommandRegistry.create(
        'tool',
        'Tool.',
        options: [enabled, disabled],
      ).toRecord();
      expect(record.options!.first.unique, true);
      expect(record.options!.last.unique, isNull);
    });
  });

  test('preserves enum value types in selected option maps', () {
    final format = PairChoiceOption<Format>('format', choices: Format.values);
    final selected = SelectedOptions<Format>([format]);
    expect(
      parser(selectedOptions: [selected])
          .parse(['--format', 'json'])
          .$2(selected),
      {'format': Format.json},
    );
  });

  group('paired options', () {
    test('preserves enum and list group value types', () {
      final format = PairChoiceOption<Format>('format', choices: Format.values);
      final formats = PairedOptions<Format>([format]);
      final tags = RepeatablePairStringOption('tag');
      final tagGroup = PairedOptions<List<String>>([tags]);
      expect(
        parser(paired: [formats]).parse(['--format', 'json']).$2(formats),
        {'format': Format.json},
      );
      expect(
        parser(paired: [tagGroup])
            .parse(['--tag', 'one', '--tag', 'two'])
            .$2(tagGroup),
        {
          'tag': ['one', 'two'],
        },
      );
    });
    test('returns an empty map when the optional group is omitted', () {
      final host = PairStringOption('host');
      final password = PairStringOption('password');
      final credentials = PairedOptions<String>([host, password]);

      final Map<String, String> values = parser(paired: [credentials])
          .parse([])
          .$2(credentials);

      expect(values, isEmpty);
    });

    test('preserves the declared map value type', () {
      final host = PairStringOption('host');
      final password = PairStringOption('password');
      final credentials = PairedOptions<String>.required([host, password]);

      final Map<String, String> values = parser(paired: [credentials])
          .parse(['--host', 'db.internal', '--password', 'mamba'])
          .$2(credentials);

      expect(values, {'host': 'db.internal', 'password': 'mamba'});
    });

    test('maps a complete group into one typed map', () {
      final host = PairStringOption('host');
      final port = PairIntOption('port');
      final server = PairedOptions<Object>.required([host, port]);

      final valueOf = parser(paired: [server])
          .parse(['--host', 'localhost', '--port', '8080'])
          .$2;

      expect(valueOf(server), {'host': 'localhost', 'port': 8080});
    });
  });

  test('discretionary positionals preserve nullable and defaulted outputs', () {
    final destination = NormalPositional.optional('destination');
    final formats = RepeatedChoicePositional.withDefault(
      'formats',
      choices: Format.values,
      defaultValue: [Format.text],
    );
    final valueOf = parser(discretionary: [destination, formats]).parse([]).$2;

    expect(valueOf(destination), isNull);
    expect(valueOf(formats), [Format.text]);
  });

  test('required and defaulted options always produce values', () {
    final name = StringOption.required('name');
    final format = ChoiceOption.withDefault(
      'format',
      choices: Format.values,
      defaultValue: Format.text,
    );

    expect(
      () => parser(options: [name, format]).parse([]),
      throwsA(isA<MambaParseException>()),
    );
    final valueOf = parser(options: [name, format])
        .parse(['--name', 'mamba'])
        .$2;
    expect(valueOf(name), 'mamba');
    expect(valueOf(format), Format.text);
  });

  test(
    'required repeatable options reject omission and return typed lists',
    () {
      final formats = RepeatableChoiceOption.required('format', Format.values);
      expect(
        () => parser(options: [formats]).parse([]),
        throwsA(isA<MambaParseException>()),
      );

      final valueOf = parser(options: [formats]).parse(['--format', 'json']).$2;
      expect(valueOf(formats), <Format>[Format.json]);
    },
  );

  group('flag and option tokens', () {
    test('parses long and clustered short flags', () {
      final verbose = BooleanFlag('verbose', short: 'V', negatable: true);
      final count = CountFlag('count', short: 'c');

      final result = parser(flags: [verbose, count])
          .parse(['--no-verbose', '--count', '-Vcch']);

      expect(result.help, isTrue);
      expect(result.$2(verbose), isTrue);
      expect(result.$2(count), 3);
    });

    test(
      'does not negate a flag merely because its declared name starts with no-',
      () {
        final noCache = BooleanFlag('no-cache');
        final cache = BooleanFlag('cache', negatable: true);
        expect(
          () => parser(flags: [noCache, cache]),
          throwsA(isA<MambaRegistryError>()),
        );
        final result = parser(flags: [noCache]).parse(['--no-cache']);
        expect(result.$2(noCache), isTrue);
      },
    );

    test('recognizes help in a clustered short flag', () {
      final xray = BooleanFlag('xray', short: 'x');

      final lone = parser(flags: [xray]).parse(['-h']);
      final clustered = parser(flags: [xray]).parse(['-xh']);

      expect(lone.help, isTrue);
      expect(clustered.help, isTrue);
      expect(lone.$2(xray), isFalse);
      expect(clustered.$2(xray), isTrue);
    });

    test('rejects unknown and valued long flags', () {
      final verbose = BooleanFlag('verbose', short: 'V');
      final subject = parser(flags: [verbose]);

      expect(
        () => subject.parse(['--unknown']),
        throwsA(
          isA<MambaParseException>().having(
            (error) => error.message,
            'message',
            'Unknown flag or option --unknown.',
          ),
        ),
      );
      expect(
        () => subject.parse(['--verbose=true']),
        throwsA(
          isA<MambaParseException>().having(
            (error) => error.message,
            'message',
            'Flag --verbose does not accept a value',
          ),
        ),
      );
    });

    test('rejects unknown clustered short flags', () {
      expect(
        () => parser().parse(['-x']),
        throwsA(
          isA<MambaParseException>().having(
            (error) => error.message,
            'message',
            '"-x" isn\'t a registered short flag or option. '
                'Registered shorts: -h, -v.',
          ),
        ),
      );
    });

    test(
      'requires separate option supply and preserves inline dashed values',
      () {
        final name = StringOption('name', short: 'n');
        final format = ChoiceOption<Format>('format', choices: Format.values);
        final subject = parser(options: [name, format]);

        expect(
          () => subject.parse(['--name']),
          throwsA(
            isA<MambaParseException>().having(
              (error) => error.message,
              'message',
              'Option --name requires a value',
            ),
          ),
        );
        expect(
          () => subject.parse(['--format', '--name']),
          throwsA(isA<MambaParseException>()),
        );
        expect(subject.parse(['-n', '-draft']).$2(name), '-draft');
        expect(subject.parse(['-n=-draft']).$2(name), '-draft');
      },
    );
  });

  group('numeric range records', () {
    test('grouped numeric members validate every accumulated value', () {
      final pair = PairedOptions<Object>.required([
        const PairIntOption('count', range: (min: 1, max: 3)),
        const PairDoubleOption('ratio', range: (min: 0.1, max: 0.8), step: 0.2),
      ]);
      final selected = SelectedOptions<Object>.required([
        const RepeatablePairIntOption('port', range: (min: 1, max: 3)),
        const RepeatablePairDoubleOption(
          'weight',
          range: (min: 0.1, max: 0.8),
          step: 0.2,
        ),
      ]);
      final subject = parser(paired: [pair], selectedOptions: [selected]);
      final base = ['--count=1', '--ratio=0.7'];
      final valueOf = subject.parse([
        ...base,
        '--port=3',
        '--port=1',
        '--weight=0.3',
        '--weight=0.1',
      ]).$2;
      expect(valueOf(pair), {'count': 1, 'ratio': 0.7});
      expect(valueOf(selected), {
        'port': [3, 1],
        'weight': [0.3, 0.1],
      });
      for (final args in [
        ['--count=4', '--ratio=0.7', '--port=1'],
        ['--count=1', '--ratio=0.8', '--port=1'],
        [...base, '--port=1', '--port=0'],
        [...base, '--weight=0.1', '--weight=0.2'],
      ]) {
        expect(() => subject.parse(args), throwsA(isA<MambaParseException>()));
      }
    });

    test(
      'null bounds and omitted ranges stay unbounded on the absent side',
      () {
        const lower = IntOption('lower', range: (min: 2, max: null));
        const upper = IntOption('upper', range: (min: null, max: -2));
        const any = IntOption('any');
        const empty = DoubleOption('empty', range: (min: null, max: null));
        const decimalLower = DoubleOption(
          'decimal-lower',
          range: (min: 0.5, max: null),
        );
        const decimalUpper = DoubleOption(
          'decimal-upper',
          range: (min: null, max: -0.5),
        );
        final subject = parser(
          options: [lower, upper, any, empty, decimalLower, decimalUpper],
        );
        final valueOf = subject.parse([
          '--lower',
          '2000',
          '--upper',
          '-2000',
          '--any',
          '-999',
          '--empty',
          '100.5',
          '--decimal-lower',
          '20.5',
          '--decimal-upper',
          '-20.5',
        ]).$2;
        expect(
          [
            valueOf(lower),
            valueOf(upper),
            valueOf(any),
            valueOf(empty),
            valueOf(decimalLower),
            valueOf(decimalUpper),
          ],
          [2000, -2000, -999, 100.5, 20.5, -20.5],
        );
        for (final args in [
          ['--lower', '1'],
          ['--upper', '-1'],
          ['--decimal-lower', '0.4'],
          ['--decimal-upper', '-0.4'],
        ]) {
          expect(
            () => subject.parse(args),
            throwsA(isA<MambaParseException>()),
          );
        }
      },
    );

    test('required and defaulted accessor ranges preserve typed reads', () {
      final port = AccessorIntOption.required('port', range: (min: 1, max: 3));
      final attempts = AccessorIntOption.withDefault(
        'attempts',
        defaultValue: 2,
        range: (min: 1, max: null),
      );
      final ratio = AccessorDoubleOption.required(
        'ratio',
        range: (min: 0.1, max: 0.8),
        step: 0.2,
      );
      final scale = AccessorDoubleOption.withDefault(
        'scale',
        defaultValue: 0.3,
        range: (min: 0.1, max: 0.8),
        step: 0.2,
      );
      final subject = parser(
        accessors: [
          AccessorListOption('config', [port, attempts, ratio, scale]),
        ],
      );
      final valueOf = subject.parse([
        '--config.port',
        '1',
        '--config.ratio',
        '0.5',
      ]).$2;
      final int requiredInt = valueOf(port);
      final int defaultInt = valueOf(attempts);
      final double requiredDouble = valueOf(ratio);
      final double defaultDouble = valueOf(scale);
      expect(
        [requiredInt, defaultInt, requiredDouble, defaultDouble],
        [1, 2, 0.5, 0.3],
      );
      expect(() => subject.parse([]), throwsA(isA<MambaParseException>()));
      for (final tail in [
        ['--config.port', '4', '--config.ratio', '0.5'],
        ['--config.port', '1', '--config.ratio', '0.4'],
        [
          '--config.port',
          '1',
          '--config.ratio',
          '0.5',
          '--config.attempts',
          '0',
        ],
        [
          '--config.port',
          '1',
          '--config.ratio',
          '0.5',
          '--config.scale',
          '0.8',
        ],
      ]) {
        expect(() => subject.parse(tail), throwsA(isA<MambaParseException>()));
      }
    });

    test(
      'accessor leaves enforce integer ranges and anchored decimal steps',
      () {
        const port = AccessorIntOption('port', range: (min: 1, max: 3));
        const ratio = AccessorDoubleOption(
          'ratio',
          range: (min: 0.1, max: 0.8),
          step: 0.2,
        );
        final subject = parser(
          accessors: [
            AccessorListOption('server', [port, ratio]),
          ],
        );
        final valueOf = subject.parse([
          '--server.port',
          '3',
          '--server.ratio',
          '0.7',
        ]).$2;
        final int? integer = valueOf(port);
        final double? decimal = valueOf(ratio);
        expect(integer, 3);
        expect(decimal, 0.7);
        expect(subject.parse([]).$2(port), isNull);
        for (final args in [
          ['--server.port', '0'],
          ['--server.ratio', '0.2'],
          ['--server.ratio', '0.8'],
        ]) {
          expect(
            () => subject.parse(args),
            throwsA(isA<MambaParseException>()),
          );
        }
      },
    );

    test('enforces inclusive integer bounds from a range record', () {
      const count = IntOption('count', range: (min: 1, max: 3));
      final subject = parser(options: [count]);
      expect(subject.parse(['--count', '1']).$2(count), 1);
      expect(subject.parse(['--count', '3']).$2(count), 3);
      for (final value in ['0', '4']) {
        expect(
          () => subject.parse(['--count', value]),
          throwsA(isA<MambaParseException>()),
        );
      }
    });
  });

  group('value validation', () {
    test('rejects values outside string patterns', () {
      final label = StringOption('label', regex: RegExp(r'[a-z]+'));

      expect(
        () => parser(options: [label]).parse(['--label', '123']),
        throwsA(
          isA<MambaParseException>().having(
            (error) => error.message,
            'message',
            "Option --label does not accept '123'.",
          ),
        ),
      );
    });

    test('rejects a selected member supplied twice', () {
      final format = PairStringOption('format');
      final subject = parser(
        selectedOptions: [
          SelectedOptions<String>([format, PairStringOption('output')]),
        ],
      );

      expect(
        () => subject.parse(['--format', 'json', '--format', 'text']),
        throwsA(
          isA<MambaParseException>().having(
            (error) => error.message,
            'message',
            contains('was provided more than once'),
          ),
        ),
      );
    });

    test(
      'stops a repeated choice positional at a word it does not declare',
      () {
        final formats = RepeatedChoicePositional<Format>(
          'formats',
          choices: Format.values,
          max: 2,
        );
        final target = NormalPositional.optional('target');

        final valueOf = parser(
          mandatory: [formats],
          discretionary: [target],
        ).parse(['json', 'text', 'extra']).$2;

        expect(valueOf(formats), [Format.json, Format.text]);
        expect(valueOf(target), 'extra');
      },
    );

    test('reads one integer syntax in every spelling', () {
      final count = IntOption('count');

      for (final args in [
        ['--count', '0x10'],
        ['--count=0x10'],
        ['--count', '-0x10'],
        ['--count=-0x10'],
      ]) {
        expect(
          () => parser(options: [count]).parse(args),
          throwsA(
            isA<MambaParseException>().having(
              (error) => error.message,
              'message',
              contains('must be a signed decimal integer'),
            ),
          ),
          reason: 'accepted $args',
        );
      }
    });

    test('accepts signed numeric values in separate tokens', () {
      final count = IntOption('count');
      final ratio = DoubleOption('ratio');
      final subject = parser(options: [count, ratio]);
      final valueOf = subject.parse(['--count', '-2', '--ratio', '-0.25']).$2;
      expect(valueOf(count), -2);
      expect(valueOf(ratio), -0.25);
    });

    test('rejects malformed integer and double values', () {
      final count = IntOption('count');
      final ratio = DoubleOption('ratio');
      final subject = parser(options: [count, ratio]);

      expect(
        () => subject.parse(['--count', 'many']),
        throwsA(
          isA<MambaParseException>().having(
            (error) => error.message,
            'message',
            contains('must be a signed decimal integer'),
          ),
        ),
      );
      for (final value in ['many', '1e2']) {
        expect(
          () => subject.parse(['--ratio', value]),
          throwsA(
            isA<MambaParseException>().having(
              (error) => error.message,
              'message',
              contains('must be a signed decimal number'),
            ),
          ),
        );
      }
    });

    test('rejects numeric values outside their range or step', () {
      final count = IntOption('count', range: (min: 1, max: 3));
      final ratio = DoubleOption('ratio', range: (min: 0, max: 1), step: 0.25);

      for (final value in ['0', '4']) {
        expect(
          () => parser(options: [count]).parse(['--count', value]),
          throwsA(
            isA<MambaParseException>().having(
              (error) => error.message,
              'message',
              'Option --count is outside its accepted range.',
            ),
          ),
        );
      }
      expect(
        () => parser(options: [ratio]).parse(['--ratio', '0.3']),
        throwsA(
          isA<MambaParseException>().having(
            (error) => error.message,
            'message',
            contains('must increment by 0.25'),
          ),
        ),
      );
      expect(parser(options: [ratio]).parse(['--ratio', '0.5']).$2(ratio), 0.5);
    });

    test('rejects unknown choices', () {
      final format = ChoiceOption<Format>('format', choices: Format.values);

      expect(
        () => parser(options: [format]).parse(['--format', 'xml']),
        throwsA(
          isA<MambaParseException>().having(
            (error) => error.message,
            'message',
            'Invalid choice for --format. Choose from: text, json.',
          ),
        ),
      );
    });
  });

  group('selected options', () {
    test('returns a map for a registered selected option', () {
      final json = PairStringOption('json');
      final output = SelectedOptions<String>([json]);

      final valueOf = parser(selectedOptions: [output])
          .parse(['--json', 'tasks.json'])
          .$2;

      expect(valueOf(output), {'json': 'tasks.json'});
    });

    group('returns typed maps for each pair option type', () {
      final name = PairStringOption('name');
      final retries = PairIntOption('retries');
      final ratio = PairDoubleOption('ratio');
      final selected = SelectedOptions<Object>([name, retries, ratio]);
      final subject = parser(selectedOptions: [selected]);
      final cases = <({List<String> arguments, Map<String, Object> expected})>[
        (arguments: ['--name', 'mamba'], expected: {'name': 'mamba'}),
        (arguments: ['--retries', '3'], expected: {'retries': 3}),
        (arguments: ['--ratio', '0.5'], expected: {'ratio': 0.5}),
      ];

      for (final testCase in cases) {
        test('returns ${testCase.expected.keys.single}', () {
          final valueOf = subject.parse(testCase.arguments).$2;

          expect(valueOf(selected), testCase.expected);
        });
      }
    });

    group('honors explicit value types', () {
      test('uses only string pair options for String', () {
        final host = PairStringOption('host');
        final database = PairStringOption('database');
        final connection = SelectedOptions<String>([host, database]);

        final Map<String, String> values = parser(selectedOptions: [connection])
            .parse(['--host', 'db.internal', '--database', 'mamba'])
            .$2(connection);

        expect(values, {'host': 'db.internal', 'database': 'mamba'});
      });

      test('uses only int pair options for int', () {
        final port = PairIntOption('port');
        final retries = PairIntOption('retries');
        final connection = SelectedOptions<int>([port, retries]);

        final Map<String, int> values = parser(selectedOptions: [connection])
            .parse(['--port', '5432', '--retries', '3'])
            .$2(connection);

        expect(values, {'port': 5432, 'retries': 3});
      });

      test('uses only double pair options for double', () {
        final timeout = PairDoubleOption('timeout');
        final ratio = PairDoubleOption('ratio');
        final connection = SelectedOptions<double>([timeout, ratio]);

        final Map<String, double> values = parser(selectedOptions: [connection])
            .parse(['--timeout', '1.5', '--ratio', '0.75'])
            .$2(connection);

        expect(values, {'timeout': 1.5, 'ratio': 0.75});
      });
    });

    group('parses multiple values', () {
      final host = PairStringOption('host');
      final port = PairIntOption('port');
      final timeout = PairDoubleOption('timeout');
      final connection = SelectedOptions<Object>([host, port, timeout]);
      final subject = parser(selectedOptions: [connection]);
      final cases = <({List<String> arguments, Map<String, Object> expected})>[
        (
          arguments: ['--host', 'db.internal', '--port', '5432'],
          expected: {'host': 'db.internal', 'port': 5432},
        ),
        (
          arguments: ['--host', 'db.internal', '--timeout', '1.5'],
          expected: {'host': 'db.internal', 'timeout': 1.5},
        ),
        (
          arguments: ['--port', '5432', '--timeout', '1.5'],
          expected: {'port': 5432, 'timeout': 1.5},
        ),
        (
          arguments: [
            '--host',
            'db.internal',
            '--port',
            '5432',
            '--timeout',
            '1.5',
          ],
          expected: {'host': 'db.internal', 'port': 5432, 'timeout': 1.5},
        ),
      ];

      for (final testCase in cases) {
        test('returns ${testCase.expected.keys.join(', ')}', () {
          final valueOf = subject.parse(testCase.arguments).$2;

          expect(valueOf(connection), testCase.expected);
        });
      }
    });

    test('requires at least one selected value', () {
      final json = PairStringOption('json');
      final text = PairStringOption('text');
      final output = SelectedOptions<String>.required([json, text]);
      final subject = parser(selectedOptions: [output]);

      expect(() => subject.parse([]), throwsA(isA<MambaParseException>()));
    });

    test('allows a single selected value when requested', () {
      final json = PairStringOption('json');
      final text = PairStringOption('text');
      final output = SelectedOptions<String>([json, text], single: true);
      final subject = parser(selectedOptions: [output]);

      expect(subject.parse(['--json', 'tasks.json']).$2(output), {
        'json': 'tasks.json',
      });
      expect(
        () => subject.parse(['--json', 'tasks.json', '--text', 'tasks.txt']),
        throwsA(isA<MambaParseException>()),
      );
    });

    group('single and required selected options', () {
      final json = PairStringOption('json');
      final text = PairStringOption('text');
      final attempts = PairIntOption('attempts');
      final delay = PairIntOption('delay');
      final output = SelectedOptions<String>([json, text], single: true);
      final retry = SelectedOptions<int>.required([
        attempts,
        delay,
      ], single: true);
      final subject = parser(selectedOptions: [output, retry]);

      test('requires a value for the required selection', () {
        expect(() => subject.parse([]), throwsA(isA<MambaParseException>()));
      });

      test('returns one required selected value', () {
        final valueOf = subject.parse(['--attempts', '3']).$2;

        expect(valueOf(retry), {'attempts': 3});
        expect(valueOf(output), isEmpty);
      });

      test('rejects multiple values for a required single selection', () {
        expect(
          () => subject.parse(['--attempts', '3', '--delay', '1']),
          throwsA(isA<MambaParseException>()),
        );
      });
    });
  });

  group('acessor options', () {
    test('returns accessor values through their top-level map', () {
      final host = AccessorStringOption('host');
      final port = AccessorIntOption('port');
      final server = AccessorListOption('server', [host, port]);
      final valueOf = parser(accessors: [server])
          .parse(['--server.host', 'localhost', '--server.port=80'])
          .$2;

      expect(valueOf(server), {'host': 'localhost', 'port': 80});
    });

    test('returns nested accessor values in immutable maps', () {
      final token = AccessorStringOption('token');
      final auth = AccessorListOption('auth', [token]);
      final server = AccessorListOption('server', [auth]);

      final values = parser(accessors: [server])
          .parse(['--server.auth.token', 'secret'])
          .$2(server);

      expect(values, {
        'auth': {'token': 'secret'},
      });
      expect(() => values['auth'] = {}, throwsUnsupportedError);
      expect(
        () => (values['auth']! as Map<String, Object?>)['token'] = 'changed',
        throwsUnsupportedError,
      );
    });

    test('answers valueOf for a nested leaf as well as its root', () {
      final leaf = AccessorStringOption('dsn');
      final root = AccessorListOption('database', [leaf]);
      final valueOf = parser(accessors: [root])
          .parse(['--database.dsn', 'pg://x'])
          .$2;

      expect(valueOf(root), {'dsn': 'pg://x'});
      expect(valueOf(leaf), 'pg://x');
    });

    test('returns defaulted accessor leaves', () {
      final format = AccessorChoiceOption.withDefault(
        'format',
        choices: Format.values,
        defaultValue: Format.text,
      );
      final output = AccessorListOption('output', [format]);

      final valueOf = parser(accessors: [output]).parse([]).$2;

      expect(valueOf(output), {'format': Format.text});
    });

    test('requires nested accessor leaves', () {
      final token = AccessorStringOption.required('token');
      final subject = parser(
        accessors: [
          AccessorListOption('server', [
            AccessorListOption('auth', [token]),
          ]),
        ],
      );

      expect(
        () => subject.parse([]),
        throwsA(
          isA<MambaParseException>().having(
            (error) => error.message,
            'message',
            'Option --server.auth.token is required.',
          ),
        ),
      );
    });

    test('rejects reusing an accessor leaf in multiple paths', () {
      final leaf = AccessorStringOption('host');

      expect(
        () => parser(
          accessors: [
            AccessorListOption('one', [leaf]),
            AccessorListOption('two', [leaf]),
          ],
        ),
        throwsA(isA<MambaRegistryError>()),
      );
    });

    test('rejects duplicate accessor paths', () {
      expect(
        () => parser(
          accessors: [
            AccessorListOption('server', [AccessorStringOption('host')]),
            AccessorListOption('server', [AccessorStringOption('host')]),
          ],
        ),
        throwsA(isA<MambaRegistryError>()),
      );
    });

    group('extracts nested values', () {
      final database = AccessorListOption('database', [
        AccessorStringOption('host'),
        AccessorIntOption('port'),
      ]);
      final cache = AccessorListOption('cache', [
        AccessorListOption('redis', [
          AccessorStringOption('host'),
          AccessorIntOption('port'),
        ]),
      ]);
      final deployment = AccessorListOption('deployment', [
        AccessorListOption('region', [
          AccessorListOption('primary', [
            AccessorStringOption('name'),
            AccessorStringOption('zone'),
          ]),
        ]),
      ]);
      final gateway = AccessorListOption('gateway', [
        AccessorListOption('tls', [
          AccessorListOption('certificate', [
            AccessorListOption('renewal', [
              AccessorStringOption('path'),
              AccessorIntOption('days'),
            ]),
          ]),
        ]),
      ]);
      final telemetry = AccessorListOption('telemetry', [
        AccessorListOption('exporter', [
          AccessorListOption('otlp', [
            AccessorListOption('authentication', [
              AccessorListOption('credentials', [
                AccessorStringOption('client-id'),
                AccessorStringOption('client-secret'),
              ]),
            ]),
          ]),
        ]),
      ]);
      final subject = parser(
        accessors: [database, cache, deployment, gateway, telemetry],
      );
      final cases =
          <
            ({
              String description,
              List<String> arguments,
              AccessorListOption accessor,
              Map<String, Object?> expected,
            })
          >[
            (
              description: 'two-level database settings',
              arguments: [
                '--database.host',
                'db.internal',
                '--database.port',
                '5432',
              ],
              accessor: database,
              expected: {'host': 'db.internal', 'port': 5432},
            ),
            (
              description: 'three-level cache settings',
              arguments: [
                '--cache.redis.host',
                'cache.internal',
                '--cache.redis.port',
                '6379',
              ],
              accessor: cache,
              expected: {
                'redis': {'host': 'cache.internal', 'port': 6379},
              },
            ),
            (
              description: 'four-level deployment settings',
              arguments: [
                '--deployment.region.primary.name',
                'us-east',
                '--deployment.region.primary.zone',
                'us-east-1a',
              ],
              accessor: deployment,
              expected: {
                'region': {
                  'primary': {'name': 'us-east', 'zone': 'us-east-1a'},
                },
              },
            ),
            (
              description: 'five-level certificate settings',
              arguments: [
                '--gateway.tls.certificate.renewal.path',
                '/etc/certs/gateway.pem',
                '--gateway.tls.certificate.renewal.days',
                '30',
              ],
              accessor: gateway,
              expected: {
                'tls': {
                  'certificate': {
                    'renewal': {'path': '/etc/certs/gateway.pem', 'days': 30},
                  },
                },
              },
            ),
            (
              description: 'six-level telemetry credentials',
              arguments: [
                '--telemetry.exporter.otlp.authentication.credentials.client-id',
                'mamba-cli',
                '--telemetry.exporter.otlp.authentication.credentials.client-secret',
                'secret',
              ],
              accessor: telemetry,
              expected: {
                'exporter': {
                  'otlp': {
                    'authentication': {
                      'credentials': {
                        'client-id': 'mamba-cli',
                        'client-secret': 'secret',
                      },
                    },
                  },
                },
              },
            ),
          ];

      for (final testCase in cases) {
        test(testCase.description, () {
          final valueOf = subject.parse(testCase.arguments).$2;

          expect(valueOf(testCase.accessor), testCase.expected);
        });
      }
    });
  });

  group('required inputs and groups', () {
    test('reports missing required paired options', () {
      final host = PairStringOption('host');
      final port = PairIntOption('port');
      final server = PairedOptions<Object>.required([host, port]);

      expect(
        () => parser(paired: [server]).parse([]),
        throwsA(
          isA<MambaParseException>().having(
            (error) => error.message,
            'message',
            'Required paired options are missing: --host, --port',
          ),
        ),
      );
    });

    test('requires optional paired options to appear together', () {
      final host = PairStringOption('host');
      final port = PairIntOption('port');
      final server = PairedOptions<Object>([host, port]);

      expect(
        () => parser(paired: [server]).parse(['--host', 'localhost']),
        throwsA(
          isA<MambaParseException>().having(
            (error) => error.message,
            'message',
            'Paired options --host, --port must be passed together',
          ),
        ),
      );
    });

    test('returns typed repeatable paired option values', () {
      final tags = RepeatablePairStringOption('tag');
      final ports = RepeatablePairIntOption('port');
      final ratios = RepeatablePairDoubleOption('ratio');
      final group = PairedOptions<Object>([tags, ports, ratios]);

      final valueOf = parser(paired: [group]).parse([
        '--tag',
        'one',
        '--tag=two',
        '--port',
        '1',
        '--port=2',
        '--ratio',
        '0.5',
        '--ratio=1',
      ]).$2;

      final result = valueOf(group);
      expect(result['tag'], ['one', 'two']);
      expect(result['port'], [1, 2]);
      expect(result['ratio'], [0.5, 1.0]);
    });
  });

  group('positionals and variadics', () {
    test('parses repeated positionals before the next matching input', () {
      final files = RepeatedStringPositional(
        'files',
        max: 2,
        regex: RegExp(r'[a-z]+'),
      );
      final count = NormalPositional('count', regex: RegExp(r'\d+'));

      final valueOf = parser(mandatory: [files, count])
          .parse(['one', 'two', '3'])
          .$2;

      expect(valueOf(files), ['one', 'two']);
      expect(valueOf(count), '3');
    });

    test('limits repeated positionals when the next input also matches', () {
      final files = RepeatedStringPositional('files', max: 2);
      final destination = NormalPositional('destination');

      final valueOf = parser(mandatory: [files, destination])
          .parse(['one', 'two', 'three'])
          .$2;

      expect(valueOf(files), ['one', 'two']);
      expect(valueOf(destination), 'three');
    });

    test('names the repeated positional that turned a value away', () {
      final files = RepeatedStringPositional(
        'files',
        regex: RegExp(r'\d+'),
        max: 3,
      );

      expect(
        () => parser(mandatory: [files]).parse(['1', 'oops', '2']),
        throwsA(
          isA<MambaParseException>().having(
            (error) => error.message,
            'message',
            "'oops' is not an accepted value for files.",
          ),
        ),
      );
    });

    test('reports missing mandatory positional inputs', () {
      final files = RepeatedStringPositional('files');
      final destination = NormalPositional('destination');

      expect(
        () => parser(mandatory: [files]).parse([]),
        throwsA(
          isA<MambaParseException>().having(
            (error) => error.message,
            'message',
            'The files is required at 0 after this command',
          ),
        ),
      );
      expect(
        () => parser(mandatory: [destination]).parse([]),
        throwsA(
          isA<MambaParseException>().having(
            (error) => error.message,
            'message',
            'The destination is required at 0 after this command',
          ),
        ),
      );
    });

    test('uses positional defaults and rejects excess terms', () {
      final format = ChoicePositional.withDefault(
        'format',
        choices: Format.values,
        defaultValue: Format.text,
      );

      expect(parser(discretionary: [format]).parse([]).$2(format), Format.text);
      expect(
        () => parser().parse(['extra']),
        throwsA(
          isA<MambaParseException>().having(
            (error) => error.message,
            'message',
            '"extra" isn\'t a registered command, alias, or argument.',
          ),
        ),
      );
    });

    test('validates normal and choice variadics', () {
      final normal = NormalVariadic(regex: RegExp(r'[a-z]+'));
      final choices = ChoiceVariadic<Format>(choices: Format.values);

      expect(parser(variadic: normal).parse(['--', 'one', 'two']).$3, [
        'one',
        'two',
      ]);
      expect(
        () => parser(variadic: normal).parse(['--', '123']),
        throwsA(isA<MambaParseException>()),
      );
      expect(
        () => parser(variadic: choices).parse(['--', 'text', 'json']),
        throwsA(
          isA<MambaParseException>().having(
            (error) => error.message,
            'message',
            'The registered variadic accepts only one value.',
          ),
        ),
      );
      expect(
        () => parser(variadic: choices).parse(['--', 'xml']),
        throwsA(isA<MambaParseException>()),
      );
      expect(parser(variadic: choices).parse(['--', 'json']).$3, ['json']);
    });
  });

  group('positional placement', () {
    final file = NormalPositional('file');
    Parser subject() => parser(
      commands: [
        TestGroupCommand('group', [
          TestCommand('run', 'Run.', mandatoryPositionals: [file]),
        ], 'Group.'),
      ],
    );

    test('rejects positional tokens before the command path', () {
      for (final args in [
        ['file.txt', 'group', 'run'],
        ['group', 'file.txt', 'run'],
      ]) {
        expect(
          () => subject().parse(args),
          throwsA(
            isA<MambaParseException>().having(
              (error) => error.message,
              'message',
              contains('"file.txt"'),
            ),
          ),
        );
      }
    });

    test('rejects numeric positional candidates before the command path', () {
      final count = IntPositional('count');
      final numeric = parser(
        commands: [
          TestGroupCommand('group', [
            TestCommand('run', 'Run.', mandatoryPositionals: [count]),
          ], 'Group.'),
        ],
      );

      expect(
        () => numeric.parse(['-5', 'group', 'run']),
        throwsA(isA<MambaParseException>()),
      );
      expect(numeric.parse(['group', 'run', '-5']).$2(count), -5);
    });

    test('accepts positionals after the command path', () {
      expect(
        subject().parse(['group', 'run', 'file.txt']).$2(file),
        'file.txt',
      );
    });

    test('accepts positionals when no command token is explicit', () {
      expect(
        parser(mandatory: [file]).parse(['file.txt']).$2(file),
        'file.txt',
      );
    });

    test('rejects excess pre-command terms by placement before content', () {
      expect(
        () => subject().parse(['junk', 'group', 'run', 'file.txt']),
        throwsA(
          isA<MambaParseException>().having(
            (error) => error.message,
            'message',
            contains('"junk"'),
          ),
        ),
      );
    });
  });

  group('rejects unregistered terms', () {
    test('names the term and the categories available at the root', () {
      expect(
        rejectionOf(['extra']),
        '"extra" isn\'t a registered command, alias, or argument.',
      );
    });

    test('says subcommand once a group owns the registry', () {
      expect(
        rejectionOf(['git', 'extra']),
        '"extra" isn\'t a registered subcommand, alias, or argument.',
      );
    });

    test('withholds a suggestion when no registered name begins with it', () {
      expect(rejectionOf(['zzzzzzzz']), isNot(contains('Did you mean')));
    });

    test('offers a command the typed word is a prefix of', () {
      expect(rejectionOf(['gi']), contains("the command 'git'"));
    });

    test('offers an alias the typed word is a prefix of', () {
      expect(rejectionOf(['bl']), contains("the alias 'bld'"));
    });

    test('leads with the shorter name when a prefix matches twice', () {
      expect(
        rejectionOf(['bui']),
        contains("the command 'build' or the command 'build-all'"),
      );
    });

    test('offers a subcommand the typed word is a prefix of', () {
      expect(rejectionOf(['git', 'rem']), contains("the command 'remote'"));
    });

    test('never offers a positional by its parser-only name', () {
      final message = rejectionOf(['build', 'one', 'flie']);

      expect(message, isNot(contains('file')));
      expect(message, isNot(contains('Did you mean')));
    });

    test('stays silent about a word no name begins with', () {
      expect(rejectionOf(['bd']), isNot(contains('Did you mean')));
    });

    test('stays silent about a single letter', () {
      expect(rejectionOf(['b']), isNot(contains('Did you mean')));
    });

    test('produces the same message for the same input', () {
      expect(rejectionOf(['bui']), rejectionOf(['bui']));
    });
  });

  group('rejects unknown inputs', () {
    /// Reads the message a parse of [args] is rejected with.
    String rejectionOf(List<String> args) {
      try {
        parser(
          flags: [_trace, _force, _quiet, _level],
          options: [_output, _tags, _plain],
          paired: [_pair],
          selectedOptions: [_selected],
          accessors: [_database],
        ).parse(args);
      } on MambaParseException catch (error) {
        return error.message;
      }
      fail('${args.join(' ')} was accepted but should have been rejected.');
    }

    test('names the input and offers the flag it is a prefix of', () {
      expect(
        rejectionOf(['--tra']),
        allOf(startsWith('Unknown flag or option --tra.'), contains('--trace')),
      );
    });

    test('offers a repeatable option, which may be written more than once', () {
      expect(rejectionOf(['--ta']), contains('--tag'));
    });

    test('offers a member of a paired group', () {
      expect(rejectionOf(['--hos']), contains('--host'));
    });

    test('offers a member of a selected group', () {
      expect(rejectionOf(['--output-f']), contains('--output-file'));
    });

    test('offers a parseable dotted accessor leaf, never its container', () {
      expect(
        rejectionOf(['--datab']),
        'Unknown flag or option --datab. Did you mean --database.dsn?',
      );
    });

    test(
      'hidden flags and options remain accepted but are never suggested',
      () {
        final secret = StringOption('secret', hidden: true);
        final subject = parser(flags: [_quiet], options: [secret]);
        for (final prefix in ['qu', 'secr']) {
          expect(
            () => subject.parse(['--$prefix']),
            throwsA(
              isA<MambaParseException>().having(
                (error) => error.message,
                'message',
                'Unknown flag or option --$prefix.',
              ),
            ),
          );
        }
        final result = subject.parse(['--quiet', '--secret=accepted']);
        expect(result.$2(_quiet), isTrue);
        expect(result.$2(secret), 'accepted');
      },
    );

    test('effective overrides determine suggestion visibility and choices', () {
      final shared = ChoiceOption('format', choices: DiagnosticFormat.values);
      final local = ChoiceOption(
        'format',
        choices: [DiagnosticFormat.sourceJson],
        hidden: true,
      );
      final subject = parser(
        commands: [
          TestGroupCommand(
            'group',
            [
              TestCommand('run', 'Run.', options: [local]),
            ],
            'Group.',
            propagatedOptions: [shared],
          ),
        ],
      );
      expect(
        () => subject.parse(['group', 'run', '--forma']),
        throwsA(
          isA<MambaParseException>().having(
            (error) => error.message,
            'message',
            'Unknown flag or option --forma.',
          ),
        ),
      );
      expect(
        () => subject.parse(['group', 'run', '--format=plain-text']),
        throwsA(
          isA<MambaParseException>().having(
            (error) => error.message,
            'message',
            'Invalid choice for --format. Choose from: wire-json.',
          ),
        ),
      );
      final result = subject.parse(['group', 'run', '--format=wire-json']);
      expect(result.$2(shared), DiagnosticFormat.sourceJson);
      expect(result.$2(local), DiagnosticFormat.sourceJson);
    });

    test('hidden accessor ancestors suppress only their own subtree', () {
      final visible = AccessorStringOption('host');
      final hidden = AccessorStringOption('password');
      final hiddenRootLeaf = AccessorStringOption('token');
      final subject = parser(
        accessors: [
          AccessorListOption('server', [
            AccessorListOption('public', [visible]),
            AccessorListOption('empty', []),
            AccessorListOption('credentials', [hidden], hidden: true),
          ]),
          AccessorListOption('private', [hiddenRootLeaf], hidden: true),
        ],
      );
      expect(
        () => subject.parse(['--server']),
        throwsA(
          isA<MambaParseException>().having(
            (error) => error.message,
            'message',
            'Unknown flag or option --server. Did you mean --server.public.host?',
          ),
        ),
      );
      for (final prefix in ['server.cred', 'priva']) {
        expect(
          () => subject.parse(['--$prefix']),
          throwsA(
            isA<MambaParseException>().having(
              (error) => error.message,
              'message',
              'Unknown flag or option --$prefix.',
            ),
          ),
        );
      }
      final result = subject.parse([
        '--server.credentials.password=accepted',
        '--private.token=accepted',
      ]);
      expect(result.$2(hidden), 'accepted');
      expect(result.$2(hiddenRootLeaf), 'accepted');
    });

    test('leads with the shorter name when a prefix matches twice', () {
      expect(rejectionOf(['--out']), contains('--output or --output-file'));
    });

    test('stays silent when nothing begins with the input', () {
      expect(rejectionOf(['--qqqqqqqqqq']), isNot(contains('Did you mean')));
    });

    test('stays silent when nothing follows the dashes', () {
      expect(rejectionOf(['--otuput']), isNot(contains('Did you mean')));
    });

    test(
      'names the rejected letter and lists the shorts it could have used',
      () {
        expect(
          rejectionOf(['-z']),
          '"-z" isn\'t a registered short flag or option. '
          'Registered shorts: -h, -v, -t, -f, -l, -o.',
        );
      },
    );

    test('lists shorts declared by paired and selected members', () {
      final pair = PairedOptions<String>([
        PairStringOption('host', short: 'p'),
      ]);
      final selected = SelectedOptions<String>([
        PairStringOption('json', short: 'j'),
      ]);

      expect(
        () => parser(paired: [pair], selectedOptions: [selected]).parse(['-z']),
        throwsA(
          isA<MambaParseException>().having(
            (error) => error.message,
            'message',
            '"-z" isn\'t a registered short flag or option. '
                'Registered shorts: -h, -v, -p, -j.',
          ),
        ),
      );
    });

    test('leads the inventory with the built-in help short', () {
      expect(rejectionOf(['-z']), contains('Registered shorts: -h,'));
    });

    test('lists shorts in the message instead of guessing at a letter', () {
      expect(rejectionOf(['-z']), isNot(contains('Did you mean')));
    });

    test('withholds a hidden short from the inventory', () {
      expect(rejectionOf(['-z']), isNot(contains('-q')));
    });

    test('withholds an input that declares no short', () {
      expect(rejectionOf(['-z']), isNot(contains('--plain')));
    });
  });
}
