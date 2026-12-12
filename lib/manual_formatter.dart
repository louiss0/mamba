import 'package:mamba/registry.dart';

/// One generated manual page and its manual-tree-relative path.
final class GeneratedManualPage {
  const new(this.path, this.contents);

  /// The portable forward-slash path below the manual root.
  final String path;

  /// The complete generated page contents.
  final String contents;
}

/// Formats a registry integration snapshot as manual pages.
abstract class ManPageFormatter {
  /// Generates pages without touching the filesystem.
  List<GeneratedManualPage> format(RegistryRecord registry);
}

/// The initial traditional `man(7)` formatter.
final class MambaManPageFormatter implements ManPageFormatter {
  /// Creates a formatter with deterministic optional publication metadata.
  const new({this.date, this.source, this.manualTitle});

  /// The revision date rendered in `.TH`, conventionally ISO `YYYY-MM-DD`.
  final String? date;

  /// The source or package version rendered in `.TH`.
  final String? source;

  /// The manual title rendered in `.TH`.
  final String? manualTitle;

  @override
  List<GeneratedManualPage> format(RegistryRecord registry) => [
    _page([registry.name], registry.description),
    ..._leaves(registry.commands, [registry.name]),
  ];

  List<GeneratedManualPage> _leaves(
    List<RegistryCommand>? commands,
    List<String> path,
  ) {
    commands ??= const <RegistryCommand>[];
    return [
      for (final command in commands)
        if (command.commands == null || command.commands!.isEmpty)
          _page([...path, command.name], command.description)
        else
          ..._leaves(command.commands, [...path, command.name]),
    ];
  }

  GeneratedManualPage _page(List<String> path, String description) {
    final pageName = path.join('-');
    final summary = description.split('\n').first;
    return GeneratedManualPage(
      'man1/$pageName.1',
      '${_titleLine(pageName)}\n'
          '.SH NAME\n'
          '$pageName \\- ${_roffText(summary, lineStart: false)}\n'
          '.SH SYNOPSIS\n'
          '.B ${path.join(' ')}\n'
          '.SH DESCRIPTION\n'
          '${_paragraphs(description)}\n',
    );
  }

  String _titleLine(String pageName) {
    final optional = [date, source, manualTitle];
    var lastSupplied = -1;
    for (final (index, value) in optional.indexed) {
      if (value != null) lastSupplied = index;
    }
    if (lastSupplied < 0) return '.TH ${pageName.toUpperCase()} 1';
    final arguments = [
      for (final value in optional.take(lastSupplied + 1)) _quoted(value ?? ''),
    ];
    return '.TH ${pageName.toUpperCase()} 1 ${arguments.join(' ')}';
  }

  String _quoted(String value) {
    if (value.contains('\n') || value.contains('\r')) {
      throw ArgumentError.value(
        value,
        'publication metadata',
        'must be single-line',
      );
    }
    final escaped = value.replaceAll('\\', '\\e').replaceAll('"', '\\(dq');
    return '"$escaped"';
  }

  String _paragraphs(String description) {
    final paragraphs = <String>[];
    final current = <String>[];
    void finishParagraph() {
      if (current.isEmpty) return;
      paragraphs.add(_roffText(current.join('\n'), lineStart: true));
      current.clear();
    }

    for (final line in description.split('\n')) {
      if (line.trim().isEmpty) {
        finishParagraph();
      } else {
        current.add(line);
      }
    }
    finishParagraph();
    return paragraphs.join('\n.PP\n');
  }

  String _roffText(String text, {required bool lineStart}) {
    final lines = text.replaceAll('\\', '\\e').split('\n');
    return [
      for (final (index, line) in lines.indexed)
        (index > 0 || lineStart) &&
                (line.startsWith('.') || line.startsWith("'"))
            ? '\\&$line'
            : line,
    ].join('\n');
  }
}
