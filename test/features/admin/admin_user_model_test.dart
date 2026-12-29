import 'package:chashibhai/features/admin/data/models/admin_user_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AdminUsersResponseModel.fromJson', () {
    final sampleResponse = <String, dynamic>{
      'success': true,
      'data': [
        {
          'id': '184ef28d-6ee6-4d08-9877-05fdece1ebf8',
          'name': 'Farmer',
          'role': 'farmer',
          'isVerified': false,
          'nidVerified': false,
          'walletBalance': 0,
          'createdAt': '2026-12-28T13:09:38.336',
          'updatedAt': '2026-12-28T14:02:16.617',
          'phone': '+8801407070311',
          'avatarUrl': null,
          'nidNumber': null,
          'nidFrontUrl': null,
          'nidBackUrl': null,
          'isBanned': false,
          'rating': 0,
          'ratingCount': 0,
          'district': null,
          'fcmToken':
              'daKNky9LT-6dQwALd-4AlV:APA91bGPLm6yVuR2mSQrrh6XgM7CKnb6t-oYNeIL5yzi6R6hk1jtYxvPlgqjtyrsxmgMeV6UME5t3bZcY68tqQ9gnIMmALOVDmpqHHVscjCZqKQrYg-AcJI',
          'deletedAt': null,
          'latitude': null,
          'longitude': null,
          'address': null,
        },
        {
          'id': 'ca3695d7-4b51-4bb7-997d-1e041243854a',
          'name': 'Rafiq Ahmed',
          'role': 'buyer',
          'isVerified': false,
          'nidVerified': false,
          'walletBalance': 0,
          'createdAt': '2026-12-28T13:07:36.218',
          'updatedAt': '2026-12-29T09:18:31.524',
          'phone': '+8801740719205',
          'avatarUrl':
              'https://nimydnehbwyorkpefbgr.supabase.co/storage/v1/object/public/product-images/products/b822e4f5-e5d8-4f91-9d06-98b334683e22-1798532586036.jpg',
          'nidNumber': '9655596585555',
          'nidFrontUrl':
              'https://nimydnehbwyorkpefbgr.supabase.co/storage/v1/object/public/kyc-docs/ca3695d7-4b51-4bb7-997d-1e041243854a/nid-front-1798535872386.jpg',
          'nidBackUrl':
              'https://nimydnehbwyorkpefbgr.supabase.co/storage/v1/object/public/kyc-docs/ca3695d7-4b51-4bb7-997d-1e041243854a/nid-back-1798535874470.jpg',
          'isBanned': false,
          'rating': 0,
          'ratingCount': 0,
          'district': 'Dhaka',
          'fcmToken':
              'dcN_i3eQQ0aNArcZ6Vvu-j:APA91bHOU05r5kG8bgCg0UI_LsOxp8VNvyxcaHmRAuFb_h-2WS8nq3F2PYwBDRFaqtRe-c74dBT4K3-vaIQrtixpxs5AIUh1BAAjZbH6ox_B6hnQuxu_tx4',
          'deletedAt': null,
          'latitude': 23.8103,
          'longitude': 90.4125,
          'address':
              'সড়ক ৩সি, সেক্টর ৯, উত্তরা, ঢাকা, ঢাকা মহানগর, ঢাকা জেলা, ঢাকা বিভাগ, 1276, বাংলাদেশ',
        },
        {
          'id': '520b50b4-06fe-4899-953f-ca4a586ea152',
          'name': 'Platform Admin',
          'role': 'admin',
          'isVerified': false,
          'nidVerified': false,
          'walletBalance': 0,
          'createdAt': '2026-12-28T12:56:27.625',
          'updatedAt': '2026-12-29T09:46:20.897',
          'phone': '+8801740719204',
          'avatarUrl': null,
          'nidNumber': null,
          'nidFrontUrl': null,
          'nidBackUrl': null,
          'isBanned': false,
          'rating': 0,
          'ratingCount': 0,
          'district': null,
          'fcmToken':
              'dcN_i3eQQ0aNArcZ6Vvu-j:APA91bHOU05r5kG8bgCg0UI_LsOxp8VNvyxcaHmRAuFb_h-2WS8nq3F2PYwBDRFaqtRe-c74dBT4K3-vaIQrtixpxs5AIUh1BAAjZbH6ox_B6hnQuxu_tx4',
          'deletedAt': null,
          'latitude': null,
          'longitude': null,
          'address': null,
        },
      ],
      'meta': {
        'page': 1,
        'limit': 20,
        'total': 3,
        'totalPages': 1,
      },
    };

    test('parses all users, KYC fields, coordinates, and meta', () {
      final response = AdminUsersResponseModel.fromJson(sampleResponse);

      expect(response.page, 1);
      expect(response.limit, 20);
      expect(response.total, 3);
      expect(response.totalPages, 1);
      expect(response.users, hasLength(3));

      final farmer = response.users[0];
      expect(farmer.role, 'farmer');
      expect(farmer.nidVerified, isFalse);
      expect(farmer.nidNumber, isNull);
      expect(farmer.nid, isNull);
      expect(farmer.hasAnyKycData, isFalse);
      expect(farmer.hasCompleteKycData, isFalse);
      expect(farmer.hasCoordinates, isFalse);
      expect(farmer.hasFcmToken, isTrue);
      expect(farmer.isDeleted, isFalse);
      expect(farmer.walletBalance, 0.0);
      expect(farmer.ratingCount, 0);

      final buyer = response.users[1];
      expect(buyer.id, 'ca3695d7-4b51-4bb7-997d-1e041243854a');
      expect(buyer.name, 'Rafiq Ahmed');
      expect(buyer.role, 'buyer');
      expect(buyer.isVerified, isFalse);
      expect(buyer.nidVerified, isFalse);
      expect(buyer.nidNumber, '9655596585555');
      expect(buyer.nid, '9655596585555');
      expect(
        buyer.nidFrontUrl,
        'https://nimydnehbwyorkpefbgr.supabase.co/storage/v1/object/public/kyc-docs/ca3695d7-4b51-4bb7-997d-1e041243854a/nid-front-1798535872386.jpg',
      );
      expect(
        buyer.nidBackUrl,
        'https://nimydnehbwyorkpefbgr.supabase.co/storage/v1/object/public/kyc-docs/ca3695d7-4b51-4bb7-997d-1e041243854a/nid-back-1798535874470.jpg',
      );
      expect(buyer.hasAnyKycData, isTrue);
      expect(buyer.hasCompleteKycData, isTrue);
      expect(buyer.district, 'Dhaka');
      expect(buyer.latitude, 23.8103);
      expect(buyer.longitude, 90.4125);
      expect(buyer.hasCoordinates, isTrue);
      expect(
        buyer.address,
        'সড়ক ৩সি, সেক্টর ৯, উত্তরা, ঢাকা, ঢাকা মহানগর, ঢাকা জেলা, ঢাকা বিভাগ, 1276, বাংলাদেশ',
      );
      expect(buyer.deletedAt, isNull);
      expect(buyer.isDeleted, isFalse);

      final admin = response.users[2];
      expect(admin.role, 'admin');
      expect(admin.avatarUrl, isNull);
      expect(admin.hasAnyKycData, isFalse);
    });

    test('copyWith and toJson preserve new fields', () {
      final original = AdminUsersResponseModel.fromJson(sampleResponse).users[1];
      final updated = original.copyWith(
        isVerified: true,
        nidVerified: true,
        ratingCount: 12,
        deletedAt: DateTime.parse('2026-12-30T10:00:00.000Z'),
      );

      expect(updated.isVerified, isTrue);
      expect(updated.nidVerified, isTrue);
      expect(updated.ratingCount, 12);
      expect(updated.isDeleted, isTrue);
      expect(updated.nidNumber, original.nidNumber);
      expect(updated.nidFrontUrl, original.nidFrontUrl);
      expect(updated.nidBackUrl, original.nidBackUrl);
      expect(updated.address, original.address);
      expect(updated.latitude, original.latitude);
      expect(updated.longitude, original.longitude);
      expect(updated.fcmToken, original.fcmToken);

      final json = updated.toJson();
      expect(json['nidVerified'], isTrue);
      expect(json['nidNumber'], '9655596585555');
      expect(json['nidFrontUrl'], original.nidFrontUrl);
      expect(json['nidBackUrl'], original.nidBackUrl);
      expect(json['ratingCount'], 12);
      expect(json['latitude'], 23.8103);
      expect(json['longitude'], 90.4125);
      expect(json['address'], original.address);
      expect(json['fcmToken'], original.fcmToken);
      expect(json['deletedAt'], isNotNull);
    });
  });
}
