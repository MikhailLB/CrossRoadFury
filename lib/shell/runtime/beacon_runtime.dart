// BeaconRuntime — POSTs the attribution body to the configuration
// endpoint and persists the partner URL on success.
//
// Responses:
//   200 + { ok:true, url, expires } → save URL, return accepted=true.
//   200 + { ok:false }              → backend declines; show game.
//   timeout / 5xx / parse error     → BeaconReply.failed(...) so the
//                                     boot gate can fall back to the
//                                     last saved URL (better than
//                                     showing nothing).

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../env/facade.dart';
import '../state/beacon_reply.dart';
import 'net_dispatcher.dart';
import 'store_box.dart';

class BeaconRuntime {
  BeaconRuntime(this._store);

  final StoreBox _store;

  Future<BeaconReply> dispatch(Map<String, dynamic> body) async {
    final endpoint = ProjectFacade.beaconUrl;
    if (endpoint.isEmpty) {
      return BeaconReply.failed('endpoint not configured');
    }

    try {
      final response = await netDispatcher
          .post(
            Uri.parse(endpoint),
            headers: const {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode(body),
          )
          .timeout(ProjectFacade.beaconTimeout);

      if (response.statusCode != 200) {
        return BeaconReply.failed('http ${response.statusCode}');
      }

      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) {
        return BeaconReply.failed('malformed payload');
      }
      final reply = BeaconReply.fromMap(decoded);

      if (reply.accepted && reply.url != null && reply.url!.isNotEmpty) {
        await _store.writeSavedUrl(reply.url!);
        if (reply.expiresAt != null) {
          await _store.writeSavedUrlExpiry(reply.expiresAt!);
        }
      }
      return reply;
    } on FormatException catch (e) {
      if (kDebugMode) debugPrint('[BeaconRuntime] format: $e');
      return BeaconReply.failed(e.message);
    } catch (e) {
      if (kDebugMode) debugPrint('[BeaconRuntime] error: $e');
      return BeaconReply.failed(e.toString());
    }
  }

  /// Convenience wrapper used by the warm-flow code path.
  Future<http.Response?> ping(String url) async {
    try {
      return await netDispatcher
          .get(Uri.parse(url))
          .timeout(const Duration(seconds: 6));
    } catch (_) {
      return null;
    }
  }
}
