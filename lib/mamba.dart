/// The public API for defining and executing Mamba command-line applications.
///
/// Mamba keeps command definition, validation, and execution separate:
///
/// 1. Commands register names, descriptions, inputs, and behavior.
/// 2. An [Executor] builds a [CommandRegistry] that organizes that data.
/// 3. A [Parser] reads the selected registry and decides whether an invocation
///    is valid, producing typed values when it is.
/// 4. The executor selects the matching command and gives it parsed values,
///    trailing arguments, and global context established by hooks.
///
/// Retain each input declaration and pass that same handle to [ValueOf]. For
/// example, an optional [StringOption] reads as `String?`, while
/// [StringOption.required] reads as `String`.
///
/// ```dart
/// final label = StringOption.withDefault('label', defaultValue: 'world');
/// final registry = CommandRegistry.create('hello', 'Say hello.',
///     options: [label]);
/// final parsed = Parser(registry).parse(['--label', 'Dart']);
/// print(parsed.$2(label)); // Dart
/// ```
///
/// This library exports application authoring, supported parser and registry
/// APIs, help customization, and completion converters. Validation mixins and
/// executor plumbing are not part of this entry point. Clix, Chalk, and YAML
/// conveniences are intentionally re-exported; [ClixInput] names Clix's text
/// prompt without colliding with Mamba's [Input].
///
/// See the [README](https://github.com/louiss0/mamba/blob/main/README.md) for
/// input syntax, rendered help, and production and test setup guidance.
library;

import 'command.dart' show Input, StringOption, ValueOf;
import 'components.dart' show ClixInput;
import 'executor.dart' show Executor;
import 'parser.dart' show Parser;
import 'registry.dart' show CommandRegistry;

export 'package:chalkdart/chalk.dart';
export 'package:clix/clix.dart' hide Input;
export 'package:yaml_writer/yaml_writer.dart';

export 'built_in_flags.dart' show MambaBuiltInFlags;
export 'command.dart'
    show
        AccessorChoiceOption,
        AccessorDoubleOption,
        AccessorIntOption,
        AccessorListOption,
        AccessorOption,
        AccessorPrimitiveOption,
        AccessorStringOption,
        BooleanFlag,
        ChoiceOption,
        ChoicePositional,
        ChoiceVariadic,
        Command,
        CountFlag,
        DefaultedAccessorOption,
        DefaultedInput,
        DefaultedOption,
        DefaultedPositional,
        DefaultedRepeatableOption,
        DiscretionaryPositional,
        DoubleOption,
        Flag,
        GroupCommand,
        GroupHelp,
        HookRunner,
        Input,
        InputDefinition,
        IntOption,
        MambaEnumValue,
        MandatoryPositional,
        NormalPositional,
        NormalVariadic,
        Option,
        OptionalInput,
        OptionalPositional,
        PairedOptions,
        PairChoiceOption,
        PairDoubleOption,
        PairIntOption,
        PairOption,
        PairStringOption,
        ParsedValue,
        PersistentHookRunner,
        Positional,
        RepeatableChoiceOption,
        RepeatableDoubleOption,
        RepeatableIntOption,
        RepeatableOption,
        RepeatablePairDoubleOption,
        RepeatablePairIntOption,
        RepeatablePairOption,
        RepeatablePairStringOption,
        RepeatableStringOption,
        RepeatedChoicePositional,
        RepeatedPositional,
        RepeatedStringPositional,
        RequiredAccessorOption,
        RequiredInput,
        RequiredOption,
        RequiredRepeatableOption,
        SelectedOptions,
        SingleOption,
        StringOption,
        ValueOf,
        Variadic;
export 'completion_command.dart'
    show CompletionCommand, CompletionFileWriter, ShellCompletion;
export 'components.dart'
    show ClixDirectoryPicker, ClixInput, ClixSelector, ClixSpinnerWork;
export 'context.dart'
    show
        MambaContext,
        MambaContextBool,
        MambaContextDouble,
        MambaContextInt,
        MambaContextKey,
        MambaContextString,
        MambaContextValue,
        MambaReadContext;
export 'errors.dart'
    show MambaException, MambaIntegrationException, MambaRegistryError;
export 'executor.dart'
    show
        Executor,
        MambaExecutionException,
        MambaExecutionPhase,
        MambaExecutionResult,
        MambaExecutor,
        MambaFailureResult,
        MambaSuccessResult;
export 'help_formatter.dart'
    show
        EntryDescriptionString,
        FormattedString,
        HelpFormatter,
        MambaColors,
        MambaHelpFormatter,
        OptionalString,
        OrString,
        PairString,
        RequiredString,
        SectionTitleString,
        SelectionString;
export 'integrations.dart'
    show
        CarapaceSpecConverter,
        CarapaceSpecWriter,
        RegistryRecordConverter,
        ToBashCompletionConverter,
        ToFishCompletionConverter,
        ToPowerShellCompletionConverter,
        ToZshCompletionConverter;
export 'parser.dart' show MambaParseException, ParsedArguments, Parser;
export 'processed_standard_input.dart' show ProcessedStandardInput;
export 'registry.dart'
    show
        CommandRegistry,
        CommandResolution,
        MambaApplicationNameException,
        MambaCommandNotFoundException,
        RegistryAccessor,
        RegistryAccessorGroup,
        RegistryAccessorValue,
        RegistryCommand,
        RegistryFlag,
        RegistryOption,
        RegistryOptionGroup,
        RegistryPositional,
        RegistryRecord,
        RegistryValueKind,
        RegistryVariadic;
