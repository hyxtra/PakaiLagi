import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../business/image_base64.dart';
import '../business/image_compressor.dart';

import '../data/pickup_methods.dart';
import '../models/app_user.dart';
import '../models/item.dart' show ItemCondition, ListingType;
import '../models/item_model.dart';
import '../notifiers/item_notifier.dart';
import '../notifiers/item_state.dart';
import '../providers/auth_provider.dart';
import '../providers/cloud_item_provider.dart';
import '../repositories/firebase_repository.dart';
import '../router/app_router.dart';
import '../services/user_messages.dart';
import '../theme/app_palette.dart';
import '../widgets/blurred_loading_overlay.dart';
import '../validators/item_validator.dart';
import '../widgets/accessible_tap.dart';
import '../widgets/form_field_widget.dart';
import '../widgets/progress_dialog.dart';

// =============================================================================
// FILE 5: post_item_screen.dart
// UI form lengkap dengan penanganan 6 kondisi state:
//   1. Initial loading (spinner)
//   2. Data berhasil dimuat (form)
//   3. Empty state (tidak ada kategori)
//   4. Error state + tombol retry
//   5. Validasi input form (pesan merah)
//   6. Loading saat submit (tombol disabled + spinner)
//
// Fitur yang ada:
//   - Upload / preview foto (image_picker)
//   - Alamat penjemputan diambil dari alamat profil (diisi di menu Profil,
//     bisa memakai GPS). Form menampilkan alamat lengkap; pengguna lain
//     hanya melihat kelurahan & kota.
//   - Multi-select metode pengambilan
//   - Tombol "Post" → simpan langsung ke Firestore + Base64
//
// Widget ini HANYA bertanggung jawab menampilkan UI.
// Semua logika bisnis ada di PostItemNotifier dan CloudItemNotifier.
// =============================================================================

class PostItemScreen extends ConsumerStatefulWidget {
  const PostItemScreen({super.key, this.initialItem});

  final ItemModel? initialItem;

  @override
  ConsumerState<PostItemScreen> createState() => _PostItemScreenState();
}

class _PostItemScreenState extends ConsumerState<PostItemScreen> {
  // ── Controller & state form ──
  final _titleCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _priceCtrl = TextEditingController();
  final _descFocus = FocusNode();
  final _scrollCtrl = ScrollController();

  /// Penanda tiap bagian form, dipakai untuk scroll ke isian yang salah.
  final Map<String, GlobalKey> _sectionKeys = {
    for (final key in const [
      'image',
      'title',
      'category',
      'condition',
      'listingType',
      'price',
      'desc',
      'methods',
      'addr'
    ])
      key: GlobalKey(debugLabel: 'section-$key'),
  };

  String? _selectedCategory;
  String _selectedCondition = ItemCondition.good;
  String _listingType = ListingType.gratis;
  final Set<String> _selectedMethods = {}; // multi-select
  final List<XFile> _pickedImages = []; // urutan pertama menjadi sampul
  final List<String> _existingImages = [];

  /// Guard double-submit. State PublishLoading di provider baru terpasang
  /// SETELAH wait readAsBytes(), jadi dua ketukan cepat bisa lolos dan
  /// membuat dua dokumen. Flag lokal ini aktif sebelum wait pertama dan
  /// bertahan sampai seluruh proses (termasuk jeda 300 ms provider) selesai.
  bool _submitting = false;

  int get _photoCount => _existingImages.length + _pickedImages.length;

  @override
  void initState() {
    super.initState();
    final item = widget.initialItem;
    if (item == null) return;
    _titleCtrl.text = item.title;
    _descCtrl.text = item.description;
    _priceCtrl.text = item.price == 0 ? '' : item.price.toString();
    _selectedCategory = item.category;
    _selectedCondition = item.condition;
    _listingType = item.listingType;
    _selectedMethods.addAll(item.availablePickupMethods);
    _existingImages.addAll(item.allImageBase64);
  }

  // ── KONDISI 5: Map error validasi per-field ──
  final Map<String, String> _validationErrors = {};

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    _priceCtrl.dispose();
    _descFocus.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  /// Profil cloud adalah sumber utama alamat; profil mock lokal hanya
  /// cadangan selama profil cloud belum termuat.
  AppUser? _profile() =>
      ref.read(cloudProfileProvider).valueOrNull ?? ref.read(authProvider);

  // ---------------------------------------------------------------------------
  // IMAGE PICKER
  // ---------------------------------------------------------------------------

  Future<void> _pickImage() async {
    if (_photoCount >= ImageBase64.maxPhotoCount) {
      AppMessenger.of(context).info('Maksimal 5 foto untuk satu barang.');
      return;
    }
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Pilih dari Galeri'),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined),
              title: const Text('Ambil Foto'),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
          ],
        ),
      ),
    );
    if (source == null) return;
    List<XFile> results = [];
    try {
      // Batasi dimensi dan kualitas agar foto kamera resolusi tinggi tidak
      // membebani memori saat dibaca dan dienkode menjadi Base64.
      if (source == ImageSource.gallery) {
        results = await ImagePicker().pickMultiImage(
          limit: ImageBase64.maxPhotoCount - _photoCount,
          maxWidth: 1024,
          maxHeight: 1024,
          imageQuality: 75,
        );
      } else {
        final result = await ImagePicker().pickImage(
          source: source,
          maxWidth: 1024,
          maxHeight: 1024,
          imageQuality: 75,
        );
        if (result != null) results = [result];
      }
    } catch (_) {
      // Mis. izin kamera/galeri ditolak. Sebelumnya error ini tidak
      // tertangani dan pengguna tidak mendapat penjelasan.
      if (mounted) {
        AppMessenger.of(context).error(source == ImageSource.camera
            ? 'Kamera tidak bisa dibuka. Periksa izin kamera di Pengaturan HP.'
            : 'Galeri tidak bisa dibuka. Periksa izin foto di Pengaturan HP.');
      }
      return;
    }
    if (results.isEmpty || !mounted) return;
    final remaining = ImageBase64.maxPhotoCount - _photoCount;
    setState(() {
      _pickedImages.addAll(results.take(remaining));
      _validationErrors.remove('image');
    });
  }

  void _removePhoto(int index) {
    setState(() {
      if (index < _existingImages.length) {
        _existingImages.removeAt(index);
      } else {
        _pickedImages.removeAt(index - _existingImages.length);
      }
      _validationErrors.remove('image');
    });
  }

  // ---------------------------------------------------------------------------
  // VALIDASI INPUT (Kondisi 5)
  // ---------------------------------------------------------------------------

  /// Validasi semua field. Return true jika valid, false jika ada error.
  ///
  /// Aturan validasi terpusat di [ItemValidator] (Separation of Concerns / DRY).
  bool _validateForm() {
    final errors = <String, String>{};

    // ── Gunakan ItemValidator sebagai sumber kebenaran ──
    final titleErr = ItemValidator.validateTitle(_titleCtrl.text);
    if (titleErr != null) errors['title'] = titleErr;

    final categoryErr = ItemValidator.validateCategory(_selectedCategory);
    if (categoryErr != null) errors['category'] = categoryErr;

    if (!ItemCondition.all.contains(_selectedCondition)) {
      errors['condition'] = 'Pilih kondisi barang';
    }
    final listingTypeErr = ItemValidator.validateListingType(_listingType);
    if (listingTypeErr != null) errors['listingType'] = listingTypeErr;
    final priceErr = ItemValidator.validateListingPrice(
      listingType: _listingType,
      price: int.tryParse(_priceCtrl.text.trim()),
    );
    if (priceErr != null) errors['price'] = priceErr;

    // Deskripsi wajib diisi (bukan hanya 5 karakter) — pesan lebih jelas
    final descValue = _descCtrl.text.trim();
    if (descValue.isEmpty) {
      errors['desc'] = 'Deskripsi wajib diisi';
    } else {
      final descErr = ItemValidator.validateDescription(descValue);
      if (descErr != null) errors['desc'] = descErr;
    }

    final methodsErr = ItemValidator.validatePickupMethods(_selectedMethods);
    if (methodsErr != null) errors['methods'] = methodsErr;

    if (widget.initialItem == null && _profile()?.hasPickupAddress != true) {
      errors['addr'] =
          'Lengkapi alamat pengambilan di menu Profil terlebih dahulu';
    }

    setState(() {
      _validationErrors
        ..clear()
        ..addAll(errors);
    });

    return errors.isEmpty;
  }

  // ---------------------------------------------------------------------------
  // PUBLISH KE CLOUD HANDLER — Firebase Firestore + Base64
  // ---------------------------------------------------------------------------

  /// Publish barang langsung ke Firestore.
  /// Gambar di-encode menjadi Base64 string (tanpa Firebase Storage).
  Future<void> _handlePublishToCloud() async {
    // Guard pertama: abaikan ketukan kedua selagi proses sebelumnya berjalan.
    if (_submitting) return;
    // Tutup keyboard agar pesan hasil dan isian yang salah tidak tertutup.
    FocusScope.of(context).unfocus();
    final isFormValid = _validateForm();
    final hasImage = _photoCount > 0;
    if (!hasImage) {
      setState(() {
        _validationErrors['image'] = 'Foto barang wajib ditambahkan untuk post';
      });
      if (mounted) {
        AppMessenger.of(context)
            .error('Tambahkan foto barang dulu sebelum post.');
      }
    }
    final profile = _profile();
    if (!isFormValid || !hasImage || profile == null) {
      // Tombol Post ada di paling bawah, sedangkan isian yang salah bisa di
      // atas layar. Scroll ke isian pertama agar pengguna tahu kenapa post
      // tidak terkirim.
      _scrollToFirstError();
      if (hasImage && mounted) {
        final count = _validationErrors.length;
        AppMessenger.of(context)
            .error('Lengkapi $count isian yang ditandai merah.');
      }
      return;
    }

    final messenger = AppMessenger.of(context);
    WriteOutcome? outcome;
    String? errorMessage;
    setState(() => _submitting = true);
    try {
      // Baca bytes dari XFile (kompatibel web + mobile). Login Firebase
      // dipastikan di repository lewat ensureSignedIn().
      final newPhotos = await Future.wait(_pickedImages.map((photo) async =>
          ImageCompressor.compressToFit(await photo.readAsBytes())));
      final currentPhotos = _existingImages
          .map(ImageBase64.decodeOrNull)
          .whereType<Uint8List>()
          .toList(growable: false);
      var photoBytes = [...currentPhotos, ...newPhotos];
      if (photoBytes.length > 1) {
        photoBytes = await Future.wait(
            photoBytes.map((bytes) => ImageCompressor.compressToFit(
                  bytes,
                  maxBytes: ImageCompressor.maxPhotoBytes,
                )));
      }
      if (photoBytes.isEmpty) {
        throw ArgumentError('Tambahkan minimal satu foto barang.');
      }
      final pickupMethods =
          kPickupMethodNames.where(_selectedMethods.contains).toList();
      final price = _listingType == ListingType.gratis
          ? 0
          : int.tryParse(_priceCtrl.text.trim()) ?? 0;
      final editing = widget.initialItem;
      if (editing != null) {
        outcome = await awaitWrite(
          ref.read(firebaseRepositoryProvider).updateItemContent(
                itemId: editing.id,
                title: _titleCtrl.text.trim(),
                category: _selectedCategory!,
                description: _descCtrl.text.trim(),
                imageBytes: photoBytes.first,
                additionalImageBytes: photoBytes.skip(1).toList(),
                ownerName: profile.name,
                kelurahan: editing.kelurahan,
                kota: editing.kota,
                pickupMethods: pickupMethods,
                condition: _selectedCondition,
                listingType: _listingType,
                price: price,
              ),
        );
      } else {
        final notifier = ref.read(cloudItemNotifierProvider.notifier);
        outcome = photoBytes.length == 1 &&
                _selectedCondition == ItemCondition.good &&
                _listingType == ListingType.gratis
            ? await notifier.publishItem(
                title: _titleCtrl.text.trim(),
                category: _selectedCategory!,
                description: _descCtrl.text.trim(),
                imageBytes: photoBytes.first,
                ownerName: profile.name,
                pickupAddress: profile,
                pickupMethods: pickupMethods,
              )
            : await notifier.publishItemWithPhotos(
                title: _titleCtrl.text.trim(),
                category: _selectedCategory!,
                description: _descCtrl.text.trim(),
                imageBytes: photoBytes.first,
                additionalImageBytes: photoBytes.skip(1).toList(),
                ownerName: profile.name,
                pickupAddress: profile,
                pickupMethods: pickupMethods,
                condition: _selectedCondition,
                listingType: _listingType,
                price: price,
              );
        final state = ref.read(cloudItemNotifierProvider);
        if (state is PublishError) errorMessage = state.message;
      }
    } catch (error) {
      errorMessage = friendlyError(error,
          fallback: widget.initialItem == null
              ? 'Gagal membaca foto. Pilih ulang foto lalu coba lagi.'
              : 'Gagal menyimpan perubahan barang. Periksa koneksi lalu coba lagi.');
    }

    // Selalu dilepas, apa pun hasilnya, agar tombol tidak terkunci selamanya.
    if (mounted) {
      setState(() => _submitting = false);
    } else {
      _submitting = false;
    }
    if (!mounted) return;
    if (outcome != null) {
      if (widget.initialItem != null) {
        if (outcome == WriteOutcome.synced) {
          messenger.success('Perubahan barang berhasil disimpan.');
          context.pop();
        } else {
          messenger.info(
              'Perubahan barang belum dikonfirmasi server. $queuedSuffix');
        }
        return;
      }
      _resetForm();
      final seeAction = SnackBarAction(
        label: 'Lihat',
        textColor: outcome == WriteOutcome.synced
            ? context.palette.onPrimary
            : Colors.white,
        onPressed: () {
          if (mounted) context.go(AppRoutes.home);
        },
      );
      // Hijau hanya bila server sudah mengonfirmasi; bila masih menunggu
      // koneksi, pesannya netral agar tidak menjanjikan hal yang belum pasti.
      if (outcome == WriteOutcome.synced) {
        messenger.success('Barang berhasil diposting!', action: seeAction);
      } else {
        messenger.info(
            'Posting barang belum dikonfirmasi server. $queuedSuffix',
            action: seeAction);
      }
    } else {
      showAppSnackBar(
          messenger, errorMessage ?? 'Gagal memposting barang. Coba lagi.',
          isError: true);
    }
  }

  /// Urutan bagian form dari atas ke bawah.
  static const _fieldOrder = [
    'image',
    'title',
    'category',
    'condition',
    'listingType',
    'price',
    'desc',
    'methods',
    'addr'
  ];

  void _scrollToFirstError() {
    final first =
        _fieldOrder.firstWhere(_validationErrors.containsKey, orElse: () => '');
    if (first.isEmpty) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _sectionKeys[first]?.currentContext;
      if (ctx != null) {
        Scrollable.ensureVisible(ctx,
            duration: const Duration(milliseconds: 300),
            alignment: 0.1,
            curve: Curves.easeOut);
      } else if (_scrollCtrl.hasClients) {
        // Bagian di luar cache ListView belum ter-build; semua bagian berada
        // di atas tombol Post, jadi scroll ke atas.
        _scrollCtrl.animateTo(0,
            duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
      }
    });
  }

  /// Reset semua field form ke kondisi awal.
  void _resetForm() {
    _titleCtrl.clear();
    _descCtrl.clear();
    _priceCtrl.clear();
    setState(() {
      _selectedCategory = null;
      _selectedCondition = ItemCondition.good;
      _listingType = ListingType.gratis;
      _selectedMethods.clear();
      _pickedImages.clear();
      _existingImages.clear();
      _validationErrors.clear();
    });
  }

  // ===========================================================================
  // BUILD — Memilih tampilan berdasarkan state dari Notifier
  // ===========================================================================

  @override
  Widget build(BuildContext context) {
    final postState = ref.watch(postItemNotifierProvider);
    final publishState = ref.watch(cloudItemNotifierProvider);
    final p = Theme.of(context).extension<AppPalette>()!;
    final profile =
        ref.watch(cloudProfileProvider).valueOrNull ?? ref.watch(authProvider);

    // Cek apakah sedang dalam proses publish ke cloud
    final isPublishing = publishState is PublishLoading;

    final scaffold = Scaffold(
      backgroundColor: p.bg,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── HEADER ──
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: p.border)),
              ),
              child: Text(
                widget.initialItem == null ? 'Posting Barang' : 'Edit Barang',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: p.text,
                ),
              ),
            ),

            // ── KONTEN UTAMA — switch berdasarkan state ──
            Expanded(
              child: switch (postState) {
                // ━━ KONDISI 1: Initial Loading ━━
                PostItemLoading() => _buildLoading(p),

                // ━━ KONDISI 3: Empty State ━━
                PostItemEmpty() => _buildEmpty(p),

                // ━━ KONDISI 4: Error State + Retry ━━
                PostItemError(message: final msg) => _buildError(p, msg),

                // ━━ KONDISI 2, 5, 6: Form ━━
                PostItemLoaded() =>
                  _buildForm(p, postState, profile, isPublishing),
              },
            ),
          ],
        ),
      ),
    );

    return Stack(
      children: [
        scaffold,
        if (isPublishing || _submitting)
          BlurredLoadingOverlay(
              message: widget.initialItem == null
                  ? 'Menyimpan barang...'
                  : 'Menyimpan perubahan...'),
      ],
    );
  }

  // ===========================================================================
  // KONDISI 1: Initial Loading
  // ===========================================================================

  Widget _buildLoading(AppPalette p) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircularProgressIndicator(color: p.primary),
          const SizedBox(height: 16),
          Text(
            'Memuat data kategori...',
            style: TextStyle(color: p.textMuted, fontSize: 14),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // KONDISI 3: Empty State
  // ===========================================================================

  Widget _buildEmpty(AppPalette p) {
    return RefreshIndicator(
      color: p.primary,
      onRefresh: () =>
          ref.read(postItemNotifierProvider.notifier).loadCategories(),
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverFillRemaining(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.category_outlined, size: 64, color: p.textMuted),
                    const SizedBox(height: 16),
                    Text(
                      'Belum Ada Kategori',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: p.text,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Data kategori barang belum tersedia.\nSilakan coba lagi nanti.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          fontSize: 14, color: p.textMuted, height: 1.5),
                    ),
                    const SizedBox(height: 24),
                    OutlinedButton.icon(
                      onPressed: () => ref
                          .read(postItemNotifierProvider.notifier)
                          .loadCategories(),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: p.primary,
                        side: BorderSide(color: p.primary),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      icon: const Icon(Icons.refresh, size: 18),
                      label: const Text('Muat Ulang'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // KONDISI 4: Error State + Tombol Retry
  // ===========================================================================

  Widget _buildError(AppPalette p, String message) {
    return RefreshIndicator(
      color: p.primary,
      onRefresh: () =>
          ref.read(postItemNotifierProvider.notifier).loadCategories(),
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverFillRemaining(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.cloud_off_rounded, size: 64, color: p.danger),
                    const SizedBox(height: 16),
                    Text(
                      'Terjadi Kesalahan',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: p.text,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      message,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          fontSize: 14, color: p.textMuted, height: 1.5),
                    ),
                    const SizedBox(height: 24),
                    ElevatedButton.icon(
                      onPressed: () => ref
                          .read(postItemNotifierProvider.notifier)
                          .loadCategories(),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: p.primary,
                        foregroundColor: p.onPrimary,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 24, vertical: 12),
                      ),
                      icon: const Icon(Icons.refresh, size: 18),
                      label: const Text('Coba Lagi',
                          style: TextStyle(fontWeight: FontWeight.w700)),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // KONDISI 2: Form (Data Berhasil Dimuat)
  // + KONDISI 5: Validasi Input
  // + KONDISI 6: Loading Saat Submit
  // ===========================================================================

  Widget _buildForm(AppPalette p, PostItemLoaded loadedState, AppUser? profile,
      bool isPublishing) {
    final isSubmitting =
        loadedState.isSubmitting || isPublishing || _submitting;

    return ListView(
      controller: _scrollCtrl,
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
      children: [
        // ── Foto Barang ──
        _label(p, 'Foto Barang', sectionKey: _sectionKeys['image']),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (var index = 0; index < _photoCount; index++)
              _photoTile(p, index, isSubmitting),
            if (_photoCount < ImageBase64.maxPhotoCount)
              AccessibleTap(
                onTap: isSubmitting ? null : _pickImage,
                label: 'Tambah foto barang. Maksimal 5 foto.',
                borderRadius: BorderRadius.circular(14),
                minSize: 0,
                child: Container(
                  width: 104,
                  height: 132,
                  decoration: BoxDecoration(
                    color: p.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: p.border),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.add_photo_alternate_outlined,
                          size: 34, color: p.textMuted),
                      const SizedBox(height: 8),
                      Text('Tambah Foto',
                          style: TextStyle(color: p.textMuted, fontSize: 12)),
                      Text('$_photoCount/5',
                          style: TextStyle(color: p.textMuted, fontSize: 11)),
                    ],
                  ),
                ),
              ),
          ],
        ),
        if (_validationErrors['image'] != null)
          AppErrorText(_validationErrors['image']!),

        const SizedBox(height: 20),

        // ── Field: Judul Barang ──
        AppLabeledField(
          label: 'Judul Barang',
          sectionKey: _sectionKeys['title'],
          controller: _titleCtrl,
          hint: 'Mis. Meja Belajar Kayu Jati Belanda',
          enabled: !isSubmitting,
          error: _validationErrors['title'],
          // "Next" langsung ke Deskripsi (melewati chip kategori).
          textInputAction: TextInputAction.next,
          onSubmitted: (_) => _descFocus.requestFocus(),
          textCapitalization: TextCapitalization.sentences,
        ),

        const SizedBox(height: 20),

        // ── Field: Kategori (chip selector) ──
        _label(p, 'Kategori', sectionKey: _sectionKeys['category']),
        // ── KONDISI 5: Error validasi untuk kategori ──
        if (_validationErrors['category'] != null)
          AppErrorText(_validationErrors['category']!),
        const SizedBox(height: 4),
        Wrap(
          spacing: 8,
          // Area sentuh chip sudah 48 dp (lebih tinggi dari tampilannya), jadi
          // jarak antarbaris dikurangi agar tampilan tetap rapat.
          runSpacing: 0,
          children: [
            for (final cat in loadedState.categories)
              _chip(
                p,
                label: '${cat.emoji} ${cat.name}',
                semanticLabel: 'Kategori ${cat.name}',
                radio: true,
                selected: _selectedCategory == cat.name,
                enabled: !isSubmitting,
                onTap: () => setState(() {
                  _selectedCategory = cat.name;
                  _validationErrors.remove('category');
                }),
              ),
          ],
        ),

        const SizedBox(height: 20),

        // ── Field: Deskripsi ──
        _label(p, 'Kondisi Barang', sectionKey: _sectionKeys['condition']),
        if (_validationErrors['condition'] != null)
          AppErrorText(_validationErrors['condition']!),
        Wrap(
          spacing: 8,
          children: [
            for (final condition in ItemCondition.all)
              _chip(
                p,
                label: condition,
                semanticLabel: 'Kondisi $condition',
                radio: true,
                selected: _selectedCondition == condition,
                enabled: !isSubmitting,
                onTap: () => setState(() {
                  _selectedCondition = condition;
                  _validationErrors.remove('condition');
                }),
              ),
          ],
        ),
        const SizedBox(height: 20),
        _label(p, 'Jenis Penawaran', sectionKey: _sectionKeys['listingType']),
        if (_validationErrors['listingType'] != null)
          AppErrorText(_validationErrors['listingType']!),
        Wrap(
          spacing: 8,
          children: [
            _chip(
              p,
              label: 'Gratis',
              semanticLabel: 'Barang gratis',
              radio: true,
              selected: _listingType == ListingType.gratis,
              enabled: !isSubmitting,
              onTap: () => setState(() {
                _listingType = ListingType.gratis;
                _priceCtrl.clear();
                _validationErrors.remove('listingType');
                _validationErrors.remove('price');
              }),
            ),
            _chip(
              p,
              label: 'Tebus Murah',
              semanticLabel: 'Tebus murah maksimal Rp50.000',
              radio: true,
              selected: _listingType == ListingType.tebusMurah,
              enabled: !isSubmitting,
              onTap: () => setState(() {
                _listingType = ListingType.tebusMurah;
                _validationErrors.remove('listingType');
              }),
            ),
          ],
        ),
        if (_listingType == ListingType.tebusMurah) ...[
          const SizedBox(height: 12),
          AppLabeledField(
            label: 'Harga tebus (maksimal Rp50.000)',
            sectionKey: _sectionKeys['price'],
            controller: _priceCtrl,
            hint: 'Contoh: 10000',
            enabled: !isSubmitting,
            error: _validationErrors['price'],
            keyboardType: TextInputType.number,
          ),
        ],
        const SizedBox(height: 20),

        AppLabeledField(
          label: 'Deskripsi',
          sectionKey: _sectionKeys['desc'],
          controller: _descCtrl,
          focusNode: _descFocus,
          hint: 'Ceritakan kondisi barang, ukuran, dll…',
          maxLines: 4,
          enabled: !isSubmitting,
          error: _validationErrors['desc'],
          textCapitalization: TextCapitalization.sentences,
        ),

        const SizedBox(height: 20),

        // ── Field: Metode Pengambilan (multi-select chip) ──
        _label(p, 'Metode Pengambilan', sectionKey: _sectionKeys['methods']),
        if (_validationErrors['methods'] != null)
          AppErrorText(_validationErrors['methods']!),
        const SizedBox(height: 4),
        Wrap(
          spacing: 8,
          // Area sentuh chip sudah 48 dp (lebih tinggi dari tampilannya), jadi
          // jarak antarbaris dikurangi agar tampilan tetap rapat.
          runSpacing: 0,
          children: [
            for (final (method, emoji, _) in kPickupMethods)
              _chip(
                p,
                label: '$emoji $method',
                semanticLabel: 'Metode $method',
                selected: _selectedMethods.contains(method),
                enabled: !isSubmitting,
                onTap: () => setState(() {
                  if (_selectedMethods.contains(method)) {
                    _selectedMethods.remove(method);
                  } else {
                    _selectedMethods.add(method);
                    _validationErrors.remove('methods');
                  }
                }),
              ),
          ],
        ),

        const SizedBox(height: 20),

        // ── Field: Alamat Penjemputan ──
        if (widget.initialItem == null) ...[
          _label(p, 'Alamat Penjemputan', sectionKey: _sectionKeys['addr']),
          _pickupAddressCard(p, profile, isSubmitting),
          if (_validationErrors['addr'] != null)
            AppErrorText(_validationErrors['addr']!),
        ] else
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: p.border),
            ),
            child: Row(
              children: [
                Icon(Icons.location_on_outlined, color: p.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Lokasi pengambilan tetap memakai alamat pada barang ini.',
                    style: TextStyle(color: p.textMuted, height: 1.4),
                  ),
                ),
              ],
            ),
          ),

        const SizedBox(height: 28),

        // ── Tombol Utama: Publish (Firestore) ──
        SizedBox(
          height: 54,
          child: ElevatedButton(
            onPressed: isSubmitting ? null : _handlePublishToCloud,
            style: ElevatedButton.styleFrom(
              backgroundColor: p.primary,
              foregroundColor: p.onPrimary,
              disabledBackgroundColor: p.primary.withValues(alpha: 0.6),
              disabledForegroundColor: p.onPrimary,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: isSubmitting
                ? Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        height: 22,
                        width: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: p.onPrimary,
                        ),
                      ),
                      const SizedBox(width: 12),
                      // Teks ini menjawab "sedang apa?" selama proses. Flexible +
                      // elipsis: pada font HP sangat besar teks tidak melimpah.
                      Flexible(
                        child: Text(
                          widget.initialItem == null
                              ? 'Memposting barang…'
                              : 'Menyimpan perubahan…',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 16, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  )
                : Text(
                    widget.initialItem == null ? 'Post' : 'Simpan Perubahan',
                    semanticsLabel: widget.initialItem == null
                        ? 'Post barang'
                        : 'Simpan perubahan barang',
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w700),
                  ),
          ),
        ),
      ],
    );
  }

  // ===========================================================================
  // HELPER WIDGETS
  // ===========================================================================

  /// Pengganti pratinjau saat berkas foto tidak bisa dibuka.
  Widget _photoTile(AppPalette p, int index, bool isSubmitting) {
    final isExisting = index < _existingImages.length;
    final photo =
        isExisting ? null : _pickedImages[index - _existingImages.length];
    final existingBytes =
        isExisting ? ImageBase64.decodeOrNull(_existingImages[index]) : null;
    final isCover = index == 0;
    return SizedBox(
      width: 104,
      height: 132,
      child: Stack(
        fit: StackFit.expand,
        children: [
          GestureDetector(
            onTap: isSubmitting ||
                    isCover ||
                    isExisting ||
                    _existingImages.isNotEmpty
                ? null
                : () => setState(() {
                      final photoIndex = index - _existingImages.length;
                      _pickedImages.removeAt(photoIndex);
                      _pickedImages.insert(0, photo!);
                    }),
            child: Container(
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                    color: isCover ? p.primary : p.border,
                    width: isCover ? 2 : 1),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  Expanded(
                    child: isExisting
                        ? (existingBytes == null
                            ? _previewError(p)
                            : Image.memory(existingBytes,
                                width: double.infinity,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => _previewError(p)))
                        : kIsWeb
                            ? Image.network(photo!.path,
                                width: double.infinity,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => _previewError(p))
                            : Image.file(File(photo!.path),
                                width: double.infinity,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => _previewError(p)),
                  ),
                  SizedBox(
                    height: 29,
                    child: Center(
                      child: Text(
                        isCover
                            ? 'Sampul'
                            : (isExisting || _existingImages.isNotEmpty
                                ? 'Foto tambahan'
                                : 'Jadikan sampul'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: isCover ? p.primary : p.textMuted,
                          fontSize: 10,
                          fontWeight: isCover ? FontWeight.w700 : null,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            top: 3,
            right: 3,
            child: IconButton.filledTonal(
              tooltip: 'Hapus foto ${index + 1}',
              visualDensity: VisualDensity.compact,
              constraints: const BoxConstraints.tightFor(width: 32, height: 32),
              padding: EdgeInsets.zero,
              onPressed: isSubmitting ? null : () => _removePhoto(index),
              icon: const Icon(Icons.close, size: 18),
            ),
          ),
        ],
      ),
    );
  }

  Widget _previewError(AppPalette p) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(Icons.broken_image_outlined, size: 28, color: p.textMuted),
        const SizedBox(height: 4),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            'Foto tidak dapat ditampilkan. Ketuk untuk memilih ulang.',
            textAlign: TextAlign.center,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: p.textMuted, fontSize: 10),
          ),
        ),
      ],
    );
  }

  /// Kartu alamat penjemputan dari profil (hanya-baca).
  Widget _pickupAddressCard(AppPalette p, AppUser? profile, bool isSubmitting) {
    final ready = profile?.hasPickupAddress == true;
    final hasError = _validationErrors['addr'] != null;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: hasError ? p.danger : p.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.location_on_outlined, size: 20, color: p.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  ready
                      ? profile!.address
                      : 'Alamat pengambilan belum diatur di Profil.',
                  style: TextStyle(
                      fontSize: 13.5,
                      height: 1.4,
                      color: ready ? p.text : p.textMuted),
                ),
              ),
            ],
          ),
          if (ready) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: p.primarySoft,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  Icon(Icons.visibility_outlined, size: 14, color: p.primary),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Terlihat oleh pengguna lain: ${profile!.areaLabel}',
                      style: TextStyle(fontSize: 12, color: p.primary),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 4),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed:
                  isSubmitting ? null : () => context.go(AppRoutes.profile),
              child: Text(ready ? 'Ubah di Profil' : 'Atur di Profil'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _label(AppPalette p, String text, {Key? sectionKey}) {
    return Padding(
      key: sectionKey,
      padding: const EdgeInsets.only(bottom: 8, left: 2),
      // Judul bagian dikenali pembaca layar sebagai heading.
      child: Semantics(
        header: true,
        child: Text(
          text,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            color: p.text,
          ),
        ),
      ),
    );
  }

  /// Chip selector yang bisa single-select (kategori) atau multi-select (metode).
  /// Area sentuh minimal 48 dp dan dikenali pembaca layar sebagai pilihan.
  Widget _chip(
    AppPalette p, {
    required String label,
    required String semanticLabel,
    required bool selected,
    required bool enabled,
    required VoidCallback onTap,
    bool radio = false,
  }) {
    return AccessibleTap(
      onTap: enabled ? onTap : null,
      label: semanticLabel,
      selected: selected,
      radio: radio,
      borderRadius: BorderRadius.circular(12),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? p.primary : p.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? p.primary : p.border,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: selected ? p.onPrimary : p.textMuted,
          ),
        ),
      ),
    );
  }
}
