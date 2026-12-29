class ApiPath {
  ApiPath._();

  /// Allow overriding base URL dynamically at runtime if needed
  static String? customBaseUrl;

  /// Returns the API base URL.
  static String get baseUrl {
    if (customBaseUrl != null && customBaseUrl!.isNotEmpty) {
      return customBaseUrl!;
    }
    return 'https://chashibhai-backend-production.up.railway.app/api/v1';
  }

  /// Returns origin (e.g. 'https://chashibhai-backend-production.up.railway.app')
  static String get serverOrigin {
    final uri = Uri.parse(baseUrl);
    return '${uri.scheme}://${uri.host}${uri.hasPort ? ':${uri.port}' : ''}';
  }

  // Upload endpoint
  static String get upload => '$baseUrl/upload';

  // Auth endpoints
  static String get loginOrRegister => '$baseUrl/auth/login-or-register';
  static String get login => '$baseUrl/auth/login';
  static String get register => '$baseUrl/auth/register';
  static String get logout => '$baseUrl/auth/logout';
  static String get me => '$baseUrl/users/me';
  static String get usersMe => '$baseUrl/users/me';
  static String get authMe => '$baseUrl/auth/me';
  static String get refresh => '$baseUrl/auth/refresh';
  static String get sendOtp => '$baseUrl/auth/send-otp';
  static String get verifyOtp => '$baseUrl/auth/verify-otp';
  static String get kycSubmit => '$baseUrl/auth/kyc/submit';

  // User & Profile
  static String get userProfile => '$baseUrl/users/profile';
  static String get updateProfile => '$baseUrl/users/profile';
  static String get usersProfile => '$baseUrl/users/profile';
  static String get usersBuyers => '$baseUrl/users/buyers';
  static String get usersFarmers => '$baseUrl/users/farmers';

  // Products
  static String get products => '$baseUrl/products';
  static String get myProducts => '$baseUrl/products/my';
  static String productById(String id) => '$baseUrl/products/$id';
  static String get productCategories => '$baseUrl/products/categories';

  // Demands
  static String get demands => '$baseUrl/demands';
  static String get myDemands => '$baseUrl/demands/my';
  static String demandById(String id) => '$baseUrl/demands/$id';
  static String demandOffer(String demandId) => '$baseUrl/demands/$demandId/offer';
  static String demandOffers(String demandId) => '$baseUrl/demands/$demandId/offers';
  static String acceptDemandOffer(String demandId, String offerId) =>
      '$baseUrl/demands/$demandId/offers/$offerId/accept';
  static String demandSelectSupplier(String demandId) =>
      '$baseUrl/demands/$demandId/select-supplier';
  static String demandConfirm(String demandId) =>
      '$baseUrl/demands/$demandId/confirm';

  // Bids & Auctions
  static String get bids => '$baseUrl/bids';
  static String get myBids => '$baseUrl/bids/my';
  static String bidsByProduct(String productId) => '$baseUrl/bids/product/$productId';
  static String productBidWinner(String productId) =>
      '$baseUrl/bids/product/${Uri.encodeComponent(productId)}/winner';
  static String auctionBids(String productId) =>
      '$baseUrl/auctions/${Uri.encodeComponent(productId)}/bids';
  static String cancelAuctionBid(String productId) =>
      '$baseUrl/auctions/${Uri.encodeComponent(productId)}/bids/cancel';
  static String closeAuction(String productId) =>
      '$baseUrl/auctions/${Uri.encodeComponent(productId)}/close';
  static String cancelAuction(String productId) =>
      '$baseUrl/auctions/${Uri.encodeComponent(productId)}/cancel';

  // Negotiations
  static String get negotiations => '$baseUrl/negotiations';
  static String get myNegotiations => '$baseUrl/negotiations/my';
  static String negotiationsByProduct(String productId) =>
      '$baseUrl/negotiations/product/${Uri.encodeComponent(productId)}';
  static String negotiationById(String id) =>
      '$baseUrl/negotiations/${Uri.encodeComponent(id)}';
  static String negotiationOffer(String id) =>
      '$baseUrl/negotiations/${Uri.encodeComponent(id)}/offer';
  static String acceptNegotiation(String id) =>
      '$baseUrl/negotiations/${Uri.encodeComponent(id)}/accept';
  static String rejectNegotiation(String id) =>
      '$baseUrl/negotiations/${Uri.encodeComponent(id)}/reject';

  // Groups
  static String get groups => '$baseUrl/groups';
  static String get myGroups => '$baseUrl/groups/my';
  static String groupById(String id) => '$baseUrl/groups/$id';
  static String joinGroup(String id) => '$baseUrl/groups/$id/join';
  static String leaveGroup(String id) => '$baseUrl/groups/$id/leave';
  static String groupMessages(String id) => '$baseUrl/groups/$id/messages';
  static String postDemandFromGroup(String id) => '$baseUrl/groups/$id/post-demand';

  // Notifications
  static String get notifications => '$baseUrl/notifications';
  static String markNotificationRead(String id) =>
      '$baseUrl/notifications/${Uri.encodeComponent(id)}/read';
  static String get registerFcmToken => '$baseUrl/notifications/fcm-token';
  static String get sendNotification => '$baseUrl/notifications/send';
  static String get sendTestNotification => '$baseUrl/notifications/send-test';

  // Reviews
  static String get reviews => '$baseUrl/reviews';
  static String get myReviews => '$baseUrl/reviews/my';
  static String reviewsByUser(String userId) => '$baseUrl/reviews/user/$userId';
  static String reviewsByOrder(String orderId) =>
      '$baseUrl/reviews/order/${Uri.encodeComponent(orderId)}';

  // Orders
  static String get orders => '$baseUrl/orders';
  static String myOrders({
    String status = 'all',
    int page = 1,
    int limit = 10,
  }) {
    final normalizedStatus =
        status.trim().isEmpty ? 'all' : status.trim().toLowerCase();
    final params = <String, String>{
      'status': normalizedStatus,
      'page': page.toString(),
      'limit': limit.toString(),
    };
    return Uri.parse('$orders/my').replace(queryParameters: params).toString();
  }
  static String orderById(String id) =>
      '$orders/${Uri.encodeComponent(id)}';
  static String placeOrder(String id) =>
      '$orders/${Uri.encodeComponent(id)}/place';
  static String dispatchOrder(String id) =>
      '$orders/${Uri.encodeComponent(id)}/dispatch';
  static String deliverOrder(String id) =>
      '$orders/${Uri.encodeComponent(id)}/deliver';
  static String confirmOrderDelivery(String id) =>
      '$orders/${Uri.encodeComponent(id)}/confirm-delivery';
  static String cancelOrder(String id) =>
      '$orders/${Uri.encodeComponent(id)}/cancel';
  static String rejectOrder(String id) =>
      '$orders/${Uri.encodeComponent(id)}/reject';
  static String disputeOrder(String id) =>
      '$orders/${Uri.encodeComponent(id)}/dispute';
  static String orderInvoice(String id) =>
      '$orders/${Uri.encodeComponent(id)}/invoice';

  // Wallet
  static String get wallet => '$baseUrl/wallet';
  static String get walletBalance => '$baseUrl/wallet/balance';
  static String get walletDeposit => '$baseUrl/wallet/deposit';
  static String get walletWithdraw => '$baseUrl/wallet/withdraw';
  static String get transactions => '$baseUrl/wallet/transactions';
  static String walletTransactions({
    String? type,
    int page = 1,
    int limit = 10,
  }) {
    final params = <String, String>{
      if (type != null && type.isNotEmpty && type.toLowerCase() != 'all')
        'type': type,
      'page': page.toString(),
      'limit': limit.toString(),
    };
    return Uri.parse(transactions).replace(queryParameters: params).toString();
  }
  static String get walletEscrow => '$baseUrl/wallet/escrow';
  static String walletEscrowById(String id) =>
      '$baseUrl/wallet/escrow/${Uri.encodeComponent(id)}';

  // Admin
  static String get adminDashboard => '$baseUrl/admin/dashboard';
  static String get adminUsers => '$baseUrl/admin/users';
  static String adminUserById(String id) => '$baseUrl/admin/users/$id';
  static String adminVerifyUser(String id) => '$baseUrl/admin/users/$id/verify';
  static String adminBanUser(String id) => '$baseUrl/admin/users/$id/ban';
  static String get adminWallets => '$baseUrl/admin/wallets';
  static String get adminWalletRequests => '$baseUrl/admin/wallet/requests';
  static String adminWalletRequestById(String id) =>
      '$baseUrl/admin/wallet/requests/${Uri.encodeComponent(id)}';
  static String adminVerifyWalletRequest(String id) =>
      '$baseUrl/admin/wallet/requests/${Uri.encodeComponent(id)}/verify';

  // Advertisements
  static String get advertisements => '$baseUrl/advertisements';
  static String get adminAdvertisements => '$baseUrl/advertisements/admin';
  static String advertisementById(String id) =>
      '$baseUrl/advertisements/${Uri.encodeComponent(id)}';
  static String advertisementBanner(String id) =>
      '$baseUrl/advertisements/${Uri.encodeComponent(id)}/banner';
}
