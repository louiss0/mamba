// Literal, independently specified acceptance examples from input-forms.md.
const pathForms = <String, String>{
  'POSIX root': '/',
  'POSIX absolute': '/etc/mamba/config.yaml',
  'relative filename': 'config.yaml',
  'nested relative': 'configs/dev/config.yaml',
  'current directory': './config.yaml',
  'parent directory': '../configs/config.yaml',
  'navigation only': '.',
  'trailing separator': '/var/log/mamba/',
  'hidden entries': '.config/mamba/.settings',
  'spaces': '/home/Ada/My Documents/report final.txt',
  'Unicode': '/home/用户/資料/résumé.txt',
  'POSIX literal backslash': r'/tmp/literal\name.txt',
  'POSIX punctuation': '/tmp/report:final?.txt',
  'unexpanded home': '~/Downloads/report.txt',
  'Windows absolute': r'C:\Users\Ada\report.txt',
  'Windows forward slashes': 'C:/Users/Ada/report.txt',
  'Windows drive relative': r'C:reports\report.txt',
  'Windows drive root': r'C:\',
  'Windows current drive rooted': r'\reports\report.txt',
  'Windows current directory': r'.\reports\report.txt',
  'Windows parent directory': r'..\reports\report.txt',
  'UNC file': r'\\server\share\reports\report.txt',
  'UNC root': r'\\server\share\',
  'extended drive': r'\\?\C:\very-long\reports\report.txt',
  'extended UNC': r'\\?\UNC\server\share\reports\report.txt',
};

Map<String, String> get urlForms {
  // Synthetic user-info constructed here; no real credentials in fixtures.
  final userInfo =
      '${Uri.encodeComponent('fixture-user')}:'
      '${Uri.encodeComponent('fixture-credential')}';
  final encodedInfo =
      '${Uri.encodeComponent('fixture-user')}:'
      '${Uri.encodeComponent('fixture@credential:part')}';
  return {
    'HTTPS empty path': 'https://example.com',
    'HTTP root': 'http://example.com/',
    'FTP': 'ftp://files.example.com/releases/mamba.zip',
    'SSH username': 'ssh://git@example.com/project/repo.git',
    'custom scheme': 'mamba+v1://service.example.com/resource',
    'localhost port': 'http://localhost:8080/health',
    'single label': 'https://build-server/status',
    'nested host': 'https://api.eu-west.example.com/v1',
    'punycode': 'https://xn--bcher-kva.example/catalog',
    'IPv4': 'http://192.0.2.10/status',
    'IPv6': 'https://[2001:db8::1]/status',
    'boundary port': 'https://example.com:65535/status',
    'credentials': 'https://$userInfo@example.com/private',
    'encoded user info': 'https://$encodedInfo@example.com/private',
    'directory URL': 'https://example.com/docs/reference/',
    'encoded path': 'https://example.com/files/a%2Fb%20c.txt',
    'Unicode URL components': 'https://example.com/日本語?q=café#概要',
    'dot segments': 'https://example.com/a/../b/./c',
    'single query': 'https://example.com/search?q=mamba',
    'ordered query': 'https://example.com/search?q=mamba&page=2&sort=name',
    'repeated query keys': 'https://example.com/search?tag=dart&tag=cli',
    'empty query fields': 'https://example.com/search?flag&empty=&q=mamba',
    'encoded query':
        'https://example.com/search?q=a+b&literal=%2B&next=%2Fdocs%3Fx%3D1',
    'fragment': 'https://example.com/docs#installation',
    'combined components':
        'custom+v1://$encodedInfo@[2001:db8::1]:8443/a%2Fb?tag=one&tag=two&empty=#section-2',
  };
}
