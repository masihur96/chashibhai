import 'package:chashibhai/core/constants/api_path.dart';
import 'package:chashibhai/features/advertisement/data/models/advertisement_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ApiPath advertisement routes', () {
    test('builds public, admin, detail, and banner upload URLs', () {
      expect(ApiPath.advertisements, endsWith('/api/v1/advertisements'));
      expect(
        ApiPath.adminAdvertisements,
        endsWith('/api/v1/advertisements/admin'),
      );
      expect(
        ApiPath.advertisementById('ad-123'),
        endsWith('/api/v1/advertisements/ad-123'),
      );
      expect(
        ApiPath.advertisementBanner('ad-123'),
        endsWith('/api/v1/advertisements/ad-123/banner'),
      );
    });
  });

  group('AdvertisementModel', () {
    test('parses camelCase product advertisement payload', () {
      final ad = AdvertisementModel.fromJson({
        'id': '11111111-1111-1111-1111-111111111111',
        'title': 'Fresh Boro Rice Offer',
        'type': 'product',
        'bannerUrl': 'https://cdn.example.com/banners/rice.jpg',
        'productId': '22222222-2222-2222-2222-222222222222',
        'isActive': true,
        'displayOrder': 2,
        'startDate': '2026-01-01T00:00:00.000Z',
        'endDate': '2027-01-01T00:00:00.000Z',
      });

      expect(ad.id, '11111111-1111-1111-1111-111111111111');
      expect(ad.title, 'Fresh Boro Rice Offer');
      expect(ad.type, AdvertisementType.product);
      expect(ad.targetId, '22222222-2222-2222-2222-222222222222');
      expect(ad.isActive, isTrue);
      expect(ad.displayOrder, 2);
      expect(ad.resolvedBannerUrl, 'https://cdn.example.com/banners/rice.jpg');
      expect(
        ad.scheduleStatusAt(DateTime.utc(2026, 6, 1)),
        AdvertisementScheduleStatus.live,
      );
    });

    test('parses snake_case demand advertisement payload & relative banner', () {
      final ad = AdvertisementModel.fromJson({
        'id': 'ad-demand-1',
        'type': 'demand',
        'banner_url': '/uploads/banners/onion.png',
        'demand_id': 'demand-99',
        'is_active': false,
        'display_order': 5,
        'start_date': '2026-12-30T00:00:00.000Z',
        'end_date': '2027-01-10T00:00:00.000Z',
      });

      expect(ad.type, AdvertisementType.demand);
      expect(ad.targetId, 'demand-99');
      expect(ad.isActive, isFalse);
      expect(ad.displayOrder, 5);
      expect(
        ad.resolvedBannerUrl,
        '${ApiPath.serverOrigin}/uploads/banners/onion.png',
      );
      expect(ad.displayTitle, 'Featured Demand');
      expect(
        ad.scheduleStatusAt(DateTime.utc(2026, 12, 31)),
        AdvertisementScheduleStatus.inactive,
      );
    });

    test('computes scheduled and expired statuses accurately', () {
      final ad = AdvertisementModel(
        id: 'ad-2',
        type: AdvertisementType.product,
        bannerUrl: 'https://example.com/b.jpg',
        isActive: true,
        startDate: DateTime.utc(2026, 6, 10),
        endDate: DateTime.utc(2026, 6, 20),
      );

      expect(
        ad.scheduleStatusAt(DateTime.utc(2026, 6, 1)),
        AdvertisementScheduleStatus.scheduled,
      );
      expect(
        ad.scheduleStatusAt(DateTime.utc(2026, 6, 15)),
        AdvertisementScheduleStatus.live,
      );
      expect(
        ad.scheduleStatusAt(DateTime.utc(2026, 6, 25)),
        AdvertisementScheduleStatus.expired,
      );
    });
  });

  group('AdvertisementsPageResponse', () {
    test('parses paginated backend response with meta', () {
      final page = AdvertisementsPageResponse.fromJson({
        'success': true,
        'data': [
          {
            'id': 'a1',
            'title': 'Ad 1',
            'type': 'product',
            'bannerUrl': 'https://example.com/1.jpg',
            'productId': 'p1',
            'displayOrder': 0,
            'isActive': true,
          },
          {
            'id': 'a2',
            'title': 'Ad 2',
            'type': 'demand',
            'bannerUrl': 'https://example.com/2.jpg',
            'demandId': 'd1',
            'displayOrder': 1,
            'isActive': true,
          },
        ],
        'meta': {'total': 25, 'page': 2, 'limit': 10, 'totalPages': 3},
      });

      expect(page.items.length, 2);
      expect(page.total, 25);
      expect(page.page, 2);
      expect(page.limit, 10);
      expect(page.totalPages, 3);
      expect(page.items.first.type, AdvertisementType.product);
      expect(page.items.last.type, AdvertisementType.demand);
    });
  });
}
