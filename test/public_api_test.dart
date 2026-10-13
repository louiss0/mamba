import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

void main() {
  group('main library client API', () {
    test('supports application and advanced client types', () async {
      final result = await _analyze('''
import 'package:mamba/mamba.dart' as mamba;
void main() {
  final types = <Type>[
    mamba.MambaBuiltInFlags,
    mamba.Command, mamba.GroupCommand, mamba.GroupHelp,
    mamba.HookRunner, mamba.PersistentHookRunner, mamba.ValueOf,
    mamba.InputDefinition, mamba.ParsedValue, mamba.Input,
    mamba.RequiredInput, mamba.OptionalInput, mamba.DefaultedInput,
    mamba.Positional, mamba.MandatoryPositional, mamba.DiscretionaryPositional,
    mamba.OptionalPositional, mamba.DefaultedPositional,
    mamba.NormalPositional, mamba.ChoicePositional, mamba.RepeatedPositional,
    mamba.RepeatedStringPositional, mamba.RepeatedChoicePositional,
    mamba.Variadic, mamba.NormalVariadic, mamba.ChoiceVariadic,
    mamba.Flag, mamba.BooleanFlag, mamba.CountFlag,
    mamba.Option, mamba.SingleOption, mamba.RequiredOption, mamba.DefaultedOption,
    mamba.StringOption, mamba.IntOption, mamba.DoubleOption, mamba.ChoiceOption,
    mamba.RepeatableOption, mamba.RequiredRepeatableOption,
    mamba.DefaultedRepeatableOption, mamba.RepeatableStringOption,
    mamba.RepeatableIntOption, mamba.RepeatableDoubleOption,
    mamba.RepeatableChoiceOption, mamba.MambaEnumValue,
    mamba.PairedOptions, mamba.SelectedOptions, mamba.PairOption,
    mamba.PairStringOption, mamba.PairIntOption, mamba.PairDoubleOption,
    mamba.PairChoiceOption, mamba.RepeatablePairOption,
    mamba.RepeatablePairStringOption, mamba.RepeatablePairIntOption,
    mamba.RepeatablePairDoubleOption,
    mamba.AccessorOption, mamba.AccessorPrimitiveOption, mamba.AccessorListOption,
    mamba.AccessorStringOption, mamba.AccessorIntOption,
    mamba.AccessorDoubleOption, mamba.AccessorChoiceOption,
    mamba.RequiredAccessorOption, mamba.DefaultedAccessorOption,
    mamba.MambaContext, mamba.MambaContextKey, mamba.MambaContextValue,
    mamba.MambaContextString, mamba.MambaContextBool,
    mamba.MambaContextInt, mamba.MambaContextDouble, mamba.MambaReadContext,
    mamba.Executor, mamba.MambaExecutor, mamba.MambaExecutionResult,
    mamba.MambaSuccessResult, mamba.MambaFailureResult,
    mamba.MambaExecutionPhase, mamba.MambaExecutionException,
    mamba.MambaException, mamba.MambaRegistryError, mamba.MambaParseException,
    mamba.MambaIntegrationException, mamba.MambaApplicationNameException,
    mamba.MambaCommandNotFoundException, mamba.ProcessedStandardInput,
    mamba.Parser, mamba.ParsedArguments, mamba.CommandRegistry,
    mamba.CommandResolution, mamba.RegistryRecord, mamba.RegistryCommand,
    mamba.RegistryFlag, mamba.RegistryOption, mamba.RegistryPositional,
    mamba.RegistryVariadic, mamba.RegistryOptionGroup, mamba.RegistryValueKind,
    mamba.RegistryAccessor, mamba.RegistryAccessorGroup, mamba.RegistryAccessorValue,
    mamba.HelpFormatter, mamba.MambaHelpFormatter, mamba.MambaColors,
    mamba.FormattedString, mamba.RequiredString, mamba.OptionalString,
    mamba.PairString, mamba.OrString, mamba.SelectionString,
    mamba.SectionTitleString, mamba.EntryDescriptionString,
    mamba.CompletionCommand, mamba.CompletionFileWriter, mamba.ShellCompletion,
    mamba.RegistryRecordConverter, mamba.ToBashCompletionConverter,
    mamba.ToZshCompletionConverter, mamba.ToFishCompletionConverter,
    mamba.ToPowerShellCompletionConverter, mamba.CarapaceSpecConverter,
    mamba.CarapaceSpecWriter,
    mamba.ClixInput, mamba.ClixSelector, mamba.ClixDirectoryPicker,
    mamba.Prompt, mamba.Confirm, mamba.Spinner, mamba.SpinnerType,
    mamba.Chalk, mamba.YamlWriter,
  ];
  print(types.length);
}
String? optional(mamba.ValueOf reader, mamba.StringOption input) => reader(input);
String required(mamba.ValueOf reader, mamba.RequiredOption<String> input) => reader(input);
List<String> defaulted(mamba.ValueOf reader,
    mamba.DefaultedRepeatableOption<String> input) => reader(input);
Map<String, String> selected(mamba.ValueOf reader,
    mamba.SelectedOptions<String> input) => reader(input);
Future<T> spin<T>(mamba.Spinner spinner, Future<T> Function() work) =>
    spinner.whileRunning(work);
final class CustomHelp extends mamba.HelpFormatter {
  final _default = mamba.MambaHelpFormatter();
  @override
  String format(mamba.CommandRegistry registry) => _default.format(registry);
  @override
  void formatLongDescription(StringBuffer buffer, String description) =>
      _default.formatLongDescription(buffer, description);
}
''');
      expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
    });

    test('does not expose implementation plumbing', () async {
      final result = await _analyze('''
import 'package:mamba/mamba.dart' as mamba;
final helpers = <Object>[
  mamba.RegExpValidated,
  mamba.ChoiceValidated,
  mamba.NumericRangeValidated,
  mamba.NumericStepValidated,
  mamba.DefaultValue,
  mamba.RepeatedPositionalDefinition,
  mamba.RepeatableOptionDefinition,
  mamba.PairedOptionsDefinition,
  mamba.valueKindOf,
  mamba.isClosedPipeFileSystemException,
  mamba.CommandHelp,
];
int slots(mamba.RegistryPositional positional) => positional.slots;
''');
      expect(result.exitCode, isNot(0));
      for (final helper in [
        'RegExpValidated',
        'ChoiceValidated',
        'NumericRangeValidated',
        'NumericStepValidated',
        'DefaultValue',
        'RepeatedPositionalDefinition',
        'RepeatableOptionDefinition',
        'PairedOptionsDefinition',
        'slots',
        'valueKindOf',
        'isClosedPipeFileSystemException',
        'CommandHelp',
      ]) {
        expect(result.stdout, contains("'$helper'"), reason: helper);
      }
    });
  });
}

Future<ProcessResult> _analyze(String source) async {
  final root = Directory.systemTemp.createTempSync('mamba-public-api-');
  try {
    Directory('${root.path}/.dart_tool').createSync();
    File('${root.path}/pubspec.yaml').writeAsStringSync('name: api_client\n');
    final configFile = File('.dart_tool/package_config.json').absolute;
    final Object? decoded = jsonDecode(configFile.readAsStringSync());
    if (decoded case {'packages': final List<Object?> packages}) {
      for (final package in packages) {
        if (package case {'rootUri': final String uri}) {
          (package as Map<String, Object?>)['rootUri'] = configFile.uri
              .resolve(uri)
              .toString();
        }
      }
    }
    File('${root.path}/.dart_tool/package_config.json')
        .writeAsStringSync(jsonEncode(decoded));
    File('${root.path}/client.dart').writeAsStringSync(source);
    return await Process.run(Platform.resolvedExecutable, [
      'analyze',
      '--format=machine',
      'client.dart',
    ], workingDirectory: root.path);
  } finally {
    root.deleteSync(recursive: true);
  }
}
