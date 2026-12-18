/// The public API for defining and executing Mamba command-line applications.
///
/// Define [Command]s and typed input declarations, then register commands with
/// an [Executor]. The executor validates and parses invocations before calling
/// the selected command's `run` method; application code need not use a parser
/// or registry directly.
///
/// Retain each input declaration and pass that same handle to [ValueOf]. For
/// example, an optional [StringOption] reads as `String?`, while
/// [StringOption.required] reads as `String`.
///
/// ```dart
/// import 'package:mamba/mamba.dart';
///
/// final class HelloCommand extends Command {
///   new() : super(options: [recipient]);
///   static final recipient =
///       StringOption.withDefault('name', defaultValue: 'world');
///   @override
///   String get name => 'hello';
///   @override
///   String get shortDescription => 'Say hello.';
///   @override
///   String run(ValueOf valueOf, List<String> args) =>
///       'Hello ${valueOf(recipient)}!';
/// }
///
/// Future<void> main() => Executor(
///   'hello-app', 'A small CLI.', '1.0.0', [HelloCommand()],
/// ).create().execute(['hello', '--name', 'Dart']); // Hello Dart!
/// ```
///
/// This entry point exports command/input authoring, lifecycle hooks and their
/// context/stdin types, [MambaException], production execution, prepared flags,
/// built-in commands, help customization, and UI conveniences. [ValueOf] is the
/// callback type used when implementing a command's `run` method.
///
/// Testing results, specialized exceptions, parser and registry APIs, and direct
/// completion converters require dedicated imports.
/// See the README for the import map. Trelis, Chalk, and YAML are
/// intentionally re-exported for terminal interaction, styling, and
/// serialization.
///
/// See the [README](https://github.com/louiss0/mamba/blob/main/README.md) for
/// input syntax, rendered help, and production and test setup guidance.
library;

import 'command.dart' show Command, StringOption, ValueOf;
import 'errors.dart' show MambaException;
import 'executor.dart' show Executor;

export 'package:chalkdart/chalk.dart';
export 'package:trelis/trelis.dart'
    show
        Accepted,
        AmbiguousWidth,
        AsciiTheme,
        BackgroundObservation,
        BackgroundPreference,
        BackgroundVariant,
        BlockTheme,
        BoxTheme,
        BracketTheme,
        BranchTheme,
        Cancelled,
        CapabilitySupport,
        ChevronTheme,
        Choice,
        ColonTheme,
        ColorDepth,
        ColorPreferences,
        ColorRoleOverrides,
        ColorTheme,
        ColorThemes,
        ComponentColors,
        DoubleTheme,
        FeedbackClock,
        FeedbackOutcome,
        FeedbackState,
        FeedbackTimer,
        FormTheme,
        GlyphSet,
        InputEnded,
        InteractionPreferences,
        Interrupted,
        IoRecipe,
        LedgerTheme,
        LineTheme,
        MinimalTheme,
        OutputGeometry,
        OutputProfile,
        PlainTheme,
        PromptMode,
        PromptResult,
        RailTheme,
        ResolvedColors,
        RoundTheme,
        ScreenReaderObservation,
        ScreenReaderPreference,
        StructuralTheme,
        TaskActivity,
        TerminalColor,
        TextKind,
        ThemeFeedback,
        ThemeLiveFeedback,
        ThemeLiveFeedbackControl,
        ThemeMultiSpinnerControl,
        ThemeProgressControl,
        ThemePrompt,
        ThemeSpinnerControl,
        Unavailable;
export 'package:yaml_writer/yaml_writer.dart';

// New path-related types
// FilePathOption replaces PathOption for file paths
// RepeatableFilePathOption replaces RepeatablePathOption for repeated file paths
// RepeatableFolderPathOption replaces FolderPathOption for repeated folder paths

export 'prepared_flags.dart' show MambaPreparedFlags, MambaPreparedOptions;
export 'command.dart'
    show
        AccessorChoiceOption,
        AccessorDoubleOption,
        AccessorIntOption,
        AccessorListOption,
        AccessorOption,
        AccessorPrimitiveOption,
        AccessorStringOption,
        Alias,
        AuthoredManualPage,
        ArgumentDocumentationInline,
        BlockDocumentationSection,
        BulletListDocumentationBlock,
        ManualPageDocumentationReference,
        ManualSection,
        BooleanFlag,
        ChoiceOption,
        ChoicePositional,
        ChoiceVariadic,
        Command,
        CommandDocumentationInline,
        CountFlag,
        DocumentationBlock,
        DocumentationEnvironmentVariable,
        DocumentationExample,
        DocumentationExitStatus,
        DocumentationFile,
        DocumentationInline,
        DocumentationListItem,
        DocumentationReference,
        DocumentationSection,
        DefaultedAccessorOption,
        DefaultedInput,
        DefaultedOption,
        DefaultedPositional,
        DefaultedRepeatableOption,
        DiscretionaryPositional,
        DoubleOption,
        EmphasisDocumentationInline,
        EnvironmentVariableDocumentationInline,
        Flag,
        FlagDocumentationInline,
        GroupCommand,
        HookRunner,
        HyperlinkDocumentationInline,
        PersistentHookRunner,
        Input,
        LightweightDocumentationSection,
        LiteralDocumentationBlock,
        LiteralDocumentationInline,
        ManualPageDocumentationInline,
        ParagraphDocumentationBlock,
        PathDocumentationInline,
        StrongDocumentationInline,
        TextDocumentationInline,
        UriDocumentationReference,
        InputDefinition,
        IntOption,
        MambaEnumValue,
        MandatoryPositional,
        NormalPositional,
        IntPositional,
        DoublePositional,
        RepeatedIntPositional,
        RepeatedDoublePositional,
        NormalVariadic,
        NumberedListDocumentationBlock,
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
        FilePathOption,
        FolderPathOption,
        FilePathPositional,
        FolderPathPositional,
        UrlPositional,
        RepeatedFilePathPositional,
        RepeatedFolderPathPositional,
        RepeatedUrlPositional,
        Positional,
        RepeatableChoiceOption,
        RepeatableDoubleOption,
        RepeatableIntOption,
        RepeatableOption,
        RepeatableFilePathOption,
        RepeatableFolderPathOption,
        RepeatableUrlOption,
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
        UrlOption,
        UrlValue,
        ValueOf,
        Variadic;

export 'completion_command.dart'
    show CompletionCommand, CompletionFileWriter, ShellCompletion;
export 'manual_command.dart' show ManualCommand;
export 'manual_formatter.dart'
    show GeneratedManualPage, MambaManPageFormatter, ManPageFormatter;
export 'mdoc_formatter.dart' show MambaMdocPageFormatter;
export 'context.dart'
    show
        MambaContext,
        MambaReadContext,
        MambaContextKey,
        MambaContextValue,
        MambaContextString,
        MambaContextBool,
        MambaContextInt,
        MambaContextDouble;
export 'processed_standard_input.dart' show ProcessedStandardInput;
export 'terminal.dart' show mambaTerminalTheme;
export 'errors.dart' show MambaException;
export 'executor.dart' show Executor, MambaExecutor, HelpTerminalCapabilities;
export 'help_formatter.dart'
    show
        EntryDescriptionString,
        FormattedString,
        HelpFormatter,
        HelpPresentation,
        MambaColors,
        MambaHelpFormatter,
        OptionalString,
        OrString,
        PairString,
        RequiredString,
        SectionTitleString,
        SelectionString;
