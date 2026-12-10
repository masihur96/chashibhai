import 'package:chashibhai/core/models/models.dart';
import 'package:chashibhai/core/presentation/widgets/demand_card.dart';
import 'package:chashibhai/core/presentation/widgets/product_image_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';

void main() {
  final sampleDemand = DemandPost(
    id: 'demand_123',
    buyerId: 'buyer_1',
    productName: 'Potatoes (Diamant)',
    quantity: 1000,
    callingPrice: 28,
    deliveryLocation: 'Karwan Bazar, Dhaka',
    expiryTime: DateTime.now().add(const Duration(days: 5)),
    status: DemandStatus.active,
    tradeType: TradeType.both,
    imageUrl: 'assets/images/potato.png',
    buyerName: 'Buyer From App',
    offersCount: 2,
    createdAt: DateTime.now().subtract(const Duration(hours: 3)),
  );

  testWidgets('DemandCard renders prominent image, key info, and triggers callbacks',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    bool tapped = false;
    bool offerTapped = false;
    final fmt = NumberFormat.currency(symbol: '৳', decimalDigits: 0);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: DemandCard(
              demand: sampleDemand,
              currencyFormat: fmt,
              onTap: () => tapped = true,
              onOfferTap: () => offerTapped = true,
            ),
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    // Image is prominently rendered
    final imageFinder = find.byType(ProductImageView);
    expect(imageFinder, findsOneWidget);
    final imageSize = tester.getSize(imageFinder);
    expect(imageSize.height, 168);
    expect(imageSize.width, greaterThan(250));

    // Informative details visible
    expect(find.text('Potatoes (Diamant)'), findsOneWidget);
    expect(find.text('1,000 KG NEEDED'), findsOneWidget);
    expect(find.text('ACTIVE'), findsOneWidget);
    expect(find.text('AUCTION & NEGOTIATION'), findsOneWidget);
    expect(find.text('Buyer From App'), findsOneWidget);
    expect(find.text('Karwan Bazar, Dhaka'), findsOneWidget);
    expect(find.text('৳28/KG'), findsOneWidget);
    expect(find.text('৳28,000'), findsOneWidget);
    expect(find.text('2 offers'), findsOneWidget);
    expect(find.text('View Details'), findsOneWidget);

    // Interactive Offer button
    await tester.tap(find.text('Send Offer'));
    await tester.pumpAndSettle();
    expect(offerTapped, true);

    // Interactive Image Preview dialog
    await tester.tap(find.byIcon(Icons.zoom_out_map_rounded));
    await tester.pumpAndSettle();
    expect(find.byType(InteractiveViewer), findsOneWidget);

    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pumpAndSettle();
    expect(find.byType(InteractiveViewer), findsNothing);

    // Tapping card triggers onTap
    await tester.tap(find.text('Potatoes (Diamant)'));
    await tester.pumpAndSettle();
    expect(tapped, true);
  });

  testWidgets('DemandCard renders cleanly inside horizontal ListView on narrow viewport',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final fmt = NumberFormat.currency(symbol: '৳', decimalDigits: 0);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: SizedBox(
              height: 396,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: 3,
                separatorBuilder: (_, __) => const SizedBox(width: 12),
                itemBuilder: (context, index) => SizedBox(
                  width: 304,
                  child: DemandCard(
                    demand: sampleDemand.copyWith(id: 'demand_$index'),
                    currencyFormat: fmt,
                    compact: true,
                    margin: const EdgeInsets.only(bottom: 6),
                    onTap: () {},
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.byType(DemandCard), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
