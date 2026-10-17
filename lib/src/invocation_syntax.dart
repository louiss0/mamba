import 'package:mamba/command.dart';
import 'package:mamba/registry.dart';

/// Structural supply rules only: never converts or validates supplied content.
/// Kept internal so resolution, consumption, and control scanning share grammar.
abstract final class InvocationSyntax {
  static (String, String?) split(String token) {
    final equals = token.indexOf('=');
    return equals < 0
        ? (token, null)
        : (token.substring(0, equals), token.substring(equals + 1));
  }

  static bool isHelp(String token) => token == '--help' || token == '-h';
  static bool isVersion(String token) => token == '--version' || token == '-v';
  static bool isControl(String token) {
    if (isHelp(token) || isVersion(token)) return true;
    if (!token.startsWith('-') || token.startsWith('--') || token == '-') {
      return false;
    }
    final (letters, _) = split(token.substring(1));
    return letters.contains('h') || letters.contains('v');
  }

  static Iterable<InputDefinition> options(CommandRegistry registry) sync* {
    yield* registry.applicableOptions;
    for (final group in registry.pairedOptionGroups) {
      yield* group.options;
    }
    for (final group in registry.selectedOptions) {
      yield* group.options;
    }
  }

  static String? shortOf(InputDefinition input) => switch (input) {
    Option(:final short) => short,
    PairOption(:final short) => short,
    Flag(:final short) => short,
    _ => null,
  };

  static InputDefinition? optionForLong(
    CommandRegistry registry,
    String name,
  ) =>
      options(registry).where((input) => input.name == name).firstOrNull ??
      accessorFor(name, registry.applicableAccessors);

  static InputDefinition? optionForShort(
    CommandRegistry registry,
    String short,
  ) => options(registry).where((input) => shortOf(input) == short).firstOrNull;

  static Flag<Object?>? flagForLong(CommandRegistry registry, String name) =>
      registry.applicableFlags.where((flag) => flag.name == name).firstOrNull ??
      registry.applicableFlags
          .where(
            (flag) =>
                flag is BooleanFlag &&
                flag.negatable &&
                name == 'no-${flag.name}',
          )
          .firstOrNull;

  static AccessorPrimitiveOption<Object?>? accessorFor(
    String path,
    List<AccessorListOption> roots,
  ) {
    final segments = path.split('.');
    AccessorOption? current = roots
        .where((item) => item.name == segments.first)
        .firstOrNull;
    for (final segment in segments.skip(1)) {
      if (current is! AccessorListOption) return null;
      current = current.options
          .where((item) => item.name == segment)
          .firstOrNull;
    }
    return current is AccessorPrimitiveOption ? current : null;
  }

  static Iterable<InputDefinition> suppliedInputs(
    CommandRegistry registry,
    String token,
  ) sync* {
    if (token.startsWith('--')) {
      final (name, _) = split(token.substring(2));
      final input =
          optionForLong(registry, name) ?? flagForLong(registry, name);
      if (input != null) yield input;
    } else if (token.startsWith('-') && token != '-') {
      final (short, _) = split(token.substring(1));
      for (final letter in short.split('')) {
        final input =
            optionForShort(registry, letter) ??
            registry.applicableFlags
                .where((flag) => flag.short == letter)
                .firstOrNull;
        if (input != null) yield input;
      }
    }
  }

  static bool acceptsFrom(
    CommandRegistry target,
    CommandRegistry source,
    String token,
  ) =>
      recognizes(source, token) &&
      suppliedInputs(source, token).every(
        (input) => suppliedInputs(target, token).any(
          (effective) =>
              identical(input, effective) ||
              identical(target.inputLineage[input], effective),
        ),
      );

  static bool ownsSeparateValue(CommandRegistry registry, String next) =>
      next != '--' && !recognizes(registry, next);

  static bool recognizes(CommandRegistry registry, String token) {
    if (token.startsWith('--')) {
      final (name, _) = split(token.substring(2));
      return name == 'help' ||
          name == 'version' ||
          optionForLong(registry, name) != null ||
          flagForLong(registry, name) != null;
    }
    if (!token.startsWith('-') || token == '-') return false;
    final (short, _) = split(token.substring(1));
    final letters = short.split('');
    return letters.isNotEmpty &&
        letters.indexed.every((entry) {
          final (index, letter) = entry;
          return letter == 'h' ||
              letter == 'v' ||
              registry.applicableFlags.any((flag) => flag.short == letter) ||
              (index == letters.length - 1 &&
                  optionForShort(registry, letter) != null);
        });
  }

  static bool supportsBundleValue(int index, int length, String? inline) =>
      index == length - 1;

  static int? tokenLength(
    CommandRegistry registry,
    String token, {
    String? next,
  }) {
    if (!recognizes(registry, token)) return null;
    int width() => next == null || ownsSeparateValue(registry, next) ? 2 : 1;
    if (token.startsWith('--')) {
      final (name, inline) = split(token.substring(2));
      final input = optionForLong(registry, name);
      if (input != null) return inline != null ? 1 : width();
      return 1;
    }
    if (token.startsWith('-') && token.length > 1) {
      final (short, inline) = split(token.substring(1));
      if (inline != null) return 1;
      final finalOption = optionForShort(registry, short[short.length - 1]);
      return finalOption == null ? 1 : width();
    }
    return null;
  }
}
