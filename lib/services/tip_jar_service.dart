import 'package:flutter/services.dart';

import '../models/tip_tier.dart';
import 'platform_channels.dart';

enum TipPurchaseStatus {
  succeeded,
  cancelled,
  unavailable,
  failed,
}

class TipPurchaseResult {
  const TipPurchaseResult({
    required this.status,
    required this.message,
  });

  final TipPurchaseStatus status;
  final String message;
}

/// StoreKit 2 (iOS) and Google Play Billing (Android) consumable Tip Jar service.
/// Strictly opt-in inside Settings — never nags or interrupts night soothing.
abstract class TipJarService {
  Future<Map<String, String>> fetchLocalizedPrices(List<TipTier> tiers);
  Future<TipPurchaseResult> purchaseTip(TipTier tier);
}

class NativeTipJarService implements TipJarService {
  NativeTipJarService({MethodChannel? channel})
      : _channel = channel ?? const MethodChannel(ShushBabyChannels.tipJar);

  final MethodChannel _channel;

  @override
  Future<Map<String, String>> fetchLocalizedPrices(List<TipTier> tiers) async {
    try {
      final raw = await _channel.invokeMapMethod<String, String>(
        'fetchProducts',
        {'productIds': tiers.map((t) => t.productId).toList()},
      );
      if (raw != null && raw.isNotEmpty) return raw;
    } on MissingPluginException {
      // Offline or test environment: fall back cleanly to default prices.
    }
    return {for (final t in tiers) t.productId: t.fallbackPrice};
  }

  @override
  Future<TipPurchaseResult> purchaseTip(TipTier tier) async {
    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>(
        'purchaseTip',
        {'productId': tier.productId},
      );
      final statusStr = raw?['status'] as String?;
      switch (statusStr) {
        case 'succeeded':
          return const TipPurchaseResult(
            status: TipPurchaseStatus.succeeded,
            message: 'Thank you so much for supporting ShushBaby!',
          );
        case 'cancelled':
          return const TipPurchaseResult(
            status: TipPurchaseStatus.cancelled,
            message: 'Tip cancelled — ShushBaby is always 100% free.',
          );
        default:
          return TipPurchaseResult(
            status: TipPurchaseStatus.unavailable,
            message: (raw?['message'] as String?) ??
                'Store checkout is unavailable while offline.',
          );
      }
    } on MissingPluginException {
      return const TipPurchaseResult(
        status: TipPurchaseStatus.unavailable,
        message: 'Tip Jar connects via App Store / Google Play on mobile devices.',
      );
    } on PlatformException catch (e) {
      return TipPurchaseResult(
        status: TipPurchaseStatus.failed,
        message: e.message ?? 'Could not complete tip purchase.',
      );
    }
  }
}
