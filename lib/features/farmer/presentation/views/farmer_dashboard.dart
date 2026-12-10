import 'package:flutter/material.dart';

import '../../../../core/presentation/views/unified_marketplace_screen.dart';

/// Farmer / Seller entry point — renders the unified single-screen Marketplace
/// View showing all Demands, Products, and Buying Groups.
class FarmerDashboard extends StatelessWidget {
  const FarmerDashboard({super.key});

  @override
  Widget build(BuildContext context) {
    return const UnifiedMarketplaceScreen();
  }
}
