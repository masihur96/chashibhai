import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/models/models.dart';
import '../../../../core/utils/storage_service.dart';
import '../../../auth/presentation/state/auth_provider.dart';
import '../../../buyer/presentation/state/demand_provider.dart';
import '../../../buyer/presentation/state/product_provider.dart';
import '../../../buyer/presentation/views/product_details.dart';
import '../../../farmer/presentation/views/demand_details_screen.dart';
import '../../../farmer/presentation/views/product_detail_screen.dart';
import '../../data/models/advertisement_model.dart';
import '../providers/advertisement_provider.dart';

/// Role-aware navigation helper when a user taps an advertisement banner.
/// Resolves the latest advertisement details (`GET /api/v1/advertisements/{id}`)
/// and navigates to the linked Product or Demand detail screen.
class AdvertisementNavigationHelper {
  AdvertisementNavigationHelper._();

  static Future<void> openAdvertisement(
    BuildContext context,
    AdvertisementModel advertisement,
  ) async {
    final authProvider = context.read<AuthProvider>();
    final adProvider = context.read<AdvertisementProvider>();
    final productProvider = context.read<ProductProvider>();
    final demandProvider = context.read<DemandProvider>();

    String? token = authProvider.token;
    if (token == null || token.isEmpty) {
      try {
        token = await StorageService().getAccessToken();
      } catch (_) {}
    }

    if (!context.mounted) return;

    // Fetch latest ad details via GET /api/v1/advertisements/{id} if linked entity isn't embedded
    AdvertisementModel resolvedAd = advertisement;
    final needsAdDetails =
        (resolvedAd.type == AdvertisementType.product &&
            resolvedAd.product == null) ||
        (resolvedAd.type == AdvertisementType.demand &&
            resolvedAd.demand == null);

    bool loadingDialogShown = false;
    void showLoading() {
      if (loadingDialogShown || !context.mounted) return;
      loadingDialogShown = true;
      showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => const Center(
          child: Card(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: CircularProgressIndicator(),
            ),
          ),
        ),
      );
    }

    void dismissLoading() {
      if (!loadingDialogShown || !context.mounted) return;
      loadingDialogShown = false;
      Navigator.of(context, rootNavigator: true).pop();
    }

    try {
      if (resolvedAd.type == AdvertisementType.product) {
        Product? product = resolvedAd.product;
        String? targetId = resolvedAd.targetId;

        if (product == null && targetId != null) {
          for (final p in productProvider.products) {
            if (p.id == targetId) {
              product = p;
              break;
            }
          }
        }

        if (product == null) {
          showLoading();
          if (needsAdDetails && resolvedAd.id.isNotEmpty) {
            final fetchedAd = await adProvider.fetchAdvertisementById(
              id: resolvedAd.id,
              token: token,
            );
            if (fetchedAd != null) {
              resolvedAd = fetchedAd;
              product = fetchedAd.product;
              targetId = fetchedAd.targetId;
            }
          }

          if (product == null && targetId != null && targetId.isNotEmpty) {
            product = await productProvider.fetchProductById(
              id: targetId,
              token: token,
            );
          }
          dismissLoading();
        }

        if (!context.mounted) return;

        if (product == null) {
          _showSnackBar(
            context,
            'This promoted product is no longer available.',
          );
          return;
        }

        final currentUserId = authProvider.currentUser?.id;
        final isOwnerFarmer =
            currentUserId != null &&
            currentUserId.isNotEmpty &&
            product.farmerId == currentUserId;

        await Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => isOwnerFarmer
                ? ProductDetailScreen(
                    productId: product!.id,
                    initialProduct: product,
                  )
                : ProductDetailsScreen(product: product!),
          ),
        );
        return;
      }

      // Demand advertisement
      DemandPost? demand = resolvedAd.demand;
      String? targetId = resolvedAd.targetId;

      if (demand == null && targetId != null) {
        for (final d in demandProvider.demands) {
          if (d.id == targetId) {
            demand = d;
            break;
          }
        }
      }

      if (demand == null) {
        showLoading();
        if (needsAdDetails && resolvedAd.id.isNotEmpty) {
          final fetchedAd = await adProvider.fetchAdvertisementById(
            id: resolvedAd.id,
            token: token,
          );
          if (fetchedAd != null) {
            resolvedAd = fetchedAd;
            demand = fetchedAd.demand;
            targetId = fetchedAd.targetId;
          }
        }

        if (demand == null && targetId != null && targetId.isNotEmpty) {
          try {
            demand = await demandProvider.fetchDemandById(
              demandId: targetId,
              token: token,
            );
          } catch (_) {
            demand = null;
          }
        }
        dismissLoading();
      }

      if (!context.mounted) return;

      if (demand == null) {
        _showSnackBar(
          context,
          'This promoted demand is no longer available.',
        );
        return;
      }

      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => DemandDetailsScreen(demand: demand!),
        ),
      );
    } catch (e) {
      dismissLoading();
      if (context.mounted) {
        _showSnackBar(
          context,
          'Could not open advertisement: ${e.toString().replaceFirst('Exception: ', '')}',
        );
      }
    }
  }

  static void _showSnackBar(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }
}
