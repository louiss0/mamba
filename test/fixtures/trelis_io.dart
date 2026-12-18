import 'dart:async';

import 'package:mamba/mamba.dart';

/// Emits one scripted answer for each new prompt subscription.
///
/// Trelis owns a fresh reader for sequential prompt active periods. A plain
/// single-subscription stream cannot be listened to again after the first
/// prompt, while an eager broadcast stream can drop later answers before the
/// next prompt subscribes. This broadcast multi-stream produces the next answer
/// only when the next reader arrives.
Stream<String> trelisAnswerStream(List<String> answers) {
  var index = 0;
  return Stream.multi((controller) {
    if (index < answers.length) {
      controller.add(answers[index++]);
    } else {
      controller.close();
    }
  }, isBroadcast: true);
}

({StructuralTheme theme, StringBuffer output}) scriptedTrelisTheme(
  List<String> answers,
) {
  final output = StringBuffer();
  final theme = RailTheme(
    io: IoRecipe.scripted(
      input: trelisAnswerStream(answers),
      output: output,
      ownershipIdentity: Object(),
      supportsRich: false,
    ),
  );
  return (theme: theme, output: output);
}
