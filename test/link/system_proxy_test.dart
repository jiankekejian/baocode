import 'package:baocode/link/system_proxy.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Windows: the server set there, https first, socks is not one', () {
    expect(systemProxyFromWindows(enabled: false, server: 'proxy:1'), isNull);
    expect(
      systemProxyFromWindows(enabled: true, server: 'proxy.corp:3128'),
      'http://proxy.corp:3128',
    );
    expect(
      systemProxyFromWindows(enabled: true, server: 'http=one:1;https=two:2'),
      'http://two:2',
    );
    expect(
      systemProxyFromWindows(enabled: true, server: 'http://proxy:8080'),
      'http://proxy:8080',
    );
    expect(
      systemProxyFromWindows(enabled: true, server: 'socks=proxy:1080'),
      isNull,
    );
    expect(systemProxyFromWindows(enabled: true, server: ''), isNull);
    expect(systemProxyFromWindows(enabled: true, server: null), isNull);
  });

  test('Windows registry: ProxyEnable decides', () {
    const on = '''
HKEY_CURRENT_USER\\\\Software\\\\Microsoft\\\\Windows\\\\CurrentVersion\\\\Internet Settings
    ProxyEnable    REG_DWORD    0x1
    ProxyServer    REG_SZ    proxy.corp:3128
''';
    const off = '''
    ProxyEnable    REG_DWORD    0x0
    ProxyServer    REG_SZ    proxy.corp:3128
''';
    expect(systemProxyFromRegistry(on), 'http://proxy.corp:3128');
    expect(systemProxyFromRegistry(off), isNull);
    expect(systemProxyFromRegistry('nothing'), isNull);
  });

  test('macOS scutil: the HTTPS proxy, else the HTTP one', () {
    const both = '''
<dictionary> {
  HTTPEnable : 1
  HTTPPort : 3128
  HTTPProxy : proxy.corp
  HTTPSEnable : 1
  HTTPSPort : 8443
  HTTPSProxy : secure.corp
}
''';
    const httpOnly = '''
<dictionary> {
  HTTPEnable : 1
  HTTPPort : 3128
  HTTPProxy : proxy.corp
  HTTPSEnable : 0
  HTTPSPort : 0
  HTTPSProxy :
}
''';
    expect(systemProxyFromScutil(both), 'http://secure.corp:8443');
    expect(systemProxyFromScutil(httpOnly), 'http://proxy.corp:3128');
    expect(systemProxyFromScutil('<dictionary> {\n}'), isNull);
  });

  test('elsewhere: HTTPS_PROXY first, then HTTP_PROXY', () {
    expect(
      systemProxyFromEnvironment({
        'HTTPS_PROXY': 'http://secure:8443',
        'HTTP_PROXY': 'http://plain:3128',
      }),
      'http://secure:8443',
    );
    expect(
      systemProxyFromEnvironment({'http_proxy': 'plain:3128'}),
      'http://plain:3128',
    );
    expect(systemProxyFromEnvironment({'NO_PROXY': '*'}), isNull);
  });
}
