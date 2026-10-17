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

  static bool ownsSeparateValue(InputDefinition input, String next) {
    final numeric =
        input is NumericRangeValidated ||
        input is AccessorIntOption ||
        input is AccessorDoubleOption;
    return next != '--' &&
        (!next.startsWith('-') ||
            next == '-' ||
            (numeric && RegExp(r'^-[0-9]').hasMatch(next)));
  }

  static bool supportsBundleValue(int index, int length, String? inline) =>
      index == length - 1 && (length == 1 || inline != null);

  static int? tokenLength(
    CommandRegistry registry,
    String token, {
    String? next,
  }) {
    if (isControl(token)) return 1;
    int width(InputDefinition input) =>
        next == null || ownsSeparateValue(input, next) ? 2 : 1;
    if (token.startsWith('--')) {
      final (name, inline) = split(token.substring(2));
      final input = optionForLong(registry, name);
      if (input != null) return inline != null ? 1 : width(input);
      if (flagForLong(registry, name) != null) return 1;
    }
    if (token.startsWith('-') && token.length > 1) {
      final (short, inline) = split(token.substring(1));
      // Preserve the historical helper's treatment of attached short supply.
      if (inline != null) return 1;
      final input = optionForShort(registry, short);
      if (input != null) return width(input);
      if (short
          .split('')
          .every(
            (letter) =>
                registry.applicableFlags.any((flag) => flag.short == letter),
          )) {
        return 1;
      }
    }
    return null;
  }
}
