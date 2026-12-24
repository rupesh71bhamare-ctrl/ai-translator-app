import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:unity_ads_plugin/unity_ads_plugin.dart';
import 'package:applovin_max/applovin_max.dart';
import 'package:http/http.dart' as http;

class WaterfallItem {
  final String network;
  final String placementId;
  final double floorEcpm;
  final int timeoutMs;

  WaterfallItem({
    required this.network,
    required this.placementId,
    required this.floorEcpm,
    this.timeoutMs = 4500,
  });

  factory WaterfallItem.fromJson(Map<String, dynamic> json) {
    return WaterfallItem(
      network: json['network'] as String,
      placementId: json['placement_id'] as String,
      floorEcpm: (json['floor_ecpm'] as num).toDouble(),
      timeoutMs: (json['timeout_ms'] as int?) ?? 4500,
    );
  }
}

abstract class AdNetworkAdapter {
  String get networkName;
  Future<void> initialize(Map<String, dynamic> config);
  Future<bool> loadInterstitial(String placementId, {Duration timeout});
  Future<void> showInterstitial({
    required Function(String network, double estimatedEcpm) onImpression,
    Function()? onDismissed,
    Function(String error)? onFailedToShow,
  });
  Future<bool> loadRewarded(String placementId, {Duration timeout});
  Future<void> showRewarded({
    required Function(String network, double estimatedEcpm) onImpression,
    required Function() onUserEarnedReward,
    Function()? onDismissed,
    Function(String error)? onFailedToShow,
  });
  Future<Widget?> loadBanner(String placementId, {Duration timeout});
}

class AdMobAdapter implements AdNetworkAdapter {
  @override
  String get networkName => 'admob';
  bool _isInitialized = false;
  InterstitialAd? _interstitialAd;
  RewardedAd? _rewardedAd;
  double _currentFloorEcpm = 0.0;

  void setFloorEcpm(double ecpm) => _currentFloorEcpm = ecpm;

  @override
  Future<void> initialize(Map<String, dynamic> config) async {
    if (_isInitialized) return;
    await MobileAds.instance.initialize();
    _isInitialized = true;
  }

  @override
  Future<bool> loadInterstitial(String placementId, {Duration timeout = const Duration(seconds: 4)}) async {
    if (!_isInitialized) await initialize({});
    final completer = Completer<bool>();
    _interstitialAd?.dispose();
    _interstitialAd = null;

    InterstitialAd.load(
      adUnitId: placementId,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) {
          _interstitialAd = ad;
          if (!completer.isCompleted) completer.complete(true);
        },
        onAdFailedToLoad: (_) {
          _interstitialAd = null;
          if (!completer.isCompleted) completer.complete(false);
        },
      ),
    );
    return completer.future.timeout(timeout, onTimeout: () {
      _interstitialAd?.dispose();
      _interstitialAd = null;
      return false;
    });
  }

  @override
  Future<void> showInterstitial({
    required Function(String network, double estimatedEcpm) onImpression,
    Function()? onDismissed,
    Function(String error)? onFailedToShow,
  }) async {
    if (_interstitialAd == null) {
      onFailedToShow?.call('Not ready');
      return;
    }
    _interstitialAd!.fullScreenContentCallback = FullScreenContentCallback(
      onAdShowedFullScreenContent: (ad) => onImpression(networkName, _currentFloorEcpm),
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        _interstitialAd = null;
        onDismissed?.call();
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        ad.dispose();
        _interstitialAd = null;
        onFailedToShow?.call(error.message);
      },
    );
    await _interstitialAd!.show();
  }

  @override
  Future<bool> loadRewarded(String placementId, {Duration timeout = const Duration(seconds: 4)}) async {
    if (!_isInitialized) await initialize({});
    final completer = Completer<bool>();
    _rewardedAd?.dispose();
    _rewardedAd = null;

    RewardedAd.load(
      adUnitId: placementId,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) {
          _rewardedAd = ad;
          if (!completer.isCompleted) completer.complete(true);
        },
        onAdFailedToLoad: (_) {
          _rewardedAd = null;
          if (!completer.isCompleted) completer.complete(false);
        },
      ),
    );
    return completer.future.timeout(timeout, onTimeout: () {
      _rewardedAd?.dispose();
      _rewardedAd = null;
      return false;
    });
  }

  @override
  Future<void> showRewarded({
    required Function(String network, double estimatedEcpm) onImpression,
    required Function() onUserEarnedReward,
    Function()? onDismissed,
    Function(String error)? onFailedToShow,
  }) async {
    if (_rewardedAd == null) {
      onFailedToShow?.call('Not ready');
      return;
    }
    _rewardedAd!.fullScreenContentCallback = FullScreenContentCallback(
      onAdShowedFullScreenContent: (ad) => onImpression(networkName, _currentFloorEcpm),
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        _rewardedAd = null;
        onDismissed?.call();
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        ad.dispose();
        _rewardedAd = null;
        onFailedToShow?.call(error.message);
      },
    );
    await _rewardedAd!.show(onUserEarnedReward: (_, __) => onUserEarnedReward());
  }

  @override
  Future<Widget?> loadBanner(String placementId, {Duration timeout = const Duration(seconds: 4)}) async {
    if (!_isInitialized) await initialize({});
    final completer = Completer<Widget?>();

    final banner = BannerAd(
      adUnitId: placementId,
      size: AdSize.banner,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (ad) {
          if (!completer.isCompleted) {
            completer.complete(SizedBox(
              width: AdSize.banner.width.toDouble(),
              height: AdSize.banner.height.toDouble(),
              child: AdWidget(ad: ad as BannerAd),
            ));
          }
        },
        onAdFailedToLoad: (ad, _) {
          ad.dispose();
          if (!completer.isCompleted) completer.complete(null);
        },
      ),
    );
    await banner.load();
    return completer.future.timeout(timeout, onTimeout: () {
      banner.dispose();
      return null;
    });
  }
}

class UnityAdapter implements AdNetworkAdapter {
  @override
  String get networkName => 'unity';
  bool _isInitialized = false;
  String? _loadedInterstitialId;
  String? _loadedRewardedId;
  double _currentFloorEcpm = 0.0;

  void setFloorEcpm(double ecpm) => _currentFloorEcpm = ecpm;

  @override
  Future<void> initialize(Map<String, dynamic> config) async {
    if (_isInitialized) return;
    final completer = Completer<void>();
    await UnityAds.init(
      gameId: config['game_id'] ?? '14851',
      testMode: config['test_mode'] ?? true,
      onComplete: () {
        _isInitialized = true;
        if (!completer.isCompleted) completer.complete();
      },
      onFailed: (_, __) {
        if (!completer.isCompleted) completer.complete();
      },
    );
    return completer.future.timeout(const Duration(seconds: 5), onTimeout: () {});
  }

  @override
  Future<bool> loadInterstitial(String placementId, {Duration timeout = const Duration(seconds: 4)}) async {
    if (!_isInitialized) await initialize({'test_mode': true});
    final completer = Completer<bool>();
    _loadedInterstitialId = null;

    UnityAds.load(
      placementId: placementId,
      onComplete: (id) {
        _loadedInterstitialId = id;
        if (!completer.isCompleted) completer.complete(true);
      },
      onFailed: (_, __, ___) {
        if (!completer.isCompleted) completer.complete(false);
      },
    );
    return completer.future.timeout(timeout, onTimeout: () => false);
  }

  @override
  Future<void> showInterstitial({
    required Function(String network, double estimatedEcpm) onImpression,
    Function()? onDismissed,
    Function(String error)? onFailedToShow,
  }) async {
    if (_loadedInterstitialId == null) {
      onFailedToShow?.call('Not ready');
      return;
    }
    final placement = _loadedInterstitialId!;
    _loadedInterstitialId = null;

    UnityAds.showVideoAd(
      placementId: placement,
      onStart: (_) => onImpression(networkName, _currentFloorEcpm),
      onComplete: (_) => onDismissed?.call(),
      onSkipped: (_) => onDismissed?.call(),
      onFailed: (_, __, msg) => onFailedToShow?.call(msg),
    );
  }

  @override
  Future<bool> loadRewarded(String placementId, {Duration timeout = const Duration(seconds: 4)}) async {
    if (!_isInitialized) await initialize({'test_mode': true});
    final completer = Completer<bool>();
    _loadedRewardedId = null;

    UnityAds.load(
      placementId: placementId,
      onComplete: (id) {
        _loadedRewardedId = id;
        if (!completer.isCompleted) completer.complete(true);
      },
      onFailed: (_, __, ___) {
        if (!completer.isCompleted) completer.complete(false);
      },
    );
    return completer.future.timeout(timeout, onTimeout: () => false);
  }

  @override
  Future<void> showRewarded({
    required Function(String network, double estimatedEcpm) onImpression,
    required Function() onUserEarnedReward,
    Function()? onDismissed,
    Function(String error)? onFailedToShow,
  }) async {
    if (_loadedRewardedId == null) {
      onFailedToShow?.call('Not ready');
      return;
    }
    final placement = _loadedRewardedId!;
    _loadedRewardedId = null;

    UnityAds.showVideoAd(
      placementId: placement,
      onStart: (_) => onImpression(networkName, _currentFloorEcpm),
      onComplete: (_) {
        onUserEarnedReward();
        onDismissed?.call();
      },
      onSkipped: (_) => onDismissed?.call(),
      onFailed: (_, __, msg) => onFailedToShow?.call(msg),
    );
  }

  @override
