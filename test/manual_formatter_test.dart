import 'dart:io';

import 'package:mamba/command.dart';
import 'package:mamba/manual_formatter.dart';
import 'package:mamba/registry.dart';
import 'package:test/test.dart';

import 'fixtures.dart';
import 'shell_support.dart';

final class _DeployCommand extends Command {
  @override
  String get name => 'deploy';
  @override
  String get shortDescription => 'Deploy a build.';
  @override
  String? run(valueOf, args) => null;
}

final class _DetailedCommand extends Command {
  new()
    : super(
        longDescription: 'First detail paragraph.\n\nSecond detail paragraph.',
      );

  @override
  String get name => 'detailed';
  @override
  String get shortDescription => 'Deploy a detailed build.';
  @override
  String? run(valueOf, args) => null;
}

final class _PunctuationCommand extends Command {
  @override
  String get name => 'punctuation';
  @override
  String get shortDescription => r'.dotfile behavior uses \ paths.';
  @override
  String? run(valueOf, args) => null;
}

String? _pandocCommand() {
  final onPath = shellOnPath('pandoc');
  if (onPath != null) return onPath;
  if (!Platform.isWindows) return null;
  final localAppData = Platform.environment['LOCALAPPDATA'];
  if (localAppData == null) return null;
  final userInstall = File('$localAppData\\Pandoc\\pandoc.exe');
  return userInstall.existsSync() ? userInstall.path : null;
}

void main() {
  group('MambaManPageFormatter', () {
    test('generates root and leaf manual pages', () {
      final registry = CommandRegistry.create(
        'rig',
        'Deployment tools.',
        commands: [_DeployCommand()],
      );

      final pages = MambaManPageFormatter().format(registry.toRecord());

      expect(pages.map((page) => page.path), [
        'man1/rig.1',
        'man1/rig-deploy.1',
      ]);
      expect(pages.first.contents, '''
.TH RIG 1
.SH NAME
rig \\- Deployment tools.
.SH SYNOPSIS
.B rig
.SH DESCRIPTION
Deployment tools.
''');
      expect(pages.last.contents, '''
.TH RIG-DEPLOY 1
.SH NAME
rig-deploy \\- Deploy a build.
.SH SYNOPSIS
.B rig deploy
.SH DESCRIPTION
Deploy a build.
''');
    });

    test('renders long descriptions as man paragraphs', () {
      final registry = CommandRegistry.create(
        'rig',
        'Deployment tools.',
        commands: [_DetailedCommand()],
      );

      final page = MambaManPageFormatter().format(registry.toRecord()).last;

      expect(page.contents, '''
.TH RIG-DETAILED 1
.SH NAME
rig-detailed \\- Deploy a detailed build.
.SH SYNOPSIS
.B rig detailed
.SH DESCRIPTION
Deploy a detailed build.
.PP
First detail paragraph.
.PP
Second detail paragraph.
''');
    });

    test('renders configured publication metadata in the title heading', () {
      final registry = CommandRegistry.create(
        'rig',
        'Deployment tools.',
        commands: [_DeployCommand()],
      );

      final pages = MambaManPageFormatter(
        date: '2025-01-02',
        source: 'rig 1.4.0',
        manualTitle: 'Rig Manual',
      ).format(registry.toRecord());

      expect(
        pages.first.contents,
        startsWith('.TH RIG 1 "2025-01-02" "rig 1.4.0" "Rig Manual"\n'),
      );
      expect(
        pages.last.contents,
        startsWith('.TH RIG-DEPLOY 1 "2025-01-02" "rig 1.4.0" "Rig Manual"\n'),
      );
    });

    test('escapes roff control text in descriptions', () {
      final registry = CommandRegistry.create(
        'rig',
        'Deployment tools.',
        commands: [_PunctuationCommand()],
      );

      final page = MambaManPageFormatter().format(registry.toRecord()).last;

      expect(page.contents, r'''
.TH RIG-PUNCTUATION 1
.SH NAME
rig-punctuation \- .dotfile behavior uses \e paths.
.SH SYNOPSIS
.B rig punctuation
.SH DESCRIPTION
\&.dotfile behavior uses \e paths.
''');
    });

    test('generated pages parse as man documents with Pandoc', () {
      final pandoc = _pandocCommand();
      final registry = CommandRegistry.create(
        'rig',
        'Deployment tools.',
        commands: [_DeployCommand()],
      );
      final pages = MambaManPageFormatter().format(registry.toRecord());
      final directory = tempDirectory('mamba_manual_pandoc_');

      for (final page in pages) {
        final file = File('${directory.path}/${page.path}')
          ..parent.createSync(recursive: true)
          ..writeAsStringSync(page.contents);
        final result = Process.runSync(pandoc!, [
          '--from=man',
          '--to=plain',
          file.path,
        ]);
        printOnFailure('pandoc stderr:\n${result.stderr}');
        expect(result.exitCode, 0);
        expect('${result.stdout}', contains('NAME'));
      }
    }, skip: _pandocCommand() == null ? 'Pandoc unavailable' : false);
  });
}
