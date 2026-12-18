import 'package:bao_link/bao_link.dart';

/// The HTTP(S) proxy this computer is set to use, from what its settings
/// say: Windows' Internet Settings, macOS's `scutil --proxy`, or the
/// environment elsewhere. Null: none the link can use.
String? systemProxyFromWindows({required bool enabled, String? server}) {
  if (!enabled) return null;
  final value = server?.trim() ?? '';
  if (value.isEmpty) return null;
  // `host:port` for every protocol, or `http=…;https=…` a protocol each.
  final byProtocol = <String, String>{};
  for (final part in value.split(';')) {
    final equals = part.indexOf('=');
    if (equals == -1) {
      final bare = part.trim();
      if (bare.isNotEmpty) byProtocol['http'] = bare;
    } else {
      byProtocol[part.substring(0, equals).trim().toLowerCase()] = part
          .substring(equals + 1)
          .trim();
    }
  }
  for (final protocol in const ['https', 'http']) {
    final entry = byProtocol[protocol];
    if (entry == null || entry.isEmpty) continue;
    final proxy = parseProxyUrl(
      entry.contains('://') ? entry : 'http://$entry',
    );
    if (proxy != null) return proxy;
  }
  // A SOCKS one alone: iroh dials only HTTP(S) proxies.
  return null;
}

/// [systemProxyFromWindows] from what Windows' Internet Settings report, as
/// `reg query` prints them.
String? systemProxyFromRegistry(String output) {
  bool? enabled;
  String? server;
  final entry = RegExp(r'^\s+(\S+)\s+REG_\w+\s+(.*)$');
  for (final line in output.split(RegExp(r'\r?\n'))) {
    final match = entry.firstMatch(line);
    if (match == null) continue;
    final value = match[2]!.trim();
    switch (match[1]) {
      case 'ProxyEnable':
        enabled = value != '0x0' && value != '0';
      case 'ProxyServer':
        server = value;
    }
  }
  return systemProxyFromWindows(enabled: enabled == true, server: server);
}

/// [systemProxyFromWindows] from what macOS's `scutil --proxy` prints: the
/// HTTPS proxy when it is on, else the HTTP one.
String? systemProxyFromScutil(String output) {
  String? value(String key) => RegExp(
    '^\\s*$key\\s*:\\s*(.*?)\\s*\$',
    multiLine: true,
  ).firstMatch(output)?.group(1);

  for (final (enabledKey, hostKey, portKey) in const [
    ('HTTPSEnable', 'HTTPSProxy', 'HTTPSPort'),
    ('HTTPEnable', 'HTTPProxy', 'HTTPPort'),
  ]) {
    if (value(enabledKey) != '1') continue;
    final host = value(hostKey);
    final port = value(portKey);
    if (host == null || host.isEmpty || port == null || port.isEmpty) {
      continue;
    }
    final proxy = parseProxyUrl('http://$host:$port');
    if (proxy != null) return proxy;
  }
  return null;
}

/// The proxy HTTPS_PROXY (`https_proxy`), else HTTP_PROXY (`http_proxy`),
/// names: for macOS and Linux, where the link takes what the shell has.
String? systemProxyFromEnvironment(Map<String, String> environment) {
  for (final key in const [
    'HTTPS_PROXY',
    'https_proxy',
    'HTTP_PROXY',
    'http_proxy',
  ]) {
    final value = environment[key]?.trim();
    if (value == null || value.isEmpty) continue;
    final proxy = parseProxyUrl(value);
    if (proxy != null) return proxy;
  }
  return null;
}
