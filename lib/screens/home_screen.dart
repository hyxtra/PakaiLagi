import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../business/item_filters.dart';
import '../models/item.dart';
import '../models/item_model.dart';
import '../providers/auth_provider.dart';
import '../providers/cloud_item_provider.dart';
import '../providers/notification_provider.dart';
import '../router/app_router.dart';
import '../theme/app_palette.dart';
import '../widgets/accessible_tap.dart';
import '../widgets/home_sections.dart';
import '../widgets/item_card.dart';

/// Batas lebar layar kecil/besar (dp). Di bawah ini: daftar 1 kolom (HP
/// portrait). Di atas ini: grid (tablet, HP landscape, browser lebar).
const double kWideBreakpoint = 360;

/// Batas lebar untuk grid 3 kolom (dp).
const double kExtraWideBreakpoint = 900;

/// Jumlah kolom daftar barang di Beranda menurut lebar yang tersedia.
/// Layar sangat sempit memakai satu kolom, HP dua kolom, layar lebar tiga.
int homeColumnsForWidth(double maxWidth) {
  if (maxWidth < kWideBreakpoint) return 1;
  if (maxWidth < kExtraWideBreakpoint) return 2;
  return 3;
}

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  String _query = '';
  String _cat = 'Semua';
  String _condition = 'Semua';
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  /// Konversi data Firestore Map → Item model agar bisa pakai ItemCard.
  Item _cloudMapToItem(ItemModel data) {
    return Item(
      id: data.id,
      title: data.title,
      category: data.category,
      description: data.description,
      ownerId: data.donorId,
      ownerName: data.ownerName,
      ownerPhone: '',
      status: ItemStatus.available,
      swatch: const Color(0xFFF4A27F),
      pickupMethods: data.availablePickupMethods,
      address: '',
      condition: data.condition,
      listingType: data.listingType,
      price: data.price,
      // Simpan Base64 string sebagai imageUrl, akan di-handle khusus
      imageUrl:
          data.imageBase64.isNotEmpty ? 'base64:${data.imageBase64}' : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final user = ref.watch(authProvider);
    final unreadNotifications =
        ref.watch(unreadCloudNotificationsCountProvider);

    final cloudAsync = ref.watch(cloudItemsStreamProvider);
    final cloudItems = cloudAsync.valueOrNull ?? const <ItemModel>[];
    final filtered = filterItems(
      items: cloudItems,
      query: _query,
      category: _cat,
      condition: _condition,
    ).map(_cloudMapToItem).toList(growable: false);
    final cats = ['Semua', ...kCategories.map((c) => c.name)];
    final chipHeight =
        MediaQuery.textScalerOf(context).scale(36).clamp(36.0, 80.0);
    final chipRowHeight = chipHeight < 48 ? 48.0 : chipHeight;

    // Header: sapaan, pencarian, banner, ringkasan, kategori, filter kondisi.
    // Seluruh Beranda menggulir sebagai satu kolom, sehingga tidak ada
    // overflow pada layar pendek maupun font besar.
    final profile = ref.watch(cloudProfileProvider).valueOrNull ?? user;
    final header = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
          child: HomeTopBar(
            initials: profile?.initials ?? '?',
            firstName: profile?.firstName ?? 'Teman',
            areaLabel: profile?.areaLabel ?? '',
            unreadNotifications: unreadNotifications,
            onBellTap: () => context.push(AppRoutes.notifications),
            onLocationTap: () => context.go(AppRoutes.profile),
          ),
        ),
        const SizedBox(height: 14),
        // Search
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: TextField(
            controller: _searchController,
            onChanged: (v) => setState(() {
              _query = v;
              if (v.trim().isEmpty) {
                _cat = 'Semua';
                _condition = 'Semua';
              }
            }),
            // Tombol keyboard "Cari" menutup keyboard agar hasil terlihat.
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => FocusScope.of(context).unfocus(),
            style: TextStyle(color: p.text),
            decoration: InputDecoration(
              hintText: 'Cari barang di sekitar kamu...',
              hintStyle: TextStyle(color: p.textMuted),
              prefixIcon:
                  Icon(Icons.search_rounded, color: p.textMuted, size: 22),
              suffixIcon: _query.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Hapus pencarian',
                      onPressed: () {
                        _searchController.clear();
                        setState(() {
                          _query = '';
                          _cat = 'Semua';
                          _condition = 'Semua';
                        });
                      },
                      icon: Icon(Icons.close_rounded,
                          color: p.textMuted, size: 20),
                    ),
              filled: true,
              fillColor: p.surface,
              contentPadding: const EdgeInsets.symmetric(vertical: 10),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(28),
                borderSide: BorderSide(color: p.border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(28),
                borderSide: BorderSide(color: p.border),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(28),
                borderSide: BorderSide(color: p.primary, width: 1.5),
              ),
            ),
          ),
        ),
        const SizedBox(height: 4),
        const SizedBox(height: 18),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Semantics(
            header: true,
            child: Text('Kategori',
                style: TextStyle(
                    fontSize: 16, fontWeight: FontWeight.w800, color: p.text)),
          ),
        ),
        const SizedBox(height: 10),
        CategoryTileRow(
          categories: cats,
          selected: _cat,
          onSelected: (c) => setState(() => _cat = c),
        ),
        const SizedBox(height: 6),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Text('Kondisi barang',
              style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: p.textMuted)),
        ),
        const SizedBox(height: 6),
        SizedBox(
          height: chipRowHeight,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            itemCount: ItemCondition.all.length + 1,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (_, index) {
              final condition =
                  index == 0 ? 'Semua' : ItemCondition.all[index - 1];
              final active = condition == _condition;
              return AccessibleTap(
                onTap: () => setState(() => _condition = condition),
                label: 'Filter kondisi $condition',
                selected: active,
                radio: true,
                borderRadius: BorderRadius.circular(30),
                child: Container(
                  height: chipHeight,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: active ? p.primarySoft : p.surface,
                    borderRadius: BorderRadius.circular(30),
                    border: Border.all(color: active ? p.primary : p.border),
                  ),
                  child: Text(condition,
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: active ? p.primary : p.textMuted)),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Semantics(
            header: true,
            child: Text('Barang di sekitar',
                style: TextStyle(
                    fontSize: 16, fontWeight: FontWeight.w800, color: p.text)),
          ),
        ),
        const SizedBox(height: 10),
      ],
    );
    // Isi di bawah header. [embedded] = true bila seluruh Beranda sedang
    // menggulir (mode layar pendek): isi tidak boleh punya scroll sendiri.
    Widget body({required bool embedded}) {
      if (cloudAsync.isLoading) {
        return _statusView(
          embedded,
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(
                  color: p.primary, semanticsLabel: 'Memuat daftar barang'),
              const SizedBox(height: 12),
              Text('Memuat barang…', style: TextStyle(color: p.textMuted)),
            ],
          ),
        );
      }
      if (cloudAsync.hasError) {
        return _statusView(
          embedded,
          Semantics(
            liveRegion: true,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Gagal memuat barang. Periksa koneksi kamu.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: p.textMuted)),
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: () => ref.invalidate(cloudItemsStreamProvider),
                  child: const Text('Coba lagi'),
                ),
              ],
            ),
          ),
        );
      }
      if (filtered.isEmpty) {
        return _statusView(
          embedded,
          Semantics(
            liveRegion: true,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const ExcludeSemantics(
                  child: Text('📦', style: TextStyle(fontSize: 48)),
                ),
                const SizedBox(height: 12),
                Text('Belum ada barang yang cocok.',
                    style: TextStyle(color: p.textMuted, fontSize: 14)),
              ],
            ),
          ),
        );
      }
      return _buildItemList(filtered, p, embedded: embedded);
    }

    return SafeArea(
      bottom: false,
      child: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            header,
            body(embedded: true),
          ],
        ),
      ),
    );
  }

  /// Tampilan Memuat / Error / Kosong. Pada mode pinned dipusatkan dan bisa
  /// di-scroll bila ruang lebih pendek dari isinya; pada mode embedded
  /// (Beranda sudah menggulir) cukup diberi jarak.
  Widget _statusView(bool embedded, Widget child) {
    if (!embedded) return _centeredScrollable(child);
    return SizedBox(
      width: double.infinity,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        child: Center(child: child),
      ),
    );
  }

  /// Memusatkan [child] di area daftar, tetapi tetap bisa di-scroll bila
  /// ruangnya lebih pendek dari isinya.
  Widget _centeredScrollable(Widget child) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        child: child,
      ),
    );
  }

  /// Daftar barang yang menyesuaikan lebar layar lewat [LayoutBuilder]:
  /// - maxWidth < 600  → ListView (1 kolom)
  /// - 600–899         → GridView 2 kolom
  /// - ≥ 900           → GridView 3 kolom
  ///
  /// [embedded] = true bila seluruh Beranda sudah menggulir (mode layar
  /// pendek): daftar ditampilkan setinggi isinya dan tidak menggulir sendiri.
  Widget _buildItemList(List<Item> items, AppPalette p,
      {required bool embedded}) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = homeColumnsForWidth(constraints.maxWidth);
        // Men-scroll daftar menutup keyboard pencarian.
        const dismiss = ScrollViewKeyboardDismissBehavior.onDrag;

        if (columns == 1) {
          return ListView.builder(
            keyboardDismissBehavior: dismiss,
            shrinkWrap: embedded,
            physics: embedded ? const NeverScrollableScrollPhysics() : null,
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            itemCount: items.length,
            itemBuilder: (_, i) => _buildItemCard(items[i]),
          );
        }

        // Grid dibuat per baris dengan IntrinsicHeight: kartu satu baris
        // otomatis sama tinggi mengikuti isinya yang terpanjang, tanpa tinggi
        // tetap yang bisa overflow atau menyisakan ruang kosong.
        final rows = <Widget>[];
        for (var start = 0; start < items.length; start += columns) {
          final chunk = items.skip(start).take(columns).toList();
          rows.add(IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var j = 0; j < columns; j++) ...[
                  if (j > 0) const SizedBox(width: 16),
                  Expanded(
                    child: j < chunk.length
                        ? _buildItemCard(chunk[j])
                        : const SizedBox.shrink(),
                  ),
                ],
              ],
            ),
          ));
        }
        final grid = Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(children: rows),
        );
        return embedded
            ? grid
            : SingleChildScrollView(
                keyboardDismissBehavior: dismiss, child: grid);
      },
    );
  }

  /// Kartu feed yang dipakai untuk barang cloud maupun lokal.
  Widget _buildItemCard(Item item) {
    return ItemCard(
      item: item,
      onTap: () => context.push(AppRoutes.itemDetail(item.id)),
    );
  }
}
