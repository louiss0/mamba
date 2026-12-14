import 'package:mamba/executor.dart'
    show MambaFailureResult, MambaSuccessResult, MambaExecutionPhase;
import 'package:mamba/mamba.dart';
import 'package:mamba/parser.dart';
import 'package:mamba/registry.dart';
import 'package:test/test.dart';

final _labelKey = MambaContextKey<String>();

final class _HookCommand(final List<String> events)
    extends Command
    with HookRunner {
  @override
  String get name => 'run';

  @override
  String get shortDescription => 'Exercise the public hook API.';

  @override
  void preRun(
    ValueOf valueOf,
    MambaReadContext context,
    ProcessedStandardInput? input,
  ) {
    events.add('${context.get(_labelKey)}:${input?.text}');
    if (input == null) throw MambaException('stdin required', exitCode: 7);
  }

  @override
  String run(ValueOf valueOf, List<String> args) => 'done';

  @override
  void postRun(ValueOf valueOf, MambaReadContext context) {
    events.add('post:${context.get(_labelKey)}');
  }
}

final class _HookGroup(final List<String> events)
    extends GroupCommand
    with PersistentHookRunner {
  this : super([_HookCommand(events)]);

  @override
  String get name => 'group';

  @override
  String get shortDescription => 'Exercise persistent hooks.';

  @override
  void prePersistentRun(ValueOf valueOf, MambaContext context) {
    context.set(_labelKey, const MambaContextString('ready'));
  }

  @override
  void postPersistentRun(ValueOf valueOf, MambaReadContext context) {
    events.add('persistent-post:${context.get(_labelKey)}');
  }
}

void main() {
  group('Numeric positional exports', () {
    test('public barrel exposes both scalar and repeated families', () {
      const count = IntPositional('count');
      const ratio = DoublePositional('ratio');
      const counts = RepeatedIntPositional('counts', max: 2);
      const ratios = RepeatedDoublePositional('ratios', max: 2);
      final registry = CommandRegistry.create(
        'tool',
        'Tool.',
        mandatoryPositionals: [count, ratio, counts, ratios],
      );
      final result = Parser(registry).parse(['1', '0.5', '2', '0.75']);
      expect(result.$2(count), 1);
      expect(result.$2(ratio), 0.5);
      expect(result.$2(counts), [2]);
      expect(result.$2(ratios), [0.75]);
    });
  });

  group('Help presentation exports', () {
    test('the public barrel configures deterministic help', () async {
      final result = await Executor(
        'tool',
        'A tool.',
        '1.0.0',
        [],
        helpPresentation: HelpPresentation(color: false, width: 24),
      ).fake().execute(['--help']) as MambaSuccessResult;
      final capabilities = HelpTerminalCapabilities(stdoutIsTerminal: false);
      expect(capabilities.stdoutIsTerminal, isFalse);
      expect(result.output, isNot(contains('\x1b')));
      expect(result.output, contains('[ -h|--help ]'));
    });
  });
  group('Manual documentation exports', () {
    test('the public barrel exposes exit-status documentation metadata', () {
      const entry = DocumentationExitStatus(2, 'Execution failed.');
      expect(entry.status, 2);
      expect(entry.description, 'Execution failed.');
    });

    test('the public barrel exposes example documentation metadata', () {
      const example = DocumentationExample(
        literal: 'tool run --fast',
        description: 'Run quickly.',
      );
      expect(example.literal, 'tool run --fast');
      expect(example.description, 'Run quickly.');
    });

    test('the public barrel exposes environment documentation metadata', () {
      const variable = DocumentationEnvironmentVariable(
        'RIG_TOKEN',
        'Access token.',
      );
      expect(variable.name, 'RIG_TOKEN');
      expect(variable.description, 'Access token.');
    });

    test('the public barrel exposes file documentation metadata', () {
      const file = DocumentationFile('config.yaml', 'Configuration file.');
      expect(file.path, 'config.yaml');
      expect(file.description, 'Configuration file.');
    });

    test('the public barrel exposes reference documentation metadata', () {
      const manual = DocumentationReference.manualPage(
        'rig-config',
        ManualSection.fileFormats,
      );
      const uri = DocumentationReference.uri(
        'https://example.com/docs',
        label: 'Documentation',
      );
      expect(manual, isA<ManualPageDocumentationReference>());
      expect((manual as ManualPageDocumentationReference).section.number, 5);
      expect(uri, isA<UriDocumentationReference>());
      expect((uri as UriDocumentationReference).label, 'Documentation');
    });

    test('the public barrel exposes authored manual page metadata', () {
      const page = AuthoredManualPage(
        name: 'rig-config',
        section: ManualSection.fileFormats,
        shortDescription: 'Configuration format.',
      );
      expect(page.name, 'rig-config');
      expect(page.section.number, 5);
    });

    test(
      'the public barrel exposes additional section documentation metadata',
      () {
        const section = DocumentationSection('NOTES', 'Additional note.');
        expect(section.title, 'NOTES');
        expect(
          (section as LightweightDocumentationSection).body,
          'Additional note.',
        );
      },
    );

    test('the public barrel exposes semantic documentation content', () {
      const section = DocumentationSection.blocks('AUTHENTICATION', [
        DocumentationBlock.paragraph([
          DocumentationInline.text('Use '),
          DocumentationInline.flag('--token'),
        ]),
        DocumentationBlock.numberedList([
          DocumentationListItem([
            DocumentationBlock.paragraph([DocumentationInline.text('Prepare')]),
          ]),
        ]),
      ]);

      final blocks = (section as BlockDocumentationSection).blocks;
      final paragraph = blocks.first as ParagraphDocumentationBlock;
      expect(paragraph.inlines.last, isA<FlagDocumentationInline>());
      expect(blocks.last, isA<NumberedListDocumentationBlock>());
    });

    test('the public barrel exposes the mdoc manual formatter', () {
      const formatter = MambaMdocPageFormatter();
      expect(formatter, isA<ManPageFormatter>());
    });
  });

  group('Alias exports', () {
    test('the public barrel exposes typed deprecation metadata', () {
      const alias = Alias('old-run', deprecated: true);
      expect(alias.name, 'old-run');
      expect(alias.deprecated, isTrue);
    });
  });

  group('Hook-authoring exports', () {
    test(
      'hooks read stdin and share context through the public barrel',
      () async {
        final events = <String>[];
        final context = MambaContext();
        final result =
            await Executor(
              'tool',
              'Tool.',
              '1.0.0',
              [_HookGroup(events)],
              context: context,
            ).fake(standardInput: ProcessedStandardInput([104, 105])).execute([
              'group',
              'run',
            ]);

        expect(
          result,
          isA<MambaSuccessResult>()
              .having((value) => value.exitCode, 'exit code', 0)
              .having((value) => value.output, 'output', 'done'),
        );
        expect(events, ['ready:hi', 'post:ready', 'persistent-post:ready']);
        expect(context.get(_labelKey), 'ready');
      },
    );

    test('all scalar context wrappers are available through the barrel', () {
      final context = MambaContext();
      final enabled = MambaContextKey<bool>();
      final count = MambaContextKey<int>();
      final ratio = MambaContextKey<double>();
      const MambaContextValue<String> label = MambaContextString('label');
      context.set(_labelKey, label);
      context.set(enabled, const MambaContextBool(true));
      context.set(count, const MambaContextInt(2));
      context.set(ratio, const MambaContextDouble(0.5));
      final read = MambaReadContext(context);

      expect(read.get(_labelKey), 'label');
      expect(read.get(enabled), isTrue);
      expect(read.get(count), 2);
      expect(read.get(ratio), 0.5);
    });

    test(
      'exported MambaException remains plain text in fake results',
      () async {
        final events = <String>[];
        final result = await Executor('tool', 'Tool.', '1.0.0', [
          _HookGroup(events),
        ]).fake().execute(['group', 'run']);

        expect(
          result,
          isA<MambaFailureResult>()
              .having((value) => value.exitCode, 'exit code', 7)
              .having((value) => value.message, 'message', 'stdin required')
              .having((value) => value.output, 'output', isNull)
              .having(
                (value) => value.error.phase,
                'phase',
                MambaExecutionPhase.preRun,
              )
              .having((value) => value.error.commandPath, 'path', [
                'tool',
                'group',
                'run',
              ])
              .having(
                (value) => value.error.exception,
                'exception',
                isA<MambaException>(),
              )
              .having(
                (value) => value.error.exception.toString(),
                'exception text',
                'stdin required',
              ),
        );
        expect(events, ['ready:null']);
      },
    );
  });

  group('Typed positional and prepared option exports', () {
    test('all positional families are available through the public barrel', () {
      final file = FilePathPositional('file');
      final folder = FolderPathPositional('folder');
      final url = UrlPositional('url');
      final files = RepeatedFilePathPositional('files');
      final folders = RepeatedFolderPathPositional('folders');
      final urls = RepeatedUrlPositional('urls');
      expect([file, folder, url, files, folders, urls], hasLength(6));
      final reader = Parser(
        CommandRegistry.create(
          'tool',
          'Tool.',
          mandatoryPositionals: [file, folder, url],
        ),
      ).parse(['a.txt', 'output/', 'https://example.com']).$2;
      final String fileValue = reader(file);
      final String folderValue = reader(folder);
      final UrlValue urlValue = reader(url);
      expect(fileValue, 'a.txt');
      expect(folderValue, 'output/');
      expect(urlValue.original, 'https://example.com');
    });
    test('prepared options and folder option are exported', () {
      expect(MambaPreparedOptions.file().short, 'f');
      expect(MambaPreparedOptions.folder(), isA<FolderPathOption>());
      expect(MambaPreparedOptions.url(), isA<UrlOption>());
      expect(MambaPreparedFlags.verbose.short, 'V');
    });
  });
}
