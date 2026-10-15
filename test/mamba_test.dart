import 'package:mamba/mamba.dart';
import 'package:mamba/parser.dart';
import 'package:mamba/registry.dart';
import 'package:test/test.dart';

void main() {
  group('Typed positional and prepared option exports', () {
    test('all positional families are available through the public barrel', () {
      final file = FilePathPositional('file');
      final folder = FolderPathPositional('folder');
      final url = UrlPositional('url');
      final files = RepeatedFilePathPositional('files');
      final folders = RepeatedFolderPathPositional('folders');
      final urls = RepeatedUrlPositional('urls');
      expect([file, folder, url, files, folders, urls], hasLength(6));
      final reader = Parser(
        CommandRegistry.create(
          'tool',
          'Tool.',
          mandatoryPositionals: [file, folder, url],
        ),
      ).parse(['a.txt', 'output/', 'https://example.com']).$2;
      final String fileValue = reader(file);
      final String folderValue = reader(folder);
      final UrlValue urlValue = reader(url);
      expect(fileValue, 'a.txt');
      expect(folderValue, 'output/');
      expect(urlValue.original, 'https://example.com');
    });
    test('prepared options and folder option are exported', () {
      expect(MambaPreparedOptions.file().short, 'f');
      expect(MambaPreparedOptions.folder(), isA<FolderPathOption>());
      expect(MambaPreparedOptions.url(), isA<UrlOption>());
      expect(MambaPreparedFlags.verbose.short, 'V');
    });
  });
}
