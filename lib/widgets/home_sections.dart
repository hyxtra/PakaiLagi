import 'package:flutter/material.dart';

import '../theme/app_palette.dart';
import 'accessible_tap.dart';

/// Ikon per kategori. Nama kategori disimpan di Firestore dan dipakai untuk
/// filter, jadi hanya ikonnya yang dipetakan di sini.
IconData categoryIcon(String name) => switch (name) {
      'Semua' => Icons.grid_view_rounded,
      'Pakaian' => Icons.checkroom_rounded,
      'Buku' => Icons.menu_book_rounded,
      'Furniture' => Icons.chair_alt_rounded,
      'Elektronik' => Icons.devices_rounded,
      'Peralatan Rumah Tangga' => Icons.kitchen_rounded,
      'Mainan' => Icons.toys_rounded,
      'Perlengkapan Bayi & Anak' => Icons.child_care_rounded,
      'Perlengkapan Sekolah' => Icons.school_rounded,
      'Perlengkapan Kantor' => Icons.work_outline_rounded,
      _ => Icons.category_rounded,
    };

/// Bar atas Beranda: avatar inisial, sapaan, lokasi profil, dan lonceng.
class HomeTopBar extends StatelessWidget {
  const HomeTopBar({
    super.key,
    required this.initials,
    required this.firstName,
    required this.areaLabel,
    required this.unreadNotifications,
    required this.onBellTap,
    required this.onLocationTap,
  });

  final String initials;
  final String firstName;

  /// Kosong bila pengguna belum mengisi kelurahan/kota di Profil.
  final String areaLabel;
  final int unreadNotifications;
  final VoidCallback onBellTap;
  final VoidCallback onLocationTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final hasArea = areaLabel.trim().isNotEmpty;
    return Row(
      children: [
        ExcludeSemantics(
          child: Container(
            width: 48,
            height: 48,
            alignment: Alignment.center,
            decoration:
                BoxDecoration(color: p.primarySoft, shape: BoxShape.circle),
            child: Text(initials,
                style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: p.primary)),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          // Nama + lokasi satu area sentuh (membuka Profil), tingginya
          // dibuat sama dengan avatar dan lonceng agar sejajar di tengah.
          child: AccessibleTap(
            onTap: onLocationTap,
            label: hasArea
                ? 'Halo, $firstName. Lokasi kamu: $areaLabel. Ketuk untuk mengubah di Profil'
                : 'Halo, $firstName. Atur lokasi di Profil',
            minSize: 48,
            borderRadius: BorderRadius.circular(10),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Halo, $firstName',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 17,
                        height: 1.2,
                        fontWeight: FontWeight.w800,
                        color: p.text)),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Icon(Icons.location_on_rounded,
                        size: 14, color: p.textMuted),
                    const SizedBox(width: 3),
                    Expanded(
                      child: Text(
                        hasArea ? areaLabel : 'Atur lokasi di Profil',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 12.5, height: 1.2, color: p.textMuted),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        AccessibleTap(
          onTap: onBellTap,
          label: unreadNotifications > 0
              ? 'Notifikasi, $unreadNotifications belum dibaca'
              : 'Notifikasi',
          tooltip: 'Notifikasi',
          borderRadius: BorderRadius.circular(24),
          child: SizedBox(
            width: 48,
            height: 48,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: p.surface,
                    shape: BoxShape.circle,
                    border: Border.all(color: p.border),
                  ),
                  child: Icon(Icons.notifications_none_rounded,
                      size: 22, color: p.text),
                ),
                if (unreadNotifications > 0)
                  Positioned(
                    top: 5,
                    right: 5,
                    child: Container(
                      constraints: const BoxConstraints(minWidth: 16),
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      alignment: Alignment.center,
                      height: 16,
                      decoration: BoxDecoration(
                        color: p.danger,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        unreadNotifications > 9 ? '9+' : '$unreadNotifications',
                        style: TextStyle(
                            color: p.onDanger,
                            fontSize: 10,
                            fontWeight: FontWeight.w800),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Deretan kategori berupa kotak ikon yang bisa digeser mendatar. Ukuran ikut
/// membesar bersama skala font agar label tidak terpotong.
class CategoryTileRow extends StatelessWidget {
  const CategoryTileRow({
    super.key,
    required this.categories,
    required this.selected,
    required this.onSelected,
  });

  final List<String> categories;
  final String selected;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.0);
    final tileWidth = 84.0 * (scale > 1.5 ? 1.5 : scale);
    final labelHeight = MediaQuery.textScalerOf(context).scale(11.5) * 1.3 * 2;
    final rowHeight = 56 + 6 + labelHeight + 8;
    return SizedBox(
      height: rowHeight,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        itemCount: categories.length,
        separatorBuilder: (_, __) => const SizedBox(width: 6),
        itemBuilder: (_, i) {
          final name = categories[i];
          final active = name == selected;
          return AccessibleTap(
            onTap: () => onSelected(name),
            label: 'Filter kategori $name',
            selected: active,
            radio: true,
            minSize: 0,
            borderRadius: BorderRadius.circular(16),
            child: SizedBox(
              width: tileWidth,
              child: Column(
                children: [
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: active ? p.primarySoft : p.surfaceAlt,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                          color: active ? p.primary : Colors.transparent,
                          width: 1.5),
                    ),
                    child: Icon(categoryIcon(name),
                        size: 26, color: active ? p.primary : p.textMuted),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    name,
                    maxLines: 2,
                    textAlign: TextAlign.center,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      height: 1.3,
                      fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                      color: active ? p.primary : p.textMuted,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
