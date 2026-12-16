import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

const _manualRoot = 'fixtures/sift/manual';
const _usage = '''
Usage: dart run tool/open_sift_manual.dart [options] <page>...

Opens generated sift manual pages in the system browser.

Pages may be logical names such as `sift-query` or exact file names such as
`sift-query.1`. Use --all to open every page in the selected tree.

Options:
  --tree man|mdoc       Select the manual macro tree (default: mdoc).
  --renderer man|mandoc Select the renderer. By default, Windows uses mandoc
                        and other operating systems use man.
  --dry-run             Render HTML without opening the browser.
  --list                List available pages without rendering them.
  --help                Show this help.

Examples:
  dart run tool/open_sift_manual.dart sift-query sift-index-create
  dart run tool/open_sift_manual.dart --tree man sift-config.5
  dart run tool/open_sift_manual.dart --all
''';

final _ansiEscape = RegExp('\u{1B}\\[[0-?]*[ -/]*[@-~]');
final _htmlEscape = const HtmlEscape();

Future<void> main(List<String> args) async {
  if (args.contains('--help')) {
    stdout.write(_usage);
    return;
  }

  try {
    final config = _parseArgs(args);
    final pages = _scanPages(config.tree);
    if (config.list) {
      for (final page in pages) {
        stdout.writeln('${page.logicalName} (${page.fileName})');
      }
      return;
    }

    final selected = _resolvePages(config, pages);
    final renderer = _selectRenderer(config.renderer);
    final outputDirectory = Directory.systemTemp.createTempSync(
      'sift-manual-html-',
    );
    final rendered = <File>[];
    for (final page in selected) {
      rendered.add(await _renderPage(page, outputDirectory, renderer));
    }

    if (config.dryRun) {
      for (final file in rendered) {
        stdout.writeln('wrote ${file.path}');
      }
      return;
    }

    for (final file in rendered) {
      await _openInBrowser(file);
      stdout.writeln('opened ${file.path}');
    }
  } on ArgumentError catch (error) {
    stderr.writeln('error: ${error.message}');
    stderr.write(_usage);
    exitCode = 64;
  } on StateError catch (error) {
    stderr.writeln('error: ${error.message}');
    exitCode = 2;
  }
}

final class _Config {
  String tree = 'mdoc';
  String? renderer;
  bool dryRun = false;
  bool list = false;
  bool all = false;
  final selectors = <String>[];
}

_Config _parseArgs(List<String> args) {
  final config = _Config();

  String valueFor(int index, String option) {
    if (index + 1 >= args.length) {
      throw ArgumentError('$option requires a value.');
    }
    return args[index + 1];
  }

  for (var index = 0; index < args.length; index++) {
    final arg = args[index];
    if (arg == '--tree') {
      config.tree = valueFor(index, arg);
      index++;
    } else if (arg.startsWith('--tree=')) {
      config.tree = arg.substring('--tree='.length);
    } else if (arg == '--renderer') {
      config.renderer = valueFor(index, arg);
      index++;
    } else if (arg.startsWith('--renderer=')) {
      config.renderer = arg.substring('--renderer='.length);
    } else if (arg == '--dry-run') {
      config.dryRun = true;
    } else if (arg == '--list') {
      config.list = true;
    } else if (arg == '--all') {
      config.all = true;
    } else if (arg.startsWith('-')) {
      throw ArgumentError('Unknown option: $arg');
    } else {
      config.selectors.add(arg);
    }
  }

  if (!const {'man', 'mdoc'}.contains(config.tree)) {
    throw ArgumentError('--tree must be man or mdoc, not ${config.tree}.');
  }
  if (config.all && config.selectors.isNotEmpty) {
    throw ArgumentError('Pass either --all or explicit pages, not both.');
  }
  if (!config.list && !config.all && config.selectors.isEmpty) {
    throw ArgumentError('Pass at least one manual page or --all.');
  }
  return config;
}

final class _ManualPage {
  const new(this.file);

  final File file;

  String get fileName => p.basename(file.path);
  String get logicalName => p.basenameWithoutExtension(fileName);
}

List<_ManualPage> _scanPages(String tree) {
  final root = Directory('$_manualRoot/$tree');
  if (!root.existsSync()) {
    throw StateError(
      'Manual tree ${root.path} does not exist. Run `dart run tool/regenerate_fixtures.dart`.',
    );
  }
  final pages = [
    for (final file in root.listSync(recursive: true).whereType<File>())
      if (RegExp(r'\.[157]$').hasMatch(file.path)) _ManualPage(file),
  ]..sort((left, right) => left.file.path.compareTo(right.file.path));
  if (pages.isEmpty) {
    throw StateError('Manual tree ${root.path} contains no manual pages.');
  }
  return pages;
}

List<_ManualPage> _resolvePages(_Config config, List<_ManualPage> pages) {
  if (config.all) return pages;

  final exact = {for (final page in pages) page.fileName: page};
  final logical = <String, List<_ManualPage>>{};
  for (final page in pages) {
    logical.putIfAbsent(page.logicalName, () => []).add(page);
  }

  final selected = <_ManualPage>[];
  final seen = <String>{};
  for (final selector in config.selectors) {
    final page = exact[selector] ?? _singleLogicalPage(selector, logical);
    if (seen.add(page.file.path)) selected.add(page);
  }
  return selected;
}

_ManualPage _singleLogicalPage(
  String selector,
  Map<String, List<_ManualPage>> logical,
) {
  final matches = logical[selector] ?? const [];
  if (matches.length == 1) return matches.single;
  if (matches.length > 1) {
    throw ArgumentError(
      '$selector is ambiguous; use one of '
      '${matches.map((page) => page.fileName).join(', ')}.',
    );
  }
  final available = logical.keys.toList()..sort();
  throw ArgumentError(
    'Unknown manual page $selector. Available pages: ${available.join(', ')}.',
  );
}

final class _Renderer {
  const new(this.name, this.executable, this.usesMandocHtml);

  final String name;
  final String executable;
  final bool usesMandocHtml;
}

_Renderer _selectRenderer(String? requested) {
  final name = requested ?? (Platform.isWindows ? 'mandoc' : 'man');
  final renderer = switch (name) {
    'mandoc' => const _Renderer('mandoc', 'mandoc', true),
    'man' => const _Renderer('man', 'man', false),
    _ => throw ArgumentError('--renderer must be man or mandoc, not $name.'),
  };
  if (!_executableOnPath(renderer.executable)) {
    throw StateError(
      '${renderer.executable} is required on ${Platform.operatingSystem} '
      'but was not found on PATH. Install ${renderer.executable} or select '
      'the correct renderer with --renderer.',
    );
  }
  return renderer;
}

bool _executableOnPath(String executable) {
  try {
    final result = Platform.isWindows
        ? Process.runSync('where.exe', [executable])
        : Process.runSync('which', [executable]);
    return result.exitCode == 0;
  } on ProcessException {
    return false;
  }
}

Future<File> _renderPage(
  _ManualPage page,
  Directory outputDirectory,
  _Renderer renderer,
) async {
  final source = page.file.path;
  final result = renderer.usesMandocHtml
      ? await Process.run(
          'mandoc',
          ['-T', 'html', source],
          stdoutEncoding: utf8,
          stderrEncoding: utf8,
        )
      : await Process.run(
          'man',
          [source],
          environment: const {
            'MANWIDTH': '100',
            'MANPAGER': 'cat',
            'PAGER': 'cat',
          },
          stdoutEncoding: utf8,
          stderrEncoding: utf8,
        );

  if (result.exitCode != 0) {
    throw StateError(
      '${renderer.name} failed for $source:\n${result.stderr}'.trimRight(),
    );
  }

  final contents = renderer.usesMandocHtml
      ? result.stdout as String
      : _terminalOutputAsHtml(page, result.stdout as String);
  final target = File(p.join(outputDirectory.path, '${page.fileName}.html'));
  await target.writeAsString(contents, flush: true);
  return target;
}

String _terminalOutputAsHtml(_ManualPage page, String terminalOutput) {
  final plainText = _collapseTerminalFormatting(terminalOutput);
  final escapedText = _htmlEscape.convert(plainText);
  final escapedTitle = _htmlEscape.convert(page.fileName);
  return '''<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>$escapedTitle</title>
<style>
body { font-family: system-ui, sans-serif; margin: 2rem auto; max-width: 90rem; padding: 0 1rem; }
h1 { font-size: 1.25rem; }
pre { font-family: ui-monospace, Consolas, monospace; line-height: 1.35; white-space: pre-wrap; }
</style>
</head>
<body>
<h1>$escapedTitle</h1>
<pre>$escapedText</pre>
</body>
</html>
''';
}

String _collapseTerminalFormatting(String text) {
  final withoutAnsi = text.replaceAll(_ansiEscape, '');
  final lines = <String>[];
  final current = <String>[];

  for (final rune in withoutAnsi.runes) {
    if (rune == 0x0d) continue;
    if (rune == 0x0a) {
      lines.add(current.join());
      current.clear();
    } else if (rune == 0x08) {
      if (current.isNotEmpty) current.removeLast();
    } else {
      current.add(String.fromCharCode(rune));
    }
  }
  lines.add(current.join());
  return lines.join('\n').trimRight();
}

Future<void> _openInBrowser(File file) async {
  final path = p.absolute(file.path);
  final (executable, arguments) = switch (Platform.operatingSystem) {
    'windows' => ('rundll32', ['url.dll,FileProtocolHandler', path]),
    'macos' => ('open', [path]),
    'linux' => ('xdg-open', [path]),
    _ => throw StateError(
      'Opening a browser is not implemented for ${Platform.operatingSystem}.',
    ),
  };

  if (!_executableOnPath(executable)) {
    throw StateError(
      '$executable is required to open browser pages but was not found on PATH.',
    );
  }
  final result = await Process.run(executable, arguments);
  if (result.exitCode != 0) {
    throw StateError(
      '$executable failed for $path:\n${result.stderr}'.trimRight(),
    );
  }
}
