import 'package:mamba/command.dart';
import 'package:mamba/registry.dart';

/// The generated input-contract annotation clauses for one positional.
///
/// Repeatable positionals report their minimum and maximum cardinality,
/// so consumers do not need to know how the range combines with the
/// required flag.
List<String> manualPositionalContract(RegistryPositional positional) =>
    manualValueContract(
      valueType: positional.valueType,
      isRequired: positional.required,
      cardinality: positional.repeatable == true
          ? 'repeated; ${positional.required ? 1 : 0}..${positional.max} values'
          : 'scalar',
      unique: positional.unique == true,
      choices: positional.choices,
      min: positional.range?.min,
      max: positional.range?.max,
      step: positional.step,
      suffixes: positional.suffixes,
      allowedSchemes: positional.allowedSchemes,
      defaultValue: positional.defaultValue,
    );

/// The generated input-contract annotation clauses for one option.
List<String> manualOptionContract(RegistryOption option) => manualValueContract(
  valueType: option.valueType,
  isRequired: option.required,
  cardinality: option.repeatable == true ? 'repeated' : 'scalar',
  unique: option.unique == true,
  choices: option.choices,
  min: option.min,
  max: option.max,
  step: option.step,
  suffixes: option.suffixes,
  allowedSchemes: option.allowedSchemes,
  defaultValue: option.defaultValue,
);

/// The generated input-contract annotation clauses for one accessor leaf.
///
/// Accessors only carry the value-level clauses because scope and
/// flattening are documented by the enclosing entry rather than the
/// contract annotation.
List<String> manualAccessorContract(RegistryAccessor accessor) =>
    manualValueContract(
      valueType: accessor.valueType,
      isRequired: accessor.required,
      cardinality: 'scalar',
      choices: accessor.choices,
      min: accessor.min,
      max: accessor.max,
      step: accessor.step,
      defaultValue: accessor.defaultValue,
    );

/// The generated input-contract annotation clauses for one flag.
///
/// Counting flags have no boolean default, so the same shape describes
/// both forms and the default count is always explicit.
List<String> manualFlagContract(RegistryFlag flag) => [
  flag.defaultValue == null ? 'count' : 'boolean',
  'optional',
  'scalar',
  'default: ${flag.defaultValue ?? 0}',
];

/// The generated value-level contract clauses shared by every value input.
///
/// The clause order is stable so generated pages stay diff-friendly:
/// kind, requirement, cardinality, uniqueness, and then each constraint in
/// the order choices, range, step, suffixes, schemes, and default.
List<String> manualValueContract({
  required String? valueType,
  required bool isRequired,
  required String cardinality,
  bool unique = false,
  List<String>? choices,
  num? min,
  num? max,
  num? step,
  List<String>? suffixes,
  List<String>? allowedSchemes,
  String? defaultValue,
}) => [
  manualValueKindLabel(valueType),
  isRequired ? 'required' : 'optional',
  cardinality,
  if (unique) 'unique',
  if (choices != null && choices.isNotEmpty) 'choices: ${choices.join(', ')}',
  if (min != null || max != null)
    'range: ${min ?? 'unbounded'}..${max ?? 'unbounded'}',
  if (step != null) 'step: $step',
  if (suffixes != null && suffixes.isNotEmpty)
    'suffixes: ${suffixes.join(', ')}',
  if (allowedSchemes != null && allowedSchemes.isNotEmpty)
    'schemes: ${allowedSchemes.join(', ')}',
  if (defaultValue != null) 'default: ${manualDisplayDefault(defaultValue)}',
];

/// The displayed form of one default value, quoting an empty string so it
/// cannot disappear inside the generated annotation.
String manualDisplayDefault(String value) => value.isEmpty ? '""' : value;

/// The human-readable kind label for one registry value type, defaulting
/// to `string` for absent or unrecognized spellings.
String manualValueKindLabel(String? valueType) => switch (valueType) {
  'int' => 'integer',
  'double' => 'decimal',
  'file' => 'file',
  'folder' => 'folder (trailing separator)',
  'path' => 'path',
  'url' => 'hosted URL',
  'choice' => 'choice',
  _ => 'string',
};

/// The merged, sorted exit-status entries for one command: automatic
/// success and usage-failure statuses first, overridden or extended by
/// authored entries, ordered numerically for stable output.
List<({int status, String description})> manualExitStatusEntries(
  List<DocumentationExitStatus>? authored, {
  bool automatic = false,
}) {
  final entries = <int, String>{
    if (automatic) ...const {
      0: 'Successful completion.',
      1: 'Command-line parsing or validation failed.',
    },
    for (final entry in authored ?? const <DocumentationExitStatus>[])
      entry.status: entry.description,
  };
  final statuses = entries.keys.toList()..sort();
  return [
    for (final status in statuses)
      (status: status, description: entries[status]!),
  ];
}
