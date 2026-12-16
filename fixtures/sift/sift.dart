import 'package:mamba/command.dart' show PathOption;
import 'package:mamba/mamba.dart';
import 'package:mamba/registry.dart';

/// A deterministic manual-page fixture for a fictional structured-log filter.
///
/// The fixture is intentionally broad rather than operationally real: its
/// command tree exercises Mamba's manual-page input contracts, relationships,
/// provenance sections, prose metadata, and authored pages without touching
/// the workstation beyond printing a description of what would run.
const siftVersion = '1.0.0';
const siftDescription = 'Filter, convert, and inspect structured logs.';
const siftLongDescription = '''
Sift is a deterministic documentation fixture for structured-log workflows.
It models a filter-first command line with *realistic* validation, **rich**
reference documentation, and no external effects.

Use `sift query` for the main workflow, `sift convert` for batch conversion,
and the schema and cache groups for administrative operations.

    sift query 'severity >= warning' app.jsonl
    sift tail app.jsonl --follow

Configuration precedence is flags, environment variables, configuration files,
and then defaults. See [the query language](https://example.com/sift/query)
for the expression model used by the fixture.
''';

final siftCommands = <Command>[
  QueryCommand(),
  TailCommand(),
  ConvertCommand(),
  IndexCommand(),
  SchemaCommand(),
  CacheCommand(),
];

const siftRootExitStatuses = <DocumentationExitStatus>[
  DocumentationExitStatus(64, 'The fixture configuration is invalid.'),
];

const siftRootExamples = <DocumentationExample>[
  DocumentationExample(
    literal: "sift query 'severity >= warning' app.jsonl --json report.json",
    description: 'Filter one structured log and write *structured* matches to `report.json`.',
  ),
  DocumentationExample(
    literal: 'sift schema validate events.siftschema events.jsonl',
    description: 'Validate one log file before using it in a batch workflow.',
  ),
];

const siftRootEnvironment = <DocumentationEnvironmentVariable>[
  DocumentationEnvironmentVariable(
    'SIFT_CONFIG',
    'Configuration file used when `--config` is not supplied.',
  ),
  DocumentationEnvironmentVariable(
    'SIFT_NO_COLOR',
    'Disables color when set to a nonempty value; `--color` and `--no-color` take precedence.',
  ),
];

const siftRootFiles = <DocumentationFile>[
  DocumentationFile(
    '~/.sift.toml',
    'User configuration read after built-in defaults and before explicit flags.',
  ),
  DocumentationFile(
    'sift.toml',
    'Project configuration discovered from the current working directory.',
  ),
];

const siftRootSeeAlso = <DocumentationReference>[
  DocumentationReference.manualPage('sift-config', ManualSection.fileFormats),
  DocumentationReference.manualPage(
    'sift-query-language',
    ManualSection.miscellaneous,
  ),
  DocumentationReference.uri(
    'https://example.com/sift/guide',
    label: 'Sift fixture guide',
  ),
];

final siftRootSections = <DocumentationSection>[
  DocumentationSection(
    'PROCESSING MODEL',
    'Sift reads records once, applies projection before aggregation, and never mutates its inputs.\n\n'
        '- Parse input records.\n'
        '- Apply the query expression.\n'
        '- Project or convert selected fields.\n\n'
        'The fixture itself is **deterministic** and performs no external effects.',
  ),
];

final siftAuthoredPages = <AuthoredManualPage>[
  AuthoredManualPage(
    name: 'sift-config',
    section: ManualSection.fileFormats,
    shortDescription: 'Sift configuration file format.',
    longDescription:
        'The configuration file is a small TOML document. Values are merged in a strict precedence order, with command-line input winning over environment and file values.\n\n'
        'Use `io.encoding` for input decoding and `filter.mode` for default query behavior.',
    examples: const [
      DocumentationExample(
        literal: 'io.encoding = "utf8"\nfilter.mode = "strict"',
        description: 'A minimal configuration using *strict* query evaluation.',
      ),
    ],
    environmentVariables: const [
      DocumentationEnvironmentVariable(
        'SIFT_CONFIG',
        'Selects the configuration file before command-line parsing finishes.',
      ),
    ],
    files: const [
      DocumentationFile('~/.sift.toml', 'User-level configuration document.'),
    ],
    seeAlso: const [
      DocumentationReference.manualPage(
        'sift-query-language',
        ManualSection.miscellaneous,
      ),
    ],
    additionalSections: const [
      DocumentationSection(
        'MERGE RULES',
        'Scalar values are replaced, while lists in project configuration replace lists in user configuration.',
      ),
    ],
  ),
  AuthoredManualPage(
    name: 'sift-query-language',
    section: ManualSection.miscellaneous,
    shortDescription: 'Overview of the Sift query language.',
    longDescription:
        'A query is a boolean expression over typed log fields. Comparisons use field names on the left and literals on the right.\n\n'
        '1. Resolve fields.\n'
        '2. Evaluate comparisons.\n'
        '3. Combine comparisons with boolean operators.\n\n'
        'The language is deliberately small so its manual examples stay readable.',
    examples: const [
      DocumentationExample(
        literal: 'severity >= warning and service == "api"',
        description: 'Match warning-or-worse records from the `api` service.',
      ),
    ],
    environmentVariables: const [
      DocumentationEnvironmentVariable(
        'SIFT_QUERY_TRACE',
        'Writes a deterministic explanation of query evaluation when enabled.',
      ),
    ],
    files: const [
      DocumentationFile(
        'queries/example.siftq',
        'Example query document used by documentation tests.',
      ),
    ],
    seeAlso: const [
      DocumentationReference.manualPage(
        'sift-config',
        ManualSection.fileFormats,
      ),
      DocumentationReference.uri(
        'https://example.com/sift/query',
        label: 'Query language reference',
      ),
    ],
    additionalSections: const [
      DocumentationSection(
        'OPERATORS',
        '- `and` requires both sides.\n- `or` requires either side.\n- `not` negates one expression.',
      ),
    ],
  ),
];

enum const ConversionFormat(@override final String value)
    implements MambaEnumValue {
  jsonLines('json-lines'),
  csv('csv'),
  yamlStream('yaml-stream'),
}

enum ConversionMode { strict, lenient }

enum Compression { none, gzip, zstd }

enum SortOrder { line, timestamp, severity }

enum TextEncoding { utf8, latin1, ascii }

enum FilterMode { strict, lenient }

enum ValidationRule { types, required, unknownFields }

enum IndexReportFormat { table, json, yaml }

final class SiftRootInputs {
  static const verbose = CountFlag(
    'verbose',
    short: 'V',
    description: 'Increase diagnostic detail.',
  );
  static const color = BooleanFlag(
    'color',
    defaultValue: true,
    negatable: true,
    description: 'Color human-readable output.',
  );
  static final config = FilePathOption.withDefault(
    'config',
    short: 'c',
    defaultValue: 'sift.toml',
    suffixes: const ['.toml'],
    description: 'Configuration file to read.',
  );

  static final encoding = AccessorChoiceOption.withDefault<TextEncoding>(
    'encoding',
    choices: TextEncoding.values,
    defaultValue: TextEncoding.utf8,
    description: 'Input text encoding.',
  );
  static final terminalWidth = AccessorIntOption.withDefault(
    'width',
    defaultValue: 80,
    range: (min: 40, max: 240),
    description: 'Terminal width used by human-readable output.',
  );
  static final terminal = AccessorListOption('terminal', [terminalWidth]);
  static final io = AccessorListOption('io', [encoding, terminal]);

  static final flags = <Flag<Object?>>[verbose, color];
  static final options = <Option<Object?>>[config];
  static final accessors = <AccessorListOption>[io];
}

CommandRegistry createSiftRegistry() => CommandRegistry.create(
  'sift',
  siftDescription,
  version: siftVersion,
  longDescription: siftLongDescription,
  exitStatuses: siftRootExitStatuses,
  examples: siftRootExamples,
  environmentVariables: siftRootEnvironment,
  files: siftRootFiles,
  seeAlso: siftRootSeeAlso,
  additionalSections: siftRootSections,
  authoredPages: siftAuthoredPages,
  flags: SiftRootInputs.flags,
  options: SiftRootInputs.options,
  accessors: SiftRootInputs.accessors,
  commands: siftCommands,
  defaultCommandPath: const ['query'],
);

Executor createSiftExecutor() => Executor(
  'sift',
  siftDescription,
  siftVersion,
  siftCommands,
  longDescription: siftLongDescription,
  exitStatuses: siftRootExitStatuses,
  examples: siftRootExamples,
  environmentVariables: siftRootEnvironment,
  files: siftRootFiles,
  seeAlso: siftRootSeeAlso,
  additionalSections: siftRootSections,
  authoredPages: siftAuthoredPages,
  flags: SiftRootInputs.flags,
  options: SiftRootInputs.options,
  accessors: SiftRootInputs.accessors,
  defaultCommandPath: const ['query'],
);

Future<void> main(List<String> args) =>
    createSiftExecutor().create().execute(args);

final class QueryCommand extends Command {
  new()
    : super(
        longDescription:
            'Evaluate a query against structured log records.\n\n'
            'Input records are read once. Projections are applied after filtering, so `include` and `exclude` never change which records match.',
        aliases: const [Alias('filter'), Alias('select', deprecated: true)],
        mandatoryPositionals: [expression],
        discretionaryPositionals: [sources],
        flags: [stream],
        options: [maxCount, sampleRate, sort, workspace, experimentalIndex],
        pairedOptions: [timeBounds],
        selectedOptions: [outputFormat, transforms],
        accessors: [filter, telemetry],
        conflicts: const {
          'stream': ['max-count', 'sample-rate'],
        },
        examples: const [
          DocumentationExample(
            literal: "sift query 'severity >= warning' app.jsonl --json matches.json",
            description: 'Write warning matches to `matches.json`.',
          ),
          DocumentationExample(
            literal: "sift filter 'service == \"api\"' --include user --include trace",
            description:
                'Use the `filter` alias and keep only selected fields.',
          ),
        ],
        exitStatuses: const [
          DocumentationExitStatus(
            0,
            'The query completed and all matches were written.',
          ),
          DocumentationExitStatus(
            2,
            'The query expression could not be compiled.',
          ),
          DocumentationExitStatus(3, 'An input record could not be decoded.'),
        ],
        seeAlso: const [
          DocumentationReference.manualPage(
            'sift-query-language',
            ManualSection.miscellaneous,
          ),
        ],
        additionalSections: [
          DocumentationSection.blocks('QUERY SEMANTICS', [
            DocumentationBlock.paragraph([
              DocumentationInline.text('Evaluate '),
              DocumentationInline.command('sift query'),
              DocumentationInline.text(' with '),
              DocumentationInline.flag('--max-count'),
              DocumentationInline.text(' when '),
              DocumentationInline.argument('expression'),
              DocumentationInline.text(' reads '),
              DocumentationInline.path('app.jsonl'),
              DocumentationInline.text(' using '),
              DocumentationInline.environmentVariable('SIFT_CONFIG'),
              DocumentationInline.text(', '),
              DocumentationInline.literal('severity >= warning'),
              DocumentationInline.text(', '),
              DocumentationInline.emphasis('careful projection'),
              DocumentationInline.text(', and '),
              DocumentationInline.strong('deterministic ordering'),
              DocumentationInline.text('. See '),
              DocumentationInline.manualPage(
                'sift-query-language',
                ManualSection.miscellaneous,
              ),
              DocumentationInline.text(' or the '),
              DocumentationInline.hyperlink(
                'query guide',
                'https://example.com/sift/query',
              ),
              DocumentationInline.text('.'),
            ]),
            DocumentationBlock.literal(
              'severity >= warning\nand service == "api"',
            ),
            DocumentationBlock.bulletList([
              DocumentationListItem([
                DocumentationBlock.paragraph([
                  DocumentationInline.text(
                    'Resolve each field before comparison.',
                  ),
                ]),
                DocumentationBlock.numberedList([
                  DocumentationListItem([
                    DocumentationBlock.paragraph([
                      DocumentationInline.text('Read the input encoding.'),
                    ]),
                  ]),
                  DocumentationListItem([
                    DocumentationBlock.paragraph([
                      DocumentationInline.text('Apply the projected type.'),
                    ]),
                  ]),
                ]),
              ]),
              DocumentationListItem([
                DocumentationBlock.paragraph([
                  DocumentationInline.text('Write results in input order.'),
                ]),
              ]),
            ]),
          ]),
        ],
      );

  static final expression = NormalPositional(
    'expression',
    regex: RegExp(r'\S.*'),
    description: 'Query expression to evaluate.',
  );
  static final sources = RepeatedFilePathPositional.optional(
    'sources',
    max: 4,
    unique: true,
    suffixes: const ['.jsonl', '.log'],
    description: 'Structured log files to query.',
  );
  static const stream = BooleanFlag(
    'stream',
    description: 'Continue streaming instead of using bounded batch behavior.',
  );
  static final maxCount = IntOption.withDefault(
    'max-count',
    short: 'n',
    defaultValue: 100,
    range: (min: 1, max: 10000),
    description: 'Maximum matching records to write.',
  );
  static final sampleRate = DoubleOption(
    'sample-rate',
    range: (min: 0.05, max: 1.0),
    step: 0.05,
    description: 'Fraction of matching records to retain.',
  );
  static final sort = ChoiceOption.withDefault<SortOrder>(
    'sort',
    choices: SortOrder.values,
    defaultValue: SortOrder.line,
    description: 'Ordering applied before output.',
  );
  static final workspace = PathOption(
    'workspace',
    description: 'Scratch path used for deterministic query planning.',
  );
  static final experimentalIndex = StringOption(
    'experimental-index',
    hidden: true,
    description: 'Experimental index implementation.',
  );

  static final timeBounds = PairedOptions<String>([
    PairStringOption(
      'since',
      regex: RegExp(r'\d\d:\d\d'),
      description: 'Inclusive lower time bound.',
    ),
    PairStringOption(
      'until',
      regex: RegExp(r'\d\d:\d\d'),
      description: 'Inclusive upper time bound.',
    ),
  ], description: 'Time bounds for one bounded query.');

  static final outputFormat = SelectedOptions<String>(
    [
      PairStringOption('json', description: 'Write JSON matches to this path.'),
      PairStringOption('yaml', description: 'Write YAML matches to this path.'),
      PairStringOption('csv', description: 'Write CSV matches to this path.'),
    ],
    single: true,
    description: 'Structured output destination.',
  );

  static final transforms = SelectedOptions<List<String>>([
    RepeatablePairStringOption(
      'include',
      regex: RegExp(r'[A-Za-z_][A-Za-z0-9_.-]*'),
      description: 'Field to retain; repeat for several fields.',
    ),
    RepeatablePairStringOption(
      'exclude',
      regex: RegExp(r'[A-Za-z_][A-Za-z0-9_.-]*'),
      description: 'Field to remove; repeat for several fields.',
    ),
  ], description: 'Projection transforms applied after filtering.');

  static final filterTimezone = AccessorStringOption.withDefault(
    'timezone',
    defaultValue: 'UTC',
    description: 'Time zone used by timestamp predicates.',
  );
  static final filterDepth = AccessorIntOption.withDefault(
    'depth',
    defaultValue: 8,
    range: (min: 1, max: 32),
    description: 'Maximum nested field depth.',
  );
  static final filterSampleRate = AccessorDoubleOption(
    'sample-rate',
    range: (min: 0.05, max: 1.0),
    step: 0.05,
    description: 'Planner sampling rate.',
  );
  static final filterMode = AccessorChoiceOption.withDefault<FilterMode>(
    'mode',
    choices: FilterMode.values,
    defaultValue: FilterMode.strict,
    description: 'Query evaluation mode.',
  );
  static final filterCacheNamespace = AccessorStringOption(
    'namespace',
    description: 'Planner cache namespace.',
  );
  static final filterCache = AccessorListOption('cache', [
    filterCacheNamespace,
  ]);
  static final filter = AccessorListOption('filter', [
    filterTimezone,
    filterDepth,
    filterSampleRate,
    filterMode,
    filterCache,
  ]);

  static final telemetryToken = AccessorStringOption(
    'token',
    description: 'Hidden telemetry token.',
  );
  static final telemetry = AccessorListOption('private', [
    telemetryToken,
  ], hidden: true);

  @override
  String get name => 'query';

  @override
  String get shortDescription => 'Filter structured log records.';

  @override
  String run(ValueOf valueOf, List<String> args) =>
      'Would evaluate ${valueOf(expression)} against structured logs.';
}

final class TailCommand extends Command {
  new()
    : super(
        longDescription:
            'Show the end of one structured log and optionally continue polling it.\n\n'
            'Arguments after `--` are passed unchanged to the configured pager.',
        mandatoryPositionals: [source],
        discretionaryPositionals: [interval],
        variadic: pagerArguments,
        flags: [follow],
        examples: const [
          DocumentationExample(
            literal: 'sift tail app.jsonl --follow -- -F',
            description: 'Follow a log and forward `-F` to the pager.',
          ),
        ],
        exitStatuses: const [
          DocumentationExitStatus(2, 'The source log could not be opened.'),
        ],
        additionalSections: const [
          DocumentationSection(
            'PAGER INTEGRATION',
            'Use `--` before pager flags so they are never interpreted as Sift input.',
          ),
        ],
      );

  static final source = FilePathPositional(
    'source',
    suffixes: const ['.log', '.jsonl'],
    description: 'Structured log to inspect.',
  );
  static final interval = DoublePositional.withDefault(
    'interval',
    defaultValue: 1.0,
    range: (min: 0.5, max: 5.0),
    step: 0.5,
    description: 'Polling interval in seconds.',
  );
  static final pagerArguments = NormalVariadic(
    description: 'Arguments forwarded to the pager.',
  );
  static const follow = BooleanFlag(
    'follow',
    short: 'f',
    description: 'Keep polling after reaching end-of-file.',
  );

  @override
  String get name => 'tail';

  @override
  String get shortDescription => 'Inspect the end of one structured log.';

  @override
  String run(ValueOf valueOf, List<String> args) =>
      'Would tail ${valueOf(source)}.';
}

final class ConvertCommand extends Command {
  new()
    : super(
        longDescription:
            'Convert one structured log into another representation.\n\n'
            'The trailing choice selects whether conversion is *strict* or *lenient* without making that mode part of the output path.',
        mandatoryPositionals: [format, input],
        discretionaryPositionals: [output],
        variadic: conversionMode,
        options: [validationSchema, compression, label, partitions],
        examples: const [
          DocumentationExample(
            literal: 'sift convert json-lines app.log app.jsonl --schema events.siftschema -- strict',
            description:
                'Convert a plain log to JSON Lines with strict validation.',
          ),
        ],
        exitStatuses: const [
          DocumentationExitStatus(2, 'Input validation failed.'),
          DocumentationExitStatus(
            3,
            'The output representation is incompatible.',
          ),
        ],
        additionalSections: const [
          DocumentationSection(
            'CONVERSION PIPELINE',
            '1. Decode input records.\n1. Validate against the schema.\n1. Encode the selected representation.',
          ),
        ],
      );

  static final format = ChoicePositional<ConversionFormat>(
    'format',
    choices: ConversionFormat.values,
    description: 'Output representation.',
  );
  static final input = FilePathPositional(
    'input',
    suffixes: const ['.log', '.jsonl', '.csv'],
    description: 'Input log file.',
  );
  static final output = FilePathPositional.optional(
    'output',
    suffixes: const ['.jsonl', '.csv', '.yaml'],
    description: 'Output file; omission writes to standard output.',
  );
  static const conversionMode = ChoiceVariadic<ConversionMode>(
    choices: ConversionMode.values,
    description: 'Conversion mode override.',
  );
  static final validationSchema = FilePathOption.required(
    'schema',
    suffixes: const ['.siftschema'],
    description: 'Schema used to validate converted records.',
  );
  static final compression = ChoiceOption.withDefault<Compression>(
    'compression',
    choices: Compression.values,
    defaultValue: Compression.none,
    description: 'Compression applied to the output.',
  );
  static final label = StringOption.withDefault(
    'label',
    defaultValue: 'converted',
    regex: RegExp(r'[A-Za-z][A-Za-z0-9-]*'),
    description: 'Batch label written into conversion metadata.',
  );
  static final partitions = RepeatableIntOption(
    'partition',
    range: (min: 1, max: 128),
    description: 'Partition to convert; repeat for several partitions.',
  );

  @override
  String get name => 'convert';

  @override
  String get shortDescription => 'Convert structured logs between formats.';

  @override
  String run(ValueOf valueOf, List<String> args) =>
      'Would convert ${valueOf(input)}.';
}

final class IndexCommand extends GroupCommand {
  new()
    : super(
        [CreateIndexCommand(), InspectIndexCommand(), DropIndexCommand()],
        propagatedFlags: [verify],
        propagatedOptions: [indexRoot],
        longDescription: 'Index commands maintain derived field indexes that make repeated queries deterministic and fast.',
        examples: const [
          DocumentationExample(
            literal: 'sift index create app-index app.jsonl --shards 8',
            description: 'Create an index from one structured log.',
          ),
        ],
        environmentVariables: const [
          DocumentationEnvironmentVariable(
            'SIFT_INDEX_ROOT',
            'Index root used when `--index-root` is absent.',
          ),
        ],
        files: const [
          DocumentationFile(
            'indexes/',
            'Default directory containing derived field indexes.',
          ),
        ],
        additionalSections: const [
          DocumentationSection(
            'INDEX LIFECYCLE',
            'Create an index from immutable inputs, inspect it before use, and drop it when the source retention period ends.',
          ),
        ],
      );

  static const verify = BooleanFlag(
    'verify',
    defaultValue: true,
    negatable: true,
    description: 'Verify index integrity after mutations.',
  );
  static final indexRoot = FolderPathOption.withDefault(
    'index-root',
    defaultValue: 'indexes/',
    description: 'Root directory for derived indexes.',
  );

  @override
  String get name => 'index';

  @override
  String get shortDescription => 'Create, inspect, and remove field indexes.';
}

final class CreateIndexCommand extends Command {
  new()
    : super(
        longDescription:
            'Create one derived field index from structured log sources.\n\n'
            'Source files are read without modification. The resulting index is written under the configured index root.',
        mandatoryPositionals: [indexName],
        discretionaryPositionals: [sources],
        flags: [overwrite, resume],
        options: [shards, compression],
        conflicts: const {
          'overwrite': ['resume'],
        },
        examples: const [
          DocumentationExample(
            literal: 'sift index create app-index app.jsonl --shards 8',
            description: 'Create an eight-shard index for `app.jsonl`.',
          ),
          DocumentationExample(
            literal: 'sift index create app-index app.jsonl --overwrite --compression none',
            description: 'Replace an existing index without compression.',
          ),
        ],
        exitStatuses: const [
          DocumentationExitStatus(2, 'A source file is missing or invalid.'),
          DocumentationExitStatus(3, 'The index already exists.'),
        ],
        additionalSections: const [
          DocumentationSection(
            'INDEXING PIPELINE',
            '1. Scan source files.\n1. Project indexed fields.\n1. Write shard manifests.\n1. Verify shard checksums.',
          ),
        ],
      );

  static final indexName = NormalPositional(
    'name',
    regex: RegExp(r'[a-z][a-z0-9-]*'),
    description: 'Index name to create.',
  );
  static final sources = RepeatedFilePathPositional.optional(
    'sources',
    max: 8,
    unique: true,
    suffixes: const ['.jsonl', '.log'],
    description: 'Source logs to index.',
  );
  static const overwrite = BooleanFlag(
    'overwrite',
    description: 'Replace an existing index with the same name.',
  );
  static const resume = BooleanFlag(
    'resume',
    description: 'Resume an incomplete indexing operation.',
  );
  static final shards = IntOption.withDefault(
    'shards',
    defaultValue: 4,
    range: (min: 1, max: 64),
    description: 'Number of index shards to write.',
  );
  static final compression = ChoiceOption.withDefault<Compression>(
    'compression',
    choices: Compression.values,
    defaultValue: Compression.zstd,
    description: 'Compression used for index shards.',
  );

  @override
  String get name => 'create';

  @override
  String get shortDescription => 'Create a derived field index.';

  @override
  String run(ValueOf valueOf, List<String> args) =>
      'Would create index ${valueOf(indexName)}.';
}

final class InspectIndexCommand extends Command {
  new()
    : super(
        longDescription: 'Inspect shard layout, source provenance, and verification metadata for one index.',
        mandatoryPositionals: [indexName],
        options: [entries, reportFormat],
        examples: const [
          DocumentationExample(
            literal: 'sift index inspect app-index --entries 20 --format json',
            description: 'Print twenty index entries as JSON.',
          ),
        ],
        exitStatuses: const [
          DocumentationExitStatus(2, 'The index does not exist.'),
          DocumentationExitStatus(3, 'Index verification failed.'),
        ],
        additionalSections: const [
          DocumentationSection(
            'INSPECTION REPORT',
            'Reports include shard identifiers, source fingerprints, record counts, and the last verification status.',
          ),
        ],
      );

  static final indexName = NormalPositional(
    'name',
    regex: RegExp(r'[a-z][a-z0-9-]*'),
    description: 'Index name to inspect.',
  );
  static final entries = IntOption.withDefault(
    'entries',
    defaultValue: 10,
    range: (min: 1, max: 100),
    description: 'Maximum sample entries to print.',
  );
  static final reportFormat = ChoiceOption.withDefault<IndexReportFormat>(
    'format',
    choices: IndexReportFormat.values,
    defaultValue: IndexReportFormat.table,
    description: 'Inspection report format.',
  );

  @override
  String get name => 'inspect';

  @override
  String get shortDescription => 'Inspect index metadata and samples.';

  @override
  String run(ValueOf valueOf, List<String> args) =>
      'Would inspect index ${valueOf(indexName)}.';
}

final class DropIndexCommand extends Command {
  new()
    : super(
        longDescription: 'Remove one derived index without changing the logs used to build it.',
        mandatoryPositionals: [indexName],
        flags: [yes, retainSnapshots],
        options: [olderThan],
        examples: const [
          DocumentationExample(
            literal: 'sift index drop app-index --yes',
            description: 'Remove an index without an interactive confirmation.',
          ),
        ],
        exitStatuses: const [
          DocumentationExitStatus(2, 'The index does not exist.'),
          DocumentationExitStatus(3, 'Removal requires confirmation.'),
        ],
        additionalSections: const [
          DocumentationSection(
            'RETENTION',
            'Snapshot metadata is retained by default so a removed index can be audited before its storage is reclaimed.',
          ),
        ],
      );

  static final indexName = NormalPositional(
    'name',
    regex: RegExp(r'[a-z][a-z0-9-]*'),
    description: 'Index name to remove.',
  );
  static const yes = BooleanFlag(
    'yes',
    short: 'y',
    description: 'Confirm removal without prompting.',
  );
  static const retainSnapshots = BooleanFlag(
    'retain-snapshots',
    defaultValue: true,
    negatable: true,
    description: 'Retain snapshot metadata after removal.',
  );
  static final olderThan = IntOption(
    'older-than',
    range: (min: 1, max: 365),
    description: 'Only remove indexes last verified this many days ago.',
  );

  @override
  String get name => 'drop';

  @override
  String get shortDescription => 'Remove a derived field index.';

  @override
  String run(ValueOf valueOf, List<String> args) =>
      'Would drop index ${valueOf(indexName)}.';
}

final class SchemaCommand extends GroupCommand {
  new()
    : super(
        [ValidateSchemaCommand(), CompileSchemaCommand()],
        defaultSubCommandPath: const ['validate'],
        aliases: const [Alias('spec')],
        propagatedFlags: [strict],
        propagatedOptions: [schemaRoot],
        longDescription: 'Schema commands compile and validate the declarations used by query and conversion workflows.',
        examples: const [
          DocumentationExample(
            literal: 'sift schema validate events.siftschema events.jsonl',
            description: 'Use the schema group default explicitly.',
          ),
        ],
        environmentVariables: const [
          DocumentationEnvironmentVariable(
            'SIFT_SCHEMA_ROOT',
            'Base directory for schema lookup when `--schema-root` is absent.',
          ),
        ],
        files: const [
          DocumentationFile('schemas/', 'Default schema lookup directory.'),
        ],
        additionalSections: const [
          DocumentationSection(
            'SCHEMA WORKFLOW',
            'Author schemas once, validate representative logs, and compile only after validation is clean.',
          ),
        ],
      );

  static const strict = BooleanFlag(
    'strict',
    defaultValue: true,
    negatable: true,
    description: 'Reject unknown schema fields.',
  );
  static final schemaRoot = FolderPathOption.withDefault(
    'schema-root',
    defaultValue: 'schemas/',
    description: 'Schema lookup directory.',
  );

  @override
  String get name => 'schema';

  @override
  String get shortDescription => 'Validate and compile log schemas.';
}

final class ValidateSchemaCommand extends Command {
  new()
    : super(
        longDescription: 'Validate a schema itself and optionally validate representative records against it.',
        aliases: const [Alias('check')],
        mandatoryPositionals: [schema],
        discretionaryPositionals: [documents],
        options: [maxErrors, rule],
        examples: const [
          DocumentationExample(
            literal: 'sift spec check events.siftschema events.jsonl --rule types --rule required',
            description: 'Use aliases while validating selected rule families.',
          ),
        ],
        exitStatuses: const [
          DocumentationExitStatus(2, 'The schema is invalid.'),
          DocumentationExitStatus(3, 'A document does not satisfy the schema.'),
        ],
        additionalSections: const [
          DocumentationSection(
            'VALIDATION ORDER',
            'Schema syntax is checked before document shape, and document shape is checked before field values.',
          ),
        ],
      );

  static final schema = FilePathPositional(
    'schema',
    suffixes: const ['.siftschema'],
    description: 'Schema file to validate.',
  );
  static final documents = RepeatedFilePathPositional.optional(
    'documents',
    max: 3,
    unique: true,
    suffixes: const ['.jsonl'],
    description: 'Representative documents to validate.',
  );
  static final maxErrors = IntOption.withDefault(
    'max-errors',
    defaultValue: 10,
    range: (min: 1, max: 100),
    description: 'Maximum validation errors to report.',
  );
  static final rule = RepeatableChoiceOption<ValidationRule>(
    'rule',
    ValidationRule.values,
    unique: true,
    description: 'Rule family to enable.',
  );

  @override
  String get name => 'validate';

  @override
  String get shortDescription => 'Validate schemas and representative logs.';

  @override
  String run(ValueOf valueOf, List<String> args) =>
      'Would validate ${valueOf(schema)}.';
}

final class CompileSchemaCommand extends Command {
  new()
    : super(
        longDescription: 'Compile a schema into one backend artifact after the release identity is complete.',
        mandatoryPositionals: [schema],
        discretionaryPositionals: [outputDirectory],
        flags: [printPlan],
        pairedOptions: [releaseIdentity],
        selectedOptions: [backend],
        examples: const [
          DocumentationExample(
            literal: 'sift schema compile events.siftschema compiled/ --namespace observability --revision 2026.12 --json-schema events.schema.json',
            description: 'Compile a JSON Schema artifact with complete release metadata.',
          ),
        ],
        exitStatuses: const [
          DocumentationExitStatus(2, 'The schema cannot be compiled.'),
        ],
        additionalSections: const [
          DocumentationSection(
            'RELEASE METADATA',
            'The namespace and revision are paired so a partial release identity can never be published.',
          ),
        ],
      );

  static final schema = FilePathPositional(
    'schema',
    suffixes: const ['.siftschema'],
    description: 'Schema file to compile.',
  );
  static final outputDirectory = FolderPathPositional.withDefault(
    'output-directory',
    defaultValue: 'compiled/',
    description: 'Directory receiving compiled artifacts.',
  );
  static const printPlan = BooleanFlag(
    'print-plan',
    description: 'Print the deterministic compilation plan.',
  );
  static final releaseIdentity = PairedOptions<String>.required([
    PairStringOption(
      'namespace',
      regex: RegExp(r'[a-z][a-z0-9-]*'),
      description: 'Release namespace.',
    ),
    PairStringOption(
      'revision',
      regex: RegExp(r'\d+\.\d+'),
      description: 'Release revision.',
    ),
  ], description: 'Complete release identity.');
  static final backend = SelectedOptions<String>.required(
    [
      PairStringOption('sql', description: 'Write SQL DDL to this path.'),
      PairStringOption(
        'json-schema',
        description: 'Write JSON Schema to this path.',
      ),
    ],
    single: true,
    description: 'Compiled backend artifact.',
  );

  @override
  String get name => 'compile';

  @override
  String get shortDescription => 'Compile a schema for one backend.';

  @override
  String run(ValueOf valueOf, List<String> args) =>
      'Would compile ${valueOf(schema)}.';
}

final class CacheCommand extends GroupCommand {
  new()
    : super(
        [InspectCacheCommand(), ClearCacheCommand()],
        aliases: const [Alias('store')],
        propagatedFlags: [offline],
        propagatedOptions: [cacheDirectory],
        longDescription: 'Cache commands inspect deterministic parser and schema caches used by the fixture model.',
        environmentVariables: const [
          DocumentationEnvironmentVariable(
            'SIFT_CACHE_DIR',
            'Cache directory used when `--cache-dir` is absent.',
          ),
        ],
        files: const [
          DocumentationFile('.sift-cache/', 'Project-local cache directory.'),
        ],
        additionalSections: const [
          DocumentationSection(
            'CACHE SAFETY',
            'Cache entries are derived data. Clearing them never changes source logs or schemas.',
          ),
        ],
      );

  static const offline = BooleanFlag(
    'offline',
    description: 'Use only local cache data.',
  );
  static final cacheDirectory = FolderPathOption.withDefault(
    'cache-dir',
    defaultValue: '.sift-cache/',
    description: 'Cache directory.',
  );

  @override
  String get name => 'cache';

  @override
  String get shortDescription => 'Inspect and maintain derived caches.';
}

final class InspectCacheCommand extends Command {
  new()
    : super(
        longDescription: 'Inspect cache metadata locally or compare it with one remote endpoint.',
        discretionaryPositionals: [endpoint],
        options: [index, mirrors],
        selectedOptions: [report],
        examples: const [
          DocumentationExample(
            literal: 'sift cache inspect --hits 20 --metadata summary --mirror https://cache.example.com/one',
            description:
                'Inspect hit and metadata summaries with one unique mirror.',
          ),
        ],
        exitStatuses: const [
          DocumentationExitStatus(2, 'Cache metadata is unreadable.'),
        ],
        additionalSections: const [
          DocumentationSection(
            'REPORT FIELDS',
            'At least one report field is required because an empty inspection report is never useful.',
          ),
        ],
      );

  static final endpoint = UrlPositional.optional(
    'endpoint',
    allowedSchemes: const ['https'],
    description: 'Remote endpoint to compare.',
  );
  static final index = UrlOption.withDefault(
    'index',
    defaultValue: UrlValue.parse('https://cache.sift.invalid/index'),
    allowedSchemes: const ['https'],
    description: 'Cache index endpoint.',
  );
  static final mirrors = RepeatableUrlOption(
    'mirror',
    unique: true,
    allowedSchemes: const ['https'],
    description: 'Mirror endpoint to inspect.',
  );
  static final report = SelectedOptions<Object>.required([
    PairIntOption(
      'hits',
      range: (min: 1, max: 100),
      description: 'Maximum hit entries to report.',
    ),
    PairStringOption('metadata', description: 'Metadata field to include.'),
  ], description: 'Report fields to include.');

  @override
  String get name => 'inspect';

  @override
  String get shortDescription => 'Inspect cache metadata.';

  @override
  String run(ValueOf valueOf, List<String> args) => 'Would inspect the cache.';
}

final class ClearCacheCommand extends Command {
  new()
    : super(
        longDescription:
            'Clear stale derived cache entries while preserving source data.',
        discretionaryPositionals: [days],
        flags: [dryRun],
        examples: const [
          DocumentationExample(
            literal: 'sift cache clear 14 --dry-run',
            description:
                'Show which entries older than fourteen days would be removed.',
          ),
        ],
        exitStatuses: const [
          DocumentationExitStatus(2, 'The cache directory is locked.'),
        ],
        additionalSections: const [
          DocumentationSection(
            'RETENTION',
            'Entries newer than the retention age are never selected for removal.',
          ),
        ],
      );

  static final days = IntPositional.withDefault(
    'days',
    defaultValue: 30,
    range: (min: 1, max: 365),
    description: 'Minimum entry age in days.',
  );
  static const dryRun = BooleanFlag(
    'dry-run',
    description: 'Report selected entries without removing them.',
  );

  @override
  String get name => 'clear';

  @override
  String get shortDescription => 'Clear stale cache entries.';

  @override
  String run(ValueOf valueOf, List<String> args) =>
      'Would clear cache entries older than ${valueOf(days)} days.';
}
