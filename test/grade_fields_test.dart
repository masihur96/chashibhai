import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:chashibhai/core/models/models.dart';
import 'package:chashibhai/core/presentation/widgets/demand_card.dart';
import 'package:chashibhai/core/presentation/widgets/listing_metrics_chart_card.dart';
import 'package:chashibhai/core/presentation/widgets/product_card.dart';
import 'package:chashibhai/features/farmer/data/models/create_product_request_model.dart';
import 'package:chashibhai/features/farmer/data/models/update_product_request_model.dart';
import 'package:chashibhai/features/buyer/data/models/create_demand_request_model.dart';
import 'package:chashibhai/features/buyer/data/models/update_demand_request_model.dart';

void main() {
  group('Grade & GradeDescription serialization tests', () {
    test('CreateProductRequestModel includes grade and gradeDescription matching curl', () {
      final request = CreateProductRequestModel(
        productName: 'Boro Rice',
        quantity: 500,
        unit: 'KG',
        minimumPrice: 45,
        tradeType: 'both',
        category: 'rice',
        grade: 'A',
        gradeDescription: 'Premium quality, uniform grain size, <12% moisture',
        startTime: DateTime.parse('2026-11-20T08:00:00Z'),
        endTime: DateTime.parse('2026-11-25T20:00:00Z'),
        imageUrl: 'https://cdn.example.com/products/rice.jpg',
        imageUrls: ['https://cdn.example.com/products/rice.jpg'],
      );

      final json = request.toJson();

      expect(json['productName'], 'Boro Rice');
      expect(json['product_name'], 'Boro Rice');
      expect(json['quantity'], 500);
      expect(json['unit'], 'KG');
      expect(json['minimumPrice'], 45);
      expect(json['minimum_price'], 45);
      expect(json['tradeType'], 'both');
      expect(json['trade_type'], 'both');
      expect(json['category'], 'rice');
      expect(json['grade'], 'A');
      expect(
        json['gradeDescription'],
        'Premium quality, uniform grain size, <12% moisture',
      );
      expect(
        json['grade_description'],
        'Premium quality, uniform grain size, <12% moisture',
      );
      expect(json['imageUrl'], 'https://cdn.example.com/products/rice.jpg');
      expect(json['image_url'], 'https://cdn.example.com/products/rice.jpg');
      expect(json['imageUrls'], ['https://cdn.example.com/products/rice.jpg']);
      expect(json['image_urls'], ['https://cdn.example.com/products/rice.jpg']);

      final parsed = CreateProductRequestModel.fromJson(json);
      expect(parsed.grade, 'A');
      expect(
        parsed.gradeDescription,
        'Premium quality, uniform grain size, <12% moisture',
      );
    });

    test('UpdateProductRequestModel includes grade and gradeDescription when set', () {
      final request = UpdateProductRequestModel(
        productName: 'Boro Rice',
        quantity: 500,
        minimumPrice: 45,
        category: 'rice',
        grade: 'A',
        gradeDescription: 'Premium quality, uniform grain size, <12% moisture',
        startTime: DateTime.parse('2026-11-20T08:00:00Z'),
        endTime: DateTime.parse('2026-11-25T20:00:00Z'),
        imageUrl: 'https://cdn.example.com/products/rice.jpg',
      );

      final json = request.toJson();
      expect(json['grade'], 'A');
      expect(
        json['gradeDescription'],
        'Premium quality, uniform grain size, <12% moisture',
      );
      expect(
        json['grade_description'],
        'Premium quality, uniform grain size, <12% moisture',
      );
    });

    test('CreateDemandRequestModel and UpdateDemandRequestModel include grade and gradeDescription', () {
      final expiry = DateTime.parse('2026-11-30T18:00:00Z');
      final createReq = CreateDemandRequestModel(
        productName: 'Boro Rice',
        quantity: 500,
        callingPrice: 45,
        deliveryLocation: 'Karwan Bazar, Dhaka',
        expiryTime: expiry,
        tradeType: 'both',
        imageUrl: 'https://cdn.example.com/products/rice.jpg',
        grade: 'A',
        gradeDescription: 'Premium quality, uniform grain size, <12% moisture',
      );

      final createJson = createReq.toJson();
      expect(createJson['grade'], 'A');
      expect(
        createJson['gradeDescription'],
        'Premium quality, uniform grain size, <12% moisture',
      );
      expect(
        createJson['grade_description'],
        'Premium quality, uniform grain size, <12% moisture',
      );

      final updateReq = UpdateDemandRequestModel(
        productName: 'Boro Rice',
        quantity: 500,
        callingPrice: 45,
        deliveryLocation: 'Karwan Bazar, Dhaka',
        expiryTime: expiry,
        tradeType: 'both',
        imageUrl: 'https://cdn.example.com/products/rice.jpg',
        grade: 'B',
        gradeDescription: 'Standard grade',
      );

      final updateJson = updateReq.toJson();
      expect(updateJson['grade'], 'B');
      expect(updateJson['gradeDescription'], 'Standard grade');
      expect(updateJson['grade_description'], 'Standard grade');
    });

    test('Product and DemandPost fromJson/toJson preserve grade and gradeDescription', () {
      final product = Product.fromJson({
        'id': 'p1',
        'farmerId': 'f1',
        'productName': 'Boro Rice',
        'quantity': 500,
        'minimumPrice': 45,
        'tradeType': 'both',
        'category': 'rice',
        'grade': 'A',
        'grade_description': 'Premium quality, uniform grain size, <12% moisture',
        'imageUrl': 'https://cdn.example.com/products/rice.jpg',
      });
      expect(product.grade, 'A');
      expect(
        product.gradeDescription,
        'Premium quality, uniform grain size, <12% moisture',
      );
      expect(product.toJson()['grade'], 'A');
      expect(
        product.toJson()['gradeDescription'],
        'Premium quality, uniform grain size, <12% moisture',
      );

      final demand = DemandPost.fromJson({
        'id': 'd1',
        'buyerId': 'b1',
        'productName': 'Boro Rice',
        'quantity': 500,
        'callingPrice': 45,
        'deliveryLocation': 'Dhaka',
        'tradeType': 'both',
        'grade': 'A',
        'gradeDescription': 'Premium quality, uniform grain size, <12% moisture',
        'imageUrl': 'https://cdn.example.com/products/rice.jpg',
      });
      expect(demand.grade, 'A');
      expect(
        demand.gradeDescription,
        'Premium quality, uniform grain size, <12% moisture',
      );
      expect(demand.toJson()['grade'], 'A');
      expect(
        demand.toJson()['grade_description'],
        'Premium quality, uniform grain size, <12% moisture',
      );
    });

    testWidgets('ProductCard displays grade and gradeDescription', (tester) async {
      final product = Product(
        id: 'p1',
        farmerId: 'f1',
        productName: 'Boro Rice',
        imageUrl: '',
        quantity: 500,
        unit: 'KG',
        minimumPrice: 45,
        tradeType: TradeType.both,
        startTime: DateTime(2026, 11, 20),
        endTime: DateTime(2026, 11, 25),
        category: 'rice',
        grade: 'A',
        gradeDescription: 'Premium quality, uniform grain size, <12% moisture',
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 200,
              height: 300,
              child: ProductCard(
                product: product,
                currencyFormat: NumberFormat.currency(symbol: '৳', decimalDigits: 0),
                onTap: () {},
              ),
            ),
          ),
        ),
      );

      expect(find.text('Grade A'), findsOneWidget);
      expect(
        find.text('Premium quality, uniform grain size, <12% moisture'),
        findsOneWidget,
      );
    });

    testWidgets('DemandCard displays grade and gradeDescription', (tester) async {
      final demand = DemandPost(
        id: 'd1',
        buyerId: 'b1',
        productName: 'Boro Rice',
        quantity: 500,
        callingPrice: 45,
        deliveryLocation: 'Dhaka',
        expiryTime: DateTime.now().add(const Duration(days: 5)),
        status: DemandStatus.active,
        tradeType: TradeType.both,
        imageUrl: '',
        grade: 'A',
        gradeDescription: 'Premium quality, uniform grain size, <12% moisture',
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: DemandCard(
                demand: demand,
                currencyFormat: NumberFormat.currency(symbol: '৳', decimalDigits: 0),
                onTap: () {},
              ),
            ),
          ),
        ),
      );

      expect(find.text('Grade A'), findsOneWidget);
      expect(
        find.text('Premium quality, uniform grain size, <12% moisture'),
        findsOneWidget,
      );
    });

    testWidgets('ListingMetricsChartCard renders timeline and quantity charts', (tester) async {
      final now = DateTime.now();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: ListingMetricsChartCard(
                startTime: now.subtract(const Duration(days: 2)),
                endTime: now.add(const Duration(days: 3)),
                currentQuantity: 500,
                unit: 'KG',
                timelineTitle: 'Listing Timeline',
                quantityLabel: 'Current Quantity',
                statusLabel: 'In Stock',
              ),
            ),
          ),
        ),
      );

      expect(find.text('Listing Timeline'), findsOneWidget);
      expect(find.text('Current Quantity'), findsOneWidget);
      expect(find.text('500 KG'), findsAtLeastNWidgets(1));
      expect(find.text('In Stock'), findsOneWidget);
    });
  });
}
