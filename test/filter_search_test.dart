import 'package:flutter_test/flutter_test.dart';
import 'package:pakailagi/business/item_filters.dart';
import 'package:pakailagi/models/item.dart';
import 'package:pakailagi/models/item_model.dart';

void main() {
  final fixtures = List.generate(
    12,
    (i) => ItemModel(
      id: 'id-$i',
      title: i.isEven ? 'Meja belajar $i' : 'Buku cerita $i',
      category: i.isEven ? 'Furniture' : 'Buku',
      description: 'Layak digunakan',
      condition: ItemCondition.all[i % ItemCondition.all.length],
      status: i == 11 ? 'reserved' : 'available',
    ),
  );

  group('P11 kombinasi pencarian dan filter kategori/kondisi', () {
    for (var i = 0; i < 22; i++) {
      final category = i % 3 == 0 ? 'Semua' : (i.isEven ? 'Furniture' : 'Buku');
      final condition = i % 4 == 0
          ? 'Semua'
          : ItemCondition.all[i % ItemCondition.all.length];
      final query = i % 5 == 0 ? '' : (i.isEven ? 'meja' : 'BUKU');
      test('filter kombinasi kasus $i', () {
        final result = filterItems(
          items: fixtures,
          query: query,
          category: category,
          condition: condition,
        );
        expect(result.every((item) => item.status == 'available'), isTrue);
        if (query.trim().isNotEmpty) {
          expect(
              result.every((item) =>
                  item.title.toLowerCase().contains(query.toLowerCase())),
              isTrue);
        }
        if (category != 'Semua') {
          expect(result.every((item) => item.category == category), isTrue);
        }
        if (condition != 'Semua') {
          expect(result.every((item) => item.condition == condition), isTrue);
        }
      });
    }
  });

  test('jenis penawaran dan kondisi diterapkan bersama pencarian', () {
    final items = [
      const ItemModel(
          id: 'free',
          title: 'Buku A',
          category: 'Buku',
          description: '',
          listingType: ListingType.gratis,
          condition: ItemCondition.good),
      const ItemModel(
          id: 'paid',
          title: 'Buku B',
          category: 'Buku',
          description: '',
          listingType: ListingType.tebusMurah,
          condition: ItemCondition.good,
          price: 10000),
      const ItemModel(
          id: 'other',
          title: 'Buku C',
          category: 'Buku',
          description: '',
          listingType: ListingType.tebusMurah,
          condition: ItemCondition.likeNew,
          price: 5000),
    ];
    final result = filterItems(
        items: items,
        query: 'buku',
        condition: ItemCondition.good,
        listingType: ListingType.tebusMurah);
    expect(result.map((item) => item.id), ['paid']);
  });

  test('urutkan terbaru atau harga terendah dengan tanggal kosong di akhir',
      () {
    final items = [
      ItemModel(
          id: 'older',
          title: 'A',
          category: 'Buku',
          description: '',
          price: 10000,
          createdAt: DateTime(2025)),
      const ItemModel(
          id: 'unknown',
          title: 'B',
          category: 'Buku',
          description: '',
          price: 0),
      ItemModel(
          id: 'newer',
          title: 'C',
          category: 'Buku',
          description: '',
          price: 10000,
          createdAt: DateTime(2026)),
    ];
    expect(filterItems(items: items).map((item) => item.id),
        ['newer', 'older', 'unknown']);
    expect(
        filterItems(items: items, sort: ItemSort.lowestPrice)
            .map((item) => item.id),
        ['unknown', 'newer', 'older']);
    expect(items.first.id, 'older');
  });
}
