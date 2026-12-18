import 'dart:async';

import 'package:mamba/src/terminal_input.dart';
import 'package:mamba/terminal.dart';
import 'package:test/test.dart';
import 'package:trelis/trelis.dart';

void main() {
  group('mambaTerminalTheme', () {
    test('creates a structural theme for the current standard input', () {
      expect(mambaTerminalTheme(), isA<StructuralTheme>());
    });
  });

  group('SequentialInputStream', () {
    test('assigns piped lines to sequential listeners', () async {
      final source = StreamController<String>();
      final input = SequentialInputStream(source.stream);
      final first = input.first;

      source.add('n\ny\n');
      unawaited(source.close());

      expect(await first, 'n\n');
      expect(await input.first, 'y\n');
    });

    test('keeps carriage-return-separated stages in one line bundle', () async {
      final source = StreamController<String>();
      final input = SequentialInputStream(source.stream);
      final first = input.first;

      source.add('/select\r\r');
      await source.close();

      expect(await first, '/select\r\r');
    });

    test('treats a split CRLF as part of the current line bundle', () async {
      final source = StreamController<String>();
      final input = SequentialInputStream(source.stream);
      final first = input.first;

      source.add('yes\r');
      source.add('\nno\r\n');
      unawaited(source.close());

      expect(await first, 'yes\r\n');
      expect(await input.first, 'no\r\n');
    });

    test('releases unterminated trailing input before closing', () async {
      final source = StreamController<String>();
      final input = SequentialInputStream(source.stream);
      final first = input.first;

      source.add('partial');
      await source.close();

      expect(await first, 'partial');
    });

    test('a canceled waiting listener does not consume input', () async {
      final source = StreamController<String>();
      final input = SequentialInputStream(source.stream);
      final waiting = input.listen((_) => fail('Unexpected input'));
      final first = input.first;
      await waiting.cancel();

      source.add('answer\n');
      unawaited(source.close());

      expect(await first, 'answer\n');
    });

    test('keeps small input flowing so end-of-input can be observed', () async {
      final source = StreamController<String>();
      final input = SequentialInputStream(source.stream);
      final first = input.first;

      source.add('one\n');
      expect(await first, 'one\n');
      expect(source.isPaused, isFalse);

      final second = input.first;
      source.add('two\n');
      expect(await second, 'two\n');
      expect(source.isPaused, isFalse);
    });

    test('pauses retained input at the high-water mark', () async {
      final source = StreamController<String>();
      final input = SequentialInputStream(source.stream);
      final first = input.first;

      source.add('start\n');
      expect(await first, 'start\n');
      source.add('x' * (64 * 1024));
      await pumpEventQueue();
      expect(source.isPaused, isTrue);

      final pending = input.first;
      expect(source.isPaused, isFalse);
      source.add('\n');
      expect(await pending, '${'x' * (64 * 1024)}\n');
    });

    test('closes listeners that subscribe after input ended', () async {
      final input = SequentialInputStream(Stream<String>.empty());
      expect(await input.isEmpty, isTrue);
      expect(await input.isEmpty, isTrue);
    });

    test('forwards source errors to waiting listeners', () async {
      final source = StreamController<String>();
      final input = SequentialInputStream(source.stream);
      final first = input.first;
      final failure = StateError('input failed');

      source.addError(failure);

      await expectLater(first, throwsA(same(failure)));
      await expectLater(input.first, throwsA(same(failure)));
      await input.close();
    });

    test('close is stable before the source starts', () async {
      final input = SequentialInputStream(StreamController<String>().stream);
      await input.close();
    });
  });
}
