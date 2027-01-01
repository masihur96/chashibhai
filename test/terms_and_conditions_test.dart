import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:chashibhai/features/account/presentation/views/terms_and_conditions_screen.dart';

void main() {
  testWidgets('TermsAndConditionsScreen renders all trading sections', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: TermsAndConditionsScreen(),
      ),
    );

    expect(find.text('Trading Terms & Conditions'), findsOneWidget);
    expect(find.text('ChashiBhai Marketplace Agreement'), findsOneWidget);
    expect(find.text('1. Account Eligibility & KYC Verification'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('2. Product Listings, Quality Grading & Pricing'),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('2. Product Listings, Quality Grading & Pricing'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('10. Prohibited Conduct & Platform Enforcement'),
      400,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('10. Prohibited Conduct & Platform Enforcement'), findsOneWidget);
  });
}
