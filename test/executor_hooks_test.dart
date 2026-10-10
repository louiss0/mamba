import 'dart:async';

import 'package:mamba/mamba.dart';
import 'package:test/test.dart';

typedef _HookActions = Map<String, FutureOr<void> Function()>;

final class _HookGroup(
  @override final String name,
  final _HookActions actions,
  super.commands,
) extends GroupCommand with PersistentHookRunner {
  @override
  String get shortDescription => 'Exercises group hooks.';

  @override
  List<String> get aliases => ['alias-$name'];

  @override
  FutureOr<void> prePersistentRun(ValueOf valueOf, MambaContext context) =>
      actions['$name.pre']?.call();

  @override
  FutureOr<void> postPersistentRun(ValueOf valueOf, MambaContext context) =>
      actions['$name.post']?.call();
}

final class _HookLeaf(final _HookActions actions)
    extends Command
    with HookRunner {
  @override
  String get name => 'leaf';

  @override
  String get shortDescription => 'Exercises command hooks.';

  @override
  FutureOr<void> preRun(
    ValueOf valueOf,
    MambaReadContext context,
    ProcessedStandardInput? input,
  ) => actions['leaf.pre']?.call();

  @override
  Future<String> run(ValueOf valueOf, List<String> args) async {
    await actions['leaf.run']?.call();
    return 'leaf output';
  }

  @override
  FutureOr<void> postRun(ValueOf valueOf, MambaReadContext context) =>
      actions['leaf.post']?.call();
}

Executor _executor(_HookActions actions, List<String> groups) {
  Command child = _HookLeaf(actions);
  for (final name in groups.reversed) {
    child = _HookGroup(name, actions, [child]);
  }
  return Executor('tool', 'Tool.', '1.0.0', [child]);
}

// Callback expectations check eligibility without collecting a hook-call log.
_HookActions _expectedHooks(List<String> groups) => {
  for (final name in groups) ...{
    '$name.pre': expectAsync0(() {}),
    '$name.post': expectAsync0(() {}),
  },
  'leaf.pre': expectAsync0(() {}),
  'leaf.run': expectAsync0(() {}),
  'leaf.post': expectAsync0(() {}),
};

void _mustNotRun() => fail('This hook or command must be skipped.');

void main() {
  group('Nested hook lifecycle', () {
    const groupPaths = [
      ['outer'],
      ['outer', 'middle'],
      ['outer', 'middle', 'inner'],
    ];
    for (final groups in groupPaths) {
      test('${groups.length} groups run every eligible hook', () async {
        final actions = _expectedHooks(groups);
        final result = await _executor(
          actions,
          groups,
        ).fake().execute([...groups, 'leaf']);
        expect(result, isA<MambaSuccessResult>());
        expect((result as MambaSuccessResult).output, 'leaf output');
        expect(result.exitCode, 0);
      });
    }
  });

  group('Persistent pre-hook failures', () {
    test('attributes a nested pre-hook failure to its owning group', () async {
      final exception = MambaException('middle setup failed', exitCode: 6);
      final actions = <String, FutureOr<void> Function()>{
        'middle.pre': () => throw exception,
      };
      final result = await _executor(actions, [
        'outer',
        'middle',
        'inner',
      ]).fake().execute(['outer', 'middle', 'inner', 'leaf']);
      expect(result, isA<MambaFailureResult>());
      final failure = result as MambaFailureResult;
      expect(failure.exitCode, 6);
      expect(failure.output, isNull);
      expect(failure.errors, hasLength(1));
      expect(failure.errors.single.phase, MambaExecutionPhase.prePersistentRun);
      expect(failure.errors.single.exception, same(exception));
      expect(failure.errors.single.commandPath, ['tool', 'outer', 'middle']);
    });
  });

  group('Persistent pre-hook eligibility', () {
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
        '${scenario.failing} setup failure with ${scenario.groups.length} groups stops setup and cleans only completed ancestors',
        () async {
          final exception = MambaException('setup failed', exitCode: 6);
          final actions = <String, FutureOr<void> Function()>{
            for (final name in scenario.groups) ...{
              '$name.pre': _mustNotRun,
              '$name.post': _mustNotRun,
            },
            for (final name in scenario.completed) ...{
              '$name.pre': expectAsync0(() {}),
              '$name.post': expectAsync0(() {}),
            },
            '${scenario.failing}.pre': () async => throw exception,
            'leaf.pre': _mustNotRun,
            'leaf.run': _mustNotRun,
            'leaf.post': _mustNotRun,
          };
          final result = await _executor(
            actions,
            scenario.groups,
          ).fake().execute([...scenario.groups, 'leaf']);
          expect(result, isA<MambaFailureResult>());
          final failure = result as MambaFailureResult;
          expect(failure.exitCode, 6);
          expect(failure.output, isNull);
          expect(failure.errors, hasLength(1));
          expect(
            failure.errors.single.phase,
            MambaExecutionPhase.prePersistentRun,
          );
          expect(failure.errors.single.exception, same(exception));
        },
      );
    }

    test(
      'retains the pre-hook failure before multiple ancestor cleanup failures',
      () async {
        final setup = MambaException('inner setup failed', exitCode: 6);
        final outer = MambaException('outer cleanup failed', exitCode: 8);
        final middle = MambaException('middle cleanup failed', exitCode: 9);
        final actions = <String, FutureOr<void> Function()>{
          'inner.pre': () async => throw setup,
          'inner.post': _mustNotRun,
          'outer.post': () => throw outer,
          'middle.post': () async => throw middle,
          'leaf.pre': _mustNotRun,
          'leaf.run': _mustNotRun,
          'leaf.post': _mustNotRun,
        };
        final result = await _executor(actions, [
          'outer',
          'middle',
          'inner',
        ]).fake().execute(['outer', 'middle', 'inner', 'leaf']);
        expect(result, isA<MambaFailureResult>());
        final failure = result as MambaFailureResult;
        expect(failure.exitCode, 6);
        expect(failure.output, isNull);
        expect(failure.errors.map((error) => error.phase), [
          MambaExecutionPhase.prePersistentRun,
          MambaExecutionPhase.postPersistentRun,
          MambaExecutionPhase.postPersistentRun,
        ]);
        expect(failure.errors.map((error) => error.exception), [
          setup,
          outer,
          middle,
        ]);
        expect(failure.errors.map((error) => error.commandPath), [
          ['tool', 'outer', 'middle', 'inner'],
          ['tool', 'outer'],
          ['tool', 'outer', 'middle'],
        ]);
      },
    );
  });

  group('Command pre-hook failures', () {
    const groupPaths = [
      ['outer'],
      ['outer', 'middle'],
      ['outer', 'middle', 'inner'],
    ];
    for (final groups in groupPaths) {
      test(
        'preRun failure with ${groups.length} groups skips run and postRun but cleans ancestors',
        () async {
          final exception = MambaException('command setup failed', exitCode: 7);
          final actions = <String, FutureOr<void> Function()>{
            for (final name in groups) '$name.post': expectAsync0(() {}),
            'leaf.pre': () async => throw exception,
            'leaf.run': _mustNotRun,
            'leaf.post': _mustNotRun,
          };
          final result = await _executor(
            actions,
            groups,
          ).fake().execute([...groups, 'leaf']);
          expect(result, isA<MambaFailureResult>());
          final failure = result as MambaFailureResult;
          expect(failure.exitCode, 7);
          expect(failure.output, isNull);
          expect(failure.errors, hasLength(1));
          expect(failure.errors.single.phase, MambaExecutionPhase.preRun);
          expect(failure.errors.single.exception, same(exception));
          expect(failure.errors.single.commandPath, [
            'tool',
            ...groups,
            'leaf',
          ]);
        },
      );
    }
  });

  group('Command post-hook failures', () {
    const groupPaths = [
      ['outer'],
      ['outer', 'middle'],
      ['outer', 'middle', 'inner'],
    ];
    for (final groups in groupPaths) {
      test(
        'postRun failure with ${groups.length} groups retains output and cleans ancestors',
        () async {
          final exception = MambaException(
            'command cleanup failed',
            exitCode: 7,
          );
          final actions = <String, FutureOr<void> Function()>{
            for (final name in groups) '$name.post': expectAsync0(() {}),
            'leaf.post': () => throw exception,
          };
          final result = await _executor(
            actions,
            groups,
          ).fake().execute([...groups, 'leaf']);
          expect(result, isA<MambaFailureResult>());
          final failure = result as MambaFailureResult;
          expect(failure.exitCode, 7);
          expect(failure.output, 'leaf output');
          expect(failure.errors, hasLength(1));
          expect(failure.errors.single.phase, MambaExecutionPhase.postRun);
          expect(failure.errors.single.exception, same(exception));
          expect(failure.errors.single.commandPath, [
            'tool',
            ...groups,
            'leaf',
          ]);
        },
      );
    }
  });

  group('Persistent post-hook failures', () {
    const groupPaths = [
      ['outer'],
      ['outer', 'middle'],
      ['outer', 'middle', 'inner'],
    ];
    for (final groups in groupPaths) {
      for (final name in groups) {
        test(
          '$name cleanup failure with ${groups.length} groups does not stop remaining cleanup',
          () async {
            final exception = MambaException(
              '$name cleanup failed',
              exitCode: 8,
            );
            final actions = <String, FutureOr<void> Function()>{
              for (final other in groups)
                if (other != name) '$other.post': expectAsync0(() {}),
              '$name.post': () async => throw exception,
            };
            final result = await _executor(
              actions,
              groups,
            ).fake().execute([...groups, 'leaf']);
            expect(result, isA<MambaFailureResult>());
            final failure = result as MambaFailureResult;
            expect(failure.exitCode, 8);
            expect(failure.output, 'leaf output');
            expect(failure.errors, hasLength(1));
            expect(
              failure.errors.single.phase,
              MambaExecutionPhase.postPersistentRun,
            );
            expect(failure.errors.single.exception, same(exception));
          },
        );
      }
    }
    test(
      'collects three failures in forward order with their owning paths',
      () async {
        final outer = MambaException('outer cleanup failed', exitCode: 8);
        final middle = MambaException('middle cleanup failed', exitCode: 9);
        final inner = MambaException('inner cleanup failed', exitCode: 10);
        final actions = <String, FutureOr<void> Function()>{
          'outer.post': () => throw outer,
          'middle.post': () async => throw middle,
          'inner.post': () => throw inner,
        };
        final result = await _executor(actions, [
          'outer',
          'middle',
          'inner',
        ]).fake().execute(['outer', 'middle', 'inner', 'leaf']);
        expect(result, isA<MambaFailureResult>());
        final failure = result as MambaFailureResult;
        expect(failure.exitCode, 8);
        expect(failure.output, 'leaf output');
        expect(failure.message, 'outer cleanup failed');
        expect(failure.errors.map((error) => error.phase), [
          MambaExecutionPhase.postPersistentRun,
          MambaExecutionPhase.postPersistentRun,
          MambaExecutionPhase.postPersistentRun,
        ]);
        expect(failure.errors.map((error) => error.exception), [
          outer,
          middle,
          inner,
        ]);
        expect(failure.errors.map((error) => error.commandPath), [
          ['tool', 'outer'],
          ['tool', 'outer', 'middle'],
          ['tool', 'outer', 'middle', 'inner'],
        ]);
      },
    );
  });

  group('Multiple command and cleanup failures', () {
    for (final (hook, phase) in [
      ('leaf.pre', MambaExecutionPhase.preRun),
      ('leaf.run', MambaExecutionPhase.run),
      ('leaf.post', MambaExecutionPhase.postRun),
    ]) {
      test(
        '$hook failure stays first when every eligible cleanup fails',
        () async {
          final primary = MambaException('$hook failed', exitCode: 7);
          final actions = <String, FutureOr<void> Function()>{
            hook: () async => throw primary,
            if (hook == 'leaf.pre') ...{
              'leaf.run': _mustNotRun,
              'leaf.post': _mustNotRun,
            },
            if (hook == 'leaf.run')
              'leaf.post': () =>
                  throw MambaException('leaf cleanup failed', exitCode: 11),
            'outer.post': () =>
                throw MambaException('outer cleanup failed', exitCode: 8),
            'middle.post': () async =>
                throw MambaException('middle cleanup failed', exitCode: 9),
            'inner.post': () =>
                throw MambaException('inner cleanup failed', exitCode: 10),
          };
          final result = await _executor(actions, [
            'outer',
            'middle',
            'inner',
          ]).fake().execute(['outer', 'middle', 'inner', 'leaf']);
          expect(result, isA<MambaFailureResult>());
          final failure = result as MambaFailureResult;
          expect(failure.exitCode, 7);
          expect(failure.message, '$hook failed');
          expect(failure.output, hook == 'leaf.post' ? 'leaf output' : isNull);
          expect(failure.errors.first.exception, same(primary));
          expect(failure.errors.map((error) => error.phase), [
            phase,
            if (hook == 'leaf.run') MambaExecutionPhase.postRun,
            MambaExecutionPhase.postPersistentRun,
            MambaExecutionPhase.postPersistentRun,
            MambaExecutionPhase.postPersistentRun,
          ]);
          expect(failure.errors.map((error) => error.exception.message), [
            '$hook failed',
            if (hook == 'leaf.run') 'leaf cleanup failed',
            'outer cleanup failed',
            'middle cleanup failed',
            'inner cleanup failed',
          ]);
          expect(failure.errors.map((error) => error.commandPath), [
            ['tool', 'outer', 'middle', 'inner', 'leaf'],
            if (hook == 'leaf.run')
              ['tool', 'outer', 'middle', 'inner', 'leaf'],
            ['tool', 'outer'],
            ['tool', 'outer', 'middle'],
            ['tool', 'outer', 'middle', 'inner'],
          ]);
        },
      );
    }
  });

  group('Hook Exception catching', () {
    const cases = [
      (
        hook: 'middle.pre',
        phase: MambaExecutionPhase.prePersistentRun,
        path: ['tool', 'outer', 'middle'],
      ),
      (
        hook: 'leaf.pre',
        phase: MambaExecutionPhase.preRun,
        path: ['tool', 'outer', 'middle', 'inner', 'leaf'],
      ),
      (
        hook: 'leaf.post',
        phase: MambaExecutionPhase.postRun,
        path: ['tool', 'outer', 'middle', 'inner', 'leaf'],
      ),
      (
        hook: 'middle.post',
        phase: MambaExecutionPhase.postPersistentRun,
        path: ['tool', 'outer', 'middle'],
      ),
    ];
    for (final scenario in cases) {
      for (final asynchronous in [false, true]) {
        test(
          '${scenario.hook} normalizes a plain Exception and preserves its trace (${asynchronous ? 'async' : 'sync'})',
          () async {
            final exception = Exception('plain hook failure');
            final trace = StackTrace.fromString(
              'original ${scenario.hook} trace',
            );
            void failHook() => Error.throwWithStackTrace(exception, trace);
            final actions = <String, FutureOr<void> Function()>{
              scenario.hook: asynchronous ? () async => failHook() : failHook,
            };
            final result = await _executor(actions, [
              'outer',
              'middle',
              'inner',
            ]).fake().execute(['outer', 'middle', 'inner', 'leaf']);
            expect(result, isA<MambaFailureResult>());
            final failure = result as MambaFailureResult;
            expect(failure.exitCode, 1);
            expect(failure.errors, hasLength(1));
            final error = failure.errors.single;
            expect(error.phase, scenario.phase);
            expect(error.commandPath, scenario.path);
            expect(error.exception, isA<MambaException>());
            expect(error.exception.message, exception.toString());
            expect(
              error.stackTrace.toString(),
              contains('original ${scenario.hook} trace'),
            );
            expect(
              failure.output,
              scenario.hook.endsWith('.post') ? 'leaf output' : isNull,
            );
          },
        );
      }
    }
  });

  group('Hook Errors escape', () {
    for (final hook in ['middle.pre', 'leaf.pre', 'leaf.post', 'middle.post']) {
      test(
        '$hook Error is not collected and releases the invocation guard',
        () async {
          final error = StateError('programmer error');
          final actions = <String, FutureOr<void> Function()>{
            hook: () async => throw error,
          };
          final executor = _executor(actions, [
            'outer',
            'middle',
            'inner',
          ]).fake();
          await expectLater(
            executor.execute(['outer', 'middle', 'inner', 'leaf']),
            throwsA(same(error)),
          );
          actions.clear();
          expect(
            await executor.execute(['outer', 'middle', 'inner', 'leaf']),
            isA<MambaSuccessResult>(),
          );
        },
      );
    }
  });

  test(
    'aliases and defaults retain canonical persistent hook error paths',
    () async {
      final actions = <String, FutureOr<void> Function()>{
        'middle.pre': () => throw MambaException('setup failed'),
      };
      final executor = Executor(
        'tool',
        'Tool.',
        '1.0.0',
        [
          _HookGroup('outer', actions, [
            _HookGroup('middle', actions, [
              _HookGroup('inner', actions, [_HookLeaf(actions)]),
            ]),
          ]),
        ],
        defaultCommandPath: ['outer', 'middle', 'inner', 'leaf'],
      ).fake();
      for (final args in [
        <String>[],
        ['alias-outer', 'alias-middle', 'alias-inner', 'leaf'],
      ]) {
        final result = await executor.execute(args);
        expect(result, isA<MambaFailureResult>());
        expect((result as MambaFailureResult).errors.single.commandPath, [
          'tool',
          'outer',
          'middle',
        ]);
      }
    },
  );
}
