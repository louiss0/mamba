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
