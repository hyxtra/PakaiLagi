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
import '../services/refresh_streams.dart';
import '../theme/app_palette.dart';
import '../widgets/catalog_filter_sheet.dart';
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

class _HomeScreenState extends ConsumerState<HomeScreen>
    with WidgetsBindingObserver {
  String _query = '';
  CatalogFilters _filters = const CatalogFilters();
  final _searchController = TextEditingController();
  final _searchFocus = FocusNode();
  bool _keyboardWasVisible = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeMetrics() {
    if (!mounted) return;
    final visible = View.of(context).viewInsets.bottom > 0;
    if (_keyboardWasVisible && !visible && _searchFocus.hasFocus) {
      _searchFocus.unfocus();
    }
    _keyboardWasVisible = visible;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _searchController.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  Future<void> _openFilters() async {
    FocusScope.of(context).unfocus();
    final result = await showModalBottomSheet<CatalogFilterResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.palette.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      clipBehavior: Clip.antiAlias,
      builder: (_) => CatalogFilterSheet(initial: _filters),
    );
    if (!mounted || result == null) return;
    setState(() {
      _filters = result.filters;
      if (result.clearSearch) {
        _query = '';
        _searchController.clear();
      }
    });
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
      category: _filters.category,
      condition: _filters.condition,
      listingType: _filters.listingType,
      sort: _filters.sort,
    ).map(_cloudMapToItem).toList(growable: false);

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
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchController,
                  focusNode: _searchFocus,
                  onChanged: (value) => setState(() => _query = value),
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => FocusScope.of(context).unfocus(),
                  onTapOutside: (_) => FocusScope.of(context).unfocus(),
                  style: TextStyle(color: p.text),
                  decoration: InputDecoration(
                    hintText: 'Cari barang di sekitar kamu...',
                    hintStyle: TextStyle(color: p.textMuted),
                    prefixIcon: Icon(Icons.search_rounded, color: p.textMuted),
                    suffixIcon: _query.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Hapus pencarian',
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _query = '');
                            },
                            icon: Icon(Icons.close_rounded, color: p.textMuted),
                          ),
                    filled: true,
                    fillColor: p.surface,
                    contentPadding: const EdgeInsets.symmetric(vertical: 10),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(18),
                      borderSide: BorderSide(color: p.border),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(18),
                      borderSide: BorderSide(color: p.border),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(18),
                      borderSide: BorderSide(color: p.primary, width: 1.5),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Semantics(
                button: true,
                label: _filters.activeCount == 0
                    ? 'Buka filter'
                    : 'Buka filter, ${_filters.activeCount} filter aktif',
                child: Tooltip(
                  message: 'Filter dan urutkan',
                  child: Material(
                    color: _filters.activeCount > 0 ? p.primarySoft : p.surface,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                      side: BorderSide(
                        color: _filters.activeCount > 0 ? p.primary : p.border,
                      ),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      excludeFromSemantics: true,
                      onTap: _openFilters,
                      child: SizedBox(
                        width: 64,
                        height: 54,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.tune_rounded,
                                    color: p.primary, size: 21),
                                const SizedBox(height: 1),
                                Text('Filter',
                                    style: TextStyle(
                                        color: p.primary,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700)),
                              ],
                            ),
                            if (_filters.activeCount > 0)
                              Positioned(
                                top: 5,
                                right: 5,
                                child: Container(
                                  padding: const EdgeInsets.all(3),
                                  constraints: const BoxConstraints(
                                      minWidth: 18, minHeight: 18),
                                  decoration: BoxDecoration(
                                      color: p.primary, shape: BoxShape.circle),
                                  child: Text(
                                    '${_filters.activeCount}',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                        color: p.onPrimary,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w800),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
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
      return const SizedBox.shrink();
    }

    final showList =
        !cloudAsync.isLoading && !cloudAsync.hasError && filtered.isNotEmpty;
    return SafeArea(
      bottom: false,
      child: LayoutBuilder(
        builder: (context, constraints) => RefreshIndicator(
          color: p.primary,
          onRefresh: () => refreshStreams([
            () => ref.refresh(cloudItemsStreamProvider.future),
            () => ref.refresh(cloudProfileProvider.future),
            () => ref.refresh(cloudNotificationsProvider.future),
          ]),
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            slivers: [
              SliverToBoxAdapter(child: header),
              if (showList)
                _buildItemSliver(filtered, constraints.maxWidth)
              else
                SliverToBoxAdapter(child: body(embedded: true)),
            ],
          ),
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

  /// Daftar barang sebagai sliver: hanya baris yang terlihat di layar yang
  /// dibangun, jadi tetap ringan walau barangnya banyak.
  /// - lebar < 360  : 1 kolom
  /// - 360-899      : grid 2 kolom
  /// - >= 900       : grid 3 kolom
  /// Grid dibuat per baris dengan IntrinsicHeight: kartu satu baris otomatis
  /// sama tinggi mengikuti isinya, tanpa tinggi tetap yang bisa overflow.
  Widget _buildItemSliver(List<Item> items, double maxWidth) {
    final columns = homeColumnsForWidth(maxWidth);
    const padding = EdgeInsets.fromLTRB(20, 0, 20, 20);
    if (columns == 1) {
      return SliverPadding(
        padding: padding,
        sliver: SliverList.builder(
          itemCount: items.length,
          itemBuilder: (_, i) => _buildItemCard(items[i]),
        ),
      );
    }
    final rowCount = (items.length / columns).ceil();
    return SliverPadding(
      padding: padding,
      sliver: SliverList.builder(
        itemCount: rowCount,
        itemBuilder: (_, row) {
          final chunk = items.skip(row * columns).take(columns).toList();
          return IntrinsicHeight(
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
          );
        },
      ),
    );
  }

  /// Kartu feed yang dipakai untuk barang cloud maupun lokal.
  Widget _buildItemCard(Item item) {
    // RepaintBoundary: kartu yang tidak berubah tidak digambar ulang saat
    // daftar menggulir.
    return RepaintBoundary(
      child: ItemCard(
        item: item,
        onTap: () => context.push(AppRoutes.itemDetail(item.id)),
      ),
    );
  }
}
