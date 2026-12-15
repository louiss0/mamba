import 'package:mamba/command.dart';

/// Parses the inline subset of Mamba lightweight documentation markup.
///
/// Unsupported or ambiguous constructs remain part of the plain-text stream.
List<DocumentationInline> parseLightweightDocumentationInline(String text) {
  final inlines = <DocumentationInline>[];
  final plainText = StringBuffer();
  var index = 0;

  void flushPlainText() {
    if (plainText.isEmpty) return;
    inlines.add(TextDocumentationInline(plainText.toString()));
    plainText.clear();
  }

  void semantic(DocumentationInline inline) {
    flushPlainText();
    inlines.add(inline);
  }

  int delimiterRun(int start) {
    var end = start;
    while (end < text.length && text[end] == '*') {
      end++;
    }
    return end - start;
  }

  int closingDelimiterRun(int start, int length) {
    var position = start;
    while (position < text.length) {
      final next = text.indexOf('*', position);
      if (next < 0) return -1;
      final run = delimiterRun(next);
      if (run == length) return next;
      position = next + run;
    }
    return -1;
  }

  int linkTargetEnd(int start) {
    var nestedParentheses = 0;
    for (var position = start; position < text.length; position++) {
      if (text[position] == '(') {
        nestedParentheses++;
      } else if (text[position] == ')') {
        if (nestedParentheses == 0) return position;
        nestedParentheses--;
      }
    }
    return -1;
  }

  while (index < text.length) {
    if (text[index] == '*') {
      final run = delimiterRun(index);
      if (run <= 2) {
        final closing = closingDelimiterRun(index + run, run);
        if (closing >= 0) {
          final content = text.substring(index + run, closing);
          if (content.isNotEmpty &&
              content.trim() == content &&
              !content.contains('*') &&
              !content.contains('\n') &&
              !content.contains('\r')) {
            semantic(
              run == 2
                  ? StrongDocumentationInline(content)
                  : EmphasisDocumentationInline(content),
            );
            index = closing + run;
            continue;
          }
        }
      }
      plainText.write(text.substring(index, index + run));
      index += run;
      continue;
    }

    if (text[index] == '`') {
      var end = index;
      while (end < text.length && text[end] == '`') {
        end++;
      }
      final run = end - index;
      final closing = run == 1 ? text.indexOf('`', index + 1) : -1;
      if (closing > index + 1) {
        final content = text.substring(index + 1, closing);
        if (!content.contains('\n') && !content.contains('\r')) {
          semantic(LiteralDocumentationInline(content));
          index = closing + 1;
          continue;
        }
      }
      plainText.write(text.substring(index, index + run));
      index += run;
      continue;
    }

    if (text[index] == '[') {
      final labelEnd = text.indexOf('](', index + 1);
      if (labelEnd > index + 1) {
        final end = linkTargetEnd(labelEnd + 2);
        if (end > labelEnd + 2) {
          final label = text.substring(index + 1, labelEnd);
          final uri = text.substring(labelEnd + 2, end);
          final valid =
              !label.contains('\n') &&
              !label.contains('\r') &&
              uri.isNotEmpty &&
              !RegExp(r'\s').hasMatch(uri);
          if (valid) {
            semantic(HyperlinkDocumentationInline(label, uri));
          } else {
            plainText.write(text.substring(index, end + 1));
          }
          index = end + 1;
          continue;
        }
      }
    }

    plainText.write(text[index]);
    index++;
  }

  flushPlainText();
  return List.unmodifiable(inlines);
}

/// Parses the block structure of Mamba lightweight documentation markup into
/// the semantic documentation block model.
///
/// Paragraphs, flat bullet and numbered lists, and indented or fenced literal
/// blocks are recognized; every list item is a single paragraph of inline
/// content because lightweight markup has no multi-line item continuation.
/// Numbered lists are normalized to the semantic model: item numbers follow
/// authored order rather than the literal numerals written in the source.
/// Ambiguous or unclosed constructs degrade to plain paragraph text rather
/// than failing.
List<DocumentationBlock> parseLightweightDocumentationBlocks(String source) {
  final lines = source
      .replaceAll('\r\n', '\n')
      .replaceAll('\r', '\n')
      .split('\n');
  final blocks = <DocumentationBlock>[];
  var index = 0;

  bool isBlank(String line) => line.trim().isEmpty;
  bool isIndentedLiteral(String line) =>
      line.startsWith('    ') || line.startsWith('\t');
  final listItemPattern = RegExp(
    r'^[ \t]{0,3}(?:(?<bullet>[-*])\s+|(?<number>\d+)\.\s+)(?<text>.+)$',
  );
  final fenceStartPattern = RegExp(r'^[ \t]{0,3}```');
  RegExpMatch? listItem(String line) => listItemPattern.firstMatch(line);
  bool isFenceStart(String line) => fenceStartPattern.hasMatch(line);
  bool startsBlock(int lineIndex) {
    final line = lines[lineIndex];
    return isIndentedLiteral(line) ||
        listItem(line) != null ||
        isFenceStart(line);
  }

  String stripLiteralIndent(String line) =>
      line.startsWith('\t') ? line.substring(1) : line.substring(4);

  DocumentationBlock paragraphBlock(String text) =>
      ParagraphDocumentationBlock(parseLightweightDocumentationInline(text));

  while (index < lines.length) {
    if (isBlank(lines[index])) {
      index++;
      continue;
    }

    if (isFenceStart(lines[index])) {
      var end = index + 1;
      while (end < lines.length && lines[end].trim() != '```') {
        end++;
      }
      if (end < lines.length) {
        blocks.add(
          LiteralDocumentationBlock(lines.sublist(index + 1, end).join('\n')),
        );
        index = end + 1;
        continue;
      }
    }

    if (isIndentedLiteral(lines[index])) {
      final literalLines = <String>[];
      while (index < lines.length) {
        if (isIndentedLiteral(lines[index])) {
          literalLines.add(stripLiteralIndent(lines[index]));
          index++;
          continue;
        }
        if (isBlank(lines[index]) &&
            index + 1 < lines.length &&
            isIndentedLiteral(lines[index + 1])) {
          literalLines.add('');
          index++;
          continue;
        }
        break;
      }
      blocks.add(LiteralDocumentationBlock(literalLines.join('\n')));
      continue;
    }

    if (listItem(lines[index]) case final firstItem?) {
      final numberedList = firstItem.namedGroup('number') != null;
      final items = <DocumentationListItem>[];
      while (index < lines.length) {
        final item = listItem(lines[index]);
        if (item == null ||
            (item.namedGroup('number') != null) != numberedList) {
          break;
        }
        items.add(
          DocumentationListItem([paragraphBlock(item.namedGroup('text')!)]),
        );
        index++;
      }
      blocks.add(
        numberedList
            ? NumberedListDocumentationBlock(items)
            : BulletListDocumentationBlock(items),
      );
      continue;
    }

    final paragraph = <String>[];
    while (index < lines.length && !isBlank(lines[index])) {
      if (paragraph.isNotEmpty && startsBlock(index)) break;
      paragraph.add(lines[index]);
      index++;
    }
    if (paragraph.isNotEmpty) {
      blocks.add(paragraphBlock(paragraph.join('\n')));
    }
  }
  return List.unmodifiable(blocks);
}

/// The visible plain text of one inline documentation node, without any
/// markup or target-specific styling.
///
/// Hyperlinks spell out their target in parentheses because plain text
/// cannot carry a link; manual references use the conventional
/// `name(section)` form.
String documentationInlinePlainText(DocumentationInline inline) =>
    switch (inline) {
      TextDocumentationInline text => text.text,
      EmphasisDocumentationInline emphasis => emphasis.text,
      StrongDocumentationInline strong => strong.text,
      LiteralDocumentationInline literal => literal.text,
      CommandDocumentationInline command => command.name,
      FlagDocumentationInline flag => flag.spelling,
      ArgumentDocumentationInline argument => argument.placeholder,
      PathDocumentationInline path => path.path,
      EnvironmentVariableDocumentationInline variable => variable.name,
      HyperlinkDocumentationInline link => '${link.label} (${link.uri})',
      ManualPageDocumentationInline manual =>
        '${manual.name}(${manual.section.number})',
    };

/// The visible plain text of lightweight markup [text] with every construct
/// interpreted rather than spelled out as source.
String lightweightDocumentationPlainText(String text) =>
    parseLightweightDocumentationInline(text)
        .map(documentationInlinePlainText)
        .join();
