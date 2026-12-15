import 'package:mamba/command.dart';
import 'package:mamba/registry.dart';
import 'package:mamba/src/alias_labels.dart';

/// One command-path segment with its accepted aliases.
typedef ManualAliasScope = ({String name, List<Alias>? aliases});

/// The generated alias explanation sentence for one command path, or null
/// when no segment declares aliases.
///
/// Segments are documented outer-to-inner without expanding every accepted
/// spelling combination, and deprecated aliases keep their marker.
String? manualAliasSentence(List<ManualAliasScope>? scopes) {
  final segments = [
    for (final scope in scopes ?? const <ManualAliasScope>[])
      if (scope.aliases case final aliases? when aliases.isNotEmpty)
        '${scope.name} may be spelled ${formatAliases(aliases)}',
  ];
  if (segments.isEmpty) return null;
  return 'Aliases: ${segments.join('; ')}.';
}

/// The generated default command-path sentence, or null when absent.
String? manualDefaultPathSentence(List<String>? path) =>
    path == null ? null : 'Default command path: ${path.join(' ')}.';

/// Escapes one exact choice spelling for visible grammar notation.
///
/// Control characters become backslash escapes and notation punctuation is
/// backslash-guarded so the spelling cannot change the meaning of the
/// surrounding expression. Target adapters apply their own macro escaping on
/// top of this notation-level escaping.
String escapeManualChoiceToken(String value) {
  final escaped = StringBuffer();
  for (final codeUnit in value.runes) {
    if (codeUnit == 0x0a) {
      escaped.write(r'\n');
    } else if (codeUnit == 0x0d) {
      escaped.write(r'\r');
    } else if (codeUnit == 0x09) {
      escaped.write(r'\t');
    } else if (codeUnit < 0x20 || codeUnit == 0x7f) {
      escaped.write(r'\u');
      escaped.write(codeUnit.toRadixString(16).padLeft(4, '0'));
    } else if (codeUnit == 0x5c) {
      escaped.write(r'\\');
    } else if (const [
      0x7c,
      0x28,
      0x29,
      0x7b,
      0x7d,
      0x5b,
      0x5d,
      0x2c,
      0x2b,
    ].contains(codeUnit)) {
      escaped.write(r'\');
      escaped.writeCharCode(codeUnit);
    } else {
      escaped.writeCharCode(codeUnit);
    }
  }
  return escaped.toString();
}

/// The grammar value expression for one named input: its uppercase name or
/// exact choice alternatives.
String manualOptionValueExpression(String name, List<String>? choices) =>
    choices == null || choices.isEmpty
    ? name.toUpperCase()
    : '(${choices.map(escapeManualChoiceToken).join('|')})';

/// Whether [members] form a paired all-or-none group rather than a selection.
bool manualGroupIsPaired(List<RegistryOption> members) =>
    members.any((option) => option.pairedOptions?.isNotEmpty == true);

/// The logical composite grammar expression for one complete option group:
/// an all-or-none sequence for paired members, alternatives for selections,
/// with finite cardinality for multi-selection groups. A repeatable member's
/// name-and-value expression carries a one-or-more quantifier, so repeating
/// one selected member reads differently from selecting several members.
String manualGroupExpression(
  RegistryOptionGroup group,
  List<RegistryOption> members,
) {
  String memberExpression(RegistryOption option) {
    final name = '--${option.name}';
    final value = manualOptionValueExpression(option.name, option.choices);
    final base = '$name $value';
    return option.repeatable == true ? '($base)+' : base;
  }

  if (manualGroupIsPaired(members)) {
    return members.map(memberExpression).join(' ');
  }
  final alternatives = members.map(memberExpression).join('|');
  return group.single
      ? '($alternatives)'
      : '($alternatives){1,${members.length}}';
}

/// One complete visible option group with its resolved members in declared
/// member order.
typedef ManualVisibleGroup = ({
  RegistryOptionGroup group,
  List<RegistryOption> members,
});

/// Resolves the declared option groups whose every member is a visible
/// effective value option, in declared group order.
///
/// Groups with a hidden or absent member are dropped entirely: neither a
/// composite nor a relationship entry may document them incompletely.
List<ManualVisibleGroup> manualVisibleGroups(
  List<RegistryOptionGroup>? optionGroups,
  Map<String, RegistryOption> visibleOptionsByName,
) => [
  for (final group in optionGroups ?? const <RegistryOptionGroup>[])
    if ([for (final member in group.members) ?visibleOptionsByName[member]]
        case final members when members.length == group.members.length)
      (group: group, members: members),
];

/// The normalized visible conflict pairs in deterministic snapshot order.
///
/// Each undirected pair appears once with endpoints sorted for display;
/// pairs with a hidden or absent endpoint are suppressed.
List<(String, String)> manualVisibleConflictPairs(
  Map<String, List<String>> conflicts,
  Set<String> visibleNames,
) {
  final seen = <String>{};
  final pairs = <(String, String)>[];
  for (final conflict in conflicts.entries) {
    for (final target in conflict.value) {
      if (!visibleNames.contains(conflict.key) ||
          !visibleNames.contains(target)) {
        continue;
      }
      final endpoints = [conflict.key, target]..sort();
      if (!seen.add(endpoints.join('|'))) continue;
      pairs.add((endpoints[0], endpoints[1]));
    }
  }
  return pairs;
}

/// The generated requiredness and relationship suffix for one group, such as
/// `(required; all members must be supplied together)`.
String manualGroupRelationshipSuffix(
  RegistryOptionGroup group,
  List<RegistryOption> members,
) {
  final relationship = manualGroupIsPaired(members)
      ? 'all members must be supplied together'
      : group.single
      ? 'select at most one member'
      : 'select one or more members';
  return '(${group.required ? 'required' : 'optional'}; $relationship)';
}

/// The generated conflict restriction sentence.
const manualConflictDescription =
    'Explicit occurrences cannot be supplied together.';
