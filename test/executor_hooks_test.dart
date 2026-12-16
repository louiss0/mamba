import 'dart:async';

import 'package:mamba/command.dart';
import 'package:mamba/context.dart';
import 'package:mamba/errors.dart';
import 'package:mamba/executor.dart';
import 'package:mamba/parser.dart';
import 'package:mamba/registry.dart';
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

abstract interface class _PersistentHooks {
  FutureOr<void> prePersistentRun(ValueOf valueOf, MambaContext context);

  FutureOr<void> postPersistentRun(ValueOf valueOf, MambaReadContext context);
}

final class _PersistentHooksMock extends Mock implements _PersistentHooks;

abstract interface class _LeafHooks {
  FutureOr<void> preRun(
    ValueOf valueOf,
    MambaReadContext context,
    ProcessedStandardInput? input,
  );

  FutureOr<String?> run(ValueOf valueOf, List<String> args);

  FutureOr<void> postRun(ValueOf valueOf, MambaReadContext context);
}

final class _LeafHooksMock extends Mock implements _LeafHooks;

final class _HookGroupCommand extends GroupCommand with PersistentHookRunner {
  new(this.name, super.commands, this.hooks) : super();

  @override
  final String name;

  final _PersistentHooks hooks;

  @override
  String get shortDescription => 'Exercises group hooks.';

  @override
  List<Alias> get aliases => [Alias('alias-$name')];

  @override
  FutureOr<void> prePersistentRun(ValueOf valueOf, MambaContext context) =>
      hooks.prePersistentRun(valueOf, context);

  @override
  FutureOr<void> postPersistentRun(ValueOf valueOf, MambaReadContext context) =>
      hooks.postPersistentRun(valueOf, context);
}

final class _HookLeafCommand extends Command with HookRunner {
  new(this.hooks);

  final _LeafHooks hooks;

  @override
  String get name => 'leaf';

  @override
  String get shortDescription => 'Exercises command hooks.';

  @override
  FutureOr<void> preRun(
    ValueOf valueOf,
    MambaReadContext context,
    ProcessedStandardInput? input,
  ) => hooks.preRun(valueOf, context, input);

  @override
  FutureOr<String?> run(ValueOf valueOf, List<String> args) =>
      hooks.run(valueOf, args);

  @override
  FutureOr<void> postRun(ValueOf valueOf, MambaReadContext context) =>
      hooks.postRun(valueOf, context);
}

typedef _HookTree = ({
  Executor executor,
  List<_PersistentHooksMock> groups,
  _LeafHooksMock leaf,
});

_HookTree _tree(List<String> path, {List<String>? defaultCommandPath}) {
  final leaf = _LeafHooksMock();
  final leafCommand = _HookLeafCommand(leaf);
  when(() => leaf.preRun(any(), any(), any())).thenAnswer((_) {});
  when(() => leaf.run(any(), any())).thenReturn('leaf output');
  when(() => leaf.postRun(any(), any())).thenAnswer((_) {});
  final groups = <_PersistentHooksMock>[];
  Command child = leafCommand;
  for (final name in path.reversed) {
    final hooks = _PersistentHooksMock();
    final group = _HookGroupCommand(name, [child], hooks);
    when(() => hooks.prePersistentRun(any(), any())).thenAnswer((_) {});
    when(() => hooks.postPersistentRun(any(), any())).thenAnswer((_) {});
    groups.insert(0, hooks);
    child = group;
  }
  return (
    executor: Executor('tool', 'Tool.', '1.0.0', [
      child,
    ], defaultCommandPath: defaultCommandPath),
    groups: groups,
    leaf: leaf,
  );
}

void _verifyNoPostHooks(_HookTree tree) {
  verifyNever(() => tree.leaf.postRun(any(), any()));
  for (final group in tree.groups) {
    verifyNever(() => group.postPersistentRun(any(), any()));
  }
}

void _expectFailure(
  MambaExecutionResult result, {
  required MambaException exception,
  required MambaExecutionPhase phase,
  required List<String> path,
  String? output,
}) {
  expect(result, isA<MambaFailureResult>());
  final failure = result as MambaFailureResult;
  expect(failure.exitCode, exception.exitCode);
  expect(failure.message, exception.message);
  expect(failure.output, output);
  expect(failure.error.phase, phase);
  expect(failure.error.exception, same(exception));
  expect(failure.error.commandPath, path);
  expect(failure.error.stackTrace.toString(), isNotEmpty);
}

void main() {
  setUpAll(() {
    registerFallbackValue(
      Parser(CommandRegistry.create('fallback', 'Fallback.')).parse([]).$2,
    );
    registerFallbackValue(MambaContext());
    registerFallbackValue(MambaReadContext(MambaContext()));
    registerFallbackValue(<String>[]);
  });

  group('Nested hook lifecycle', () {
    test('persistent post-hooks receive the shared read-only view of pre-hook state', () async {
      final tree = _tree(['outer', 'middle', 'inner']);
      final key = MambaContextKey<String>();
      final outer = tree.groups[0];
      when(() => outer.prePersistentRun(any(), any())).thenAnswer((invocation) {
        final context = invocation.positionalArguments[1] as MambaContext;
        context.set(key, const MambaContextString('prepared'));
      });
      final result = await tree.executor.fake().execute([
        'outer',
        'middle',
        'inner',
        'leaf',
      ]);
      expect(result, isA<MambaSuccessResult>());
      expect(result.exitCode, 0);
      expect((result as MambaSuccessResult).output, 'leaf output');
      final commandContext =
          verify(() => tree.leaf.postRun(any(), captureAny())).captured.single
              as MambaReadContext;
      for (final group in tree.groups) {
        final context =
            verify(() => group.postPersistentRun(any(), captureAny()))
                    .captured
                    .single
                as MambaReadContext;
        expect(context, same(commandContext));
        expect(context, isNot(isA<MambaContext>()));
        expect(context.get(key), 'prepared');
      }
    });

    const groupPaths = [
      ['outer'],
      ['outer', 'middle'],
      ['outer', 'middle', 'inner'],
    ];
    for (final path in groupPaths) {
      test('${path.length} groups run every eligible hook', () async {
        final tree = _tree(path);
        final result = await tree.executor.fake().execute([...path, 'leaf']);
        expect(result, isA<MambaSuccessResult>());
        expect((result as MambaSuccessResult).output, 'leaf output');
        expect(result.exitCode, 0);
        verifyInOrder([
          for (final group in tree.groups)
            () => group.prePersistentRun(any(), any()),
          () => tree.leaf.preRun(any(), any(), any()),
          () => tree.leaf.run(any(), any()),
          () => tree.leaf.postRun(any(), any()),
        ]);
        for (final group in tree.groups) {
          verify(() => group.postPersistentRun(any(), any())).called(1);
        }
      });
    }
  });

  group('Persistent pre-hook failures', () {
    test('awaits a paused outer pre-hook then skips every post-hook after inner setup fails', () async {
      final tree = _tree(['outer', 'inner']);
      final outer = tree.groups[0];
      final inner = tree.groups[1];
      final outerStarted = Completer<void>();
      final resumeOuter = Completer<void>();
      final exception = MambaException('inner setup failed', exitCode: 6);
      when(() => outer.prePersistentRun(any(), any())).thenAnswer((_) async {
        outerStarted.complete();
        await resumeOuter.future;
      });
      when(() => inner.prePersistentRun(any(), any())).thenThrow(exception);
      final invocation = tree.executor.fake().execute([
        'outer',
        'inner',
        'leaf',
      ]);
      try {
        await outerStarted.future;
        await Future<void>.delayed(Duration.zero);
        verifyNever(() => inner.prePersistentRun(any(), any()));
        verifyNever(() => tree.leaf.preRun(any(), any(), any()));
      } finally {
        resumeOuter.complete();
      }
      _expectFailure(
        await invocation,
        exception: exception,
        phase: MambaExecutionPhase.prePersistentRun,
        path: ['tool', 'outer', 'inner'],
      );
      verifyInOrder([
        () => outer.prePersistentRun(any(), any()),
        () => inner.prePersistentRun(any(), any()),
      ]);
      verifyNever(() => tree.leaf.run(any(), any()));
      _verifyNoPostHooks(tree);
    });

    const cases = [
      (groups: ['outer'], failing: 'outer', completed: <String>[]),
      (groups: ['outer', 'middle'], failing: 'outer', completed: <String>[]),
      (groups: ['outer', 'middle'], failing: 'middle', completed: ['outer']),
      (
        groups: ['outer', 'middle', 'inner'],
        failing: 'outer',
        completed: <String>[],
      ),
      (
        groups: ['outer', 'middle', 'inner'],
        failing: 'middle',
        completed: ['outer'],
      ),
      (
        groups: ['outer', 'middle', 'inner'],
        failing: 'inner',
        completed: ['outer', 'middle'],
      ),
    ];
    for (final scenario in cases) {
      test(
        '${scenario.failing} setup failure with ${scenario.groups.length} groups stops setup and skips all post-hooks',
        () async {
          final tree = _tree(scenario.groups);
          final failing = tree.groups[scenario.completed.length];
          final exception = MambaException('setup failed', exitCode: 6);
          when(() => failing.prePersistentRun(any(), any()))
              .thenAnswer((_) async => throw exception);
          final result = await tree.executor.fake().execute([
            ...scenario.groups,
            'leaf',
          ]);
          _expectFailure(
            result,
            exception: exception,
            phase: MambaExecutionPhase.prePersistentRun,
            path: ['tool', ...scenario.completed, scenario.failing],
          );
          verifyInOrder([
            for (final group in tree.groups.take(scenario.completed.length + 1))
              () => group.prePersistentRun(any(), any()),
          ]);
          for (final group in tree.groups.skip(scenario.completed.length + 1)) {
            verifyNever(() => group.prePersistentRun(any(), any()));
          }
          verifyNever(() => tree.leaf.preRun(any(), any(), any()));
          verifyNever(() => tree.leaf.run(any(), any()));
          _verifyNoPostHooks(tree);
        },
      );
    }
  });

  group('Command pre-hook failures', () {
    const groupPaths = [
      ['outer'],
      ['outer', 'middle'],
      ['outer', 'middle', 'inner'],
    ];
    for (final path in groupPaths) {
      test(
        'preRun failure with ${path.length} groups skips run and all post-hooks',
        () async {
          final tree = _tree(path);
          final exception = MambaException('command setup failed', exitCode: 7);
          when(() => tree.leaf.preRun(any(), any(), any()))
              .thenAnswer((_) async => throw exception);
          final result = await tree.executor.fake().execute([...path, 'leaf']);
          _expectFailure(
            result,
            exception: exception,
            phase: MambaExecutionPhase.preRun,
            path: ['tool', ...path, 'leaf'],
          );
          verifyInOrder([
            for (final group in tree.groups)
              () => group.prePersistentRun(any(), any()),
            () => tree.leaf.preRun(any(), any(), any()),
          ]);
          verifyNever(() => tree.leaf.run(any(), any()));
          _verifyNoPostHooks(tree);
        },
      );
    }
  });

  group('Command run failures', () {
    const groupPaths = [
      ['outer'],
      ['outer', 'middle'],
      ['outer', 'middle', 'inner'],
    ];
    for (final path in groupPaths) {
      for (final asynchronous in [false, true]) {
        test(
          'run failure with ${path.length} groups skips every post-hook (${asynchronous ? 'async' : 'sync'})',
          () async {
            final tree = _tree(path);
            final exception = MambaException('run failed', exitCode: 7);
            final stub = when(() => tree.leaf.run(any(), any()));
            if (asynchronous) {
              stub.thenAnswer((_) async => throw exception);
            } else {
              stub.thenThrow(exception);
            }
            final result = await tree.executor.fake().execute([
              ...path,
              'leaf',
            ]);
            _expectFailure(
              result,
              exception: exception,
              phase: MambaExecutionPhase.run,
              path: ['tool', ...path, 'leaf'],
            );
            verifyInOrder([
              for (final group in tree.groups)
                () => group.prePersistentRun(any(), any()),
              () => tree.leaf.preRun(any(), any(), any()),
              () => tree.leaf.run(any(), any()),
            ]);
            _verifyNoPostHooks(tree);
          },
        );
      }
    }
  });

  group('Command post-hook failures', () {
    const groupPaths = [
      ['outer'],
      ['outer', 'middle'],
      ['outer', 'middle', 'inner'],
    ];
    for (final path in groupPaths) {
      for (final asynchronous in [false, true]) {
        test(
          'postRun failure with ${path.length} groups retains output and skips persistent post-hooks (${asynchronous ? 'async' : 'sync'})',
          () async {
            final tree = _tree(path);
            final exception = MambaException('postRun failed', exitCode: 7);
            final stub = when(() => tree.leaf.postRun(any(), any()));
            if (asynchronous) {
              stub.thenAnswer((_) async => throw exception);
            } else {
              stub.thenThrow(exception);
            }
            final result = await tree.executor.fake().execute([
              ...path,
              'leaf',
            ]);
            _expectFailure(
              result,
              exception: exception,
              phase: MambaExecutionPhase.postRun,
              path: ['tool', ...path, 'leaf'],
              output: 'leaf output',
            );
            verifyInOrder([
              () => tree.leaf.run(any(), any()),
              () => tree.leaf.postRun(any(), any()),
            ]);
            for (final group in tree.groups) {
              verifyNever(() => group.postPersistentRun(any(), any()));
            }
          },
        );
      }
    }
  });

  group('Persistent post-hook failures', () {
    const groupPaths = [
      ['outer'],
      ['outer', 'middle'],
      ['outer', 'middle', 'inner'],
    ];
    for (final path in groupPaths) {
      for (final name in path) {
        test(
          '$name post-hook failure with ${path.length} groups retains the owning path',
          () async {
            final tree = _tree(path);
            final failing = tree.groups[path.indexOf(name)];
            final exception = MambaException('$name post failed', exitCode: 8);
            when(() => failing.postPersistentRun(any(), any()))
                .thenAnswer((_) async => throw exception);
            final result = await tree.executor.fake().execute([
              ...path,
              'leaf',
            ]);
            _expectFailure(
              result,
              exception: exception,
              phase: MambaExecutionPhase.postPersistentRun,
              path: ['tool', ...path.take(path.indexOf(name) + 1)],
              output: 'leaf output',
            );
            verify(() => tree.leaf.postRun(any(), any())).called(1);
            for (final group in tree.groups) {
              verify(() => group.postPersistentRun(any(), any())).called(1);
            }
          },
        );
      }
    }

    for (final laterError in [false, true]) {
      test(
        'returns the inner post-hook failure while the outer hook remains paused and ignores its later ${laterError ? 'Error' : 'Exception'}',
        () async {
          final tree = _tree(['outer', 'inner']);
          final outer = tree.groups[0];
          final inner = tree.groups[1];
          final outerStarted = Completer<void>();
          final resumeOuter = Completer<void>();
          final outerFinished = Completer<void>();
          var invocationCompleted = false;
          final exception = MambaException('inner post failed', exitCode: 9);
          final trace = StackTrace.fromString('original inner post trace');
          when(() => outer.postPersistentRun(any(), any()))
              .thenAnswer((_) async {
                outerStarted.complete();
                await resumeOuter.future;
                outerFinished.complete();
                if (laterError) throw StateError('outer post error');
                throw MambaException('outer post failed', exitCode: 8);
              });
          when(() => inner.postPersistentRun(any(), any()))
              .thenAnswer((_) async {
                Error.throwWithStackTrace(exception, trace);
              });
          final fake = tree.executor.fake();
          final invocation = fake.execute(['outer', 'inner', 'leaf']);
          invocation.then<void>((_) => invocationCompleted = true);
          try {
            await outerStarted.future;
            await Future<void>.delayed(Duration.zero);
            verify(() => inner.postPersistentRun(any(), any())).called(1);
            expect(invocationCompleted, isTrue);
            expect(resumeOuter.isCompleted, isFalse);
            expect(outerFinished.isCompleted, isFalse);
            final result = await invocation;
            _expectFailure(
              result,
              exception: exception,
              phase: MambaExecutionPhase.postPersistentRun,
              path: ['tool', 'outer', 'inner'],
              output: 'leaf output',
            );
            expect(
              (result as MambaFailureResult).error.stackTrace.toString(),
              contains('original inner post trace'),
            );
          } finally {
            resumeOuter.complete();
            await outerFinished.future;
            await Future<void>.delayed(Duration.zero);
            await invocation;
          }
          _expectFailure(
            await invocation,
            exception: exception,
            phase: MambaExecutionPhase.postPersistentRun,
            path: ['tool', 'outer', 'inner'],
            output: 'leaf output',
          );
          verify(() => outer.postPersistentRun(any(), any())).called(1);
          when(() => outer.postPersistentRun(any(), any())).thenAnswer((_) {});
          when(() => inner.postPersistentRun(any(), any())).thenAnswer((_) {});
          expect(
            await fake.execute(['outer', 'inner', 'leaf']),
            isA<MambaSuccessResult>(),
          );
        },
      );
    }

    test('a synchronous persistent post-hook failure still starts the other batch hooks', () async {
      final tree = _tree(['outer', 'middle', 'inner']);
      final outer = tree.groups[0];
      final exception = MambaException('outer post failed', exitCode: 8);
      when(() => outer.postPersistentRun(any(), any())).thenThrow(exception);
      final result = await tree.executor.fake().execute([
        'outer',
        'middle',
        'inner',
        'leaf',
      ]);
      _expectFailure(
        result,
        exception: exception,
        phase: MambaExecutionPhase.postPersistentRun,
        path: ['tool', 'outer'],
        output: 'leaf output',
      );
      for (final group in tree.groups) {
        verify(() => group.postPersistentRun(any(), any())).called(1);
      }
    });
  });

  group('Concurrent persistent post-hook success', () {
    test(
      'starts all three post-hooks before any completes and awaits them all',
      () async {
        final tree = _tree(['outer', 'middle', 'inner']);
        final gates = [Completer<void>(), Completer<void>(), Completer<void>()];
        final outerStarted = Completer<void>();
        var invocationCompleted = false;
        for (final (index, group) in tree.groups.indexed) {
          when(() => group.postPersistentRun(any(), any()))
              .thenAnswer((_) async {
                if (index == 0) outerStarted.complete();
                await gates[index].future;
              });
        }
        final invocation = tree.executor.fake().execute([
          'outer',
          'middle',
          'inner',
          'leaf',
        ]);
        invocation.then<void>((_) => invocationCompleted = true);
        try {
          await outerStarted.future;
          await Future<void>.delayed(Duration.zero);
          for (final group in tree.groups) {
            verify(() => group.postPersistentRun(any(), any())).called(1);
          }
          gates[2].complete();
          gates[1].complete();
          await Future<void>.delayed(Duration.zero);
          expect(invocationCompleted, isFalse);
        } finally {
          for (final gate in gates) {
            if (!gate.isCompleted) gate.complete();
          }
        }
        final result = await invocation;
        expect(result, isA<MambaSuccessResult>());
        expect(result.exitCode, 0);
        expect((result as MambaSuccessResult).output, 'leaf output');
      },
    );
  });

  group('Hook Exception catching', () {
    const cases = [
      (
        phase: MambaExecutionPhase.prePersistentRun,
        path: ['tool', 'outer', 'middle'],
      ),
      (
        phase: MambaExecutionPhase.preRun,
        path: ['tool', 'outer', 'middle', 'inner', 'leaf'],
      ),
      (
        phase: MambaExecutionPhase.postRun,
        path: ['tool', 'outer', 'middle', 'inner', 'leaf'],
      ),
      (
        phase: MambaExecutionPhase.postPersistentRun,
        path: ['tool', 'outer', 'middle'],
      ),
    ];
    for (final scenario in cases) {
      for (final asynchronous in [false, true]) {
        test(
          '${scenario.phase.name} normalizes a plain Exception and preserves its trace (${asynchronous ? 'async' : 'sync'})',
          () async {
            final tree = _tree(['outer', 'middle', 'inner']);
            final middle = tree.groups[1];
            final hook = switch (scenario.phase) {
              MambaExecutionPhase.prePersistentRun =>
                () => middle.prePersistentRun(any(), any()),
              MambaExecutionPhase.preRun => () => tree.leaf.preRun(
                any(),
                any(),
                any(),
              ),
              MambaExecutionPhase.postRun => () => tree.leaf.postRun(
                any(),
                any(),
              ),
              MambaExecutionPhase.postPersistentRun =>
                () => middle.postPersistentRun(any(), any()),
              _ => throw StateError('Unexpected hook phase.'),
            };
            final exception = Exception('plain hook failure');
            final trace = StackTrace.fromString(
              'original ${scenario.phase.name} trace',
            );
            final stub = when(hook);
            if (asynchronous) {
              stub.thenAnswer(
                (_) async => Error.throwWithStackTrace(exception, trace),
              );
            } else {
              stub.thenAnswer(
                (_) => Error.throwWithStackTrace(exception, trace),
              );
            }
            final result = await tree.executor.fake().execute([
              'outer',
              'middle',
              'inner',
              'leaf',
            ]);
            expect(result, isA<MambaFailureResult>());
            final failure = result as MambaFailureResult;
            expect(failure.exitCode, 1);
            expect(failure.message, exception.toString());
            expect(failure.error.phase, scenario.phase);
            expect(failure.error.commandPath, scenario.path);
            expect(failure.error.exception, isA<MambaException>());
            expect(
              failure.error.stackTrace.toString(),
              contains('original ${scenario.phase.name} trace'),
            );
            expect(
              failure.output,
              scenario.phase == MambaExecutionPhase.postRun ||
                      scenario.phase == MambaExecutionPhase.postPersistentRun
                  ? 'leaf output'
                  : isNull,
            );
            verify(hook).called(1);
            if (scenario.phase == MambaExecutionPhase.prePersistentRun ||
                scenario.phase == MambaExecutionPhase.preRun) {
              _verifyNoPostHooks(tree);
            } else if (scenario.phase == MambaExecutionPhase.postRun) {
              for (final group in tree.groups) {
                verifyNever(() => group.postPersistentRun(any(), any()));
              }
            }
          },
        );
      }
    }
  });

  group('Hook Errors escape', () {
    for (final phase in [
      MambaExecutionPhase.prePersistentRun,
      MambaExecutionPhase.preRun,
      MambaExecutionPhase.postRun,
      MambaExecutionPhase.postPersistentRun,
    ]) {
      test(
        '${phase.name} Error escapes and the executor can be reused',
        () async {
          final tree = _tree(['outer', 'middle', 'inner']);
          final middle = tree.groups[1];
          final hook = switch (phase) {
            MambaExecutionPhase.prePersistentRun =>
              () => middle.prePersistentRun(any(), any()),
            MambaExecutionPhase.preRun => () => tree.leaf.preRun(
              any(),
              any(),
              any(),
            ),
            MambaExecutionPhase.postRun => () => tree.leaf.postRun(
              any(),
              any(),
            ),
            MambaExecutionPhase.postPersistentRun =>
              () => middle.postPersistentRun(any(), any()),
            _ => throw StateError('Unexpected hook phase.'),
          };
          final error = StateError('programmer error');
          when(hook).thenAnswer((_) async => throw error);
          final executor = tree.executor.fake();
          await expectLater(
            executor.execute(['outer', 'middle', 'inner', 'leaf']),
            throwsA(same(error)),
          );
          verify(hook).called(1);
          when(hook).thenAnswer((_) {});
          expect(
            await executor.execute(['outer', 'middle', 'inner', 'leaf']),
            isA<MambaSuccessResult>(),
          );
        },
      );
    }

    test(
      'an Error escapes the concurrent batch while a sibling remains paused',
      () async {
        final tree = _tree(['outer', 'inner']);
        final outer = tree.groups[0];
        final inner = tree.groups[1];
        final outerStarted = Completer<void>();
        final resumeOuter = Completer<void>();
        final error = StateError('inner post error');
        var errorEscaped = false;
        when(() => outer.postPersistentRun(any(), any())).thenAnswer((_) async {
          outerStarted.complete();
          await resumeOuter.future;
        });
        when(() => inner.postPersistentRun(any(), any()))
            .thenAnswer((_) async => throw error);
        final executor = tree.executor.fake();
        final verification = expectLater(
          executor.execute(['outer', 'inner', 'leaf']),
          throwsA(same(error)),
        ).then<void>((_) => errorEscaped = true);
        try {
          await outerStarted.future;
          await Future<void>.delayed(Duration.zero);
          verify(() => inner.postPersistentRun(any(), any())).called(1);
          expect(errorEscaped, isTrue);
          expect(resumeOuter.isCompleted, isFalse);
        } finally {
          resumeOuter.complete();
        }
        await verification;
        when(() => outer.postPersistentRun(any(), any())).thenAnswer((_) {});
        when(() => inner.postPersistentRun(any(), any())).thenAnswer((_) {});
        expect(
          await executor.execute(['outer', 'inner', 'leaf']),
          isA<MambaSuccessResult>(),
        );
      },
    );
  });

  test(
    'aliases and defaults retain canonical persistent hook error paths',
    () async {
      final tree = _tree(
        ['outer', 'middle', 'inner'],
        defaultCommandPath: ['outer', 'middle', 'inner', 'leaf'],
      );
      final middle = tree.groups[1];
      final exception = MambaException('setup failed');
      when(() => middle.prePersistentRun(any(), any())).thenThrow(exception);
      final executor = tree.executor.fake();
      for (final args in [
        <String>[],
        ['alias-outer', 'alias-middle', 'alias-inner', 'leaf'],
      ]) {
        _expectFailure(
          await executor.execute(args),
          exception: exception,
          phase: MambaExecutionPhase.prePersistentRun,
          path: ['tool', 'outer', 'middle'],
        );
      }
      verify(() => middle.prePersistentRun(any(), any())).called(2);
      verifyNever(() => tree.leaf.run(any(), any()));
      _verifyNoPostHooks(tree);
    },
  );
}
