import 'dart:convert';
import 'dart:io';

import 'package:mamba/errors.dart';
import 'package:mamba/integrations.dart';
import 'package:mamba/mamba.dart';
import 'package:mamba/src/manual_formatter.dart';
import 'package:mamba/src/mdoc_formatter.dart';
import 'package:mamba/parser.dart';
import 'package:mamba/registry.dart';
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

import '../fixtures/rig/rig.dart';
import '../fixtures/sift/sift.dart' as sift;
import 'fixtures.dart';
import 'shell_support.dart';

enum Mode { json, text }

enum const TrailingLiteral(@override final String value)
    implements MambaEnumValue {
  ready('ready-now'),
  spaced('two words'),
  quoted("quote's"),
  expression(r'$(throw "unsafe")'),
}

enum const FishLiteral(@override final String value) implements MambaEnumValue {
  newline('one\ntwo'),
  dashNewline('--one\ntwo'),
  tab('one\ttwo'),
  ordinary('plain'),
}

/// Decodes Fish's public single-quoted argument syntax, not generator tables.
(String, int) _fishQuoted(String script, int start) {
  final value = StringBuffer();
  var index = start + 1;
  while (index < script.length) {
    final char = script[index++];
    if (char == "'") return (value.toString(), index);
    if (char == r'\' &&
        index < script.length &&
        (script[index] == r'\' || script[index] == "'")) {
      value.write(script[index++]);
    } else {
      value.write(char);
    }
  }
  throw FormatException('Unclosed Fish string literal');
}

final first = BooleanFlag('first');
final second = BooleanFlag('second');

/// The parse errors PowerShell's own parser reports for [script].
///
/// Returns null when no PowerShell is installed, so the check runs wherever a
/// shell exists and skips itself elsewhere instead of failing the build.
List<String>? _parseErrorsInPowerShell(String script) {
  final shell = _powershellShell();
  if (shell == null) return null;
  final file = File(
    '${Directory.systemTemp.path}/mamba-completion-${DateTime.now().microsecondsSinceEpoch}.ps1',
  );
  try {
    file.writeAsStringSync(script);
    final escaped = file.path.replaceAll("'", "''");
    final result = Process.runSync(shell, [
      '-NoProfile',
      '-Command',
      "\$e = \$null; "
          '[void][System.Management.Automation.Language.Parser]::'
          "ParseFile('$escaped', [ref]\$null, [ref]\$e); "
          r'$e | ForEach-Object { $_.Message }',
    ]);
    expect(result.exitCode, 0, reason: '${result.stderr}');
    return '${result.stdout}'
        .split('\n')
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .toList();
  } finally {
    if (file.existsSync()) file.deleteSync();
  }
}

String? _powershellShell() => firstShellOnPath(['pwsh', 'powershell.exe']);

final class _TestDirectory extends Mock implements Directory;

final class _TestFile extends Mock implements File;

RegistryFlag _flag(
  String name, {
  String? short,
  bool? defaultValue,
  bool? negatable,
  bool hidden = false,
  String? description,
}) => (
  name: name,
  short: short,
  defaultValue: defaultValue,
  negatable: negatable,
  hidden: hidden,
  description: description,
);

RegistryOption _option(
  String name, {
  String? short,
  bool required = false,
  bool hidden = false,
  String? description,
  String valueType = 'string',
  bool? repeatable,
  bool? unique,
  List<String>? choices,
  String? defaultValue,
  String? pattern,
  num? min,
  num? max,
  num? step,
  List<String>? pairedOptions,
  List<String>? suffixes,
}) => (
  name: name,
  short: short,
  required: required,
  hidden: hidden,
  description: description,
  valueType: valueType,
  repeatable: repeatable,
  unique: unique,
  choices: choices,
  defaultValue: defaultValue,
  pattern: pattern,
  min: min,
  max: max,
  step: step,
  pairedOptions: pairedOptions,
  allowedSchemes: null,
  suffixes: suffixes,
);

RegistryRecord _complexRecord() {
  final persistentFlags = [
    _flag(
      'verbose',
      short: 'V',
      defaultValue: false,
      negatable: true,
      description: 'Write extra detail.',
    ),
  ];
  final persistentOptions = [
    _option(
      'config',
      short: 'c',
      description: 'Configuration file.',
      defaultValue: 'mamba.yaml',
    ),
  ];
  final child = RegistryCommand(
    name: 'deploy',
    description: 'Deploy a release.\nWith care.',
    shortDescription: 'Deploy a release.',
    longDescription: 'With care.',
    aliases: const [Alias('ship')],
    flags: [
      _flag('force', short: 'f', defaultValue: true, description: 'Force it.'),
      _flag('attempts', short: 'a', description: 'Count attempts.'),
      _flag('private', hidden: true, description: 'Do not show.'),
    ],
    persistentFlags: persistentFlags,
    options: [
      _option(
        'region',
        short: 'r',
        required: true,
        description: 'Release region.',
        valueType: 'choice',
        choices: ['eu', 'us'],
      ),
      _option(
        'retries',
        description: 'Retry count.',
        valueType: 'int',
        min: 1,
        max: 3,
      ),
      _option(
        'ratio',
        description: 'Rollout ratio.',
        valueType: 'double',
        min: 0.0,
        max: 1.0,
        step: 0.5,
      ),
    ],
    persistentOptions: persistentOptions,
    positionals: [
      (
        name: 'target',
        allowedSchemes: null,
        required: true,
        description: 'Target environment.',
        choices: ['stage', 'production'],
        defaultValue: null,
        repeatable: true,
        max: 1,
        range: null,
        step: null,
        pattern: null,
        valueType: 'choice',
        suffixes: null,
        unique: null,
      ),
      (
        name: 'note',
        allowedSchemes: null,
        required: false,
        description: null,
        choices: null,
        defaultValue: null,
        repeatable: null,
        max: null,
        range: null,
        step: null,
        pattern: null,
        valueType: 'string',
        suffixes: null,
        unique: null,
      ),
    ],
    variadic: (
      description: 'Files to deploy.',
      choices: ['one.dart', 'two.dart'],
      pattern: null,
    ),
    accessors: [
      RegistryAccessor.group(
        name: 'remote',
        hidden: false,
        description: 'Remote configuration.',
        options: [
          RegistryAccessor.value(
            name: 'kind',
            valueType: 'choice',
            description: 'Remote kind.',
            choices: ['ssh', 'https'],
          ),
        ],
      ),
      RegistryAccessor.group(
        name: 'internal',
        hidden: true,
        options: [
          RegistryAccessor.value(
            name: 'token',
            valueType: 'string',
            description: 'Internal token.',
          ),
        ],
      ),
    ],
    commands: [
      RegistryCommand(
        name: 'status',
        description: 'Show deployment status.',
        shortDescription: 'Show deployment status.',
        aliases: const [Alias('state')],
        options: [_option('watch', description: 'Watch for changes.')],
      ),
    ],
  );

  return (
    name: 'mamba-tool',
    version: null,
    conflicts: const {},
    defaultCommandPath: null,
    description: 'Manage releases.\nUse responsibly.',
    shortDescription: 'Manage releases.',
    longDescription: 'Use responsibly.',
    exitStatuses: null,
    examples: null,
    environmentVariables: null,
    files: null,
    seeAlso: null,
    additionalSections: null,
    authoredPages: null,
    commands: [child],
    variadic: (
      description: 'Root files.',
      choices: const <String>[],
      pattern: null,
    ),
    positionals: [
      (
        name: 'workspace',
        allowedSchemes: null,
        required: true,
        description: 'Workspace name.',
        choices: ['core', 'docs'],
        defaultValue: null,
        repeatable: false,
        max: null,
        range: null,
        step: null,
        pattern: null,
        valueType: 'choice',
        suffixes: null,
        unique: null,
      ),
    ],
    flags: [
      _flag(
        'colour',
        short: 'C',
        defaultValue: true,
        negatable: true,
        description: 'Use colour.',
      ),
      _flag('quiet', short: 'q', description: 'Reduce output.'),
      _flag('plain', description: 'Use the default mode.'),
      _flag('hidden-flag', hidden: true, description: 'Do not show.'),
    ],
    persistentFlags: persistentFlags,
    options: [
      _option(
        'format',
        short: 'F',
        required: true,
        description: 'Output format.',
        valueType: 'choice',
        repeatable: true,
        unique: true,
        choices: ['json', 'text'],
      ),
      _option(
        'limit',
        short: 'l',
        description: 'Result limit.',
        valueType: 'int',
        min: 1,
        max: 3,
      ),
      _option(
        'scale',
        description: 'Scale factor.',
        valueType: 'double',
        min: 0.1,
        max: 0.3,
        step: 0.1,
      ),
      _option('path', description: 'Source path.', defaultValue: 'src'),
      _option('hidden-option', hidden: true, description: 'Do not show.'),
      _option(
        'credentials',
        required: true,
        description: 'Credential pair.',
        pairedOptions: ['secret'],
      ),
      _option('secret', hidden: true, description: 'Credential secret.'),
      _option('json', description: 'JSON mode.', valueType: 'choice'),
      _option('text', description: 'Text mode.', valueType: 'choice'),
      _option('input', description: 'Input file.', valueType: 'choice'),
      _option('output', description: 'Output file.', valueType: 'choice'),
    ],
    persistentOptions: persistentOptions,
    optionGroups: [
      (
        required: true,
        single: false,
        description: null,
        members: ['input', 'output'],
      ),
    ],
    accessors: [
      RegistryAccessor.group(
        name: 'network',
        hidden: false,
        description: 'Network settings.',
        options: [
          RegistryAccessor.value(
            name: 'protocol',
            valueType: 'choice',
            description: 'Network protocol.',
            choices: ['http', 'https'],
            defaultValue: 'https',
          ),
        ],
      ),
    ],
    inputScopes: null,
  );
}

RegistryRecord _emptyRecord() => (
  name: 'empty',
  version: null,
  conflicts: const {},
  defaultCommandPath: null,
  description: 'Empty command.',
  shortDescription: 'Empty command.',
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
  options: null,
  persistentOptions: null,
  optionGroups: null,
  accessors: null,
  inputScopes: null,
);

void main() {
  test('completes bounded integer and stepped double positionals', () {
    final registry = CommandRegistry.create(
      'probe',
      'Numeric positionals.',
      commands: [
        TestCommand(
          'run',
          'Run.',
          mandatoryPositionals: [
            IntPositional('count', range: (min: 1, max: 2)),
            DoublePositional('ratio', range: (min: 0.1, max: 0.3), step: 0.1),
          ],
        ),
      ],
    );

    final script = ToFishCompletionConverter(registry.toRecord()).convert();

    expect(script, contains('1'));
    expect(script, contains('0.1'));
    expect(script, contains('0.3'));
  });

  test('writes a Carapace numeric range for an integer accessor leaf', () {
    final registry = CommandRegistry.create(
      'probe',
      'Accessors.',
      accessors: [
        AccessorListOption('network', [
          AccessorIntOption('port', range: (min: 1, max: 3)),
        ]),
      ],
    );

    final completion = CarapaceSpecConverter(registry.toRecord()).convert();

    expect(completion, contains(r'$carapace.number.Range({start: 1, end: 3})'));
  });

  group('deprecated command alias candidates', () {
    final registry = CommandRegistry.create(
      'alias-probe',
      'Aliases.',
      commands: [
        TestGroupCommand(
          'remote',
          [
            TestCommand(
              'add',
              'Add.',
              aliases: const [Alias('a'), Alias('obsolete', deprecated: true)],
              options: [ChoiceOption('format', choices: Mode.values)],
            ),
          ],
          'Remotes.',
          aliases: const [Alias('r'), Alias('old', deprecated: true)],
        ),
      ],
    );
    final record = registry.toRecord();

    test('Bash filters offers but retains accepted alias routes', () {
      final script = ToBashCompletionConverter(record).convert();
      final offers = script
          .split('\n')
          .where((line) => line.contains('_mamba_filter "\$current"'));
      expect(offers.join('\n'), contains("'remote' 'r'"));
      expect(offers.join('\n'), contains("'add' 'a'"));
      expect(offers.join('\n'), isNot(contains("'old'")));
      expect(offers.join('\n'), isNot(contains("'obsolete'")));
      expect(script, contains('|old'));
      expect(script, contains('|obsolete'));
    });

    test('Zsh filters offers but retains alias patterns', () {
      final script = ToZshCompletionConverter(record).convert();
      expect(script, contains("'remote:Remotes.'"));
      expect(script, contains("'r:Alias for remote'"));
      expect(script, isNot(contains("'old:Alias for remote'")));
      expect(script, isNot(contains("'obsolete:Alias for add'")));
      expect(script, contains('remote|r|old'));
      expect(script, contains('add|a|obsolete'));
    });

    test('Fish filters offered names but retains alias path conditions', () {
      final script = ToFishCompletionConverter(record).convert();
      expect(script, contains("-a 'remote r'"));
      expect(script, contains("-a 'add a'"));
      expect(script, isNot(contains("-a 'remote r old'")));
      expect(script, isNot(contains("-a 'add a obsolete'")));
      expect(script, contains('remote,r,old'));
      expect(script, contains('add,a,obsolete'));
    });

    for (final shellName in ['powershell.exe', 'pwsh']) {
      final shell = firstShellOnPath([shellName]);
      test(
        'PowerShell filters offers and resolves old paths in $shellName',
        () {
          final directory = tempDirectory('mamba_alias_');
          final artifact = File('${directory.path}/aliases.ps1')
            ..writeAsStringSync(
              ToPowerShellCompletionConverter(record).convert(),
            );
          final harness = File('${directory.path}/harness.ps1')
            ..writeAsStringSync('''
\$ErrorActionPreference = 'Stop'
Set-StrictMode -Version 2
. '${artifact.path.replaceAll("'", "''")}'
function Assert-Names([string]\$line, [string]\$type, [string[]]\$expected) {
    \$results = [System.Management.Automation.CommandCompletion]::CompleteInput(\$line, \$line.Length, \$null)
    \$actual = @(\$results.CompletionMatches | Where-Object { \$_.ResultType -eq \$type } | ForEach-Object ListItemText)
    if ((\$actual -join '|') -cne (\$expected -join '|')) {
        throw "\$line expected [\$(\$expected -join '|')], got [\$(\$actual -join '|')]"
    }
}
Assert-Names 'alias-probe ' 'Command' @('remote', 'r')
Assert-Names 'alias-probe o' 'Command' @()
Assert-Names 'alias-probe old ' 'Command' @('add', 'a')
Assert-Names 'alias-probe old o' 'Command' @()
Assert-Names 'alias-probe old obsolete --format ' 'ParameterValue' @('json', 'text')
'ALIASES-OK'
''');
          final result = Process.runSync(shell!, [
            '-NoProfile',
            '-NonInteractive',
            '-File',
            harness.path,
          ]);
          expect(
            result.exitCode,
            0,
            reason: '${result.stdout}\n${result.stderr}',
          );
          expect(result.stdout, contains('ALIASES-OK'));
        },
        skip: shell == null
            ? '$shellName unavailable; runtime unverified'
            : false,
      );
    }

    final pinnedCarapace = File(
      '.dart_tool/carapace-1.8.0/carapace${Platform.isWindows ? '.exe' : ''}',
    );
    final carapace =
        Platform.environment['MAMBA_CARAPACE_BIN'] ??
        (pinnedCarapace.existsSync()
            ? pinnedCarapace.absolute.path
            : shellOnPath('carapace'));
    test(
      'Carapace runtime filters offers and resolves deprecated nested paths',
      () {
        final directory = tempDirectory('mamba_alias_carapace_');
        CarapaceSpecWriter(
          CarapaceSpecConverter(record),
          outputPath: '${directory.path}/carapace/specs/alias-probe.yaml',
        ).write();
        List<String> candidates(List<String> arguments) {
          final result = Process.runSync(
            carapace!,
            ['alias-probe', 'export', 'alias-probe', ...arguments],
            workingDirectory: directory.path,
            environment: {
              'XDG_CONFIG_HOME': directory.path,
              'APPDATA': directory.path,
              'CARAPACE_BRIDGES': '',
            },
          );
          expect(
            result.exitCode,
            0,
            reason: '${result.stdout}\n${result.stderr}',
          );
          final output = jsonDecode('${result.stdout}') as Map<String, Object?>;
          return (output['values'] as List<Object?>)
              .map(
                (value) => (value as Map<String, Object?>)['value'] as String,
              )
              .toList();
        }

        expect(candidates(['']), containsAll(['remote', 'r']));
        expect(candidates(['']), isNot(contains('old')));
        expect(candidates(['o']), isEmpty);
        expect(candidates(['old', '']), containsAll(['add', 'a']));
        expect(candidates(['old', '']), isNot(contains('obsolete')));
        expect(
          candidates(['old', 'obsolete', '--format', '']),
          containsAll(['json', 'text']),
        );
      },
      skip: carapace == null
          ? 'Native Carapace unavailable; runtime unverified'
          : false,
    );

    test(
      'Carapace keeps deprecated routes hidden instead of offering aliases',
      () {
        final spec =
            loadYaml(CarapaceSpecConverter(record).convert()) as YamlMap;
        final children = spec['commands'] as YamlList;
        final remote = children.first as YamlMap;
        expect(remote['name'], 'remote');
        expect(remote['aliases'], ['r']);
        final old = children.last as YamlMap;
        expect(old['name'], 'old');
        expect(old['hidden'], isTrue);
        expect(old['aliases'], isNull);
        final nested = remote['commands'] as YamlList;
        expect((nested.first as YamlMap)['aliases'], ['a']);
        expect((nested.last as YamlMap)['name'], 'obsolete');
        expect((nested.last as YamlMap)['hidden'], isTrue);
        expect((old['commands'] as YamlList).length, nested.length);
        expect(record.commands!.single.aliases!.last.deprecated, isTrue);
        expect(Parser(registry).parse(['old', 'obsolete']).$1, [
          'remote',
          'add',
        ]);
      },
    );
  });
  test('Fish static choices preserve newlines and omit native tab-description values', () {
    final option = RepeatableChoiceOption(
      'format',
      FishLiteral.values,
      unique: true,
    );
    final registry = CommandRegistry.create(
      'probe',
      'Literal choices.',
      options: [option],
    );
    final script = ToFishCompletionConverter(registry.toRecord()).convert();
    final candidates = <String>{};
    for (final match in RegExp("\\s-a\\s+'").allMatches(script)) {
      final (argument, _) = _fishQuoted(script, match.end - 1);
      if (argument.startsWith("'")) candidates.add(_fishQuoted(argument, 0).$1);
    }
    expect(candidates, {'one\ntwo', '--one\ntwo', 'plain'});
    expect(Parser(registry).parse(['--format=one\ttwo']).$2(option), [
      FishLiteral.tab,
    ]);
    expect(script, isNot(contains('one\ttwo')));
    for (final candidate in candidates) {
      expect(
        () => Parser(registry).parse(['--format=$candidate']),
        returnsNormally,
      );
    }
  });
  test('Fish static choices with short option cover short alias branch', () {
    final option = RepeatableChoiceOption(
      'format',
      FishLiteral.values,
      unique: true,
      short: 'f',
    );
    final registry = CommandRegistry.create(
      'probe',
      'Literal choices.',
      options: [option],
    );
    final script = ToFishCompletionConverter(registry.toRecord()).convert();
    expect(script, contains('-s f'));
    expect(script, isNot(contains('one\ttwo')));
  });
  test('Fish omits native tab-description choices across named, accessor, positional and trailing shapes', () {
    final record = CommandRegistry.create(
      'probe',
      'Tabs.',
      options: [
        ChoiceOption('format', choices: [FishLiteral.tab]),
      ],
      accessors: [
        AccessorListOption('settings', [
          AccessorChoiceOption('format', choices: [FishLiteral.tab]),
        ]),
      ],
      variadic: ChoiceVariadic(choices: [FishLiteral.tab]),
      commands: [
        TestCommand(
          'run',
          'Run.',
          mandatoryPositionals: [
            ChoicePositional('format', choices: [FishLiteral.tab]),
          ],
        ),
      ],
    ).toRecord();
    final script = ToFishCompletionConverter(record).convert();
    expect(script, isNot(contains('one\ttwo')));
    expect(record.options!.single.choices, ['one\ttwo']);
    expect(record.variadic!.choices, ['one\ttwo']);
    expect(record.commands!.single.positionals!.single.choices, ['one\ttwo']);
  });
  group('numeric accessor completion', () {
    test('offers exactly the stepped values enforced on the dotted leaf', () {
      const ratio = AccessorDoubleOption(
        'ratio',
        range: (min: 0.1, max: 0.8),
        step: 0.2,
      );
      final registry = CommandRegistry.create(
        'probe',
        'Accessors.',
        accessors: [
          AccessorListOption('config', [ratio]),
        ],
      );
      final record = registry.toRecord();
      for (final converter in <RegistryRecordConverter>[
        ToBashCompletionConverter(record),
        ToZshCompletionConverter(record),
        ToFishCompletionConverter(record),
        ToPowerShellCompletionConverter(record),
        CarapaceSpecConverter(record),
      ]) {
        final candidates = RegExp(r'''(["'])([+-]?[0-9]+\.[0-9]+)(?:\\)?\1''')
            .allMatches(converter.convert())
            .map((match) => match.group(2)!)
            .toSet();
        expect(
          candidates,
          unorderedEquals(['0.1', '0.3', '0.5', '0.7']),
          reason: '${converter.runtimeType}',
        );
        for (final candidate in candidates) {
          expect(
            Parser(registry).parse(['--config.ratio=$candidate']).$2(ratio),
            double.parse(candidate),
          );
        }
      }
    });
  });

  test('finite decimal artifacts contain only parser-accepted candidates in every converter', () {
    for (final (option, expected) in [
      (
        DoubleOption('ratio', range: (min: 0, max: 1), step: 0.3),
        ['0.0', '0.3', '0.6', '0.9'],
      ),
      (
        DoubleOption('tiny', range: (min: 1e-7, max: 3e-7), step: 1e-7),
        ['0.0000001', '0.0000002', '0.0000003'],
      ),
      (
        DoubleOption('shifted', range: (min: 1, max: 1.0000002), step: 1e-7),
        ['1.0'],
      ),
    ]) {
      final registry = CommandRegistry.create(
        'probe',
        'Finite decimals.',
        options: [option],
      );
      final record = registry.toRecord();
      for (final converter in [
        ToBashCompletionConverter(record),
        ToZshCompletionConverter(record),
        ToFishCompletionConverter(record),
        ToPowerShellCompletionConverter(record),
        CarapaceSpecConverter(record),
      ]) {
        // With one numeric declaration, standalone quoted decimals are its
        // static value literals. Fish additionally escapes their closing quote
        // inside the complete argument. Decode the logical numeric text without
        // depending on generated handler names, arrays, or table layouts.
        final candidates = RegExp(r'''(["'])([+-]?[0-9]+\.[0-9]+)(?:\\)?\1''')
            .allMatches(converter.convert())
            .map((match) => match.group(2)!)
            .toSet();
        expect(
          candidates,
          unorderedEquals(expected),
          reason: '${converter.runtimeType}: ${option.name}',
        );
        for (final candidate in candidates) {
          expect(
            () => Parser(registry).parse(['--${option.name}=$candidate']),
            returnsNormally,
            reason: '${converter.runtimeType}: $candidate',
          );
        }
      }
    }
  });
  test(
    'static decimal candidates reject invalid manually assembled ranges',
    () {
      final RegistryRecord record = (
        name: 'app',
        version: null,
        description: 'App.',
        shortDescription: 'App.',
        longDescription: null,
        exitStatuses: null,
        examples: null,
        environmentVariables: null,
        files: null,
        seeAlso: null,
        additionalSections: null,
        authoredPages: null,
        conflicts: const {},
        defaultCommandPath: null,
        commands: null,
        variadic: null,
        positionals: null,
        flags: null,
        persistentFlags: null,
        persistentOptions: null,
        optionGroups: null,
        accessors: null,
        inputScopes: null,
        options: [
          _option(
            'ratio',
            valueType: 'double',
            min: 0,
            max: 1,
            step: double.nan,
          ),
        ],
      );
      for (final converter in [
        ToBashCompletionConverter(record),
        ToZshCompletionConverter(record),
        ToFishCompletionConverter(record),
        ToPowerShellCompletionConverter(record),
        CarapaceSpecConverter(record),
      ]) {
        expect(converter.convert, throwsA(isA<MambaIntegrationException>()));
      }
    },
  );
  test(
    'required accessor metadata and hidden containers survive flattening',
    () {
      final record = CommandRegistry.create(
        'probe',
        'Accessors.',
        accessors: [
          AccessorListOption('config', [AccessorStringOption.required('host')]),
          AccessorListOption('secret', [
            AccessorStringOption('token'),
          ], hidden: true),
        ],
      ).toRecord();
      expect(
        CarapaceSpecConverter(record).convert(),
        contains('config.host!='),
      );
      expect(
        CarapaceSpecConverter(record).convert(),
        contains('--secret.token&='),
      );
      for (final converter in <RegistryRecordConverter>[
        ToBashCompletionConverter(record),
        ToZshCompletionConverter(record),
        ToFishCompletionConverter(record),
        ToPowerShellCompletionConverter(record),
      ]) {
        expect(converter.convert(), isNot(contains('--secret.token')));
      }
    },
  );
  group('completion converters', () {
    test('carries a selected group and whether it is exclusive', () {
      final record = CommandRegistry.create(
        'tool',
        'Tool.',
        selectedOptions: [
          SelectedOptions<String>([
            PairStringOption('json'),
            PairStringOption('text'),
          ]),
          SelectedOptions<String>.required([
            PairStringOption('all'),
            PairStringOption('none'),
          ], single: true),
        ],
      ).toRecord();

      expect(
        record.optionGroups!.map((group) => (group.required, group.single)),
        [(false, false), (true, true)],
      );
      expect(record.optionGroups!.map((group) => group.members), [
        ['json', 'text'],
        ['all', 'none'],
      ]);
      expect(record.options!.map((option) => option.pairedOptions), [
        <String>[],
        <String>[],
        <String>[],
        <String>[],
      ]);
      expect(() => record.optionGroups!.clear(), throwsUnsupportedError);
      expect(
        () => record.optionGroups!.first.members.clear(),
        throwsUnsupportedError,
      );
    });

    test('consume uniqueness metadata', () {
      final record = CommandRegistry.create(
        'tool',
        'Tool.',
        options: [
          RepeatableChoiceOption<Mode>('format', Mode.values, unique: true),
        ],
      ).toRecord();
      expect(
        ToFishCompletionConverter(record).convert(),
        contains('__mamba_unique_choices format _ json text'),
      );
      expect(CarapaceSpecConverter(record).convert(), contains('format'));
    });

    test('keep distinct names in distinct generated identifiers', () {
      final record = CommandRegistry.create(
        'probe',
        'Collision probe.',
        commands: [
          TestCommand('foo-bar', 'Hyphenated.', flags: [first]),
          TestCommand('foo_bar', 'Underscored.', flags: [second]),
        ],
      ).toRecord();

      final bash = ToBashCompletionConverter(record).convert();

      expect(bash, contains('--first'));
      expect(bash, contains('--second'));
      final identifiers = RegExp(r'_probe_foo_(2D|5F)bar_completion')
          .allMatches(bash)
          .map((match) => match.group(0))
          .toSet();
      expect(identifiers, hasLength(2), reason: bash);
    });

    test('PowerShell trailing choices need no repeatability metadata', () {
      final record = CommandRegistry.create(
        'probe',
        'Trailing choices.',
        commands: [
          TestCommand(
            'run',
            'Run.',
            variadic: ChoiceVariadic(choices: Mode.values),
          ),
        ],
      ).toRecord();
      final script = ToPowerShellCompletionConverter(record).convert();

      expect(script, contains("Choices = @('json', 'text')"));
      expect(script, isNot(contains(r'$handler.Repeatable')));
    });

    for (final shellName in ['powershell.exe', 'pwsh']) {
      final shell = firstShellOnPath([shellName]);
      test(
        'PowerShell trailing choices execute safely in $shellName',
        () {
          final directory = tempDirectory('mamba_trailing_');
          final input = NormalPositional('source');
          final registry = CommandRegistry.create(
            'choice-probe',
            'Trailing choices.',
            commands: [
              TestCommand(
                'run',
                'Run.',
                aliases: const [Alias('r')],
                mandatoryPositionals: [input],
                options: [ChoiceOption('format', choices: Mode.values)],
                variadic: ChoiceVariadic(choices: TrailingLiteral.values),
              ),
              TestCommand('raw', 'Raw.', variadic: NormalVariadic()),
            ],
          );
          final artifact = File('${directory.path}/choices.ps1')
            ..writeAsStringSync(
              ToPowerShellCompletionConverter(registry.toRecord()).convert(),
            );
          final harness = File('${directory.path}/harness.ps1')
            ..writeAsStringSync('''
\$ErrorActionPreference = 'Stop'
Set-StrictMode -Version 2
. '${artifact.path.replaceAll("'", "''")}'
. '${artifact.path.replaceAll("'", "''")}'
function Assert-Choices([string]\$line, [string[]]\$expected) {
    \$result = [System.Management.Automation.CommandCompletion]::CompleteInput(\$line, \$line.Length, \$null)
    \$actual = @(\$result.CompletionMatches | Where-Object { \$_.ResultType -eq 'ParameterValue' } | ForEach-Object ListItemText)
    if ((\$actual -join '|') -cne (\$expected -join '|')) {
        throw "\$line expected [\$(\$expected -join '|')], got [\$(\$actual -join '|')]"
    }
}
Assert-Choices 'choice-probe run source -- ' @('ready-now', 'two words', 'quote''s', '\$(throw "unsafe")')
Assert-Choices 'choice-probe r source -- re' @('ready-now')
Assert-Choices 'choice-probe run --format json source -- tw' @('two words')
Assert-Choices 'choice-probe run source -- ready-now ' @()
Assert-Choices 'choice-probe run source -- ready-now tw' @()
Assert-Choices 'choice-probe raw -- ' @()
Assert-Choices 'choice-probe raw -- arbitrary --flags ' @()
function Echo-Literal([string]\$value) { \$value }
\$line = 'choice-probe run source -- '
\$results = [System.Management.Automation.CommandCompletion]::CompleteInput(\$line, \$line.Length, \$null).CompletionMatches
foreach (\$match in \$results) {
    if (\$match.ResultType -eq 'ParameterValue') {
        \$value = Invoke-Expression ('Echo-Literal ' + \$match.CompletionText)
        if (\$value -cne \$match.ListItemText) { throw 'Trailing choice did not round-trip literally' }
    }
}
'CHOICES-OK'
''');
          final result = Process.runSync(shell!, [
            '-NoProfile',
            '-NonInteractive',
            '-File',
            harness.path,
          ]);
          expect(
            result.exitCode,
            0,
            reason: '${result.stdout}\n${result.stderr}',
          );
          expect(result.stdout, contains('CHOICES-OK'));
          for (final choice in TrailingLiteral.values) {
            final parsed = Parser(registry)
                .parse(['run', 'source', '--', choice.value]);
            expect(parsed.$2(input), 'source');
            expect(parsed.$3, [choice.value]);
          }
        },
        skip: shell == null
            ? '$shellName unavailable; runtime unverified'
            : false,
      );
    }

    test('give every generated PowerShell script a parsable syntax', () {
      final record = CommandRegistry.create(
        'probe',
        'Scoped names.',
        commands: [
          TestGroupCommand('admin', [
            TestCommand(
              'status',
              'Show admin status.',
              aliases: const [Alias('st')],
            ),
          ], 'Admin.'),
          TestGroupCommand('server', [
            TestCommand(
              'status',
              'Show server status.',
              aliases: const [Alias('st')],
            ),
          ], 'Server.'),
        ],
      ).toRecord();

      final script = ToPowerShellCompletionConverter(record).convert();

      final errors = _parseErrorsInPowerShell(script);
      if (errors != null) expect(errors, isEmpty);
    }, skip: _powershellShell() == null ? 'PowerShell is not installed' : null);

    test('keep nested paths whose flattened identifiers could collide', () {
      final record = CommandRegistry.create(
        'probe',
        'Nested collisions.',
        commands: [
          TestGroupCommand('a-b', [
            TestCommand('c', 'Leaf of a-b.'),
          ], 'Group a-b.'),
          TestGroupCommand('a', [TestCommand('b-c', 'Leaf of a.')], 'Group a.'),
        ],
      ).toRecord();

      final bash = ToBashCompletionConverter(record).convert();

      expect(
        bash,
        allOf(
          contains('_probe_a_2Db_c_completion'),
          contains('_probe_a_b_2Dc_completion'),
        ),
      );
    });

    test('read one integer syntax in every input shape', () {
      final pair = PairedOptions<int>([
        PairIntOption('host'),
        PairIntOption('port'),
      ]);
      final registry = CommandRegistry.create(
        'probe',
        'Integer shapes.',
        options: [RepeatableIntOption('retries'), IntOption('count')],
        pairedOptions: [pair],
        accessors: [
          AccessorListOption('limits', [AccessorIntOption.required('max')]),
        ],
      );

      for (final args in [
        ['--retries', '0x10'],
        ['--retries=0x10'],
        ['--count', '0x10'],
        ['--host', '0x10', '--port', '80'],
        ['--limits.max', '0x10'],
      ]) {
        expect(
          () => Parser(registry).parse(args),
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

    test('tell an unsupported bash why the completion cannot load', () {
      final script = ToBashCompletionConverter(_complexRecord()).convert();

      expect(script, contains(r'((BASH_VERSINFO[0] < 4))'));
      expect(
        script,
        contains('mamba-tool: completion requires bash 4 or newer'),
      );
      expect(
        script.indexOf('BASH_VERSINFO'),
        lessThan(script.indexOf('declare -A')),
        reason: 'the guard has to run before anything the old bash rejects',
      );
    });

    test('render rich command metadata for every shell', () {
      final record = _complexRecord();
      final bash = ToBashCompletionConverter(record).convert();
      final zsh = ToZshCompletionConverter(record).convert();
      final fish = ToFishCompletionConverter(record).convert();
      final powerShell = ToPowerShellCompletionConverter(record).convert();

      expect(bash, allOf(contains('--no-colour'), contains("'0.1'")));
      expect(bash, contains('_mamba_2Dtool_deploy_status_completion'));
      expect(
        zsh,
        allOf(
          contains("'--no-colour[Use colour.]'"),
          contains('_numbers -l 1 -m 3'),
        ),
      );
      expect(zsh, contains("'1:workspace:"));
      expect(zsh, contains("compadd -- 'core' 'docs'"));
      expect(fish, contains("complete -c mamba-tool -s C -l colour"));
      expect(fish, contains('__mamba_unique_choices format F json text'));
      expect(fish, isNot(contains('-l internal.token')));
      expect(
        powerShell,
        allOf(contains("Name = 'ship'"), contains("Canonical = 'deploy'")),
      );
      expect(powerShell, contains("'root.deploy.--ratio'"));
      expect(powerShell, contains("'0.5'"));
    });

    test('zsh escapes individual backslashes in descriptions', () {
      final base = _emptyRecord();
      final record = (
        name: base.name,
        version: base.version,
        description: base.description,
        shortDescription: base.shortDescription,
        longDescription: base.longDescription,
        exitStatuses: base.exitStatuses,
        examples: base.examples,
        environmentVariables: base.environmentVariables,
        files: base.files,
        seeAlso: base.seeAlso,
        additionalSections: base.additionalSections,
        authoredPages: base.authoredPages,
        commands: base.commands,
        conflicts: base.conflicts,
        defaultCommandPath: base.defaultCommandPath,
        variadic: base.variadic,
        positionals: base.positionals,
        flags: [_flag('verbose', description: 'Use C\\tmp\\')],
        persistentFlags: base.persistentFlags,
        options: base.options,
        persistentOptions: base.persistentOptions,
        optionGroups: base.optionGroups,
        accessors: base.accessors,
        inputScopes: base.inputScopes,
      );

      final zsh = ToZshCompletionConverter(record).convert();

      expect(zsh, contains(r'--verbose[Use C\\tmp\\]'));
    });

    test('strips lightweight markup from completion descriptions', () {
      final base = _emptyRecord();
      final record = (
        name: base.name,
        version: base.version,
        description: base.description,
        shortDescription: base.shortDescription,
        longDescription: base.longDescription,
        exitStatuses: base.exitStatuses,
        examples: base.examples,
        environmentVariables: base.environmentVariables,
        files: base.files,
        seeAlso: base.seeAlso,
        additionalSections: base.additionalSections,
        authoredPages: base.authoredPages,
        commands: base.commands,
        conflicts: base.conflicts,
        defaultCommandPath: base.defaultCommandPath,
        variadic: base.variadic,
        positionals: base.positionals,
        flags: [_flag('verbose', description: 'Use *careful* `mode` output.')],
        persistentFlags: base.persistentFlags,
        options: base.options,
        persistentOptions: base.persistentOptions,
        optionGroups: base.optionGroups,
        accessors: base.accessors,
        inputScopes: base.inputScopes,
      );

      final zsh = ToZshCompletionConverter(record).convert();
      final fish = ToFishCompletionConverter(record).convert();

      expect(zsh, contains('Use careful mode output.'));
      expect(zsh, isNot(contains('*careful*')));
      expect(fish, contains('Use careful mode output.'));
      expect(fish, isNot(contains('*careful*')));
    });

    test('respects repeated positional maximum in every shell', () {
      final record = _complexRecord();
      final bash = ToBashCompletionConverter(record).convert();
      final zsh = ToZshCompletionConverter(record).convert();
      final fish = ToFishCompletionConverter(record).convert();
      final powerShell = ToPowerShellCompletionConverter(record).convert();
      final carapace = CarapaceSpecConverter(record).convert();
      expect(bash, contains('    0)'));
      expect(bash, isNot(contains('    0|1)')));
      expect(zsh, contains("'1:target:"));
      expect(zsh, isNot(contains("'2:target:")));
      expect(fish, contains('__mamba_positional_slot 0'));
      expect(fish, isNot(contains('__mamba_positional_slot 1')));
      expect(powerShell, contains('    0 = [PSCustomObject]@{'));
      expect(powerShell, isNot(contains('    1 = [PSCustomObject]@{')));
      expect(RegExp(r'- - "stage"').allMatches(carapace), hasLength(1));
    });

    test('render empty command records', () {
      final record = _emptyRecord();

      expect(
        ToBashCompletionConverter(record).convert(),
        contains('complete -F _empty_completion empty'),
      );
      expect(
        ToZshCompletionConverter(record).convert(),
        contains('compdef _empty empty'),
      );
      expect(
        ToFishCompletionConverter(record).convert(),
        contains('# Completion for empty: Empty command.'),
      );
      expect(
        ToPowerShellCompletionConverter(record).convert(),
        contains("-CommandName 'empty'"),
      );
    });
  });

  group('Carapace native suffix filtering', () {
    final pinned = File(
      '.dart_tool/carapace-1.8.0/carapace${Platform.isWindows ? '.exe' : ''}',
    );
    final runtime =
        Platform.environment['MAMBA_CARAPACE_BIN'] ??
        (pinned.existsSync() ? pinned.absolute.path : shellOnPath('carapace'));
    test(
      'exports matching suffixes and navigation directories for options and positionals',
      () {
        final directory = Directory.systemTemp.createTempSync(
          'mamba-suffix-test-',
        );
        try {
          for (final name in [
            'one.txt',
            'two.md',
            'three.json',
            'archive.tar.gz',
            'bare-txt',
            'go.mod',
          ]) {
            File('${directory.path}/$name').writeAsStringSync('fixture');
          }
          Directory('${directory.path}/nested').createSync();
          final record = CommandRegistry.create(
            'suffix-probe',
            'Suffix probe.',
            options: [
              const FilePathOption(
                'file',
                short: 'f',
                suffixes: ['.txt', '.md'],
              ),
              const FilePathOption('literal', suffixes: ['.txt', '.mod']),
              const FolderPathOption('folder'),
            ],
            commands: [
              TestCommand(
                'read',
                'Read.',
                mandatoryPositionals: [
                  FilePathPositional('input', suffixes: ['.tar.gz']),
                ],
              ),
            ],
          ).toRecord();
          CarapaceSpecWriter(
            CarapaceSpecConverter(record),
            outputPath: '${directory.path}/carapace/specs/suffix-probe.yaml',
          ).write();
          List<String> candidates(List<String> arguments) {
            final result = Process.runSync(
              runtime!,
              ['suffix-probe', 'export', 'suffix-probe', ...arguments],
              workingDirectory: directory.path,
              environment: {
                'XDG_CONFIG_HOME': directory.path,
                'APPDATA': directory.path,
                'CARAPACE_BRIDGES': '',
              },
            );
            expect(result.exitCode, 0, reason: '${result.stderr}');
            final output =
                jsonDecode('${result.stdout}') as Map<String, Object?>;
            final values = output['values'] as List<Object?>;
            return values
                .map(
                  (value) => (value as Map<String, Object?>)['value'] as String,
                )
                .toList();
          }

          final files = candidates(['--file', '']);
          expect(files, containsAll(['one.txt', 'two.md', 'nested/']));
          expect(files, isNot(contains('three.json')));
          expect(files, isNot(contains('archive.tar.gz')));
          expect(files, isNot(contains('bare-txt')));
          expect(
            candidates(['--literal', '']),
            containsAll(['one.txt', 'go.mod']),
          );
          expect(candidates(['--literal', '']), isNot(contains('bare-txt')));
          expect(candidates(['-f', '']), unorderedEquals(files));
          expect(
            candidates(['--file=']),
            containsAll(['--file=one.txt', '--file=two.md']),
          );
          final positional = candidates(['read', '']);
          expect(positional, containsAll(['archive.tar.gz', 'nested/']));
          expect(positional, isNot(contains('one.txt')));
          expect(
            candidates(['--folder', '']),
            unorderedEquals(['carapace/', 'nested/']),
          );
        } finally {
          directory.deleteSync(recursive: true);
        }
      },
      skip: runtime == null
          ? 'Native Carapace is unavailable; set MAMBA_CARAPACE_BIN.'
          : null,
    );
  });

  group('Carapace typed paths and URLs', () {
    test(
      'file filters preserve parser suffix semantics and extensionless hints',
      () {
        const archive = FilePathOption(
          'archive',
          suffixes: ['.tar.gz', '.TXT'],
        );
        const any = FilePathOption('any');
        final registry = CommandRegistry.create(
          'app',
          'App.',
          options: [archive, any],
        );
        final spec = CarapaceSpecConverter(registry.toRecord()).convert();
        expect(spec, contains(r'$files([.tar.gz, .TXT])'));
        expect(spec, contains(r'$files'));
        final parser = Parser(registry);
        for (final value in ['a.tar.gz', 'a.TXT']) {
          expect(parser.parse(['--archive=$value']).$2(archive), value);
        }
        for (final value in ['a.TAR.GZ', 'a.txt', 'README']) {
          expect(
            () => parser.parse(['--archive=$value']),
            throwsA(isA<MambaParseException>()),
          );
        }
        expect(parser.parse(['--any=README']).$2(any), 'README');
      },
    );
    test(
      'uses identical producers for positional slots and all file option forms',
      () {
        final record = CommandRegistry.create(
          'tool',
          'Tool.',
          options: [
            FilePathOption('file', suffixes: ['.txt', '.md']),
            FilePathOption.required('source', suffixes: ['.txt', '.md']),
            FilePathOption.withDefault(
              'output',
              defaultValue: 'out.txt',
              suffixes: ['.txt', '.md'],
            ),
            RepeatableFilePathOption('files', suffixes: ['.txt', '.md']),
            RepeatableFilePathOption.required(
              'sources',
              suffixes: ['.txt', '.md'],
            ),
            RepeatableFilePathOption.withDefault(
              'outputs',
              defaultValue: ['out.txt'],
              suffixes: ['.txt', '.md'],
            ),
            FolderPathOption('folder'),
            UrlOption('url'),
          ],
          commands: [
            TestCommand(
              'read',
              'Read.',
              mandatoryPositionals: [
                RepeatedFilePathPositional(
                  'inputs',
                  max: 2,
                  suffixes: ['.txt', '.md'],
                ),
                FolderPathPositional('directory'),
                UrlPositional('endpoint'),
              ],
            ),
          ],
        ).toRecord();
        final spec = CarapaceSpecConverter(record).convert();
        expect(
          RegExp(r'\$files\(\[\.txt, \.md\]\)').allMatches(spec),
          hasLength(14),
        );
        expect(spec, contains(r'$directories'));
        expect(spec, contains(r'$carapace.net.http.Urls'));
        expect(spec, isNot(contains('?=')));
        expect(spec, contains('--source!='));
      },
    );
    test('optional and defaulted file positional forms carry the same suffix arrays', () {
      final suffixes = ['.txt', '.tar.gz'];
      final record = CommandRegistry.create(
        'tool',
        'Tool.',
        commands: [
          TestCommand(
            'read',
            'Read.',
            discretionaryPositionals: [
              FilePathPositional.optional('file', suffixes: suffixes),
              FilePathPositional.withDefault(
                'default-file',
                defaultValue: 'a.txt',
                suffixes: suffixes,
              ),
              RepeatedFilePathPositional.optional(
                'files',
                max: 2,
                suffixes: suffixes,
              ),
              RepeatedFilePathPositional.withDefault(
                'default-files',
                max: 2,
                defaultValue: ['a.txt'],
                suffixes: suffixes,
              ),
            ],
          ),
        ],
      ).toRecord();
      suffixes.clear();
      final spec = CarapaceSpecConverter(record).convert();
      expect(
        RegExp(r'\$files\(\[\.txt, \.tar.gz\]\)').allMatches(spec),
        hasLength(6),
      );
      for (final input in record.commands!.single.positionals!) {
        expect(input.suffixes, ['.txt', '.tar.gz']);
        expect(() => input.suffixes!.clear(), throwsUnsupportedError);
      }
    });
    test('manual persistent options get actions and local overrides win', () {
      final base = _emptyRecord();
      final record = (
        name: base.name,
        version: base.version,
        description: base.description,
        shortDescription: base.shortDescription,
        longDescription: base.longDescription,
        exitStatuses: base.exitStatuses,
        examples: base.examples,
        environmentVariables: base.environmentVariables,
        files: base.files,
        seeAlso: base.seeAlso,
        additionalSections: base.additionalSections,
        authoredPages: base.authoredPages,
        commands: <RegistryCommand>[
          RegistryCommand(
            name: 'read',
            description: 'Read.',
            shortDescription: 'Read.',
            persistentOptions: [
              _option('file', valueType: 'file', suffixes: ['.txt']),
              _option('folder', valueType: 'folder'),
            ],
            options: [
              _option('file', valueType: 'file', suffixes: ['.md']),
            ],
          ),
        ],
        conflicts: base.conflicts,
        defaultCommandPath: base.defaultCommandPath,
        variadic: base.variadic,
        positionals: base.positionals,
        flags: base.flags,
        persistentFlags: base.persistentFlags,
        options: base.options,
        persistentOptions: base.persistentOptions,
        optionGroups: base.optionGroups,
        accessors: base.accessors,
        inputScopes: base.inputScopes,
      );
      final spec = CarapaceSpecConverter(record).convert();
      expect(spec, contains(r'$files([.md])'));
      expect(spec, isNot(contains(r'$files([.txt])')));
      expect(spec, contains(r'$directories'));
    });
    test(
      'URL defaults never become completion values or native flag defaults',
      () {
        final spec = CarapaceSpecConverter(
          CommandRegistry.create(
            'tool',
            'Tool.',
            options: [
              UrlOption.withDefault(
                'url',
                defaultValue: UrlValue.parse(
                  'https://example.com/?q=fixture-private',
                ),
              ),
            ],
            commands: [
              TestCommand(
                'read',
                'Read.',
                discretionaryPositionals: [
                  RepeatedUrlPositional.withDefault(
                    'urls',
                    max: 2,
                    defaultValue: [UrlValue.parse('https://example.com')],
                  ),
                ],
              ),
            ],
          ).toRecord(),
        ).convert();
        expect(spec, isNot(contains('fixture-private')));
        expect(spec, isNot(contains('[URL]')));
        expect(spec, contains(r'$carapace.net.http.Urls'));
      },
    );
    test(
      'plain overrides emit empty actions and boolean defaults are strings',
      () {
        final record = CommandRegistry.create(
          'tool',
          'Tool.',
          flags: [BooleanFlag('enabled', defaultValue: true)],
          options: [StringOption('plain')],
        ).toRecord();
        final spec = CarapaceSpecConverter(record).convert();
        expect(spec, contains('plain: []'));
        expect(spec, contains('default: "true"'));
      },
    );
    test(
      'unfiltered files use the bare macro and unsafe manual suffixes fail',
      () {
        final spec = CarapaceSpecConverter(
          CommandRegistry.create(
            'tool',
            'Tool.',
            options: [FilePathOption('file')],
          ).toRecord(),
        ).convert();
        expect(spec, contains('"\$files"'));
        final base = _emptyRecord();
        for (final suffix in [
          '',
          '.',
          'txt',
          'go.mod',
          '.txt], .md',
          '.txt\n',
        ]) {
          for (final location in ['option', 'persistent', 'positional']) {
            final file = _option('file', valueType: 'file', suffixes: [suffix]);
            final unsafe = (
              name: base.name,
              version: base.version,
              description: base.description,
              shortDescription: base.shortDescription,
              longDescription: base.longDescription,
              exitStatuses: base.exitStatuses,
              examples: base.examples,
              environmentVariables: base.environmentVariables,
              files: base.files,
              seeAlso: base.seeAlso,
              additionalSections: base.additionalSections,
              authoredPages: base.authoredPages,
              commands: base.commands,
              conflicts: base.conflicts,
              defaultCommandPath: base.defaultCommandPath,
              variadic: base.variadic,
              positionals: location == 'positional'
                  ? <RegistryPositional>[
                      (
                        name: 'file',
                        required: true,
                        description: null,
                        choices: null,
                        defaultValue: null,
                        repeatable: null,
                        max: null,
                        range: null,
                        step: null,
                        pattern: null,
                        valueType: 'file',
                        allowedSchemes: null,
                        suffixes: [suffix],
                        unique: null,
                      ),
                    ]
                  : null,
              flags: base.flags,
              persistentFlags: base.persistentFlags,
              options: location == 'option' ? [file] : null,
              persistentOptions: location == 'persistent' ? [file] : null,
              optionGroups: base.optionGroups,
              accessors: base.accessors,
              inputScopes: base.inputScopes,
            );
            expect(
              () => CarapaceSpecConverter(unsafe).convert(),
              throwsA(
                isA<MambaIntegrationException>().having(
                  (error) => error.toString(),
                  'diagnostic',
                  contains('leading dot'),
                ),
              ),
              reason: '$location must reject suffix "$suffix"',
            );
          }
        }
      },
    );
  });

  group('Carapace conversion', () {
    test('does not require every member of a required selected group', () {
      final record = CommandRegistry.create(
        'tool',
        'Tool.',
        pairedOptions: [
          PairedOptions<String>.required([
            PairStringOption('host'),
            PairStringOption('port'),
          ]),
        ],
        selectedOptions: [
          SelectedOptions<String>.required([
            PairStringOption('json'),
            PairStringOption('text'),
          ], single: true),
          SelectedOptions<String>.required([
            PairStringOption('log'),
            PairStringOption('report'),
          ]),
        ],
      ).toRecord();
      final completion = CarapaceSpecConverter(record).convert();

      expect(completion, contains('--host!='));
      expect(completion, contains('--port!='));
      for (final name in ['json', 'text', 'log', 'report']) {
        expect(completion, contains('--$name='));
        expect(completion, isNot(contains('--$name!=')));
      }
    });
    test('uses max as the maximum number of positional slots', () {
      final completion = CarapaceSpecConverter(_complexRecord()).convert();
      expect(RegExp(r'- - "stage"').allMatches(completion), hasLength(1));
      expect(completion, contains('        - []'));
    });
    test('maps paired, grouped, persistent, and accessor valueOf', () {
      final completion = CarapaceSpecConverter(_complexRecord()).convert();

      expect(completion, contains('persistentflags:'));
      expect(completion, contains('--no-colour'));
      expect(completion, contains('--credentials!='));
      expect(completion, contains('--secret!='));
      expect(completion, contains('--input!='));
      expect(completion, contains('network.protocol'));
      expect(
        completion,
        contains(r'$carapace.number.Range({start: 1, end: 3})'),
      );
      expect(completion, contains('dashany:'));
    });
  });

  group('Carapace spec writer', () {
    test('resolves both development and platform spec paths', () {
      final converter = CarapaceSpecConverter(_emptyRecord());
      final development = CarapaceSpecWriter(converter, development: true);
      final platform = CarapaceSpecWriter(converter);

      expect(
        development.path,
        contains(
          '${Platform.pathSeparator}carapace${Platform.pathSeparator}specs${Platform.pathSeparator}empty.yaml',
        ),
      );
      expect(platform.path, endsWith('${Platform.pathSeparator}empty.yaml'));
    });

    test('writes a spec through the file-system boundary', () {
      final directory = _TestDirectory();
      final file = _TestFile();
      final writer = CarapaceSpecWriter(
        CarapaceSpecConverter(_emptyRecord()),
        outputPath: 'nested${Platform.pathSeparator}empty.yaml',
      );
      when(() => file.parent).thenReturn(directory);
      when(() => directory.createSync(recursive: true)).thenReturn(null);
      when(() => file.writeAsStringSync(any())).thenReturn(null);

      String? createdPath;
      final written = IOOverrides.runZoned(
        writer.write,
        createFile: (path) {
          createdPath = path;
          return file;
        },
      );

      expect(createdPath, 'nested${Platform.pathSeparator}empty.yaml');
      expect(written, same(file));
      verify(() => directory.createSync(recursive: true)).called(1);
      final content =
          verify(() => file.writeAsStringSync(captureAny())).captured.single
              as String;
      expect(content, contains('name: "empty"'));
    });

    test('wraps file-system failures in an integration exception', () {
      final directory = _TestDirectory();
      final file = _TestFile();
      final writer = CarapaceSpecWriter(
        CarapaceSpecConverter(_emptyRecord()),
        outputPath: 'nested${Platform.pathSeparator}empty.yaml',
      );
      when(() => file.parent).thenReturn(directory);
      when(() => directory.createSync(recursive: true))
          .thenThrow(FileSystemException('cannot create directory'));

      String? createdPath;
      expect(
        () => IOOverrides.runZoned(
          writer.write,
          createFile: (path) {
            createdPath = path;
            return file;
          },
        ),
        throwsA(isA<MambaIntegrationException>()),
      );
      expect(createdPath, 'nested${Platform.pathSeparator}empty.yaml');
    });
  });

  group('completion fixtures', () {
    test('the checked-in PowerShell fixture parses', () {
      final checkedIn = File('fixtures/rig/completions/rig.ps1')
          .readAsStringSync();
      final errors = _parseErrorsInPowerShell(checkedIn);

      if (errors != null) expect(errors, isEmpty);
    }, skip: _powershellShell() == null ? 'PowerShell is not installed' : null);

    test('checked-in rig completions match generated artifacts', () {
      final record = CommandRegistry.create(
        'rig',
        'Completion fixture.',
        commands: [RigCommand()],
      ).toRecord();

      // The fixtures only earn their keep if the record is a real one, so the
      // shapes every converter has to render are asserted before comparing.
      final root = record.commands!.single;
      expect(root.name, 'rig');
      final deploy = root.commands!.singleWhere((c) => c.name == 'deploy');
      expect(root.commands!.map((command) => command.name), [
        'deploy',
        'status',
      ]);
      expect(
        deploy.options!.where((option) => option.required).map((o) => o.name),
        containsAll(['format', 'token']),
      );
      expect(
        deploy.options!
            .where((option) => option.repeatable == true)
            .map((o) => o.name),
        ['tag'],
      );
      expect(
        deploy.flags!.where((flag) => flag.hidden).map((flag) => flag.name),
        ['quiet'],
      );
      // Both kinds of group reach `optionGroups`, so a selected group no longer
      // arrives as members that happen to be independent.
      expect(deploy.optionGroups!.map((group) => group.members), [
        ['host', 'port'],
        ['log', 'report'],
      ]);
      expect(
        deploy.options!.map((option) => option.name),
        containsAll(['log', 'report']),
      );
      expect(deploy.accessors!.map((accessor) => accessor.name), ['database']);
      expect(deploy.variadic, isNotNull);
      expect(
        root.commands!
            .singleWhere((c) => c.name == 'status')
            .positionals!
            .single
            .max,
        3,
      );

      final completions = <String, String>{
        'rig.bash': ToBashCompletionConverter(record).convert(),
        '_rig': ToZshCompletionConverter(record).convert(),
        'rig.fish': ToFishCompletionConverter(record).convert(),
        'rig.ps1': ToPowerShellCompletionConverter(record).convert(),
        'rig.yaml': CarapaceSpecConverter(record).convert(),
      };
      for (final entry in completions.entries) {
        expect(
          File('fixtures/rig/completions/${entry.key}').readAsStringSync(),
          entry.value,
          reason:
              'Run `dart run tool/regenerate_fixtures.dart` to refresh '
              'fixtures/rig/completions/${entry.key}.',
        );
      }
    });
  });

  group('manual fixtures', () {
    Map<String, List<int>> readManualTree(String root) {
      final normalizedRoot = root.replaceAll(r'\', '/');
      return {
        for (final file in Directory(
          root,
        ).listSync(recursive: true).whereType<File>())
          file.path.replaceAll(r'\', '/').substring(normalizedRoot.length + 1):
              file.readAsBytesSync(),
      };
    }

    void expectManualTree(String root, List<GeneratedManualPage> pages) {
      final expected = {
        for (final page in pages) page.path: utf8.encode(page.contents),
      };
      final actual = readManualTree(root);
      final missing = expected.keys.toSet().difference(actual.keys.toSet());
      final unexpected = actual.keys.toSet().difference(expected.keys.toSet());
      expect(missing, isEmpty, reason: 'Missing manual pages in $root');
      expect(unexpected, isEmpty, reason: 'Unexpected manual pages in $root');
      final paths = expected.keys.toList()..sort();
      for (final path in paths) {
        expect(
          actual[path],
          expected[path],
          reason:
              '$root/$path differs. Run `dart run '
              'tool/regenerate_fixtures.dart` to refresh it.',
        );
      }
    }

    List<String> manualFiles(String root) =>
        Directory(root)
            .listSync(recursive: true)
            .whereType<File>()
            .map((file) => file.path)
            .toList()
          ..sort();

    test('checked-in sift manual trees match generated artifacts', () {
      final record = sift.createSiftRegistry().toRecord();
      expect(record.commands!.map((command) => command.name), [
        'query',
        'tail',
        'convert',
        'index',
        'schema',
        'cache',
      ]);
      expect(record.authoredPages!.map((page) => page.name), [
        'sift-config',
        'sift-query-language',
      ]);

      final manPages = const MambaManPageFormatter(
        date: '2026-12-15',
        source: 'sift 1.0.0',
        manualTitle: 'Sift User Manual',
      ).format(record);
      final mdocPages = const MambaMdocPageFormatter(
        date: '2026-12-15',
        source: 'sift 1.0.0',
      ).format(record);
      expect(manPages, hasLength(16));
      expect(mdocPages, hasLength(16));
      expect(manPages.map((page) => page.path).toSet(), hasLength(16));
      expect(mdocPages.map((page) => page.path).toSet(), hasLength(16));

      expectManualTree('fixtures/sift/manual/man', manPages);
      expectManualTree('fixtures/sift/manual/mdoc', mdocPages);
    });

    test('man fixture pages parse with Pandoc', () {
      for (final path in manualFiles('fixtures/sift/manual/man')) {
        final result = Process.runSync('pandoc', [
          '--from=man',
          '--to=native',
          path,
        ]);
        expect(
          result.exitCode,
          0,
          reason: '$path did not parse:\n${result.stderr}',
        );
      }
    }, skip: shellOnPath('pandoc') == null ? 'Pandoc is not installed' : null);

    test('mdoc fixture pages pass mandoc error lint', () {
      for (final path in manualFiles('fixtures/sift/manual/mdoc')) {
        final result = Process.runSync('mandoc', [
          '-T',
          'lint',
          '-W',
          'error',
          path,
        ]);
        expect(
          result.exitCode,
          0,
          reason: '$path did not lint:\n${result.stderr}${result.stdout}',
        );
      }
    }, skip: shellOnPath('mandoc') == null ? 'mandoc is not installed' : null);
  });
}
