import 'package:flutter/material.dart';

import '../business/item_filters.dart';
import '../models/item.dart';
import '../theme/app_palette.dart';

@immutable
class CatalogFilters {
  const CatalogFilters({
    this.category = 'Semua',
    this.condition = 'Semua',
    this.listingType,
    this.sort = ItemSort.newest,
  });

  final String category;
  final String condition;
  final String? listingType;
  final ItemSort sort;

  int get activeCount =>
      (category == 'Semua' ? 0 : 1) +
      (condition == 'Semua' ? 0 : 1) +
      (listingType == null ? 0 : 1) +
      (sort == ItemSort.newest ? 0 : 1);
}

class CatalogFilterResult {
  const CatalogFilterResult(this.filters, {this.clearSearch = false});
  final CatalogFilters filters;
  final bool clearSearch;
}

class CatalogFilterSheet extends StatefulWidget {
  const CatalogFilterSheet({super.key, required this.initial});
  final CatalogFilters initial;

  @override
  State<CatalogFilterSheet> createState() => _CatalogFilterSheetState();
}

class _CatalogFilterSheetState extends State<CatalogFilterSheet> {
  late String category = widget.initial.category;
  late String condition = widget.initial.condition;
  late String? listingType = widget.initial.listingType;
  late ItemSort sort = widget.initial.sort;
  bool clearSearch = false;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SafeArea(
      top: false,
      child: FractionallySizedBox(
        heightFactor: 0.88,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Column(
              children: [
                const SizedBox(height: 10),
                Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: p.border,
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 20, 16, 14),
                  child: Row(children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: p.primarySoft,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(Icons.tune_rounded, color: p.primary),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Filter & Urutkan',
                              style: TextStyle(
                                  color: p.text,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800)),
                          const SizedBox(height: 2),
                          Text('Temukan barang yang kamu cari',
                              style:
                                  TextStyle(color: p.textMuted, fontSize: 12)),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Tutup filter',
                      onPressed: () => Navigator.pop(context),
                      icon: Icon(Icons.close_rounded, color: p.textMuted),
                    ),
                  ]),
                ),
                Divider(height: 1, color: p.border),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(24, 22, 24, 24),
                    children: [
                      _section('Urutkan', 'Tampilkan barang sesuai pilihanmu', [
                        _choice('Terbaru', sort == ItemSort.newest,
                            () => setState(() => sort = ItemSort.newest)),
                        _choice('Harga terendah', sort == ItemSort.lowestPrice,
                            () => setState(() => sort = ItemSort.lowestPrice)),
                      ]),
                      _section(
                          'Jenis penawaran', 'Pilih cara mendapatkan barang', [
                        _choice('Semua', listingType == null,
                            () => setState(() => listingType = null)),
                        _choice(
                            'Gratis',
                            listingType == ListingType.gratis,
                            () => setState(
                                () => listingType = ListingType.gratis)),
                        _choice(
                            'Tebus Murah',
                            listingType == ListingType.tebusMurah,
                            () => setState(
                                () => listingType = ListingType.tebusMurah)),
                      ]),
                      _section(
                          'Kondisi barang', 'Sesuaikan dengan kebutuhanmu', [
                        for (final value in ['Semua', ...ItemCondition.all])
                          _choice(value, condition == value,
                              () => setState(() => condition = value)),
                      ]),
                      _section(
                          'Kategori',
                          'Pilih kategori barang',
                          [
                            for (final value in [
                              'Semua',
                              ...kCategories.map((c) => c.name)
                            ])
                              _choice(value, category == value,
                                  () => setState(() => category = value)),
                          ],
                          last: true),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.fromLTRB(24, 14, 24, 16),
                  decoration: BoxDecoration(
                    color: p.surface,
                    border: Border(top: BorderSide(color: p.border)),
                  ),
                  child: Row(children: [
                    TextButton(
                      onPressed: () => setState(() {
                        category = 'Semua';
                        condition = 'Semua';
                        listingType = null;
                        sort = ItemSort.newest;
                        clearSearch = true;
                      }),
                      child: const Text('Reset semua'),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () => Navigator.pop(
                          context,
                          CatalogFilterResult(
                            CatalogFilters(
                              category: category,
                              condition: condition,
                              listingType: listingType,
                              sort: sort,
                            ),
                            clearSearch: clearSearch,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          minimumSize: const Size.fromHeight(50),
                          backgroundColor: p.primary,
                          foregroundColor: p.onPrimary,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14)),
                        ),
                        child: const Text('Terapkan filter',
                            style: TextStyle(fontWeight: FontWeight.w700)),
                      ),
                    ),
                  ]),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _section(String title, String subtitle, List<Widget> choices,
      {bool last = false}) {
    final p = context.palette;
    return Padding(
      padding: EdgeInsets.only(bottom: last ? 0 : 26),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title,
            style: TextStyle(
                color: p.text, fontSize: 15, fontWeight: FontWeight.w800)),
        const SizedBox(height: 3),
        Text(subtitle, style: TextStyle(color: p.textMuted, fontSize: 12)),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: choices),
      ]),
    );
  }

  Widget _choice(String label, bool selected, VoidCallback onSelected) {
    final p = context.palette;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onSelected(),
      showCheckmark: false,
      backgroundColor: p.surface,
      selectedColor: p.primarySoft,
      side: BorderSide(color: selected ? p.primary : p.border),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      labelStyle: TextStyle(
        color: selected ? p.primary : p.text,
        fontSize: 13,
        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 5),
    );
  }
}
