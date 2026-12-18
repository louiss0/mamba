import 'dart:io';

import 'package:mamba/command.dart';
import 'package:mamba/errors.dart';
import 'package:mamba/src/manual_formatter.dart';
import 'package:mamba/src/mdoc_formatter.dart';
import 'package:mamba/src/integration_command.dart';
import 'package:path/path.dart' as p;

/// An executor-owned integration generating manual pages from its registry snapshot.
///
/// Supply an instance through `Executor.manualCommand`. The executor installs it
/// as a canonical root command and assigns the validated root registry snapshot.
base class ManualCommand extends IntegrationCommand {
  /// The revision date rendered in generated page headers, or `null` to omit it.
  final String? date;

  /// The source or package version rendered in generated page headers.
  final String? source;

  /// The manual title rendered in `man(7)` page headers; ignored for `mdoc`.
  final String? manualTitle;

  /// Creates a manual-generation command.
  new({
    this.date,
    this.source,
    this.manualTitle,
    super.longDescription,
    super.aliases,
  }) : super(options: [outputRootInput, formatInput], flags: [forceInput]);

  /// Adds the standard `manpages` alias and default long help description.
  new preset({String? date, String? source, String? manualTitle})
    : this(
        date: date,
        source: source,
        manualTitle: manualTitle,
        longDescription: 'Generate manual pages into a manual root.',
        aliases: const [Alias('manpages')],
      );

  /// The exact manual root receiving `manN` section folders.
  static final outputRootInput = StringOption(
    'output-root',
    description: 'Manual root containing man1, man5, and man7 folders.',
  );

  /// Overrides the manual page format selected from the host operating system.
  static final formatInput = ChoiceOption<ManualPageFormat>(
    'format',
    choices: ManualPageFormat.values,
    description:
        'Manual page format; defaults to mdoc on macOS and man elsewhere.',
  );

  /// Replaces files at exact generated page paths.
  static const forceInput = BooleanFlag(
    'force',
    description: 'Replace existing generated manual pages.',
  );

  @override
  String get name => 'manual';

  @override
  String get shortDescription => 'Generate manual pages';

  @override
  String? run(ValueOf valueOf, List<String> args) {
    final explicitRoot = valueOf(outputRootInput);
    // Default-root probing writes outside the test sandbox and is exercised in
    // compiled child processes, whose execution the parent VM cannot measure.
    final resolution = explicitRoot == null
        ? _defaultManualRoot() // coverage:ignore-line
        : (root: explicitRoot, warning: null);
    final root = resolution.root;
    final force = valueOf(forceInput);
    final pages = _formatterFor(valueOf(formatInput)).format(registryRecord);
    final targets = [
      for (final page in pages) (file: File('$root/${page.path}'), page: page),
    ];
    final directories = targets.where(
      (target) =>
          FileSystemEntity.typeSync(target.file.path) ==
          FileSystemEntityType.directory,
    );
    if (directories.isNotEmpty) {
      throw MambaException(
        'Cannot generate manual pages; refusing to replace directories: '
        '${directories.map((target) => target.file.path).join(', ')}',
      );
    }
    if (!force) {
      final existing = targets.where(
        (target) =>
            FileSystemEntity.typeSync(target.file.path) !=
            FileSystemEntityType.notFound,
      );
      if (existing.isNotEmpty) {
        throw MambaException(
          'Cannot generate manual pages; existing destinations require --force: '
          '${existing.map((target) => target.file.path).join(', ')}',
        );
      }
    }
    final invalidParents = <String>{
      for (final target in targets)
        if (!const {
          FileSystemEntityType.notFound,
          FileSystemEntityType.directory,
        }.contains(FileSystemEntity.typeSync(target.file.parent.path)))
          target.file.parent.path,
    };
    if (invalidParents.isNotEmpty) {
      throw MambaException(
        'Manual section paths are not directories: ${invalidParents.join(', ')}',
      );
    }
    for (final target in targets) {
      target.file.parent.createSync(recursive: true);
      if (target.file.existsSync() && !force) continue;
      target.file.writeAsStringSync(target.page.contents, flush: true);
    }
    final message = 'Generated ${pages.length} manual pages in $root';
    final warning = resolution.warning;
    if (warning == null) return message;
    // Fallback warnings only arise from default-root probing, which is
    // exercised in compiled child processes outside the parent VM collector.
    return '$message\nWarning: $warning'; // coverage:ignore-line
  }

  ManPageFormatter _formatterFor(ManualPageFormat? explicit) {
    final format =
        explicit ??
        // The macOS auto-detection branch cannot execute on a Linux or Windows
        // CI host.
        (Platform.isMacOS
            ? ManualPageFormat.mdoc
            : ManualPageFormat.man); // coverage:ignore-line
    return switch (format) {
      ManualPageFormat.man => MambaManPageFormatter(
        date: date,
        source: source,
        manualTitle: manualTitle,
      ),
      ManualPageFormat.mdoc => MambaMdocPageFormatter(
        date: date,
        source: source,
      ),
    };
  }

  // Windows, macOS, and Linux default-root and permission-fallback branches
  // cannot all execute on one CI host, and real probing runs in compiled child
  // processes outside the parent VM coverage collector.
  // coverage:ignore-start
  ({String root, String? warning}) _defaultManualRoot() {
    final executableDirectory = p.dirname(Platform.resolvedExecutable);
    if (Platform.isWindows) {
      final preferred = p.join(executableDirectory, 'man');
      if (_canWriteDirectory(preferred)) {
        return (root: preferred, warning: null);
      }
      final localAppData = Platform.environment['LOCALAPPDATA'];
      if (localAppData == null || localAppData.isEmpty) {
        throw MambaException(
          'Cannot select a default manual root because LOCALAPPDATA is not set; '
          'pass --output-root explicitly.',
        );
      }
      return (
        root: p.join(localAppData, registryRecord.name, 'man'),
        warning: 'Cannot write beside the executable; using the per-user application manual root.',
      );
    }

    String? fallbackBase;
    if (Platform.isLinux) {
      fallbackBase = Platform.environment['XDG_DATA_HOME'];
      if (fallbackBase == null || fallbackBase.isEmpty) {
        final home = Platform.environment['HOME'];
        if (home != null && home.isNotEmpty) {
          fallbackBase = p.join(home, '.local', 'share');
        }
      }
    } else if (Platform.isMacOS) {
      final home = Platform.environment['HOME'];
      if (home != null && home.isNotEmpty) {
        fallbackBase = p.join(home, '.local', 'share');
      }
    }
    if (fallbackBase == null) {
      throw MambaException(
        'Cannot select a default manual root because the user data home is unknown; '
        'pass --output-root explicitly.',
      );
    }
    final fallback = p.join(fallbackBase, 'man');

    if (p.basename(executableDirectory) != 'bin') {
      return (root: fallback, warning: null);
    }
    final prefix = p.dirname(executableDirectory);
    final preferred = p.join(prefix, 'share', 'man');
    if (_canWriteDirectory(preferred)) {
      return (root: preferred, warning: null);
    }
    return (
      root: fallback,
      warning:
          'Cannot write $preferred; using $fallback instead. '
          'Discovery through man may depend on PATH or MANPATH.',
    );
  }

  bool _canWriteDirectory(String path) {
    var current = path;
    for (;;) {
      final type = FileSystemEntity.typeSync(current);
      if (type != FileSystemEntityType.notFound) {
        if (type != FileSystemEntityType.directory) return false;
        break;
      }
      final parent = p.dirname(current);
      if (parent == current) return false;
      current = parent;
    }

    final probe = File(
      p.join(
        current,
        '.mamba-manual-write-test-$pid-${DateTime.now().microsecondsSinceEpoch}',
      ),
    );
    try {
      probe.createSync(exclusive: true);
      probe.deleteSync();
      return true;
    } on FileSystemException {
      return false;
    } finally {
      if (probe.existsSync()) {
        try {
          probe.deleteSync();
        } on FileSystemException {
          // A failed probe must not turn into a second failure after the real answer.
        }
      }
    }
  }
  // coverage:ignore-end
}
