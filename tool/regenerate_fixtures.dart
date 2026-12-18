import 'dart:io';

import 'package:mamba/integrations.dart';
import 'package:mamba/src/manual_formatter.dart';
import 'package:mamba/src/mdoc_formatter.dart';
import 'package:mamba/registry.dart';

import '../fixtures/rig/rig.dart';
import '../fixtures/sift/sift.dart';

const siftPublicationDate = '2026-12-15';
const siftPublicationSource = 'sift 1.0.0';
const siftManualTitle = 'Sift User Manual';

/// Rewrites every checked-in generated fixture artifact.
void main() {
  _writeRigCompletions();
  _writeSiftManualTrees();
}

void _writeRigCompletions() {
  final record = CommandRegistry.create(
    'rig',
    'Completion fixture.',
    commands: [RigCommand()],
  ).toRecord();
  final artifacts = <String, String>{
    'rig.bash': ToBashCompletionConverter(record).convert(),
    '_rig': ToZshCompletionConverter(record).convert(),
    'rig.fish': ToFishCompletionConverter(record).convert(),
    'rig.ps1': ToPowerShellCompletionConverter(record).convert(),
    'rig.yaml': CarapaceSpecConverter(record).convert(),
  };
  for (final artifact in artifacts.entries) {
    File('fixtures/rig/completions/${artifact.key}')
        .writeAsStringSync(artifact.value);
    stdout.writeln('wrote ${artifact.key} (${artifact.value.length} bytes)');
  }
}

void _writeSiftManualTrees() {
  final record = createSiftRegistry().toRecord();
  final trees = <String, List<GeneratedManualPage>>{
    'man': const MambaManPageFormatter(
      date: siftPublicationDate,
      source: siftPublicationSource,
      manualTitle: siftManualTitle,
    ).format(record),
    'mdoc': const MambaMdocPageFormatter(
      date: siftPublicationDate,
      source: siftPublicationSource,
    ).format(record),
  };
  for (final tree in trees.entries) {
    final root = Directory('fixtures/sift/manual/${tree.key}');
    if (root.existsSync()) root.deleteSync(recursive: true);
    root.createSync(recursive: true);
    for (final page in tree.value) {
      final file = File('${root.path}/${page.path}');
      file.parent.createSync(recursive: true);
      file.writeAsStringSync(page.contents, flush: true);
    }
    stdout.writeln(
      'wrote ${tree.value.length} ${tree.key} manual pages '
      '(${tree.value.fold<int>(0, (bytes, page) => bytes + page.contents.length)} bytes)',
    );
  }
}
