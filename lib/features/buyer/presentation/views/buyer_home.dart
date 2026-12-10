import 'package:flutter/material.dart';

import '../../../../core/presentation/views/unified_marketplace_screen.dart';

/// Buyer entry point — renders the unified single-screen Marketplace View
/// showing all Demands, Products, and Buying Groups.
class BuyerHomeScreen extends StatelessWidget {
  const BuyerHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const UnifiedMarketplaceScreen();
  }
}
