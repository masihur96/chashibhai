double _parseDouble(dynamic val, [double fallback = 0.0]) {
  if (val == null) return fallback;
  if (val is num) return val.toDouble();
  return double.tryParse(val.toString()) ?? fallback;
}

double? _parseNullableDouble(dynamic val) {
  if (val == null) return null;
  if (val is num) return val.toDouble();
  return double.tryParse(val.toString());
}

int _parseInt(dynamic val, [int fallback = 0]) {
  if (val == null) return fallback;
  if (val is num) return val.toInt();
  return int.tryParse(val.toString()) ?? fallback;
}

DateTime? _parseDateTime(dynamic val) {
  if (val == null) return null;
  final s = val.toString().trim();
  if (s.isEmpty) return null;
  return DateTime.tryParse(s)?.toLocal();
}

String? _firstNonEmptyString(List<dynamic> candidates) {
  for (final item in candidates) {
    if (item != null) {
      final str = item.toString().trim();
      if (str.isNotEmpty && str.toLowerCase() != 'null') {
        return str;
      }
    }
  }
  return null;
}

/// Represents a user's wallet returned from `GET /api/v1/admin/wallets`.
class AdminUserWalletModel {
  final String id;
  final String userId;
  final String userName;
  final String userPhone;
  final String? userEmail;
  final String userRole;
  final String? userAvatarUrl;
  final bool isUserVerified;
  final double availableBalance;
  final double lockedBalance;
  final double totalBalance;
  final double? totalDeposited;
  final double? totalWithdrawn;
  final String currency;
  final String status; // 'active' | 'frozen'
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const AdminUserWalletModel({
    required this.id,
    required this.userId,
    required this.userName,
    required this.userPhone,
    this.userEmail,
    required this.userRole,
    this.userAvatarUrl,
    this.isUserVerified = false,
    required this.availableBalance,
    this.lockedBalance = 0.0,
    double? totalBalance,
    this.totalDeposited,
    this.totalWithdrawn,
    this.currency = 'BDT',
    this.status = 'active',
    this.createdAt,
    this.updatedAt,
  }) : totalBalance = totalBalance ?? (availableBalance + lockedBalance);

  bool get isFrozen => status.toLowerCase() == 'frozen';

  factory AdminUserWalletModel.fromJson(Map<String, dynamic> json) {
    final userMap = json['user'] is Map<String, dynamic>
        ? json['user'] as Map<String, dynamic>
        : (json['owner'] is Map<String, dynamic>
              ? json['owner'] as Map<String, dynamic>
              : const <String, dynamic>{});

    final available =
        _parseNullableDouble(
          json['availableBalance'] ??
              json['available_balance'] ??
              json['balance'] ??
              json['walletBalance'] ??
              json['wallet_balance'],
        ) ??
        0.0;
    final locked =
        _parseNullableDouble(
          json['lockedBalance'] ??
              json['locked_balance'] ??
              json['escrowBalance'] ??
              json['escrow_balance'] ??
              json['locked'],
        ) ??
        0.0;
    final total =
        _parseNullableDouble(
          json['totalBalance'] ?? json['total_balance'],
        ) ??
        (available + locked);

    final isFrozenFlag =
        json['isFrozen'] == true || json['is_frozen'] == true;
    final rawStatus =
        _firstNonEmptyString([
          json['status'],
          json['walletStatus'],
          json['wallet_status'],
        ])?.toLowerCase() ??
        (isFrozenFlag ? 'frozen' : 'active');

    return AdminUserWalletModel(
      id:
          _firstNonEmptyString([
            json['id'],
            json['_id'],
            json['walletId'],
            json['wallet_id'],
          ]) ??
          '',
      userId:
          _firstNonEmptyString([
            json['userId'],
            json['user_id'],
            userMap['id'],
            userMap['_id'],
          ]) ??
          '',
      userName:
          _firstNonEmptyString([
            json['userName'],
            json['user_name'],
            userMap['name'],
            userMap['fullName'],
            userMap['full_name'],
          ]) ??
          'User',
      userPhone:
          _firstNonEmptyString([
            json['userPhone'],
            json['user_phone'],
            json['phone'],
            userMap['phone'],
            userMap['phoneNumber'],
            userMap['mobile'],
          ]) ??
          '',
      userEmail: _firstNonEmptyString([
        json['userEmail'],
        json['user_email'],
        json['email'],
        userMap['email'],
      ]),
      userRole:
          _firstNonEmptyString([
            json['userRole'],
            json['user_role'],
            json['role'],
            userMap['role'],
          ])?.toLowerCase() ??
          'user',
      userAvatarUrl: _firstNonEmptyString([
        json['avatarUrl'],
        json['avatar_url'],
        userMap['avatarUrl'],
        userMap['avatar_url'],
        userMap['avatar'],
      ]),
      isUserVerified:
          json['isVerified'] == true ||
          json['is_verified'] == true ||
          userMap['isVerified'] == true ||
          userMap['is_verified'] == true,
      availableBalance: available,
      lockedBalance: locked,
      totalBalance: total,
      totalDeposited: _parseNullableDouble(
        json['totalDeposited'] ??
            json['total_deposited'] ??
            json['totalDeposits'],
      ),
      totalWithdrawn: _parseNullableDouble(
        json['totalWithdrawn'] ??
            json['total_withdrawn'] ??
            json['totalWithdrawals'],
      ),
      currency:
          _firstNonEmptyString([json['currency']]) ?? 'BDT',
      status: rawStatus,
      createdAt: _parseDateTime(json['createdAt'] ?? json['created_at']),
      updatedAt: _parseDateTime(json['updatedAt'] ?? json['updated_at']),
    );
  }
}

/// Aggregate wallet totals from `GET /api/v1/admin/wallets`.
class AdminWalletsSummaryModel {
  final int totalWallets;
  final double totalAvailableBalance;
  final double totalLockedBalance;
  final double totalBalance;
  final int activeCount;
  final int frozenCount;

  const AdminWalletsSummaryModel({
    this.totalWallets = 0,
    this.totalAvailableBalance = 0.0,
    this.totalLockedBalance = 0.0,
    this.totalBalance = 0.0,
    this.activeCount = 0,
    this.frozenCount = 0,
  });

  factory AdminWalletsSummaryModel.fromJson(
    Map<String, dynamic> json, {
    List<AdminUserWalletModel> fallbackWallets = const [],
    int? fallbackTotal,
  }) {
    final available =
        _parseNullableDouble(
          json['totalAvailableBalance'] ??
              json['total_available_balance'] ??
              json['totalAvailable'] ??
              json['availableBalance'],
        ) ??
        fallbackWallets.fold<double>(
          0.0,
          (sum, w) => sum + w.availableBalance,
        );
    final locked =
        _parseNullableDouble(
          json['totalLockedBalance'] ??
              json['total_locked_balance'] ??
              json['totalEscrowBalance'] ??
              json['totalEscrow'] ??
              json['totalLocked'] ??
              json['lockedBalance'],
        ) ??
        fallbackWallets.fold<double>(
          0.0,
          (sum, w) => sum + w.lockedBalance,
        );
    final totalBal =
        _parseNullableDouble(
          json['totalBalance'] ??
              json['total_balance'] ??
              json['grandTotal'],
        ) ??
        (available + locked);

    return AdminWalletsSummaryModel(
      totalWallets: _parseInt(
        json['totalWallets'] ??
            json['total_wallets'] ??
            json['count'] ??
            fallbackTotal,
        fallbackWallets.length,
      ),
      totalAvailableBalance: available,
      totalLockedBalance: locked,
      totalBalance: totalBal,
      activeCount: _parseInt(
        json['activeCount'] ?? json['activeWallets'] ?? json['active'],
        fallbackWallets.where((w) => !w.isFrozen).length,
      ),
      frozenCount: _parseInt(
        json['frozenCount'] ?? json['frozenWallets'] ?? json['frozen'],
        fallbackWallets.where((w) => w.isFrozen).length,
      ),
    );
  }
}

/// Paginated response wrapper for `GET /api/v1/admin/wallets`.
class AdminWalletsResponseModel {
  final List<AdminUserWalletModel> wallets;
  final AdminWalletsSummaryModel summary;
  final int total;
  final int page;
  final int limit;
  final int totalPages;

  const AdminWalletsResponseModel({
    required this.wallets,
    required this.summary,
    this.total = 0,
    this.page = 1,
    this.limit = 20,
    this.totalPages = 1,
  });

  factory AdminWalletsResponseModel.fromJson(
    dynamic json, {
    int page = 1,
    int limit = 20,
  }) {
    var walletList = <AdminUserWalletModel>[];
    var totalCount = 0;
    var curPage = page;
    var pageLimit = limit;
    var pages = 1;
    Map<String, dynamic> summaryMap = const {};

    if (json is Map<String, dynamic>) {
      dynamic rawList = json['data'] ?? json['wallets'] ?? json['items'];
      Map<String, dynamic>? nestedContainer;
      if (rawList is Map<String, dynamic>) {
        nestedContainer = rawList;
        rawList =
            rawList['wallets'] ??
            rawList['items'] ??
            rawList['data'] ??
            rawList['rows'];
      }

      if (rawList is List) {
        walletList = rawList
            .whereType<Map<String, dynamic>>()
            .map(AdminUserWalletModel.fromJson)
            .toList();
      }

      final meta =
          json['meta'] ??
          json['pagination'] ??
          nestedContainer?['meta'] ??
          nestedContainer?['pagination'];
      if (meta is Map<String, dynamic>) {
        totalCount = _parseInt(
          meta['total'] ?? meta['totalCount'],
          walletList.length,
        );
        curPage = _parseInt(meta['page'] ?? meta['currentPage'], page);
        pageLimit = _parseInt(meta['limit'] ?? meta['pageSize'], limit);
        pages = _parseInt(
          meta['totalPages'] ?? meta['pageCount'],
          pageLimit > 0 ? (totalCount / pageLimit).ceil().clamp(1, 9999) : 1,
        );
      } else {
        totalCount = _parseInt(
          json['total'] ?? nestedContainer?['total'],
          walletList.length,
        );
        pages = pageLimit > 0
            ? (totalCount / pageLimit).ceil().clamp(1, 9999)
            : 1;
      }

      final rawSummary =
          json['summary'] ??
          json['totals'] ??
          nestedContainer?['summary'] ??
          nestedContainer?['totals'];
      if (rawSummary is Map<String, dynamic>) {
        summaryMap = rawSummary;
      }
    } else if (json is List) {
      walletList = json
          .whereType<Map<String, dynamic>>()
          .map(AdminUserWalletModel.fromJson)
          .toList();
      totalCount = walletList.length;
      pages = pageLimit > 0
          ? (totalCount / pageLimit).ceil().clamp(1, 9999)
          : 1;
    }

    return AdminWalletsResponseModel(
      wallets: walletList,
      summary: AdminWalletsSummaryModel.fromJson(
        summaryMap,
        fallbackWallets: walletList,
        fallbackTotal: totalCount,
      ),
      total: totalCount,
      page: curPage,
      limit: pageLimit,
      totalPages: pages,
    );
  }
}

/// Represents a deposit or withdrawal request from `/api/v1/admin/wallet/requests`.
class AdminWalletRequestModel {
  final String id;
  final String userId;
  final String? walletId;
  final String userName;
  final String userPhone;
  final String? userEmail;
  final String userRole;
  final String type; // 'deposit' | 'withdrawal'
  final String status; // 'pending' | 'approved' | 'rejected'
  final double amount;
  final String paymentMethod;
  final String? accountNumber;
  final String? transactionId;
  final String? referenceId;
  final String? userNote;
  final String? adminNote;
  final String? verifiedBy;
  final DateTime? verifiedAt;
  final double? balanceBefore;
  final double? balanceAfter;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const AdminWalletRequestModel({
    required this.id,
    required this.userId,
    this.walletId,
    required this.userName,
    required this.userPhone,
    this.userEmail,
    this.userRole = 'user',
    required this.type,
    required this.status,
    required this.amount,
    this.paymentMethod = 'Unknown',
    this.accountNumber,
    this.transactionId,
    this.referenceId,
    this.userNote,
    this.adminNote,
    this.verifiedBy,
    this.verifiedAt,
    this.balanceBefore,
    this.balanceAfter,
    this.createdAt,
    this.updatedAt,
  });

  bool get isPending => status.toLowerCase() == 'pending';
  bool get isApproved => status.toLowerCase() == 'approved';
  bool get isRejected => status.toLowerCase() == 'rejected';
  bool get isDeposit => type.toLowerCase().contains('deposit');
  bool get isWithdrawal => !isDeposit;

  factory AdminWalletRequestModel.fromJson(Map<String, dynamic> json) {
    final userMap = json['user'] is Map<String, dynamic>
        ? json['user'] as Map<String, dynamic>
        : const <String, dynamic>{};
    final walletMap = json['wallet'] is Map<String, dynamic>
        ? json['wallet'] as Map<String, dynamic>
        : const <String, dynamic>{};
    final verifierMap = json['verifier'] is Map<String, dynamic>
        ? json['verifier'] as Map<String, dynamic>
        : (json['verifiedByUser'] is Map<String, dynamic>
              ? json['verifiedByUser'] as Map<String, dynamic>
              : const <String, dynamic>{});

    final rawType =
        _firstNonEmptyString([
          json['type'],
          json['requestType'],
          json['request_type'],
          json['transactionType'],
          json['transaction_type'],
        ])?.toLowerCase() ??
        'deposit';

    final normalizedType = rawType.contains('withdraw')
        ? 'withdrawal'
        : 'deposit';

    final rawStatus =
        _firstNonEmptyString([
          json['status'],
          json['requestStatus'],
          json['request_status'],
        ])?.toLowerCase() ??
        'pending';

    return AdminWalletRequestModel(
      id:
          _firstNonEmptyString([
            json['id'],
            json['_id'],
            json['requestId'],
            json['request_id'],
          ]) ??
          '',
      userId:
          _firstNonEmptyString([
            json['userId'],
            json['user_id'],
            userMap['id'],
            userMap['_id'],
            walletMap['userId'],
            walletMap['user_id'],
          ]) ??
          '',
      walletId: _firstNonEmptyString([
        json['walletId'],
        json['wallet_id'],
        walletMap['id'],
        walletMap['_id'],
      ]),
      userName:
          _firstNonEmptyString([
            json['userName'],
            json['user_name'],
            userMap['name'],
            userMap['fullName'],
            userMap['full_name'],
          ]) ??
          'User',
      userPhone:
          _firstNonEmptyString([
            json['userPhone'],
            json['user_phone'],
            userMap['phone'],
            userMap['phoneNumber'],
            userMap['mobile'],
          ]) ??
          '',
      userEmail: _firstNonEmptyString([
        json['userEmail'],
        json['user_email'],
        userMap['email'],
      ]),
      userRole:
          _firstNonEmptyString([
            json['userRole'],
            json['user_role'],
            userMap['role'],
          ])?.toLowerCase() ??
          'user',
      type: normalizedType,
      status: rawStatus,
      amount: _parseDouble(json['amount']),
      paymentMethod:
          _firstNonEmptyString([
            json['paymentMethod'],
            json['payment_method'],
            json['method'],
            json['provider'],
          ]) ??
          'N/A',
      accountNumber: _firstNonEmptyString([
        json['accountNumber'],
        json['account_number'],
        json['senderNumber'],
        json['sender_number'],
        json['recipientNumber'],
        json['recipient_number'],
        json['accountNo'],
      ]),
      transactionId: _firstNonEmptyString([
        json['transactionId'],
        json['transaction_id'],
        json['trxId'],
        json['txId'],
        json['externalTransactionId'],
        json['external_transaction_id'],
      ]),
      referenceId: _firstNonEmptyString([
        json['referenceId'],
        json['reference_id'],
        json['refId'],
      ]),
      userNote: _firstNonEmptyString([
        json['note'],
        json['userNote'],
        json['user_note'],
        json['description'],
      ]),
      adminNote: _firstNonEmptyString([
        json['adminNote'],
        json['admin_note'],
        json['verificationNote'],
        json['verification_note'],
        json['reason'],
      ]),
      verifiedBy: _firstNonEmptyString([
        verifierMap['name'],
        json['verifiedByName'],
        json['verifiedBy'],
        json['verified_by'],
        json['reviewedBy'],
      ]),
      verifiedAt: _parseDateTime(
        json['verifiedAt'] ??
            json['verified_at'] ??
            json['reviewedAt'] ??
            json['processedAt'],
      ),
      balanceBefore: _parseNullableDouble(
        json['balanceBefore'] ?? json['balance_before'],
      ),
      balanceAfter: _parseNullableDouble(
        json['balanceAfter'] ?? json['balance_after'],
      ),
      createdAt: _parseDateTime(json['createdAt'] ?? json['created_at']),
      updatedAt: _parseDateTime(json['updatedAt'] ?? json['updated_at']),
    );
  }

  AdminWalletRequestModel copyWith({
    String? status,
    String? transactionId,
    String? adminNote,
    String? verifiedBy,
    DateTime? verifiedAt,
    double? balanceBefore,
    double? balanceAfter,
    DateTime? updatedAt,
  }) {
    return AdminWalletRequestModel(
      id: id,
      userId: userId,
      walletId: walletId,
      userName: userName,
      userPhone: userPhone,
      userEmail: userEmail,
      userRole: userRole,
      type: type,
      status: status ?? this.status,
      amount: amount,
      paymentMethod: paymentMethod,
      accountNumber: accountNumber,
      transactionId: transactionId ?? this.transactionId,
      referenceId: referenceId,
      userNote: userNote,
      adminNote: adminNote ?? this.adminNote,
      verifiedBy: verifiedBy ?? this.verifiedBy,
      verifiedAt: verifiedAt ?? this.verifiedAt,
      balanceBefore: balanceBefore ?? this.balanceBefore,
      balanceAfter: balanceAfter ?? this.balanceAfter,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

/// Paginated response wrapper for `GET /api/v1/admin/wallet/requests`.
class AdminWalletRequestsResponseModel {
  final List<AdminWalletRequestModel> requests;
  final int total;
  final int page;
  final int limit;
  final int totalPages;
  final int pendingCount;

  const AdminWalletRequestsResponseModel({
    required this.requests,
    this.total = 0,
    this.page = 1,
    this.limit = 20,
    this.totalPages = 1,
    this.pendingCount = 0,
  });

  factory AdminWalletRequestsResponseModel.fromJson(
    dynamic json, {
    int page = 1,
    int limit = 20,
  }) {
    var list = <AdminWalletRequestModel>[];
    var totalCount = 0;
    var curPage = page;
    var pageLimit = limit;
    var pages = 1;
    int? serverPendingCount;

    if (json is Map<String, dynamic>) {
      dynamic rawList = json['data'] ?? json['requests'] ?? json['items'];
      Map<String, dynamic>? nestedContainer;
      if (rawList is Map<String, dynamic>) {
        nestedContainer = rawList;
        rawList =
            rawList['requests'] ??
            rawList['items'] ??
            rawList['data'] ??
            rawList['rows'];
      }

      if (rawList is List) {
        list = rawList
            .whereType<Map<String, dynamic>>()
            .map(AdminWalletRequestModel.fromJson)
            .toList();
      }

      final meta =
          json['meta'] ??
          json['pagination'] ??
          nestedContainer?['meta'] ??
          nestedContainer?['pagination'];
      if (meta is Map<String, dynamic>) {
        totalCount = _parseInt(
          meta['total'] ?? meta['totalCount'],
          list.length,
        );
        curPage = _parseInt(meta['page'] ?? meta['currentPage'], page);
        pageLimit = _parseInt(meta['limit'] ?? meta['pageSize'], limit);
        pages = _parseInt(
          meta['totalPages'] ?? meta['pageCount'],
          pageLimit > 0 ? (totalCount / pageLimit).ceil().clamp(1, 9999) : 1,
        );
      } else {
        totalCount = _parseInt(
          json['total'] ?? nestedContainer?['total'],
          list.length,
        );
        pages = pageLimit > 0
            ? (totalCount / pageLimit).ceil().clamp(1, 9999)
            : 1;
      }

      final rawPending =
          json['pendingCount'] ??
          nestedContainer?['pendingCount'] ??
          (json['summary'] is Map ? json['summary']['pending'] : null);
      if (rawPending != null) {
        serverPendingCount = _parseInt(rawPending);
      }
    } else if (json is List) {
      list = json
          .whereType<Map<String, dynamic>>()
          .map(AdminWalletRequestModel.fromJson)
          .toList();
      totalCount = list.length;
      pages = pageLimit > 0
          ? (totalCount / pageLimit).ceil().clamp(1, 9999)
          : 1;
    }

    return AdminWalletRequestsResponseModel(
      requests: list,
      total: totalCount,
      page: curPage,
      limit: pageLimit,
      totalPages: pages,
      pendingCount:
          serverPendingCount ?? list.where((r) => r.isPending).length,
    );
  }
}
