// Persisted decision made by the backend on the first launch.
// `relayed` and `standalone` are sticky — once a user has been
// classified as one or the other, the client must not flip back
// (the backend owns conversion).

enum RuntimeMode {
  /// First launch — no decision yet, run the full handshake flow.
  handshake,

  /// Backend asked us to forward the user to a partner URL.
  relayed,

  /// Backend declined; the device should run the bundled game forever.
  standalone;

  static const Map<String, RuntimeMode> _byTag = {
    'handshake': RuntimeMode.handshake,
    'relayed': RuntimeMode.relayed,
    'standalone': RuntimeMode.standalone,
  };

  static RuntimeMode parse(String? value) =>
      _byTag[value] ?? RuntimeMode.handshake;

  String get tag => switch (this) {
        RuntimeMode.handshake => 'handshake',
        RuntimeMode.relayed => 'relayed',
        RuntimeMode.standalone => 'standalone',
      };
}
