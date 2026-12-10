import 'package:flutter/material.dart';

import '../business/share_formatter.dart';
import '../models/item.dart';
import '../theme/app_palette.dart';
import 'accessible_tap.dart';
import 'photo_placeholder.dart';

class ItemCard extends StatelessWidget {
  const ItemCard({super.key, required this.item, required this.onTap});

  final Item item;
  final VoidCallback onTap;

  /// Kalimat yang dibacakan pembaca layar untuk satu kartu barang.
  static String semanticLabel(Item item) =>
      '${item.title}. Kategori ${item.category}. '
      'Kondisi ${item.condition}. '
      '${ShareFormatter.priceLabel(listingType: item.listingType, price: item.price)}. '
      'Status ${item.status.label.toLowerCase()}. '
      'Pemberi ${item.ownerName}. Ketuk dua kali untuk membuka detail.';

  /// Teks harga di kartu: "Gratis" atau "Tebus Rp15.000".
  static String priceText(Item item) =>
      item.listingType == ListingType.tebusMurah
          ? 'Tebus ${ShareFormatter.formatRupiah(item.price)}'
          : 'Gratis';

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AccessibleTap(
        onTap: onTap,
        label: semanticLabel(item),
        borderRadius: BorderRadius.circular(14),
        minSize: 0,
        child: Container(
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: p.border, width: 1),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AspectRatio(
                aspectRatio: 1.4,
                child: LayoutBuilder(builder: (context, constraints) {
                  final width = (constraints.maxWidth *
                          MediaQuery.devicePixelRatioOf(context))
                      .ceil()
                      .clamp(1, 720);
                  return PhotoPlaceholder(
                      item: item, height: 220, radius: 0, decodeWidth: width);
                }),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Urutan: nama barang, kategori, harga, kondisi, pemberi.
                    // Katalog hanya berisi barang tersedia, jadi lencana
                    // status tidak ditampilkan di sini.
                    Text(
                      item.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          height: 1.25,
                          color: p.text),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      item.category,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 11.5,
                          color: p.textMuted,
                          fontWeight: FontWeight.w600),
                    ),
                    if (item.address.trim().isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(item.address,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 11.5, color: p.textMuted)),
                    ],
                    const SizedBox(height: 8),
                    Text(
                      priceText(item),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: p.primary),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 1),
                          child: Icon(Icons.verified_outlined,
                              size: 13, color: p.textMuted),
                        ),
                        const SizedBox(width: 4),
                        // Tidak dipotong: bila sempit, teks turun ke baris
                        // berikutnya.
                        Expanded(
                          child: Text(item.condition,
                              style:
                                  TextStyle(fontSize: 12, color: p.textMuted)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(Icons.person_outline,
                            size: 13, color: p.textMuted),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            item.ownerName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style:
                                TextStyle(fontSize: 12.5, color: p.textMuted),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
