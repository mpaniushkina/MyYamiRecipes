import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yandex_mobileads/mobile_ads.dart';

import 'analytics_service.dart';

/// Interstitial ads (Yandex Mobile Ads), shown after the user finishes a menu.
///
/// Rules that keep ads from being annoying:
/// - only on Android/iOS (desktop builds silently skip ads);
/// - never on the very first finished menu (persisted counter);
/// - at most once per [_minInterval];
/// - only if an ad is already preloaded: the user never waits for an ad.
class AdService {
  AdService._();

  static final AdService instance = AdService._();

  // Real interstitial units from the Yandex Advertising Network (one app per platform). Debug builds
  // use the demo unit so development taps never count as real impressions/clicks (that can get the
  // account banned).
  static const _demoInterstitialUnitId = 'demo-interstitial-yandex';
  static const _androidInterstitialUnitId =
      kReleaseMode ? 'R-M-20537869-1' : _demoInterstitialUnitId;
  static const _iosInterstitialUnitId =
      kReleaseMode ? 'R-M-20537892-1' : _demoInterstitialUnitId;

  static const _minInterval = Duration(minutes: 3);
  static const _completionsKey = 'ad_menu_completions';

  InterstitialAdLoader? _loader;
  InterstitialAd? _ad;
  bool _isLoading = false;
  DateTime? _lastShownAt;

  bool get _isSupported => !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  String get _unitId => Platform.isIOS ? _iosInterstitialUnitId : _androidInterstitialUnitId;

  /// Initializes the SDK and preloads the first ad. Safe to call without awaiting.
  Future<void> init() async {
    if (!_isSupported) return;
    try {
      await YandexAds.initialize();
      _loader = InterstitialAdLoader();
      unawaited(_preload());
    } catch (e) {
      debugPrint('AdService: init failed: $e');
    }
  }

  Future<void> _preload() async {
    final loader = _loader;
    if (loader == null || _ad != null || _isLoading) return;
    _isLoading = true;
    try {
      _ad = await loader.loadAd(adRequest: AdRequest(adUnitId: _unitId));
    } catch (e) {
      debugPrint('AdService: failed to load interstitial: $e');
    } finally {
      _isLoading = false;
    }
  }

  /// Call when the user has finished composing a menu. Shows an interstitial
  /// if the rules allow it and completes after the ad is closed (or right away).
  Future<void> onMenuCompleted() async {
    if (!_isSupported) return;

    final prefs = await SharedPreferences.getInstance();
    final completions = (prefs.getInt(_completionsKey) ?? 0) + 1;
    await prefs.setInt(_completionsKey, completions);
    if (completions <= 1) return;

    final last = _lastShownAt;
    if (last != null && DateTime.now().difference(last) < _minInterval) return;

    final ad = _ad;
    if (ad == null) {
      unawaited(_preload());
      return;
    }
    _ad = null;

    final closed = Completer<void>();
    void complete() {
      if (!closed.isCompleted) closed.complete();
    }

    await ad.setAdEventListener(
      eventListener: InterstitialAdEventListener(
        onAdShown: () {
          _lastShownAt = DateTime.now();
          AnalyticsService.instance.interstitialShown();
        },
        onAdDismissed: complete,
        onAdFailedToShow: (error) {
          debugPrint('AdService: failed to show interstitial: ${error.description}');
          complete();
        },
      ),
    );
    try {
      await ad.show();
      // Safety net: never block the UI forever if the SDK misses a callback.
      await closed.future.timeout(const Duration(minutes: 2), onTimeout: () {});
    } catch (e) {
      debugPrint('AdService: show failed: $e');
    } finally {
      unawaited(ad.destroy());
      unawaited(_preload());
    }
  }
}
