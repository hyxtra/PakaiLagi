import '../models/item_model.dart';

enum ItemSort { newest, lowestPrice }

/// Filter katalog dan urutkan hasil tanpa mengubah daftar sumber.
List<ItemModel> filterItems({
  required Iterable<ItemModel> items,
  String query = '',
  String category = 'Semua',
  String condition = 'Semua',
  String? listingType,
  ItemSort sort = ItemSort.newest,
  DateTime? now,
}) {
  final at = now ?? DateTime.now();
  final normalizedQuery = query.trim().toLowerCase();
  final filtered = items.where((item) {
    // Barang tersedia, atau pesanan tebus yang tidak dibayar sampai batas
    // waktu (kembali ke katalog).
    if (!item.isListed(at)) return false;
    final matchesQuery = normalizedQuery.isEmpty ||
        item.title.toLowerCase().contains(normalizedQuery);
    final matchesCategory = category == 'Semua' || item.category == category;
    final matchesCondition =
        condition == 'Semua' || item.condition == condition;
    return matchesQuery &&
        matchesCategory &&
        matchesCondition &&
        (listingType == null || item.listingType == listingType);
  }).toList();
  // Pertahankan urutan asal bila nilai sama atau tanggal belum tersedia.
  final indexed = filtered.asMap().entries.toList();
  indexed.sort((a, b) {
    if (sort == ItemSort.lowestPrice) {
      final price = a.value.price.compareTo(b.value.price);
      if (price != 0) return price;
    }
    final first = a.value.createdAt;
    final second = b.value.createdAt;
    if (first != null && second != null) {
      final date = second.compareTo(first);
      if (date != 0) return date;
    } else if (first != null || second != null) {
      return first == null ? 1 : -1;
    }
    return a.key.compareTo(b.key);
  });
  return indexed.map((entry) => entry.value).toList(growable: false);
}
