/// Optional, non-intrusive Tip Jar tiers backed by StoreKit 2 (iOS) and
/// Google Play Billing (Android). All app features remain 100% free.
class TipTier {
  const TipTier({
    required this.productId,
    required this.title,
    required this.subtitle,
    required this.fallbackPrice,
  });

  final String productId;
  final String title;
  final String subtitle;
  final String fallbackPrice;

  static const List<TipTier> defaults = [
    TipTier(
      productId: 'shushbaby_tip_espresso',
      title: 'Espresso',
      subtitle: 'Fuel a late-night bug fix',
      fallbackPrice: '\$1.99',
    ),
    TipTier(
      productId: 'shushbaby_tip_latte',
      title: 'Latte',
      subtitle: 'Keep ShushBaby ad-free forever',
      fallbackPrice: '\$4.99',
    ),
    TipTier(
      productId: 'shushbaby_tip_sleep',
      title: 'Full Night\'s Sleep',
      subtitle: 'Support an independent parent dev',
      fallbackPrice: '\$9.99',
    ),
  ];
}
