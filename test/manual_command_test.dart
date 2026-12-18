import 'dart:io';

import 'package:mamba/executor.dart';
import 'package:mamba/mamba.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import 'fixtures.dart';

void main() {
  group('ManualCommand', () {
    test('writes the manual tree below an explicit output root', () async {
      final directory = tempDirectory('mamba_manual_');
      final result = await Executor(
        'probe',
        'Probe tool.',
        '1.0.0',
        [],
        manualCommand: ManualCommand.preset(),
      ).fake().execute(['manual', '--output-root', directory.path]);

      expect(result, isA<MambaSuccessResult>());
      expect(
        File('${directory.path}/man1/probe.1').readAsStringSync(),
        contains('.TH PROBE 1 "" "probe 1.0.0"'),
      );
      expect(
        File('${directory.path}/man1/probe-manual.1').readAsStringSync(),
        contains('.TH PROBE-MANUAL 1'),
      );
    });

    test(
      'selects the manual page format from the host operating system',
      () async {
        final directory = tempDirectory('mamba_manual_os_format_');
        final result = await Executor(
          'probe',
          'Probe tool.',
          '1.0.0',
          [],
          manualCommand: ManualCommand.preset(),
        ).fake().execute(['manual', '--output-root', directory.path]);

        expect(result, isA<MambaSuccessResult>());
        final page = File('${directory.path}/man1/probe.1').readAsStringSync();
        if (Platform.isMacOS) {
          expect(page, contains('.Dt PROBE 1'));
        } else {
          expect(page, contains('.TH PROBE 1'));
        }
      },
    );

    test('writes mdoc pages when the format option selects mdoc', () async {
      final directory = tempDirectory('mamba_manual_mdoc_');
      final result =
          await Executor(
            'probe',
            'Probe tool.',
            '1.0.0',
            [],
            manualCommand: ManualCommand.preset(),
          ).fake().execute([
            'manual',
            '--output-root',
            directory.path,
            '--format',
            'mdoc',
          ]);

      expect(result, isA<MambaSuccessResult>());
      final page = File('${directory.path}/man1/probe.1').readAsStringSync();
      expect(page, contains('.Dt PROBE 1'));
      expect(page, isNot(contains('.TH PROBE 1')));
    });

    test('writes man pages when the format option selects man', () async {
      final directory = tempDirectory('mamba_manual_man_');
      final result =
          await Executor(
            'probe',
            'Probe tool.',
            '1.0.0',
            [],
            manualCommand: ManualCommand.preset(),
          ).fake().execute([
            'manual',
            '--output-root',
            directory.path,
            '--format',
            'man',
          ]);

      expect(result, isA<MambaSuccessResult>());
      final page = File('${directory.path}/man1/probe.1').readAsStringSync();
      expect(page, contains('.TH PROBE 1'));
    });

    test('renders publication metadata in man page headers', () async {
      final directory = tempDirectory('mamba_manual_metadata_');
      final result =
          await Executor(
            'probe',
            'Probe tool.',
            '1.0.0',
            [],
            manualCommand: ManualCommand.preset(
              date: '2026-12-18',
              source: 'probe 1.0.0',
              manualTitle: 'Probe User Manual',
            ),
          ).fake().execute([
            'manual',
            '--output-root',
            directory.path,
            '--format',
            'man',
          ]);

      expect(result, isA<MambaSuccessResult>());
      expect(
        File('${directory.path}/man1/probe.1').readAsStringSync(),
        contains('.TH PROBE 1 "2026-12-18" "probe 1.0.0" "Probe User Manual"'),
      );
    });

    test('renders publication metadata in mdoc page headers', () async {
      final directory = tempDirectory('mamba_manual_mdoc_metadata_');
      final result =
          await Executor(
            'probe',
            'Probe tool.',
            '1.0.0',
            [],
            manualCommand: ManualCommand.preset(
              date: '2026-12-18',
              source: 'probe 1.0.0',
            ),
          ).fake().execute([
            'manual',
            '--output-root',
            directory.path,
            '--format',
            'mdoc',
          ]);

      expect(result, isA<MambaSuccessResult>());
      final page = File('${directory.path}/man1/probe.1').readAsStringSync();
      expect(page, contains('.Dd 2026-12-18'));
      expect(page, contains('.Os probe 1.0.0'));
    });

    test(
      'writes root exit-status documentation from executor metadata',
      () async {
        final directory = tempDirectory('mamba_manual_exit_status_');
        final result = await Executor(
          'probe',
          'Probe tool.',
          '1.0.0',
          [],
          manualCommand: ManualCommand.preset(),
          exitStatuses: const [
            DocumentationExitStatus(64, 'The configuration is invalid.'),
          ],
        ).fake().execute(['manual', '--output-root', directory.path]);

        expect(result, isA<MambaSuccessResult>());
        expect(
          File('${directory.path}/man1/probe.1').readAsStringSync(),
          contains(
            '.SH EXIT STATUS\n'
            '.TP\n'
            '.B 64\n'
            'The configuration is invalid.\n',
          ),
        );
      },
    );

    test(
      'writes authored examples from executor and command metadata',
      () async {
        final directory = tempDirectory('mamba_manual_examples_');
        final result = await Executor(
          'probe',
          'Probe tool.',
          '1.0.0',
          [
            TestCommand(
              'run',
              'Run a probe.',
              examples: const [
                DocumentationExample(literal: 'probe run --fast'),
              ],
            ),
          ],
          manualCommand: ManualCommand.preset(),
          examples: const [
            DocumentationExample(
              literal: 'probe --help',
              description: 'Show application help.',
            ),
          ],
        ).fake().execute(['manual', '--output-root', directory.path]);

        expect(result, isA<MambaSuccessResult>());
        expect(
          File('${directory.path}/man1/probe.1').readAsStringSync(),
          contains('.SH EXAMPLES'),
        );
        expect(
          File('${directory.path}/man1/probe.1').readAsStringSync(),
          contains('probe --help'),
        );
        expect(
          File('${directory.path}/man1/probe-run.1').readAsStringSync(),
          contains('probe run --fast'),
        );
      },
    );

    test(
      'writes inherited environment documentation from executor metadata',
      () async {
        final directory = tempDirectory('mamba_manual_environment_');
        final result = await Executor(
          'probe',
          'Probe tool.',
          '1.0.0',
          [
            TestCommand(
              'run',
              'Run a probe.',
              environmentVariables: const [
                DocumentationEnvironmentVariable('PROBE_TOKEN', 'Run token.'),
              ],
            ),
          ],
          manualCommand: ManualCommand.preset(),
          environmentVariables: const [
            DocumentationEnvironmentVariable('PROBE_CONFIG', 'Root config.'),
          ],
        ).fake().execute(['manual', '--output-root', directory.path]);

        expect(result, isA<MambaSuccessResult>());
        final rootPage = File('${directory.path}/man1/probe.1')
            .readAsStringSync();
        final leafPage = File('${directory.path}/man1/probe-run.1')
            .readAsStringSync();
        expect(rootPage, contains('.SH ENVIRONMENT'));
        expect(rootPage, contains('.B PROBE_CONFIG'));
        expect(leafPage, contains('.B PROBE_CONFIG'));
        expect(leafPage, contains('.B PROBE_TOKEN'));
      },
    );

    test(
      'writes inherited file documentation from executor and command metadata',
      () async {
        final directory = tempDirectory('mamba_manual_files_');
        final result = await Executor(
          'probe',
          'Probe tool.',
          '1.0.0',
          [
            TestCommand(
              'run',
              'Run a probe.',
              files: const [
                DocumentationFile('probe.cache', 'Probe cache file.'),
              ],
            ),
          ],
          manualCommand: ManualCommand.preset(),
          files: const [
            DocumentationFile('probe.yaml', 'Probe configuration file.'),
          ],
        ).fake().execute(['manual', '--output-root', directory.path]);

        expect(result, isA<MambaSuccessResult>());
        final rootPage = File('${directory.path}/man1/probe.1')
            .readAsStringSync();
        final leafPage = File('${directory.path}/man1/probe-run.1')
            .readAsStringSync();
        expect(rootPage, contains('.SH FILES'));
        expect(rootPage, contains('.B probe.yaml'));
        expect(leafPage, contains('.B probe.yaml'));
        expect(leafPage, contains('.B probe.cache'));
      },
    );

    test(
      'writes scope-local references from executor and command metadata',
      () async {
        final directory = tempDirectory('mamba_manual_references_');
        final result = await Executor(
          'probe',
          'Probe tool.',
          '1.0.0',
          [
            TestCommand(
              'run',
              'Run a probe.',
              seeAlso: [
                DocumentationReference.uri('https://example.com/probe-run'),
              ],
            ),
          ],
          manualCommand: ManualCommand.preset(),
          seeAlso: [
            DocumentationReference.manualPage(
              'probe-config',
              ManualSection.fileFormats,
            ),
          ],
        ).fake().execute(['manual', '--output-root', directory.path]);

        expect(result, isA<MambaSuccessResult>());
        final rootPage = File('${directory.path}/man1/probe.1')
            .readAsStringSync();
        final leafPage = File('${directory.path}/man1/probe-run.1')
            .readAsStringSync();
        expect(rootPage, contains('.SH SEE ALSO'));
        expect(rootPage, contains('.BR probe-config (5)'));
        expect(leafPage, contains('https://example.com/probe-run'));
        expect(leafPage, isNot(contains('probe-config')));
      },
    );

    test(
      'writes additional sections from executor and command metadata',
      () async {
        final directory = tempDirectory('mamba_manual_sections_');
        final result = await Executor(
          'probe',
          'Probe tool.',
          '1.0.0',
          [
            TestCommand(
              'run',
              'Run a probe.',
              additionalSections: const [
                DocumentationSection('AUTHENTICATION', 'Use `--token`.'),
              ],
            ),
          ],
          manualCommand: ManualCommand.preset(),
          additionalSections: const [
            DocumentationSection('NOTES', 'Use **carefully**.'),
          ],
        ).fake().execute(['manual', '--output-root', directory.path]);

        expect(result, isA<MambaSuccessResult>());
        final rootPage = File('${directory.path}/man1/probe.1')
            .readAsStringSync();
        final leafPage = File('${directory.path}/man1/probe-run.1')
            .readAsStringSync();
        expect(rootPage, contains('.SH NOTES'));
        expect(rootPage, contains(r'\fBcarefully\fR'));
        expect(leafPage, contains('.SH AUTHENTICATION'));
        expect(leafPage, contains(r'\f(CR--token\fR'));
        expect(leafPage, isNot(contains('.SH NOTES')));
      },
    );

    test('writes typed semantic documentation sections', () async {
      final directory = tempDirectory('mamba_manual_semantic_');
      final result = await Executor(
        'probe',
        'Probe tool.',
        '1.0.0',
        [
          TestCommand(
            'run',
            'Run a probe.',
            additionalSections: const [
              DocumentationSection.blocks('AUTHENTICATION', [
                DocumentationBlock.paragraph([
                  DocumentationInline.text('Use '),
                  DocumentationInline.flag('--token'),
                  DocumentationInline.text(' or '),
                  DocumentationInline.environmentVariable('PROBE_TOKEN'),
                  DocumentationInline.text('.'),
                ]),
                DocumentationBlock.bulletList([
                  DocumentationListItem([
                    DocumentationBlock.paragraph([
                      DocumentationInline.text('Keep the token secret.'),
                    ]),
                  ]),
                ]),
              ]),
            ],
          ),
        ],
        manualCommand: ManualCommand.preset(),
      ).fake().execute(['manual', '--output-root', directory.path]);

      expect(result, isA<MambaSuccessResult>());
      final page = File('${directory.path}/man1/probe-run.1')
          .readAsStringSync();
      expect(page, contains('.SH AUTHENTICATION'));
      expect(page, contains(r'Use \fB--token\fR or \fBPROBE_TOKEN\fR.'));
      expect(page, contains(r'.IP \[bu] 2'));
      expect(page, contains('Keep the token secret.'));
    });

    test('writes authored non-command manual pages', () async {
      final directory = tempDirectory('mamba_manual_authored_');
      final result = await Executor(
        'probe',
        'Probe tool.',
        '1.0.0',
        [],
        manualCommand: ManualCommand.preset(),
        authoredPages: const [
          AuthoredManualPage(
            name: 'probe-config',
            section: ManualSection.fileFormats,
            shortDescription: 'Probe configuration format.',
            additionalSections: [
              DocumentationSection.blocks('SCHEMA', [
                DocumentationBlock.paragraph([
                  DocumentationInline.text('Use '),
                  DocumentationInline.strong('strict'),
                  DocumentationInline.text(' YAML.'),
                ]),
              ]),
            ],
          ),
        ],
      ).fake().execute(['manual', '--output-root', directory.path]);

      expect(result, isA<MambaSuccessResult>());
      final page = File('${directory.path}/man5/probe-config.5');
      expect(page.existsSync(), isTrue);
      final contents = page.readAsStringSync();
      expect(contents, contains('.TH PROBE-CONFIG 5'));
      expect(
        contents,
        contains('probe-config \\- Probe configuration format.'),
      );
      expect(contents, contains('.SH SCHEMA'));
      expect(contents, contains(r'Use \fBstrict\fR YAML.'));
      expect(contents, isNot(contains('.SH SYNOPSIS')));
    });

    test(
      'uses the OS-aware default manual root for an installed executable',
      () async {
        final installation = tempDirectory('mamba_manual_install_');
        final bin = Directory(p.join(installation.path, 'bin'))..createSync();
        final binary = File(
          p.join(bin.path, Platform.isWindows ? 'probe.exe' : 'probe'),
        );
        final compile = await Process.run(Platform.resolvedExecutable, [
          'compile',
          'exe',
          'test/support/manual_probe.dart',
          '-o',
          binary.path,
        ]);
        expect(
          compile.exitCode,
          0,
          reason: '${compile.stdout}\n${compile.stderr}',
        );

        final result = await Process.run(binary.path, ['manual']);

        expect(
          result.exitCode,
          0,
          reason: '${result.stdout}\n${result.stderr}',
        );
        final root = Platform.isWindows
            ? p.join(bin.path, 'man')
            : p.join(installation.path, 'share', 'man');
        expect(File(p.join(root, 'man1', 'probe.1')).existsSync(), isTrue);
      },
    );

    test(
      'an unusable Windows executable manual directory falls back to LOCALAPPDATA',
      () async {
        final installation = tempDirectory('mamba_manual_windows_install_');
        final bin = Directory(p.join(installation.path, 'bin'))..createSync();
        final binary = File(p.join(bin.path, 'probe.exe'));
        final compile = await Process.run(Platform.resolvedExecutable, [
          'compile',
          'exe',
          'test/support/manual_probe.dart',
          '-o',
          binary.path,
        ]);
        expect(
          compile.exitCode,
          0,
          reason: '${compile.stdout}\n${compile.stderr}',
        );
        File(p.join(bin.path, 'man')).writeAsStringSync('blocks man');
        final localAppData = Directory(p.join(installation.path, 'local'))
          ..createSync();

        final result = await Process.run(
          binary.path,
          ['manual'],
          environment: {'LOCALAPPDATA': localAppData.path},
        );

        expect(
          result.exitCode,
          0,
          reason: '${result.stdout}\n${result.stderr}',
        );
        final fallback = p.join(localAppData.path, 'probe', 'man');
        expect(File(p.join(fallback, 'man1', 'probe.1')).existsSync(), isTrue);
        expect('${result.stdout}', contains('Warning: Cannot write'));
      },
      skip: !Platform.isWindows
          ? 'Windows executable-adjacent behavior'
          : false,
    );

    test('preflights every section parent before writing any page', () async {
      final directory = tempDirectory('mamba_manual_preflight_');
      File(p.join(directory.path, 'man5')).writeAsStringSync('blocks man5');

      final result = await Executor(
        'probe',
        'Probe tool.',
        '1.0.0',
        [],
        manualCommand: ManualCommand.preset(),
        authoredPages: const [
          AuthoredManualPage(
            name: 'probe-format',
            section: ManualSection.fileFormats,
            shortDescription: 'Probe file format.',
          ),
        ],
      ).fake().execute(['manual', '--output-root', directory.path]);

      expect(result, isA<MambaFailureResult>());
      expect(
        File(p.join(directory.path, 'man1', 'probe.1')).existsSync(),
        isFalse,
      );
    });

    test('an unwritable Unix prefix falls back to the user manual root with a warning', () async {
      final installation = tempDirectory('mamba_manual_unix_install_');
      final bin = Directory(p.join(installation.path, 'bin'))..createSync();
      final binary = File(p.join(bin.path, 'probe'));
      final compile = await Process.run(Platform.resolvedExecutable, [
        'compile',
        'exe',
        'test/support/manual_probe.dart',
        '-o',
        binary.path,
      ]);
      expect(
        compile.exitCode,
        0,
        reason: '${compile.stdout}\n${compile.stderr}',
      );
      File(p.join(installation.path, 'share'))
          .writeAsStringSync('blocks share/man');
      final dataHome = Directory(p.join(installation.path, 'data'))
        ..createSync();
      final home = Directory(p.join(installation.path, 'home'))..createSync();

      final result = await Process.run(
        binary.path,
        ['manual'],
        environment: {'XDG_DATA_HOME': dataHome.path, 'HOME': home.path},
      );

      expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
      final fallbackBase = Platform.isMacOS
          ? p.join(home.path, '.local', 'share')
          : dataHome.path;
      final fallback = p.join(fallbackBase, 'man');
      expect(File(p.join(fallback, 'man1', 'probe.1')).existsSync(), isTrue);
      expect('${result.stdout}', contains('Warning: Cannot write'));
    }, skip: Platform.isWindows ? 'Unix manual-prefix behavior' : false);

    test(
      'an existing directory preflights the whole manual tree without force',
      () async {
        final directory = tempDirectory('mamba_manual_directory_');
        Directory('${directory.path}/man1/probe-manual.1')
            .createSync(recursive: true);
        final result = await Executor(
          'probe',
          'Probe tool.',
          '1.0.0',
          [],
          manualCommand: ManualCommand.preset(),
        ).fake().execute(['manual', '--output-root', directory.path]);

        expect(result, isA<MambaFailureResult>());
        expect(File('${directory.path}/man1/probe.1').existsSync(), isFalse);
      },
    );

    test('force never replaces an existing directory', () async {
      final directory = tempDirectory('mamba_manual_force_directory_');
      Directory('${directory.path}/man1/probe-manual.1')
          .createSync(recursive: true);
      final result = await Executor(
        'probe',
        'Probe tool.',
        '1.0.0',
        [],
        manualCommand: ManualCommand.preset(),
      ).fake().execute(['manual', '--output-root', directory.path, '--force']);

      expect(result, isA<MambaFailureResult>());
      expect(File('${directory.path}/man1/probe.1').existsSync(), isFalse);
      expect(
        FileSystemEntity.typeSync('${directory.path}/man1/probe-manual.1'),
        FileSystemEntityType.directory,
      );
    });

    test('existing pages require force', () async {
      final directory = tempDirectory('mamba_manual_force_');
      Directory('${directory.path}/man1').createSync(recursive: true);
      File('${directory.path}/man1/probe.1').writeAsStringSync('old');
      final executor = Executor(
        'probe',
        'Probe tool.',
        '1.0.0',
        [],
        manualCommand: ManualCommand.preset(),
      ).fake();

      final failure = await executor.execute([
        'manual',
        '--output-root',
        directory.path,
      ]);
      expect(failure, isA<MambaFailureResult>());

      final success = await executor.execute([
        'manual',
        '--output-root',
        directory.path,
        '--force',
      ]);
      expect(success, isA<MambaSuccessResult>());
      expect(
        File('${directory.path}/man1/probe.1').readAsStringSync(),
        contains('.TH PROBE 1'),
      );
    });
  });
}
