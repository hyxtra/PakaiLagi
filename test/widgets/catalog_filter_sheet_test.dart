import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pakailagi/business/item_filters.dart';
import 'package:pakailagi/models/item.dart';
import 'package:pakailagi/theme/app_palette.dart';
import 'package:pakailagi/widgets/catalog_filter_sheet.dart';

void main() {
  Future<void> openSheet(WidgetTester tester,
      {CatalogFilters initial = const CatalogFilters()}) async {
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(extensions: const [AppPalette.light]),
      home: Builder(
          builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () async {
                    result = await showModalBottomSheet<CatalogFilterResult>(
                      context: context,
                      isScrollControlled: true,
                      builder: (_) => CatalogFilterSheet(initial: initial),
                    );
                  },
                  child: const Text('Buka'),
                ),
              )),
    ));
    await tester.tap(find.text('Buka'));
    await tester.pumpAndSettle();
  }

  setUp(() => result = null);

  testWidgets('pilihan digabung dan diterapkan', (tester) async {
    await openSheet(tester);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Harga terendah'));
    await tester.tap(find.widgetWithText(ChoiceChip, 'Tebus Murah'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.widgetWithText(ChoiceChip, 'Buku'),
      250,
      scrollable: find.descendant(
        of: find.byType(ListView),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.tap(find.widgetWithText(ChoiceChip, 'Buku'));
    await tester.tap(find.text('Terapkan filter'));
    await tester.pumpAndSettle();
    expect(result?.filters.sort, ItemSort.lowestPrice);
    expect(result?.filters.listingType, ListingType.tebusMurah);
    expect(result?.filters.category, 'Buku');
    expect(result?.filters.activeCount, 3);
    expect(result?.clearSearch, isFalse);
  });

  testWidgets('reset dan terapkan menghapus pilihan dan pencarian',
      (tester) async {
    await openSheet(tester,
        initial: const CatalogFilters(
            category: 'Buku',
            condition: ItemCondition.good,
            listingType: ListingType.gratis,
            sort: ItemSort.lowestPrice));
    await tester.tap(find.text('Reset semua'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Terapkan filter'));
    await tester.pumpAndSettle();
    expect(result?.filters.activeCount, 0);
    expect(result?.clearSearch, isTrue);
  });

  testWidgets('menutup panel membatalkan perubahan', (tester) async {
    await openSheet(tester);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Gratis'));
    await tester.tap(find.byTooltip('Tutup filter'));
    await tester.pumpAndSettle();
    expect(result, isNull);
  });

  testWidgets('panel dapat dibuka pada layar sempit', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await openSheet(tester);
    expect(find.text('Filter & Urutkan'), findsOneWidget);
    expect(find.text('Terapkan filter'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

CatalogFilterResult? result;
