/// BaoCode's relays, for when two ends cannot reach each other directly:
/// both keep to them, and a connection goes through one until a direct
/// path is found, or for good when none is. More than one, in different
/// places: an end sends through all it knows of the other's until a path
/// is chosen, so one being down holds nothing up.
///
/// A relay only passes along what is sealed between the two ends; it
/// cannot read it.
const defaultLinkRelays = ['https://relay-hk1.baocode.dev'];

/// Built-in relays that have been retired (NXDOMAIN). Filtered out of cached
/// relay lists when at least one active relay remains, so endpoints do not
/// stall 3 s on every bind/rebind probing dead hosts.
const retiredLinkRelays = {
  'https://relay-us1.baocode.dev',
  'https://relay-jp1.baocode.dev',
};

/// Drops [retiredLinkRelays] from [urls] when another relay is present.
List<String> filterActiveRelays(Iterable<String> urls) {
  final normalized = <String>{
    for (final url in urls) parseRelayUrl(url) ?? url,
  };
  final active = [
    for (final url in normalized)
      if (!retiredLinkRelays.contains(url)) url,
  ];
  return active.isNotEmpty ? active : normalized.toList();
}

/// [text] as a relay URL (`https://host[:port]`, a bare host taken as
/// https), or null when it is not one.
///
/// A relay may also be given as the WebSocket URL it answers on
/// (`wss://host/relay`): that is the same relay, over TLS. `ws://` stands
/// for `http://`, for one that answers plainly.
String? parseRelayUrl(String text) {
  var value = text.trim();
  if (value.isEmpty || value.contains(RegExp(r'\s'))) return null;
  if (!value.contains('://')) value = 'https://$value';
  final Uri uri;
  try {
    uri = Uri.parse(value);
  } on FormatException {
    return null;
  }
  final scheme = switch (uri.scheme) {
    'wss' => 'https',
    'ws' => 'http',
    final scheme => scheme,
  };
  if ((scheme != 'https' && scheme != 'http') || uri.host.isEmpty) {
    return null;
  }
  if (uri.path.isNotEmpty &&
      uri.path != '/' &&
      uri.path != '/relay' &&
      uri.path != '/relay/') {
    return null;
  }
  final port = uri.hasPort ? ':${uri.port}' : '';
  final host = uri.host.contains(':') ? '[${uri.host}]' : uri.host;
  return '$scheme://$host$port';
}

/// [text] as an HTTP(S) proxy (`http://[user:password@]host[:port]`), or
/// null when it is not one. No scheme taken as `http://`.
///
/// iroh dials the relay through it with `CONNECT`; that is the way out of
/// a network that allows nothing else.
String? parseProxyUrl(String text) {
  var value = text.trim();
  if (value.isEmpty || value.contains(RegExp(r'\s'))) return null;
  if (!value.contains('://')) value = 'http://$value';
  final Uri uri;
  try {
    uri = Uri.parse(value);
  } on FormatException {
    return null;
  }
  if ((uri.scheme != 'http' && uri.scheme != 'https') || uri.host.isEmpty) {
    return null;
  }
  if (uri.path.isNotEmpty && uri.path != '/') return null;
  final user = uri.userInfo.isEmpty ? '' : '${uri.userInfo}@';
  final host = uri.host.contains(':') ? '[${uri.host}]' : uri.host;
  final port = uri.hasPort ? ':${uri.port}' : '';
  return '${uri.scheme}://$user$host$port';
}

/// The relays to keep to: BaoCode's, and the user's own [custom] ones (a
/// self-hosted one, say). iroh keeps to the nearest that answers.
List<String> linkRelays([List<String> custom = const []]) => {
  ...defaultLinkRelays,
  for (final url in custom) ?parseRelayUrl(url),
}.toList();
