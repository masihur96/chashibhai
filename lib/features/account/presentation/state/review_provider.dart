import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/models/models.dart';
import '../../../../core/utils/storage_service.dart';
import '../../../../services/notification_service.dart';
import '../../../order/data/datasources/review_remote_data_source.dart';
import '../../../order/data/models/create_review_request_model.dart';
import '../../../order/data/repositories/review_repository_impl.dart';
import '../../../order/domain/repositories/review_repository.dart';
import '../../../order/domain/usecases/get_order_reviews_usecase.dart';

class ReviewProvider with ChangeNotifier {
  final ReviewRepository _reviewRepository;
  final GetOrderReviewsUseCase _getOrderReviewsUseCase;
  final HttpClient _client;
  final List<Review> _reviews = [];
  final Map<String, ReviewUserSummary> _userSummaries = {};

  bool _isSubmitting = false;
  String? _submitError;

  bool _isLoadingReviews = false;
  String? _reviewsError;

  List<Review> _orderReviews = [];
  bool _isLoadingOrderReviews = false;
  String? _orderReviewsError;
  String? _lastLoadedOrderId;

  /// Default fallback token provided from cURL specification
  static const String defaultFallbackToken =
      ReviewRemoteDataSourceImpl.defaultFallbackToken;

  /// Default order reviews token provided from cURL specification
  static const String defaultOrderReviewsToken =
      ReviewRemoteDataSourceImpl.defaultOrderReviewsToken;

  ReviewProvider({
    HttpClient? client,
    ReviewRepository? repository,
    GetOrderReviewsUseCase? getOrderReviewsUseCase,
  })  : _client = client ?? HttpClient(),
        _reviewRepository = repository ??
            ReviewRepositoryImpl(
              remoteDataSource: ReviewRemoteDataSourceImpl(
                client: client,
              ),
            ),
        _getOrderReviewsUseCase = getOrderReviewsUseCase ??
            GetOrderReviewsUseCase(
              repository ??
                  ReviewRepositoryImpl(
                    remoteDataSource: ReviewRemoteDataSourceImpl(
                      client: client,
                    ),
                  ),
            ) {
    _client.connectionTimeout = const Duration(seconds: 15);
  }

  List<Review> get reviews => List.unmodifiable(_reviews);
  bool get isSubmitting => _isSubmitting;
  String? get submitError => _submitError;
  bool get isLoadingReviews => _isLoadingReviews;
  String? get reviewsError => _reviewsError;
  List<Review> get orderReviews => List.unmodifiable(_orderReviews);
  bool get isLoadingOrderReviews => _isLoadingOrderReviews;
  String? get orderReviewsError => _orderReviewsError;
  String? get lastLoadedOrderId => _lastLoadedOrderId;
  ReviewRepository get reviewRepository => _reviewRepository;

  ReviewUserSummary? getUserSummary(String userId) => _userSummaries[userId];

  List<Review> getReviewsForUser(String userId) {
    return _reviews.where((r) => r.revieweeId == userId).toList();
  }

  double getAverageRating(String userId) {
    final userReviews = getReviewsForUser(userId);
    if (userReviews.isEmpty) return 0.0;

    double total = 0.0;
    for (var r in userReviews) {
      total += r.rating;
    }
    return total / userReviews.length;
  }

  bool hasReviewedOrder(String orderId, String reviewerId) {
    return _reviews.any((r) => r.orderId == orderId && r.reviewerId == reviewerId);
  }

  /// Synchronous local addition (for offline or instantaneous fallback)
  void addReview({
    required String reviewerId,
    required String revieweeId,
    String? orderId,
    required double rating,
    String? comment,
  }) {
    final newReview = Review(
      id: const Uuid().v4(),
      reviewerId: reviewerId,
      revieweeId: revieweeId,
      orderId: orderId,
      rating: rating,
      comment: comment,
      createdAt: DateTime.now(),
    );
    _reviews.insert(0, newReview);
    notifyListeners();
  }

  /// Asynchronous review submission making HTTP POST request to ApiPath.reviews
  /// using the bearer authentication token and supporting dual-casing cURL format.
  Future<Review> submitReview({
    required String reviewerId,
    required String revieweeId,
    String? orderId,
    required double rating,
    String? comment,
    String? token,
  }) async {
    _isSubmitting = true;
    _submitError = null;
    notifyListeners();

    // Resolve bearer token
    String? resolvedToken = token;
    if (resolvedToken == null || resolvedToken.isEmpty) {
      try {
        resolvedToken = await StorageService().getAccessToken();
      } catch (_) {}
    }
    if (resolvedToken == null || resolvedToken.isEmpty) {
      resolvedToken = defaultFallbackToken;
    }

    try {
      final request = CreateReviewRequestModel(
        revieweeId: revieweeId,
        orderId: orderId,
        rating: rating,
        comment: comment,
        reviewerId: reviewerId,
      );

      final reviewResult = await _reviewRepository.createReview(
        request: request,
        token: resolvedToken,
      );

      // Add or update review in local list
      _reviews.removeWhere((r) =>
          (orderId != null && r.orderId == orderId && r.reviewerId == reviewerId) ||
          (r.id == reviewResult.id));
      _reviews.insert(0, reviewResult);

      _isSubmitting = false;
      _submitError = null;
      notifyListeners();

      if (revieweeId.isNotEmpty && revieweeId != reviewerId) {
        NotificationService()
            .sendPushNotification(
              title: 'New Rating & Review ⭐',
              body: 'You received a ${rating.toStringAsFixed(1)}★ review!',
              userId: revieweeId,
              data: {
                'type': 'review',
                if (orderId != null && orderId.isNotEmpty) 'orderId': orderId,
                'reviewId': reviewResult.id,
              },
              authToken: resolvedToken,
            )
            .ignore();
      }
      return reviewResult;
    } catch (e) {
      debugPrint('[ReviewProvider] Error submitting review: $e');
      _isSubmitting = false;
      _submitError = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      rethrow;
    }
  }

  /// Fetch user reviews from server if available
  Future<List<Review>> fetchReviewsForUser(String userId, {String? token}) async {
    _isLoadingReviews = true;
    _reviewsError = null;
    notifyListeners();

    try {
      final list = await _reviewRepository.getReviewsByUser(userId: userId, token: token);
      if (_reviewRepository is ReviewRepositoryImpl) {
        final summary = _reviewRepository.getCachedUserSummary(userId);
        if (summary != null) {
          _userSummaries[userId] = summary;
        }
      }
      for (final r in list) {
        final idx = _reviews.indexWhere((existing) => existing.id == r.id);
        if (idx >= 0) {
          final existing = _reviews[idx];
          _reviews[idx] = r.copyWith(
            reviewerName: r.reviewerName ?? existing.reviewerName,
            reviewerAvatarUrl:
                r.reviewerAvatarUrl ?? existing.reviewerAvatarUrl,
            reviewerRole: r.reviewerRole ?? existing.reviewerRole,
          );
        } else {
          _reviews.add(r);
        }
      }
      _isLoadingReviews = false;
      notifyListeners();
      return list;
    } catch (e) {
      _isLoadingReviews = false;
      _reviewsError = e.toString();
      notifyListeners();
      return getReviewsForUser(userId);
    }
  }

  /// Fetches reviews for a specific order using GET /api/v1/reviews/order/{orderId}
  Future<List<Review>> fetchReviewsForOrder({
    required String orderId,
    String? token,
  }) async {
    _isLoadingOrderReviews = true;
    _orderReviewsError = null;
    _lastLoadedOrderId = orderId;
    notifyListeners();

    try {
      final list = await _getOrderReviewsUseCase(
        orderId: orderId,
        token: token,
      );
      final mergedOrderReviews = <Review>[];
      for (final r in list) {
        final idx = _reviews.indexWhere((existing) => existing.id == r.id);
        final existing = idx >= 0 ? _reviews[idx] : null;
        final merged = r.copyWith(
          reviewerName: r.reviewerName ?? existing?.reviewerName,
          reviewerAvatarUrl: r.reviewerAvatarUrl ?? existing?.reviewerAvatarUrl,
          reviewerRole: r.reviewerRole ?? existing?.reviewerRole,
        );
        mergedOrderReviews.add(merged);
        if (idx >= 0) {
          _reviews.removeAt(idx);
        }
        _reviews.insert(0, merged);
      }
      _orderReviews = mergedOrderReviews;
      _isLoadingOrderReviews = false;
      notifyListeners();
      return list;
    } catch (e) {
      _isLoadingOrderReviews = false;
      _orderReviewsError = e.toString().replaceFirst('Exception: ', '');

      // Fallback: check if local reviews have one matching this orderId
      final localMatching =
          _reviews.where((r) => r.orderId == orderId).toList();
      _orderReviews = localMatching;

      notifyListeners();
      return _orderReviews;
    }
  }

  List<Review> getReviewsForOrder(String orderId) {
    return _reviews.where((r) => r.orderId == orderId).toList();
  }
}
