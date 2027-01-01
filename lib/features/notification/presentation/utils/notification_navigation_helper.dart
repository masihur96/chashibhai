import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/models/models.dart';
import '../../../../core/utils/router.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../buyer/presentation/state/demand_provider.dart';
import '../../../buyer/presentation/state/product_provider.dart';
import '../../../buyer/presentation/views/demand_offers_screen.dart';
import '../../../buyer/presentation/views/negotiation_details_screen.dart';
import '../../../buyer/presentation/views/product_details.dart';
import '../../../farmer/presentation/views/demand_details_screen.dart';
import '../../../farmer/presentation/views/product_detail_screen.dart';
import '../../../group/presentation/views/group_detail_screen.dart';
import '../../../order/presentation/views/order_details_screen.dart';
import '../../../wallet/presentation/state/order_provider.dart';
import '../../../wallet/presentation/views/escrow_detail_screen.dart';
import '../../../wallet/presentation/views/wallet_screen.dart';
import '../views/notification_screen.dart';

class NotificationNavigationHelper {
  NotificationNavigationHelper._();

  static bool canNavigate(
    Map<String, dynamic>? metadata, {
    NotificationType? type,
  }) {
    if (metadata == null || metadata.isEmpty) {
      return type == NotificationType.payment;
    }
    final path = metadata['path']?.toString().trim().toLowerCase() ?? '';
    return _extractId(metadata, ['orderId', 'order_id']) != null ||
        _extractId(metadata, ['escrowId', 'escrow_id']) != null ||
        _extractId(metadata, ['negotiationId', 'negotiation_id']) != null ||
        _extractId(metadata, ['demandId', 'demand_id']) != null ||
        _extractId(metadata, ['productId', 'product_id', 'supplyId']) != null ||
        _extractId(metadata, ['groupId', 'group_id']) != null ||
        path.isNotEmpty ||
        type == NotificationType.payment;
  }

  static String? _extractId(Map<String, dynamic> data, List<String> keys) {
    for (final key in keys) {
      final val = data[key]?.toString().trim();
      if (val != null && val.isNotEmpty) return val;
    }
    return null;
  }

  static Future<void> handlePayload(
    Map<String, dynamic> data, {
    BuildContext? context,
    NotificationType? type,
  }) async {
    final navState = AppRouter.navigatorKey.currentState;
    final resolvedContext = context ?? AppRouter.currentContext;
    if (resolvedContext == null && navState == null) return;

    final path = data['path']?.toString().trim().toLowerCase() ?? '';
    final uuid = data['uuid']?.toString().trim();
    final rawType = data['type']?.toString().toLowerCase() ?? '';

    if (path.startsWith('/wallet') ||
        rawType.contains('wallet') ||
        rawType == 'payment' ||
        type == NotificationType.payment) {
      final reqAmtRaw = data['requiredAmount'] ?? data['required_amount'];
      final reqAmt = reqAmtRaw is num
          ? reqAmtRaw.toDouble()
          : double.tryParse(reqAmtRaw?.toString() ?? '');
      await _pushPage(
        context: context,
        page: WalletScreen(requiredAmount: reqAmt),
      );
      return;
    }

    final orderId = _extractId(data, ['orderId', 'order_id']) ??
        (path.startsWith('/order') ? uuid : null);
    if (orderId != null) {
      Order? cached;
      if (resolvedContext != null) {
        try {
          final orders = resolvedContext.read<OrderProvider>().orders;
          for (final o in orders) {
            if (o.id == orderId) {
              cached = o;
              break;
            }
          }
        } catch (_) {}
      }
      final order = cached ??
          Order(
            id: orderId,
            buyerId: '',
            farmerId: '',
            finalPrice: 0,
            quantity: 0,
            commission: 0,
            status: OrderStatus.confirmed,
          );
      await _pushPage(
        context: context,
        page: OrderDetailsScreen(order: order),
      );
      return;
    }

    final escrowId = _extractId(data, ['escrowId', 'escrow_id']) ??
        (path.startsWith('/escrow') ? uuid : null);
    if (escrowId != null) {
      await _pushPage(
        context: context,
        page: EscrowDetailScreen(escrowId: escrowId),
      );
      return;
    }

    final negotiationId =
        _extractId(data, ['negotiationId', 'negotiation_id']) ??
            (path.startsWith('/negotiation') ? uuid : null);
    if (negotiationId != null) {
      await _pushPage(
        context: context,
        page: NegotiationDetailsScreen(negotiationId: negotiationId),
      );
      return;
    }

    final demandId = _extractId(data, ['demandId', 'demand_id']) ??
        (path.startsWith('/demand') ? uuid : null);
    if (demandId != null) {
      DemandPost? cachedDemand;
      UserRole? userRole;
      if (resolvedContext != null) {
        try {
          userRole = resolvedContext.read<AuthProvider>().currentUser?.role;
        } catch (_) {}
        try {
          final demands = resolvedContext.read<DemandProvider>().demands;
          for (final d in demands) {
            if (d.id == demandId) {
              cachedDemand = d;
              break;
            }
          }
        } catch (_) {}
      }
      if (userRole == UserRole.farmer && cachedDemand != null) {
        await _pushPage(
          context: context,
          page: DemandDetailsScreen(demand: cachedDemand),
        );
      } else {
        await _pushPage(
          context: context,
          page: DemandOffersScreen(demandId: demandId, demand: cachedDemand),
        );
      }
      return;
    }

    final productId =
        _extractId(data, ['productId', 'product_id', 'supplyId']) ??
            (path.startsWith('/product') ? uuid : null);
    if (productId != null) {
      Product? cachedProduct;
      UserRole? userRole;
      if (resolvedContext != null) {
        try {
          userRole = resolvedContext.read<AuthProvider>().currentUser?.role;
        } catch (_) {}
        try {
          final products = resolvedContext.read<ProductProvider>().products;
          for (final p in products) {
            if (p.id == productId) {
              cachedProduct = p;
              break;
            }
          }
        } catch (_) {}
      }
      if (userRole != UserRole.farmer && cachedProduct != null) {
        await _pushPage(
          context: context,
          page: ProductDetailsScreen(product: cachedProduct),
        );
      } else {
        await _pushPage(
          context: context,
          page: ProductDetailScreen(
            productId: productId,
            initialProduct: cachedProduct,
          ),
        );
      }
      return;
    }

    final groupId = _extractId(data, ['groupId', 'group_id']) ??
        (path.startsWith('/group') ? uuid : null);
    if (groupId != null) {
      await _pushPage(
        context: context,
        page: GroupDetailScreen(groupId: groupId),
      );
      return;
    }

    if (path.startsWith('/notification')) {
      await _pushPage(context: context, page: const NotificationScreen());
      return;
    }

    if (path == '/home' || path == '/') {
      if (context != null && context.mounted) {
        Navigator.of(context).popUntil((route) => route.isFirst);
      } else {
        navState?.popUntil((route) => route.isFirst);
      }
    }
  }

  static Future<void> _pushPage({
    required Widget page,
    BuildContext? context,
  }) async {
    if (context != null && context.mounted) {
      await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => page),
      );
      return;
    }
    final nav = AppRouter.navigatorKey.currentState;
    if (nav != null) {
      await nav.push(MaterialPageRoute(builder: (_) => page));
    }
  }
}
