import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

void main() {
  group('main library client API', () {
    test('supports command authoring and production execution', () async {
      final result = await _analyze('''
import 'package:mamba/mamba.dart' as mamba;
void main() {
  final types = <Type>[
    mamba.MambaPreparedFlags,
    mamba.Command, mamba.GroupCommand, mamba.ValueOf, mamba.Alias,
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
    mamba.FilePathOption, mamba.RepeatableFilePathOption, mamba.UrlOption, mamba.UrlValue,
    mamba.RepeatableUrlOption,
    mamba.RepeatableFolderPathOption,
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
    mamba.Executor, mamba.MambaExecutor,
    mamba.HookRunner, mamba.PersistentHookRunner,
    mamba.MambaContext, mamba.MambaReadContext, mamba.MambaContextKey,
    mamba.MambaContextValue, mamba.MambaContextString, mamba.MambaContextBool,
    mamba.MambaContextInt, mamba.MambaContextDouble,
    mamba.ProcessedStandardInput, mamba.MambaException,
    mamba.HelpFormatter, mamba.MambaHelpFormatter, mamba.MambaColors,
    mamba.FormattedString, mamba.RequiredString, mamba.OptionalString,
    mamba.PairString, mamba.OrString, mamba.SelectionString,
    mamba.SectionTitleString, mamba.EntryDescriptionString,
    mamba.CompletionCommand, mamba.CompletionFileWriter, mamba.ShellCompletion,
    mamba.Accepted, mamba.Cancelled, mamba.InputEnded, mamba.Interrupted,
    mamba.Unavailable, mamba.PromptResult, mamba.Choice, mamba.PromptMode,
    mamba.PlainTheme, mamba.RailTheme, mamba.AsciiTheme, mamba.DoubleTheme,
    mamba.ChevronTheme, mamba.ColonTheme, mamba.BoxTheme, mamba.BracketTheme,
    mamba.BlockTheme, mamba.BranchTheme, mamba.RoundTheme, mamba.LineTheme,
    mamba.MinimalTheme, mamba.FormTheme, mamba.LedgerTheme,
    mamba.StructuralTheme, mamba.ThemePrompt, mamba.ThemeFeedback,
    mamba.ThemeLiveFeedback, mamba.ThemeLiveFeedbackControl,
    mamba.ThemeSpinnerControl, mamba.ThemeProgressControl,
    mamba.ThemeMultiSpinnerControl, mamba.IoRecipe, mamba.OutputProfile,
    mamba.OutputGeometry, mamba.CapabilitySupport, mamba.ColorDepth,
    mamba.GlyphSet, mamba.AmbiguousWidth, mamba.InteractionPreferences,
    mamba.ScreenReaderObservation, mamba.ScreenReaderPreference,
    mamba.ColorPreferences, mamba.ColorRoleOverrides, mamba.ComponentColors,
    mamba.ResolvedColors, mamba.ColorTheme, mamba.ColorThemes,
    mamba.TerminalColor, mamba.BackgroundObservation,
    mamba.BackgroundPreference, mamba.BackgroundVariant,
    mamba.FeedbackClock, mamba.FeedbackTimer, mamba.FeedbackOutcome,
    mamba.FeedbackState, mamba.TaskActivity, mamba.TextKind,
    mamba.Chalk, mamba.YamlWriter,
  ];
  print(types.length);
  print(mamba.mambaTerminalTheme);
}
String? optional(mamba.ValueOf reader, mamba.StringOption input) => reader(input);
String? path(mamba.ValueOf reader, mamba.FilePathOption input) => reader(input);
mamba.UrlValue? url(mamba.ValueOf reader, mamba.UrlOption input) => reader(input);
List<mamba.UrlValue>? urls(mamba.ValueOf reader, mamba.RepeatableUrlOption input) => reader(input);
String required(mamba.ValueOf reader, mamba.RequiredOption<String> input) => reader(input);
List<String> defaulted(mamba.ValueOf reader,
    mamba.DefaultedRepeatableOption<String> input) => reader(input);
Map<String, String> selected(mamba.ValueOf reader,
    mamba.SelectedOptions<String> input) => reader(input);
final class Greet extends mamba.Command {
  new() : super(options: [label]);
  static final label = mamba.StringOption.withDefault('label', defaultValue: 'world');
  @override
  String get name => 'greet';
  @override
  String get shortDescription => 'Say hello.';
  @override
  String run(mamba.ValueOf valueOf, List<String> args) => valueOf(label);
}
Future<void> execute(List<String> args) =>
    mamba.Executor('tool', 'A tool.', '1.0.0', [Greet()]).create().execute(args);
final class CustomApplicationHelp extends mamba.HelpFormatter {
  final _default = mamba.MambaHelpFormatter();
  @override
  String format(registry) => _default.format(registry);
  @override
  void formatLongDescription(StringBuffer buffer, String description) =>
      _default.formatLongDescription(buffer, description);
}
''');
      expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
    });

    test(
      'URL values cannot bypass validation or use unchecked string defaults',
      () async {
        final result = await _analyze('''
import 'package:mamba/mamba.dart';
void main() {
  print(UrlValue('https://example.com'));
  print(UrlValue._('https://example.com', Uri.parse('https://example.com')));
  print(UrlOption.withDefault('url', defaultValue: 'https://example.com'));
}
''');
        expect(result.exitCode, isNot(0));
        expect(result.stdout, contains('NEW_WITH_UNDEFINED_CONSTRUCTOR'));
        expect(result.stdout, contains('ARGUMENT_TYPE_NOT_ASSIGNABLE'));
      },
    );

    test('optional and advanced APIs work with dedicated imports', () async {
      final result = await _analyze('''
import 'package:mamba/mamba.dart';
import 'package:mamba/command.dart' show GroupHelp, HookRunner, PersistentHookRunner;
import 'package:mamba/context.dart';
import 'package:mamba/processed_standard_input.dart';
import 'package:mamba/errors.dart';
import 'package:mamba/executor.dart';
import 'package:mamba/parser.dart';
import 'package:mamba/registry.dart';
import 'package:mamba/help_formatter.dart';
import 'package:mamba/integrations.dart';
void main() {
  final types = <Type>[
    GroupHelp, HookRunner, PersistentHookRunner, MambaContext, MambaReadContext,
    MambaContextKey, MambaContextValue, MambaContextString, MambaContextBool,
    MambaContextInt, MambaContextDouble, ProcessedStandardInput,
    MambaExecutionResult, MambaSuccessResult, MambaFailureResult,
    MambaExecutionException, MambaExecutionPhase,
    MambaException, MambaRegistryError, MambaIntegrationException,
    Parser, ParsedArguments, MambaParseException, CommandRegistry, CommandResolution,
    MambaApplicationNameException, MambaCommandNotFoundException,
    RegistryRecord, RegistryCommand, RegistryFlag, RegistryOption,
    RegistryPositional, RegistryVariadic, RegistryOptionGroup, RegistryValueKind,
    RegistryAccessor, RegistryAccessorGroup, RegistryAccessorValue,
    HelpFormatter, MambaHelpFormatter, MambaColors, FormattedString,
    RequiredString, OptionalString, PairString, OrString, SelectionString,
    SectionTitleString, EntryDescriptionString,
    RegistryRecordConverter, ToBashCompletionConverter, ToZshCompletionConverter,
    ToFishCompletionConverter, ToPowerShellCompletionConverter,
    CarapaceSpecConverter, CarapaceSpecWriter, Command,
  ];
  print(types.length);
}
final class CustomHelp extends HelpFormatter {
  final _default = MambaHelpFormatter();
  @override
  String format(CommandRegistry registry) => _default.format(registry);
  @override
  void formatLongDescription(StringBuffer buffer, String description) =>
      _default.formatLongDescription(buffer, description);
}
int slots(RegistryPositional positional) => positional.slots;
''');
      expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
    });

    test('requires dedicated imports for optional and advanced APIs', () async {
      const excluded = [
        'GroupHelp',
        'MambaExecutionResult',
        'MambaSuccessResult',
        'MambaFailureResult',
        'MambaExecutionPhase',
        'MambaExecutionException',
        'MambaRegistryError',
        'MambaParseException',
        'MambaIntegrationException',
        'MambaApplicationNameException',
        'MambaCommandNotFoundException',
        'Parser',
        'ParsedArguments',
        'CommandRegistry',
        'CommandResolution',
        'RegistryRecord',
        'RegistryCommand',
        'RegistryFlag',
        'RegistryOption',
        'RegistryPositional',
        'RegistryVariadic',
        'RegistryOptionGroup',
        'RegistryValueKind',
        'RegistryAccessor',
        'RegistryAccessorGroup',
        'RegistryAccessorValue',
        'RegistryRecordConverter',
        'ToBashCompletionConverter',
        'ToZshCompletionConverter',
        'ToFishCompletionConverter',
        'ToPowerShellCompletionConverter',
        'CarapaceSpecConverter',
        'CarapaceSpecWriter',
        'RegExpValidated',
        'PathValidated',
        'UrlValidated',
        'FilePathValidated',
        'FolderPathValidated',
        'ChoiceValidated',
        'NumericRangeValidated',
        'NumericStepValidated',
        'DefaultValue',
        'RepeatedPositionalDefinition',
        'RepeatableOptionDefinition',
        'PairedOptionsDefinition',
        'valueKindOf',
        'isClosedPipeFileSystemException',
        'CommandHelp',
      ];
      final result = await _analyze('''
import 'package:mamba/mamba.dart' as mamba;
final unavailable = <Object>[
${excluded.map((name) => 'mamba.$name,').join('\n')}
];
''');
      expect(result.exitCode, isNot(0));
      for (final name in excluded) {
        expect(result.stdout, contains("'$name'"), reason: name);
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
