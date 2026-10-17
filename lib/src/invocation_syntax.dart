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

  static InputDefinition? optionForLong(
    CommandRegistry registry,
    String name,
  ) => InvocationSupply.at(registry).optionForLong(name);

  static InputDefinition? optionForShort(
    CommandRegistry registry,
    String short,
  ) => InvocationSupply.at(registry).optionForShort(short);

  static Flag<Object?>? flagForLong(CommandRegistry registry, String name) =>
      InvocationSupply.at(registry).flagForLong(name);

  static Iterable<InputDefinition> suppliedInputs(
    CommandRegistry registry,
    String token,
  ) => InvocationSupply.at(registry).suppliedInputs(token);

  static bool acceptsFrom(
    CommandRegistry target,
    CommandRegistry source,
    String token,
  ) => InvocationSupply.at(source).acceptedBy(target, token);

  static bool ownsSeparateValue(CommandRegistry registry, String next) =>
      InvocationSupply.at(registry).ownsSeparateValue(next);

  static bool recognizes(CommandRegistry registry, String token) =>
      InvocationSupply.at(registry).recognizes(token);

  static bool supportsBundleValue(int index, int length, String? inline) =>
      index == length - 1;

  static int? tokenLength(
    CommandRegistry registry,
    String token, {
    String? next,
  }) => InvocationSupply.at(registry).tokenLength(token, next: next);
}

/// The syntax available at one token, including only a chosen route's future
/// propagated declarations. This is a supply view, never a new registry scope.
final class InvocationSupply {
  new _(this.flags, this.options, this.accessors);

  factory at(CommandRegistry scope) => InvocationSupply._(
    scope.applicableFlags,
    InvocationSyntax.options(scope).toList(),
    scope.applicableAccessors,
  );

  factory before(
    CommandRegistry scope,
    CommandRegistry explicitTarget,
    CommandRegistry effectiveTarget,
  ) {
    final future = <InputDefinition>[];
    var ancestor = explicitTarget;
    while (!identical(ancestor, scope)) {
      future.addAll(ancestor.publishedFlags);
      future.addAll(ancestor.publishedOptions);
      ancestor = ancestor.parent as CommandRegistry;
    }
    final effective = future.map(
      (input) => effectiveTarget.inputLineage[input] ?? input,
    );
    // Ancestor-local inputs cannot own syntax on a descendant invocation,
    // including a short spelling reused by an unrelated propagated input.
    bool applicable(InputDefinition input) =>
        effectiveTarget.inputLineage.containsKey(input) ||
        InvocationSyntax.options(effectiveTarget).contains(input);
    return InvocationSupply._(
      {
        for (final flag in scope.applicableFlags.where(applicable))
          flag.name: flag,
        for (final flag in effective.whereType<Flag<Object?>>())
          flag.name: flag,
      }.values.toList(),
      {
        for (final input in InvocationSyntax.options(scope).where(applicable))
          input.name: input,
        for (final input in effective.whereType<Option<Object?>>())
          input.name: input,
      }.values.toList(),
      scope.applicableAccessors.where(applicable).toList(),
    );
  }

  final List<Flag<Object?>> flags;
  final List<InputDefinition> options;
  final List<AccessorListOption> accessors;

  InputDefinition? optionForLong(String name) =>
      options.where((input) => input.name == name).firstOrNull ??
      InvocationSyntax.accessorFor(name, accessors);

  InputDefinition? optionForShort(String short) => options
      .where((input) => InvocationSyntax.shortOf(input) == short)
      .firstOrNull;

  Flag<Object?>? flagForLong(String name) =>
      flags.where((flag) => flag.name == name).firstOrNull ??
      flags
          .where(
            (flag) =>
                flag is BooleanFlag &&
                flag.negatable &&
                name == 'no-${flag.name}',
          )
          .firstOrNull;

  Iterable<InputDefinition> suppliedInputs(String token) sync* {
    if (token.startsWith('--')) {
      final (name, _) = InvocationSyntax.split(token.substring(2));
      final input = optionForLong(name) ?? flagForLong(name);
      if (input != null) yield input;
    } else if (token.startsWith('-') && token != '-') {
      final (short, _) = InvocationSyntax.split(token.substring(1));
      for (final letter in short.split('')) {
        final input =
            optionForShort(letter) ??
            flags.where((flag) => flag.short == letter).firstOrNull;
        if (input != null) yield input;
      }
    }
  }

  bool acceptedBy(CommandRegistry target, String token) =>
      recognizes(token) &&
      suppliedInputs(token).every(
        (input) => InvocationSyntax.suppliedInputs(target, token).any(
          (effective) =>
              identical(input, effective) ||
              identical(target.inputLineage[input], effective),
        ),
      );

  bool ownsSeparateValue(String next) => next != '--' && !recognizes(next);

  bool recognizes(String token) {
    if (token.startsWith('--')) {
      final (name, _) = InvocationSyntax.split(token.substring(2));
      return name == 'help' ||
          name == 'version' ||
          optionForLong(name) != null ||
          flagForLong(name) != null;
    }
    if (!token.startsWith('-') || token == '-') return false;
    final (short, _) = InvocationSyntax.split(token.substring(1));
    final letters = short.split('');
    return letters.isNotEmpty &&
        letters.indexed.every((entry) {
          final (index, letter) = entry;
          return letter == 'h' ||
              letter == 'v' ||
              flags.any((flag) => flag.short == letter) ||
              (index == letters.length - 1 && optionForShort(letter) != null);
        });
  }

  int? tokenLength(String token, {String? next}) {
    if (!recognizes(token)) return null;
    int width() => next == null || ownsSeparateValue(next) ? 2 : 1;
    if (token.startsWith('--')) {
      final (name, inline) = InvocationSyntax.split(token.substring(2));
      if (optionForLong(name) != null) return inline != null ? 1 : width();
      return 1;
    }
    if (token.startsWith('-') && token.length > 1) {
      final (short, inline) = InvocationSyntax.split(token.substring(1));
      if (inline != null) return 1;
      return optionForShort(short[short.length - 1]) == null ? 1 : width();
    }
    return null;
  }
}
