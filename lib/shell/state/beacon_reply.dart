// Beacon ("config endpoint") response payload.
//
// Shape on the wire:
//   { "ok": true,  "url": "https://...", "expires": 1700000000 }
//   { "ok": false, "message": "organic" }
//
// `BeaconReply.failed(...)` represents network/parse failures
// (NOT a backend "no" — those still return ok:false JSON).

class BeaconReply {
  const BeaconReply({
    required this.accepted,
    this.url,
    this.expiresAt,
    this.message,
    this.transportError = false,
  });

  /// True if the backend said `ok: true`.
  final bool accepted;

  /// Partner URL to load in the WebView. Only meaningful when
  /// [accepted] is true.
  final String? url;

  /// Optional Unix timestamp telling us when [url] should be
  /// re-fetched on subsequent launches.
  final int? expiresAt;

  /// Human-readable error / explanation text. Server-supplied or
  /// transport-side.
  final String? message;

  /// Set when the failure was network-level (timeout, DNS, 5xx) —
  /// i.e. callers should fall back to the saved URL.
  final bool transportError;

  factory BeaconReply.fromMap(Map<String, dynamic> json) {
    return BeaconReply(
      accepted: json['ok'] as bool? ?? false,
      url: json['url'] as String?,
      expiresAt: (json['expires'] as num?)?.toInt(),
      message: json['message'] as String?,
    );
  }

  factory BeaconReply.failed(String reason) =>
      BeaconReply(accepted: false, message: reason, transportError: true);
}
