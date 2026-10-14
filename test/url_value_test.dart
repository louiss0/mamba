import 'package:mamba/mamba.dart';
import 'package:test/test.dart';

import 'path_url_fixtures.dart';

void main() {
  for (final entry in urlForms.entries) {
    test('URL structure: ${entry.key}', () {
      final value = UrlValue.parse(entry.value);
      expect(value.original, entry.value);
      expect(value.uri.hasScheme, isTrue);
      expect(value.uri.host, isNotEmpty);
    });
  }

  test('URL value equality and display use exact text and redact all data', () {
    final first = UrlValue.parse('https://EXAMPLE.com/?token=fixture');
    final same = UrlValue.parse(first.original);
    final normalized = UrlValue.parse('https://example.com/?token=fixture');
    expect(first, same);
    expect(first.hashCode, same.hashCode);
    expect(first, isNot(normalized));
    expect(first, isNot('https://EXAMPLE.com/?token=fixture'));
    expect(first.toString(), '[URL]');
    expect(
      () => UrlValue.parse('https://example.com/?token=fixture%'),
      throwsA(
        isA<FormatException>()
            .having((error) => error.source, 'source', isNull)
            .having(
              (error) => error.toString(),
              'safe display',
              isNot(contains('fixture')),
            ),
      ),
    );
  });

  test('URL structural delimiters remain unchanged in original text', () {
    for (final text in [
      'https://example.com?',
      'https://example.com#',
      'https://example.com?#',
      'HTTPS://EXAMPLE.COM./a%2fb?x=1&x=&flag&&#',
      'custom-1.2://localhost:0/?next=/path?x=1',
      'https://[::1]:00080/',
      'https://[::ffff:192.0.2.1]/',
      'ssh://用户@example.com/路径',
    ]) {
      expect(UrlValue.parse(text).original, text);
    }
  });
  test(
    'URL validation rejects malformed and unsupported structures safely',
    () {
      final invalid = [
        '',
        'example.com/path',
        '//example.com/path',
        '/path?q=x',
        'mailto:user@example.com',
        'urn:isbn:123',
        'https:///path',
        'https://',
        'https://example.com:',
        'https://example.com:-1',
        'https://example.com:65536',
        'https://example.com:abc',
        'https://example.com/%',
        'https://example.com/%2',
        'https://example.com/%GG',
        'https://example.com/a b',
        'https://example.com/\t',
        'https://example.com/\n',
        'https://example.com/\u0000',
        'https://example.com/\u0085',
        'https://example.com/\u00a0',
        r'https://example.com/a\b',
        'https://bücher.example/path',
        'https://exa_mple.com',
        'https://-example.com',
        'https://example-.com',
        'https://a..com',
        'https://256.1.1.1',
        'https://1.2.3',
        'https://[::1',
        'https://::1/',
        'https://[not-ip]/',
        'https://[fe80::1%25eth0]/',
        'https://[v1.ab]/',
        'https://user@@example.com/',
        'https://example.com/a[bad]',
        'https://example.com/{bad}',
        'https://example.com/\uD800',
        'https://[::1]extra/',
        'https://[::1]:bad/',
        'https://./',
        'https://${'a' * 64}.example/',
        'https://${List.filled(4, 'a' * 63).join('.')}/',
        'https://example.com:${'9' * 100}/',
        '1bad://example.com',
        'bad_scheme://example.com',
      ];
      for (final text in invalid) {
        expect(() => UrlValue.parse(text), throwsFormatException, reason: text);
      }
    },
  );
  test('DNS and port limits accept their valid boundary neighbors', () {
    final maximumHost = '${'a' * 63}.${'b' * 63}.${'c' * 63}.${'d' * 61}';
    for (final text in [
      'https://${'a' * 63}.example/',
      'https://$maximumHost/',
      'https://$maximumHost./',
      'https://127.0.0.1/',
      'https://[0:0:0:0:0:0:0:1]/',
      'https://example.com:0',
      'https://example.com:1',
      'https://example.com:65535',
    ]) {
      expect(UrlValue.parse(text).original, text);
    }
  });

  test('URL value retains original spelling and exposes parsed components', () {
    final value = UrlValue.parse('HTTPS://EXAMPLE.com/search?q=mamba#results');
    expect(value.original, 'HTTPS://EXAMPLE.com/search?q=mamba#results');
    expect(value.uri.scheme, 'https');
    expect(value.uri.host, 'example.com');
    expect(value.uri.path, '/search');
    expect(value.uri.query, 'q=mamba');
    expect(value.uri.fragment, 'results');
  });
}
