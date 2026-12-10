import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pakailagi/models/item.dart';
import 'package:pakailagi/models/item_model.dart';
import 'package:pakailagi/providers/auth_provider.dart';
import 'package:pakailagi/providers/cloud_item_provider.dart';
import 'package:pakailagi/providers/notification_provider.dart';
import 'package:pakailagi/screens/home_screen.dart';
import 'package:pakailagi/theme/app_palette.dart';

void main() {
  testWidgets('ketuk di luar pencarian melepas fokus dan menutup keyboard',
      (tester) async {
    await tester.pumpWidget(ProviderScope(
      overrides: [
        authProvider.overrideWith((ref) => AuthNotifier.forTest()),
        cloudProfileProvider.overrideWith((ref) => Stream.value(null)),
        cloudItemsStreamProvider.overrideWith((ref) => Stream.value(const [])),
        unreadCloudNotificationsCountProvider.overrideWith((ref) => 0),
      ],
      child: MaterialApp(
        theme: ThemeData(extensions: const [AppPalette.light]),
        home: const Scaffold(body: HomeScreen()),
      ),
    ));
    await tester.pumpAndSettle();
    final search = find.byType(TextField);
    await tester.tap(search);
    await tester.pumpAndSettle();
    expect(tester.testTextInput.isVisible, isTrue);
    await tester.tap(find.text('Barang di sekitar'));
    await tester.pumpAndSettle();
    expect(tester.testTextInput.isVisible, isFalse);
    expect(
        tester
            .widget<EditableText>(find.byType(EditableText))
            .focusNode
            .hasFocus,
        isFalse);
    await tester.tap(search);
    await tester.pumpAndSettle();
    expect(tester.testTextInput.isVisible, isTrue);
  });

  testWidgets('Beranda menerapkan filter dan reset juga membersihkan pencarian',
      (tester) async {
    const items = [
      ItemModel(
          id: 'a',
          title: 'Buku Gratis',
          category: 'Buku',
          description: 'Layak',
          listingType: ListingType.gratis),
      ItemModel(
          id: 'b',
          title: 'Buku Tebus',
          category: 'Buku',
          description: 'Layak',
          listingType: ListingType.tebusMurah,
          price: 5000),
      ItemModel(
          id: 'c',
          title: 'Meja Gratis',
          category: 'Furniture',
          description: 'Layak',
          listingType: ListingType.gratis),
    ];
    await tester.pumpWidget(ProviderScope(
      overrides: [
        authProvider.overrideWith((ref) => AuthNotifier.forTest()),
        cloudProfileProvider.overrideWith((ref) => Stream.value(null)),
        cloudItemsStreamProvider.overrideWith((ref) => Stream.value(items)),
        unreadCloudNotificationsCountProvider.overrideWith((ref) => 0),
      ],
      child: MaterialApp(
        theme: ThemeData(extensions: const [AppPalette.light]),
        home: const Scaffold(body: HomeScreen()),
      ),
    ));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Buku');
    await tester.tap(find.byTooltip('Filter dan urutkan'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'Tebus Murah'));
    await tester.tap(find.text('Terapkan filter'));
    await tester.pumpAndSettle();
    expect(find.text('Buku Tebus'), findsOneWidget);
    expect(find.text('Buku Gratis'), findsNothing);
    expect(find.text('Meja Gratis'), findsNothing);

    await tester.tap(find.byTooltip('Filter dan urutkan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reset semua'));
    await tester.tap(find.text('Terapkan filter'));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text,
        isEmpty);
    expect(find.text('Buku Gratis'), findsOneWidget);
    expect(find.text('Meja Gratis'), findsOneWidget);
  });
}
