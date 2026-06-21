// Single facade used across the shell runtime. Replaces the
// generic "AppSettings" pattern with a more focused descriptor.

import 'attribution_keys.dart';
import 'beacon_keys.dart';
import 'support_links.dart';

class ProjectFacade {
  ProjectFacade._();

  // Identity ----------------------------------------------------------
  static const String packageId = 'com.furyfarm.chickencrossroadfury';
  static const String storeListingId = 'com.furyfarm.chickencrossroadfury';
  static const String displayName = 'Crossroad Fury';

  // iOS App Store id stays empty for the Android-first release.
  static const String iosStoreId = '';

  // Resolved at first access (cipher unwraps the blobs).
  static String get beaconUrl => resolveBeaconUrl();
  static String get attributionDevKey => resolveAttributionKey();
  static String get firebaseProjectNumber => resolveFirebaseProjectNumber();

  // Static document URLs.
  static String get privacyUrl => privacyPolicyPageUrl;
  static String get supportUrl => supportPageUrl;
  static String get homePageUrl => marketingSiteUrl;

  // Behaviour knobs ---------------------------------------------------
  /// Push promo "skip until" cooldown — three days as required by TZ.
  static const Duration pushPromoCooldown = Duration(days: 3);

  /// How long we wait before retrying GCD when AppsFlyer first
  /// reports `af_status: Organic`.
  static const Duration organicRetryDelay = Duration(seconds: 5);

  /// First-launch attribution wait window.
  static const Duration firstLaunchAttributionTimeout = Duration(seconds: 30);

  /// Returning user: shorter window so the WebView opens fast.
  static const Duration warmAttributionTimeout = Duration(seconds: 10);

  static const Duration deepLinkTimeout = Duration(seconds: 5);

  static const Duration beaconTimeout = Duration(seconds: 15);
}
