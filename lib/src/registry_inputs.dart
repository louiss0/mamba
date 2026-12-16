import 'package:mamba/registry.dart';

/// The input scopes relevant to one command, partitioned by provenance.
typedef RegistryInputScopePartition = ({
  RegistryInputScope? current,
  List<RegistryInputScope> inheritedNearestFirst,
  RegistryInputScope? global,
});

/// Named inputs flattened in documented provenance order.
typedef OrderedRegistryInputs = ({
  List<RegistryFlag> flags,
  List<RegistryOption> options,
  List<RegistryAccessor> accessors,
});

/// One visible leaf in a flattened dotted accessor tree.
typedef RegistryAccessorLeaf = ({RegistryAccessor accessor, String path});

/// Flattens [accessor] into visible leaves below [path].
List<RegistryAccessorLeaf> registryAccessorLeaves(
  RegistryAccessor accessor,
  String path,
) {
  if (accessor.hidden == true) return const [];
  final children = accessor.options;
  if (children == null) return [(accessor: accessor, path: path)];
  return [
    for (final child in children)
      ...registryAccessorLeaves(child, '$path.${child.name}'),
  ];
}

/// Whether two canonical root-relative input-scope paths are equal.
bool _sameRegistryInputPath(List<String> left, List<String> right) =>
    left.length == right.length &&
    left.indexed.every((entry) => entry.$2 == right[entry.$1]);

/// Returns registry input scopes, or a scope synthesized from flat fallback
/// inputs when a manually constructed snapshot carries no scope metadata.
/// [commandPath] includes the application name.
List<RegistryInputScope> registryInputScopesWithFallback(
  List<String> commandPath,
  List<RegistryInputScope>? inputScopes, {
  List<RegistryFlag>? fallbackFlags,
  List<RegistryOption>? fallbackOptions,
  List<RegistryAccessor>? fallbackAccessors,
}) {
  final scopes = inputScopes ?? const <RegistryInputScope>[];
  if (scopes.isNotEmpty) return scopes;
  return [
    (
      name: commandPath.last,
      path: List.unmodifiable(commandPath.skip(1)),
      flags: fallbackFlags,
      options: fallbackOptions,
      accessors: fallbackAccessors,
    ),
  ];
}

/// Partitions ordered registry input scopes for [currentPath].
RegistryInputScopePartition partitionRegistryInputScopes(
  List<String> currentPath,
  List<RegistryInputScope> scopes,
) {
  final current = scopes
      .where((scope) => _sameRegistryInputPath(scope.path, currentPath))
      .firstOrNull;
  final inherited = [
    for (final scope in scopes)
      if (scope.path.isNotEmpty &&
          !_sameRegistryInputPath(scope.path, currentPath))
        scope,
  ];
  return (
    current: current,
    inheritedNearestFirst: inherited.reversed.toList(),
    global: scopes.where((scope) => scope.path.isEmpty).firstOrNull,
  );
}

/// Flattens input scopes in current-to-inherited-to-global order.
OrderedRegistryInputs orderedRegistryInputsByScope(
  List<String> currentPath,
  List<RegistryInputScope>? inputScopes, {
  List<RegistryFlag>? fallbackFlags,
  List<RegistryOption>? fallbackOptions,
  List<RegistryAccessor>? fallbackAccessors,
}) {
  final scopes = inputScopes ?? const <RegistryInputScope>[];
  if (scopes.isEmpty) {
    return (
      flags: fallbackFlags ?? const <RegistryFlag>[],
      options: fallbackOptions ?? const <RegistryOption>[],
      accessors: fallbackAccessors ?? const <RegistryAccessor>[],
    );
  }
  final partitioned = partitionRegistryInputScopes(currentPath, scopes);
  final current = partitioned.current;
  final orderedScopes = [
    if (current != null && currentPath.isNotEmpty) current,
    ...partitioned.inheritedNearestFirst,
    ?partitioned.global,
  ];
  return (
    flags: [
      for (final scope in orderedScopes)
        ...scope.flags ?? const <RegistryFlag>[],
    ],
    options: [
      for (final scope in orderedScopes)
        ...scope.options ?? const <RegistryOption>[],
    ],
    accessors: [
      for (final scope in orderedScopes)
        ...scope.accessors ?? const <RegistryAccessor>[],
    ],
  );
}

/// Which input family one OPTIONS subsection renders.
enum ManualOptionsSectionKind { ordinary, accessors }

/// One ordered OPTIONS subsection in the shared provenance plan: the title
/// and the scope whose inputs fill it. Adapters render the entries in their
/// own syntax and skip sections whose visible entries are empty.
typedef ManualOptionsSection = ({
  String title,
  ManualOptionsSectionKind kind,
  RegistryInputScope scope,
});

/// The ordered OPTIONS subsection plan shared by both manual adapters:
/// current ordinary inputs, inherited ordinary inputs nearest first, then
/// current, inherited, and global accessor sections. Section titles and
/// ordering are documentation policy, so both adapters must agree on them.
List<ManualOptionsSection> manualOptionsSectionPlan(
  List<String> commandPath,
  RegistryInputScopePartition partitioned, {
  required bool groupPage,
}) {
  final currentPath = commandPath.skip(1).toList();
  String displayPath(RegistryInputScope scope) =>
      [commandPath.first, ...scope.path].join(' ');
  return [
    if (partitioned.current case final current?
        when currentPath.isNotEmpty) ...[
      (
        title: groupPage ? 'Group options' : 'Command options',
        kind: ManualOptionsSectionKind.ordinary,
        scope: current,
      ),
    ],
    for (final scope in partitioned.inheritedNearestFirst)
      (
        title: 'Inherited from ${displayPath(scope)}',
        kind: ManualOptionsSectionKind.ordinary,
        scope: scope,
      ),
    if (partitioned.current case final current? when currentPath.isNotEmpty)
      (
        title: 'Command accessor options',
        kind: ManualOptionsSectionKind.accessors,
        scope: current,
      ),
    for (final scope in partitioned.inheritedNearestFirst)
      (
        title: 'Inherited accessor options from ${displayPath(scope)}',
        kind: ManualOptionsSectionKind.accessors,
        scope: scope,
      ),
    if (partitioned.global case final global?)
      (
        title: 'Global accessor options',
        kind: ManualOptionsSectionKind.accessors,
        scope: global,
      ),
  ];
}
