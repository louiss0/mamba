// Verifies that the packages Mamba re-exports are reachable through
// `package:mamba/mamba.dart` alone, which is how an application imports it.
import 'dart:async';

import 'package:mamba/mamba.dart';
import 'package:test/test.dart';

void main() {
  test('re-exports the terminal prompting toolkit applications use', () {
    final output = StringBuffer();
    final theme = RailTheme(
      io: IoRecipe.scripted(
        input: const Stream<String>.empty(),
        output: output,
      ),
    );

    expect(theme, isA<StructuralTheme>());
    expect(theme.textInput('Name'), isA<ThemePrompt<String>>());
    expect(Choice('value', 'Label').value, 'value');
    expect(FeedbackOutcome.completed, isNotNull);
    expect(BooleanFlag('verbose'), isA<Input<bool>>());
  });

  test('re-exports the styling and serialization packages', () {
    expect(chalk, isA<Chalk>());
    expect(YamlWriter, isNotNull);
  });
}
