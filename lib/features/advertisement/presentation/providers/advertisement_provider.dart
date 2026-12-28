import 'package:flutter/material.dart';

import '../../../../core/services/upload_service.dart';
import '../../data/datasources/advertisement_remote_data_source.dart';
import '../../data/models/advertisement_model.dart';

class AdvertisementProvider extends ChangeNotifier {
  final AdvertisementRemoteDataSource _dataSource;

  AdvertisementProvider({AdvertisementRemoteDataSource? dataSource})
    : _dataSource = dataSource ?? AdvertisementRemoteDataSourceImpl();

  // ─── Public Marketplace Banners (Role-wise) ────────────────────────────────

  List<AdvertisementModel> _productAds = [];
  bool _isLoadingProductAds = false;
  String? _productAdsError;

  List<AdvertisementModel> _demandAds = [];
  bool _isLoadingDemandAds = false;
  String? _demandAdsError;

  List<AdvertisementModel> _allPublicAds = [];
  bool _isLoadingAllPublicAds = false;
  String? _allPublicAdsError;

  // ─── Admin Management State ────────────────────────────────────────────────

  List<AdvertisementModel> _adminAds = [];
  int _adminTotal = 0;
  int _adminPage = 1;
  int _adminLimit = 20;
  int _adminTotalPages = 1;
  AdvertisementType? _typeFilter; // null = all
  bool? _activeFilter; // null = all, true = active, false = inactive
  String _searchQuery = '';
  bool _isLoadingAdminAds = false;
  String? _adminAdsError;

  bool _isSubmitting = false;
  String? _submitError;
  final Set<String> _togglingIds = <String>{};
  final Set<String> _deletingIds = <String>{};
  final Set<String> _uploadingBannerIds = <String>{};
  DateTime? _lastAdminSync;

  // ─── Public Getters ────────────────────────────────────────────────────────

  List<AdvertisementModel> get productAds => _productAds;
  bool get isLoadingProductAds => _isLoadingProductAds;
  String? get productAdsError => _productAdsError;

  List<AdvertisementModel> get demandAds => _demandAds;
  bool get isLoadingDemandAds => _isLoadingDemandAds;
  String? get demandAdsError => _demandAdsError;

  List<AdvertisementModel> get allPublicAds => _allPublicAds;
  bool get isLoadingAllPublicAds => _isLoadingAllPublicAds;
  String? get allPublicAdsError => _allPublicAdsError;

  List<AdvertisementModel> publicAdsForType(AdvertisementType? type) {
    if (type == AdvertisementType.product) return _productAds;
    if (type == AdvertisementType.demand) return _demandAds;
    return _allPublicAds;
  }

  bool isLoadingPublicAdsForType(AdvertisementType? type) {
    if (type == AdvertisementType.product) return _isLoadingProductAds;
    if (type == AdvertisementType.demand) return _isLoadingDemandAds;
    return _isLoadingAllPublicAds;
  }

  // ─── Admin Getters ─────────────────────────────────────────────────────────

  List<AdvertisementModel> get adminAds => _adminAds;
  int get adminTotal => _adminTotal;
  int get adminPage => _adminPage;
  int get adminLimit => _adminLimit;
  int get adminTotalPages => _adminTotalPages;
  AdvertisementType? get typeFilter => _typeFilter;
  bool? get activeFilter => _activeFilter;
  String get searchQuery => _searchQuery;
  bool get isLoadingAdminAds => _isLoadingAdminAds;
  String? get adminAdsError => _adminAdsError;
  bool get isSubmitting => _isSubmitting;
  String? get submitError => _submitError;
  DateTime? get lastAdminSync => _lastAdminSync;

  bool get hasActiveFilters =>
      _typeFilter != null ||
      _activeFilter != null ||
      _searchQuery.trim().isNotEmpty;

  bool isToggling(String id) => _togglingIds.contains(id);
  bool isDeleting(String id) => _deletingIds.contains(id);
  bool isUploadingBanner(String id) => _uploadingBannerIds.contains(id);

  int get liveAdminAdsCount => _adminAds.where((a) => a.isLiveNow).length;
  int get productAdminAdsCount =>
      _adminAds.where((a) => a.type == AdvertisementType.product).length;
  int get demandAdminAdsCount =>
      _adminAds.where((a) => a.type == AdvertisementType.demand).length;

  // ─── Public Actions ────────────────────────────────────────────────────────

  Future<List<AdvertisementModel>> fetchPublicAdvertisements({
    AdvertisementType? type,
    int page = 1,
    int limit = 20,
    String? token,
  }) async {
    _setPublicLoading(type, true, error: null);
    notifyListeners();

    try {
      final res = await _dataSource.getPublicAdvertisements(
        type: type,
        page: page,
        limit: limit,
        token: token,
      );
      final sorted = List<AdvertisementModel>.from(res.items)
        ..sort((a, b) => a.displayOrder.compareTo(b.displayOrder));

      if (type == AdvertisementType.product) {
        _productAds = sorted;
      } else if (type == AdvertisementType.demand) {
        _demandAds = sorted;
      } else {
        _allPublicAds = sorted;
      }
      _setPublicLoading(type, false, error: null);
      notifyListeners();
      return sorted;
    } catch (e) {
      final err = e.toString().replaceFirst('Exception: ', '');
      _setPublicLoading(type, false, error: err);
      notifyListeners();
      return publicAdsForType(type);
    }
  }

  void _setPublicLoading(
    AdvertisementType? type,
    bool value, {
    String? error,
  }) {
    if (type == AdvertisementType.product) {
      _isLoadingProductAds = value;
      _productAdsError = error;
    } else if (type == AdvertisementType.demand) {
      _isLoadingDemandAds = value;
      _demandAdsError = error;
    } else {
      _isLoadingAllPublicAds = value;
      _allPublicAdsError = error;
    }
  }

  Future<AdvertisementModel?> fetchAdvertisementById({
    required String id,
    String? token,
  }) async {
    try {
      final ad = await _dataSource.getAdvertisementById(id: id, token: token);
      _upsertInLocalLists(ad);
      notifyListeners();
      return ad;
    } catch (_) {
      return null;
    }
  }

  // ─── Admin Actions ─────────────────────────────────────────────────────────

  Future<void> fetchAdminAdvertisements({
    String? token,
    bool resetPage = false,
  }) async {
    if (resetPage) _adminPage = 1;
    _isLoadingAdminAds = true;
    _adminAdsError = null;
    notifyListeners();

    try {
      final res = await _dataSource.getAdminAdvertisements(
        type: _typeFilter,
        isActive: _activeFilter,
        search: _searchQuery,
        page: _adminPage,
        limit: _adminLimit,
        token: token,
      );
      _adminAds = res.items;
      _adminTotal = res.total;
      _adminPage = res.page;
      _adminLimit = res.limit;
      _adminTotalPages = res.totalPages;
      _lastAdminSync = DateTime.now();
      _adminAdsError = null;
    } catch (e) {
      _adminAdsError = e.toString().replaceFirst('Exception: ', '');
    } finally {
      _isLoadingAdminAds = false;
      notifyListeners();
    }
  }

  void setTypeFilter(AdvertisementType? type, {String? token}) {
    if (_typeFilter == type) return;
    _typeFilter = type;
    _adminPage = 1;
    fetchAdminAdvertisements(token: token);
  }

  void setActiveFilter(bool? isActive, {String? token}) {
    if (_activeFilter == isActive) return;
    _activeFilter = isActive;
    _adminPage = 1;
    fetchAdminAdvertisements(token: token);
  }

  void setSearchQuery(String query, {String? token}) {
    final trimmed = query.trim();
    if (_searchQuery == trimmed) return;
    _searchQuery = trimmed;
    _adminPage = 1;
    fetchAdminAdvertisements(token: token);
  }

  void clearFilters({String? token}) {
    _typeFilter = null;
    _activeFilter = null;
    _searchQuery = '';
    _adminPage = 1;
    fetchAdminAdvertisements(token: token);
  }

  void setAdminPage(int page, {String? token}) {
    if (page < 1 || page > _adminTotalPages || page == _adminPage) return;
    _adminPage = page;
    fetchAdminAdvertisements(token: token);
  }

  Future<AdvertisementModel> createAdvertisement({
    required AdvertisementType type,
    String? title,
    String? productId,
    String? demandId,
    String? bannerUrl,
    UploadFileItem? bannerFile,
    bool isActive = true,
    int displayOrder = 0,
    DateTime? startDate,
    DateTime? endDate,
    String? token,
  }) async {
    _isSubmitting = true;
    _submitError = null;
    notifyListeners();

    try {
      final created = await _dataSource.createAdvertisement(
        type: type,
        title: title,
        productId: productId,
        demandId: demandId,
        bannerUrl: bannerUrl,
        bannerFile: bannerFile,
        isActive: isActive,
        displayOrder: displayOrder,
        startDate: startDate,
        endDate: endDate,
        token: token,
      );
      _adminAds.insert(0, created);
      _adminTotal += 1;
      _syncPublicCacheWith(created);
      _isSubmitting = false;
      notifyListeners();
      return created;
    } catch (e) {
      _isSubmitting = false;
      _submitError = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      rethrow;
    }
  }

  Future<AdvertisementModel> updateAdvertisement({
    required String id,
    String? title,
    bool clearTitle = false,
    AdvertisementType? type,
    String? productId,
    String? demandId,
    String? bannerUrl,
    UploadFileItem? bannerFile,
    bool? isActive,
    int? displayOrder,
    DateTime? startDate,
    bool clearStartDate = false,
    DateTime? endDate,
    bool clearEndDate = false,
    String? token,
  }) async {
    _isSubmitting = true;
    _submitError = null;
    notifyListeners();

    try {
      final updated = await _dataSource.updateAdvertisement(
        id: id,
        title: title,
        clearTitle: clearTitle,
        type: type,
        productId: productId,
        demandId: demandId,
        bannerUrl: bannerUrl,
        bannerFile: bannerFile,
        isActive: isActive,
        displayOrder: displayOrder,
        startDate: startDate,
        clearStartDate: clearStartDate,
        endDate: endDate,
        clearEndDate: clearEndDate,
        token: token,
      );
      _upsertInLocalLists(updated);
      _isSubmitting = false;
      notifyListeners();
      return updated;
    } catch (e) {
      _isSubmitting = false;
      _submitError = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      rethrow;
    }
  }

  Future<AdvertisementModel> toggleActive({
    required AdvertisementModel ad,
    required bool isActive,
    String? token,
  }) async {
    _togglingIds.add(ad.id);
    notifyListeners();

    try {
      final updated = await _dataSource.updateAdvertisement(
        id: ad.id,
        isActive: isActive,
        token: token,
      );
      _upsertInLocalLists(updated);
      _togglingIds.remove(ad.id);
      notifyListeners();
      return updated;
    } catch (e) {
      _togglingIds.remove(ad.id);
      notifyListeners();
      rethrow;
    }
  }

  Future<AdvertisementModel> uploadBanner({
    required String id,
    required UploadFileItem bannerFile,
    String? token,
  }) async {
    _uploadingBannerIds.add(id);
    notifyListeners();

    try {
      final updated = await _dataSource.uploadBanner(
        id: id,
        bannerFile: bannerFile,
        token: token,
      );
      _upsertInLocalLists(updated);
      _uploadingBannerIds.remove(id);
      notifyListeners();
      return updated;
    } catch (e) {
      _uploadingBannerIds.remove(id);
      notifyListeners();
      rethrow;
    }
  }

  Future<bool> deleteAdvertisement({
    required String id,
    String? token,
  }) async {
    _deletingIds.add(id);
    notifyListeners();

    try {
      final ok = await _dataSource.deleteAdvertisement(id: id, token: token);
      if (ok) {
        _adminAds.removeWhere((a) => a.id == id);
        _productAds.removeWhere((a) => a.id == id);
        _demandAds.removeWhere((a) => a.id == id);
        _allPublicAds.removeWhere((a) => a.id == id);
        if (_adminTotal > 0) _adminTotal -= 1;
      }
      _deletingIds.remove(id);
      notifyListeners();
      return ok;
    } catch (e) {
      _deletingIds.remove(id);
      notifyListeners();
      rethrow;
    }
  }

  void _upsertInLocalLists(AdvertisementModel ad) {
    final adminIdx = _adminAds.indexWhere((a) => a.id == ad.id);
    if (adminIdx != -1) {
      _adminAds[adminIdx] = ad;
    }
    _syncPublicCacheWith(ad);
  }

  void _syncPublicCacheWith(AdvertisementModel ad) {
    _productAds.removeWhere((a) => a.id == ad.id);
    _demandAds.removeWhere((a) => a.id == ad.id);
    _allPublicAds.removeWhere((a) => a.id == ad.id);

    if (ad.isLiveNow) {
      if (ad.type == AdvertisementType.product) {
        _productAds.add(ad);
        _productAds.sort((a, b) => a.displayOrder.compareTo(b.displayOrder));
      } else {
        _demandAds.add(ad);
        _demandAds.sort((a, b) => a.displayOrder.compareTo(b.displayOrder));
      }
      _allPublicAds.add(ad);
      _allPublicAds.sort((a, b) => a.displayOrder.compareTo(b.displayOrder));
    }
  }
}
