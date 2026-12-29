import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:naurangia_bazaar/core/l10n/app_localizations.dart';
import 'package:naurangia_bazaar/core/widgets/naurangia_logo.dart';

void main() {
  testWidgets('NaurangiaAppLogo and NaurangiaHeaderLogo load app_logo.png without asset errors', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          appBar: AppBar(
            title: NaurangiaHeaderLogo(
              strings: const AppStrings('en'),
            ),
          ),
          body: const Center(
            child: NaurangiaAppLogo(size: 88),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byType(Image), findsNWidgets(2));
    expect(find.text('Naurangia'), findsOneWidget);
    expect(find.text('Bazaar'), findsOneWidget);
    expect(find.byType(NaurangiaBagIcon), findsNothing);
  });

  testWidgets('NaurangiaHeaderLogo renders Hindi title cleanly alongside app logo badge', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: NaurangiaHeaderLogo(
              strings: const AppStrings('hi'),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('नौरंगिया'), findsOneWidget);
    expect(find.text('बाज़ार'), findsOneWidget);
  });
}
