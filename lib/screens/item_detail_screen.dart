import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/pickup_methods.dart';
import '../business/image_base64.dart';
import '../business/item_ownership.dart';
import '../business/item_status_rules.dart';
import '../business/payment_rules.dart';
import '../models/cloud_pickup_request.dart';
import '../business/share_formatter.dart';
import '../models/item.dart';
import '../models/item_model.dart';
import '../providers/auth_provider.dart';
import '../providers/cloud_item_provider.dart';
import '../providers/items_provider.dart';
import '../providers/requests_provider.dart';
import '../providers/wallet_provider.dart';
import '../repositories/firebase_repository.dart';
import '../services/firebase_auth_service.dart';
import '../services/location_service.dart';
import '../services/user_messages.dart';
import '../router/app_router.dart';
import '../theme/app_palette.dart';
import '../widgets/blurred_loading_overlay.dart';
import '../widgets/accessible_tap.dart';
import '../widgets/badges.dart';
import '../widgets/payment_sheets.dart';
import '../widgets/photo_placeholder.dart';
import '../widgets/pin_preview_map.dart';
import '../widgets/progress_dialog.dart';
import '../widgets/transaction_progress.dart';

class ItemDetailScreen extends ConsumerWidget {
  const ItemDetailScreen({super.key, required this.itemId});

  final String itemId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final localItem = ref.watch(itemByIdProvider(itemId));
    if (localItem != null) return _detailScaffold(context, ref, localItem);

    // Barang cloud tidak ada pada provider mock. Ambil langsung memakai
    // Firestore document ID yang diterima route.
    final cloudItem = ref.watch(cloudItemByIdProvider(itemId));
    return cloudItem.when(
      loading: () => Scaffold(
        backgroundColor: context.palette.bg,
        body: const Center(child: CircularProgressIndicator()),
      ),
      error: (_, __) => _notFoundScaffold(
        context,
        onRetry: () => ref.invalidate(cloudItemByIdProvider(itemId)),
      ),
      data: (data) {
        if (data == null) {
          return _notFoundScaffold(
            context,
            onRetry: () => ref.invalidate(cloudItemByIdProvider(itemId)),
          );
        }
        return _detailScaffold(
            context,
            ref,
            Item(
              id: data.id,
              title: data.title,
              category: data.category,
              description: data.description,
              ownerId: data.donorId,
              ownerName: data.ownerName,
              ownerPhone: '',
              status: data.status == 'completed'
                  ? ItemStatus.completed
                  : data.status == 'reserved' &&
                          !data.isReservationExpired(DateTime.now())
                      ? ItemStatus.reserved
                      : ItemStatus.available,
              swatch: const Color(0xFFF4A27F),
              pickupMethods: data.availablePickupMethods,
              address: data.areaLabel,
              condition: data.condition,
              listingType: data.listingType,
              price: data.price,
              imageUrl:
                  data.imageBytes == null ? null : 'base64:${data.imageBase64}',
            ),
            isCloudItem: true,
            cloudModel: data,
            galleryBase64: data.allImageBase64);
      },
    );
  }

  Scaffold _notFoundScaffold(BuildContext context, {VoidCallback? onRetry}) =>
      Scaffold(
        backgroundColor: context.palette.bg,
        appBar: AppBar(),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Detail barang tidak dapat dimuat',
                  textAlign: TextAlign.center,
                ),
                if (onRetry != null) ...[
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: onRetry,
                    icon: const Icon(Icons.refresh, size: 18),
                    label: const Text('Coba lagi'),
                  ),
                ],
              ],
            ),
          ),
        ),
      );

  Widget _detailScaffold(BuildContext context, WidgetRef ref, Item item,
      {bool isCloudItem = false,
      ItemModel? cloudModel,
      List<String> galleryBase64 = const []}) {
    final p = context.palette;
    final user = ref.watch(authProvider);
    final firebaseUid = ref.watch(firebaseAuthStateProvider).valueOrNull?.uid;

    final ownedByMe = user != null && item.ownerId == user.id;
    final canDeleteCloudItem = isCloudItem &&
        ItemOwnership.canModify(
          donorId: item.ownerId,
          currentUserId: firebaseUid,
        );
    // Barang cloud dimiliki UID Firebase, barang lokal dimiliki ID mock.
    final isOwner = ownedByMe || canDeleteCloudItem;
    final available = item.status == ItemStatus.available;

    // Status pengajuan saya untuk barang ini, agar tombol tidak lagi
    // menawarkan "Ajukan" setelah pengajuan terkirim.
    final myRequest = isCloudItem && !isOwner
        ? ref.watch(myCloudRequestForItemProvider(item.id)).valueOrNull
        : null;

    // Bagi pemilik, ambil pengajuan yang diterima saat status reserved/completed
    // agar timeline progress dan tombol chat peminta bisa tampil akurat.
    CloudPickupRequest? acceptedRequest;
    if (isCloudItem &&
        canDeleteCloudItem &&
        item.status != ItemStatus.available) {
      final incoming =
          ref.watch(cloudRequestsForItemProvider(item.id)).valueOrNull ??
              const <CloudPickupRequest>[];
      for (final req in incoming) {
        if (req.status == 'accepted') {
          acceptedRequest = req;
          break;
        }
      }
    }
    final activeRequest = isOwner ? acceptedRequest : myRequest;
    final showProgressTimeline = isCloudItem &&
        ((!isOwner && myRequest != null) ||
            (isOwner && item.status != ItemStatus.available));

    // Nomor HP pemberi mengikuti aturan privasi alamat: tampil untuk pemilik
    // (dari profilnya sendiri) dan peminta yang pengajuannya sudah diterima.
    // Hitung mundur batas bayar (diperbarui tiap menit).
    ref.watch(minuteTickProvider);
    final now = DateTime.now();
    final paymentRequest = isOwner ? acceptedRequest : myRequest;
    final phase = paymentPhase(paymentRequest, cloudModel, now);
    final paymentNote = paymentSummary(phase, paymentRequest, cloudModel, now);
    // Barang tebus belum dibayar: pemilik belum bisa menandai selesai.
    final ownerAwaitingPayment = isOwner &&
        cloudModel != null &&
        item.status == ItemStatus.reserved &&
        cloudModel.needsPayment &&
        !cloudModel.paid;
    final requesterAccepted = myRequest?.status == 'accepted';
    var ownerPhone = item.ownerPhone;
    if (isCloudItem && ownerPhone.isEmpty) {
      if (isOwner) {
        ownerPhone = ref.watch(cloudProfileProvider).valueOrNull?.phone ?? '';
      } else if (requesterAccepted) {
        ownerPhone = ref
                .watch(cloudItemPrivateLocationProvider(item.id))
                .valueOrNull
                ?.phone ??
            '';
      }
    }
    final phoneNote = ownerPhone.isNotEmpty
        ? ownerPhone
        : (isCloudItem && !isOwner && !requesterAccepted
            ? 'Nomor HP dibagikan setelah pengajuan diterima'
            : 'Nomor HP tidak dicantumkan');
    return Scaffold(
      backgroundColor: p.bg,
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                Stack(
                  children: [
                    if (galleryBase64.length > 1)
                      _ItemPhotoGallery(item: item, images: galleryBase64)
                    else
                      PhotoPlaceholder(
                          item: item, height: 280, radius: 0, large: true),
                    Positioned(
                      // Area sentuh 48 dp; lingkaran tampilan tetap 40 dp,
                      // jadi posisi visualnya sama seperti sebelumnya.
                      top: 12,
                      left: 12,
                      child: SafeArea(
                        child: _circleButton(
                          Icons.arrow_back,
                          const Color(0xFF111827),
                          Colors.white.withValues(alpha: 0.92),
                          () => context.pop(),
                        ),
                      ),
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Wrap: pada layar sempit lencana turun ke baris berikutnya.
                      Wrap(spacing: 8, runSpacing: 8, children: [
                        CategoryBadge(category: item.category),
                        StatusBadge(status: item.status),
                      ]),
                      const SizedBox(height: 14),
                      Semantics(
                        header: true,
                        child: Text(item.title,
                            style: TextStyle(
                                fontSize: 26,
                                fontWeight: FontWeight.w800,
                                height: 1.25,
                                color: p.text)),
                      ),
                      const SizedBox(height: 16),
                      _ItemInfoCard(
                          item: item,
                          postedAt: cloudModel?.createdAt,
                          paymentNote: paymentNote),
                      const SizedBox(height: 20),
                      Semantics(
                        header: true,
                        child: Text('Deskripsi',
                            style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: p.text)),
                      ),
                      const SizedBox(height: 6),
                      Text(item.description,
                          style: TextStyle(
                              fontSize: 14.5,
                              height: 1.55,
                              color: p.textMuted)),
                      if (showProgressTimeline) ...[
                        const SizedBox(height: 22),
                        TransactionProgressTimeline(
                          steps: buildTransactionStepsWithDates(
                            itemStatus: item.status,
                            request: activeRequest,
                            isOwner: isOwner,
                            itemCreatedAt: cloudModel?.createdAt,
                            completedAt: cloudModel?.updatedAt,
                          ),
                        ),
                      ],
                      if (isCloudItem) ...[
                        const SizedBox(height: 22),
                        _PickupLocationSection(
                          itemId: item.id,
                          areaLabel: item.address,
                          isOwner: canDeleteCloudItem,
                        ),
                      ],
                      const SizedBox(height: 22),
                      Semantics(
                        header: true,
                        child: Text('Pemberi Barang',
                            style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: p.text)),
                      ),
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: p.surface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: p.border),
                        ),
                        child: Row(
                          children: [
                            CircleAvatar(
                              radius: 23,
                              backgroundColor: p.surfaceAlt,
                              child: const ExcludeSemantics(
                                child:
                                    Text('👤', style: TextStyle(fontSize: 22)),
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(item.ownerName,
                                      style: TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 15,
                                          color: p.text)),
                                  const SizedBox(height: 2),
                                  Row(children: [
                                    Icon(Icons.phone,
                                        size: 12, color: p.textMuted),
                                    const SizedBox(width: 4),
                                    // Sebelumnya teks kosong (nomor HP belum
                                    // disimpan di data barang).
                                    Expanded(
                                      child: Text(phoneNote,
                                          style: TextStyle(
                                              fontSize: 13,
                                              color: p.textMuted)),
                                    ),
                                  ]),
                                ],
                              ),
                            ),
                            Icon(Icons.verified,
                                size: 20,
                                color: p.primary,
                                semanticLabel: 'Pemberi terverifikasi'),
                          ],
                        ),
                      ),
                      // Chat untuk calon penerima, atau pemilik dengan peminta yang diterima.
                      if (!isOwner) ...[
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          height: 50,
                          child: OutlinedButton.icon(
                            onPressed: () => context.push(AppRoutes.chat(
                              item.id,
                              item.ownerName,
                              requesterId: firebaseUid,
                            )),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: p.primary,
                              side: BorderSide(color: p.primary),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14)),
                            ),
                            icon:
                                const Icon(Icons.chat_bubble_outline, size: 19),
                            label: const Text('Chat Pemberi',
                                style: TextStyle(
                                    fontSize: 15, fontWeight: FontWeight.w800)),
                          ),
                        ),
                      ] else if (acceptedRequest != null) ...[
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          height: 50,
                          child: OutlinedButton.icon(
                            onPressed: () => context.push(AppRoutes.chat(
                              item.id,
                              acceptedRequest!.requesterName,
                              requesterId: acceptedRequest.requesterId,
                            )),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: p.primary,
                              side: BorderSide(color: p.primary),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14)),
                            ),
                            icon:
                                const Icon(Icons.chat_bubble_outline, size: 19),
                            label: Text(
                              'Chat ${acceptedRequest.requesterName}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontSize: 15, fontWeight: FontWeight.w800),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (canDeleteCloudItem)
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Serah terima selesai: hanya untuk barang yang sudah
                    // disetujui (reserved). Sebelumnya status Selesai tidak
                    // pernah bisa diatur dari aplikasi.
                    if (item.status == ItemStatus.reserved) ...[
                      SizedBox(
                        width: double.infinity,
                        height: 54,
                        child: ElevatedButton.icon(
                          onPressed: ownerAwaitingPayment
                              ? null
                              : () => _confirmComplete(
                                  context, ref, item, acceptedRequest),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: p.primary,
                            foregroundColor: p.onPrimary,
                            disabledBackgroundColor: p.surfaceAlt,
                            disabledForegroundColor: p.textMuted,
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14)),
                          ),
                          icon: const Icon(Icons.task_alt),
                          label: Text(
                              ownerAwaitingPayment
                                  ? 'Menunggu Pembayaran Peminta'
                                  : 'Tandai Serah Terima Selesai',
                              style: const TextStyle(
                                  fontSize: 16, fontWeight: FontWeight.w700)),
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                    if (available && cloudModel != null)
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () => context.push(
                                AppRoutes.editItem(item.id),
                                extra: cloudModel,
                              ),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: p.primary,
                                minimumSize: const Size.fromHeight(52),
                                side: BorderSide(color: p.primary),
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14)),
                              ),
                              icon: const Icon(Icons.edit_outlined),
                              label: const Text('Edit'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: () =>
                                  _confirmDelete(context, ref, item),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: p.danger,
                                foregroundColor: p.onDanger,
                                minimumSize: const Size.fromHeight(52),
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14)),
                              ),
                              icon: const Icon(Icons.delete_outline),
                              label: const Text('Hapus'),
                            ),
                          ),
                        ],
                      )
                    else
                      SizedBox(
                        width: double.infinity,
                        height: 54,
                        child: ElevatedButton.icon(
                          onPressed: () => _confirmDelete(context, ref, item),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: p.danger,
                            foregroundColor: p.onDanger,
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14)),
                          ),
                          icon: const Icon(Icons.delete_outline),
                          label: const Text('Hapus Barang',
                              style: TextStyle(
                                  fontSize: 16, fontWeight: FontWeight.w700)),
                        ),
                      ),
                  ],
                ),
              ),
            )
          else if (!isOwner)
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                child: _requestButton(context, ref, p, item,
                    available: available,
                    isCloudItem: isCloudItem,
                    myRequestStatus: myRequest?.status,
                    phase: phase,
                    cloudModel: cloudModel),
              ),
            ),
        ],
      ),
    );
  }

  /// Menandai serah terima selesai (reserved -> completed), satu arah.
  Future<void> _confirmComplete(BuildContext context, WidgetRef ref, Item item,
      CloudPickupRequest? acceptedRequest) async {
    final p = context.palette;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Serah Terima Selesai?'),
        content:
            Text('Tandai "${item.title}" sudah diserahkan kepada penerima. '
                'Status berubah menjadi Selesai dan tidak bisa dikembalikan.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Batal')),
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              style: TextButton.styleFrom(foregroundColor: p.primary),
              child: const Text('Tandai Selesai')),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    final messenger = AppMessenger.of(context);
    try {
      final outcome = await runWithProgress(
        context,
        message: 'Menandai selesai…',
        task: () =>
            awaitWrite(ref.read(firebaseRepositoryProvider).updateItemStatus(
                  item.id,
                  ItemStatusRules.completed,
                  from: ItemStatusRules.reserved,
                  acceptedRequesterId: acceptedRequest?.requesterId,
                  itemTitle: item.title,
                  ownerName: item.ownerName,
                )),
      );
      messenger.result(outcome,
          done: 'Serah terima selesai. Terima kasih sudah berbagi!',
          queued: 'Status selesai belum dikonfirmasi server. $queuedSuffix');
    } catch (error) {
      showAppSnackBar(messenger,
          friendlyError(error, fallback: 'Gagal menandai selesai. Coba lagi.'),
          isError: true);
    }
  }

  Future<void> _confirmDelete(
      BuildContext context, WidgetRef ref, Item item) async {
    final p = context.palette;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus Barang'),
        content: Text(
            'Hapus "${item.title}"? Barang dan pengajuan yang menunggu tidak '
            'bisa dikembalikan.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Batal')),
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              style: TextButton.styleFrom(foregroundColor: p.danger),
              child: const Text('Hapus')),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    final messenger = AppMessenger.of(context);
    try {
      final outcome = await runWithProgress(
        context,
        message: 'Menghapus barang…',
        task: () => awaitWrite(
            ref.read(firebaseRepositoryProvider).deleteItem(item.id)),
      );
      messenger.result(outcome,
          done: 'Barang berhasil dihapus.',
          queued:
              'Penghapusan barang belum dikonfirmasi server. $queuedSuffix');
      if (context.mounted) context.pop();
    } catch (error) {
      showAppSnackBar(messenger,
          friendlyError(error, fallback: 'Gagal menghapus barang. Coba lagi.'),
          isError: true);
    }
  }

  /// Tombol bulat di atas foto. Lingkaran tampilan 40 dp, area sentuh 48 dp.
  Widget _circleButton(IconData icon, Color fg, Color bg, VoidCallback onTap) {
    return AccessibleTap(
      onTap: onTap,
      label: 'Kembali',
      tooltip: 'Kembali',
      borderRadius: BorderRadius.circular(20),
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
        child: Icon(icon, size: 20, color: fg),
      ),
    );
  }

  /// Tombol utama calon penerima. Teksnya mencerminkan status pengajuan
  /// sehingga pengguna tahu langkah berikutnya tanpa menebak.
  Widget _requestButton(
    BuildContext context,
    WidgetRef ref,
    AppPalette p,
    Item item, {
    required bool available,
    required bool isCloudItem,
    required String? myRequestStatus,
    PaymentPhase phase = PaymentPhase.notRequired,
    ItemModel? cloudModel,
  }) {
    final payNow = myRequestStatus == 'accepted' &&
        phase == PaymentPhase.awaiting &&
        cloudModel != null;
    final (String label, IconData icon, bool enabled) =
        switch (myRequestStatus) {
      'pending' => (
          'Menunggu Persetujuan Pemberi',
          Icons.hourglass_top_rounded,
          false
        ),
      'accepted' => switch (phase) {
          PaymentPhase.awaiting => (
              'Bayar ${ShareFormatter.formatRupiah(item.price)}',
              Icons.payments_rounded,
              true
            ),
          PaymentPhase.paid => (
              'Sudah Dibayar',
              Icons.check_circle_outline,
              false
            ),
          PaymentPhase.expired => (
              'Waktu Pembayaran Habis',
              Icons.timer_off_outlined,
              false
            ),
          _ => ('Pengajuan Diterima', Icons.check_circle_outline, false),
        },
      'rejected' => phase == PaymentPhase.expired
          ? ('Waktu Pembayaran Habis', Icons.timer_off_outlined, false)
          : ('Pengajuan Ditolak', Icons.info_outline, false),
      _ => available
          ? ('Ajukan Pengambilan', Icons.card_giftcard, true)
          : ('Barang Tidak Tersedia', Icons.block, false),
    };

    return SizedBox(
      width: double.infinity,
      child: ElevatedButton.icon(
        onPressed: payNow
            ? () => showPaymentSheet(context, ref,
                itemId: item.id, itemTitle: item.title, amount: item.price)
            : enabled
                ? () => _openRequestSheet(context, ref, item,
                    isCloudItem: isCloudItem)
                : null,
        style: ElevatedButton.styleFrom(
          // Tinggi minimum 52 tetapi boleh
          // bertambah bila ukuran font HP diperbesar.
          minimumSize: const Size.fromHeight(52),
          backgroundColor: p.primary,
          foregroundColor: p.onPrimary,
          disabledBackgroundColor: p.surfaceAlt,
          disabledForegroundColor: p.textMuted,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
        icon: Icon(icon, size: 20),
        label: Text(label,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
      ),
    );
  }

  void _openRequestSheet(BuildContext context, WidgetRef ref, Item item,
      {bool isCloudItem = false}) {
    final p = context.palette;
    final methods =
        item.pickupMethods.isNotEmpty ? item.pickupMethods : kPickupMethodNames;
    var selected = 0;
    var sending = false;
    // Diambil sebelum await: SnackBar tetap tampil walaupun sheet sudah
    // ditutup pengguna saat proses berjalan.
    final messenger = AppMessenger.of(context);

    showModalBottomSheet(
      context: context,
      backgroundColor: p.surface,
      // Sheet boleh lebih tinggi dan bisa di-scroll bila font diperbesar.
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheet) {
            Future<void> submitInner() async {
              setSheet(() => sending = true);
              try {
                if (isCloudItem) {
                  final outcome = await awaitWrite(
                    ref.read(firebaseRepositoryProvider).createPickupRequest(
                          itemId: item.id,
                          method: methods[selected],
                        ),
                    timeout: const Duration(seconds: 12),
                  );
                  messenger.result(outcome,
                      done: 'Pengajuan terkirim via "${methods[selected]}" 🎉 '
                          'Tunggu persetujuan pemberi.',
                      queued: 'Pengajuan via "${methods[selected]}". '
                          '$queuedSuffix');
                } else {
                  final user = ref.read(authProvider);
                  if (user != null) {
                    ref.read(requestsProvider.notifier).addRequest(
                          itemId: item.id,
                          requesterId: user.id,
                          requesterName: user.name,
                          method: methods[selected],
                          message: 'Halo, saya berminat dengan barang ini.',
                        );
                  }
                  messenger.success(
                      'Pengajuan terkirim via "${methods[selected]}" 🎉');
                }
                if (ctx.mounted) Navigator.pop(ctx);
              } catch (error) {
                // Sheet tetap terbuka agar pengguna bisa langsung mencoba lagi.
                if (ctx.mounted) setSheet(() => sending = false);
                showAppSnackBar(
                    messenger,
                    friendlyError(error,
                        fallback: 'Gagal mengirim pengajuan. Coba lagi.'),
                    isError: true);
              }
            }

            Future<void> submit() async {
              final entry = OverlayEntry(
                builder: (_) => const Stack(children: [
                  BlurredLoadingOverlay(message: 'Mengajukan pengambilan...'),
                ]),
              );
              Overlay.of(ctx, rootOverlay: true).insert(entry);
              try {
                await submitInner();
              } finally {
                entry.remove();
              }
            }

            return SafeArea(
              top: false,
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 44,
                        height: 5,
                        decoration: BoxDecoration(
                            color: p.border,
                            borderRadius: BorderRadius.circular(3)),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Semantics(
                      header: true,
                      child: Text('Metode Pengambilan',
                          style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: p.text)),
                    ),
                    const SizedBox(height: 4),
                    Text('Pilih cara kamu ingin menerima barang ini.',
                        style: TextStyle(fontSize: 14, color: p.textMuted)),
                    const SizedBox(height: 18),
                    for (var i = 0; i < methods.length; i++)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: AccessibleTap(
                          onTap: sending
                              ? null
                              : () => setSheet(() => selected = i),
                          label: 'Metode ${methods[i]}',
                          selected: selected == i,
                          radio: true,
                          borderRadius: BorderRadius.circular(14),
                          minSize: 0,
                          child: Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: selected == i ? p.surfaceAlt : p.surface,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                  color: selected == i ? p.primary : p.border,
                                  width: selected == i ? 1.6 : 1),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(methods[i],
                                      style: TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 15,
                                          color: p.text)),
                                ),
                                Icon(
                                  selected == i
                                      ? Icons.radio_button_checked
                                      : Icons.radio_button_off,
                                  color: selected == i ? p.primary : p.border,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        // Nonaktif selama mengirim: mencegah pengajuan ganda.
                        onPressed: sending ? null : submit,
                        style: ElevatedButton.styleFrom(
                          minimumSize: const Size.fromHeight(54),
                          backgroundColor: p.accent,
                          foregroundColor: p.onAccent,
                          disabledBackgroundColor:
                              p.accent.withValues(alpha: 0.6),
                          disabledForegroundColor: p.onAccent,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14)),
                        ),
                        child: sending
                            ? Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2.4, color: p.onAccent),
                                  ),
                                  const SizedBox(width: 12),
                                  const Flexible(
                                    child: Text('Mengirim pengajuan…',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.w700)),
                                  ),
                                ],
                              )
                            : const Text('Konfirmasi Pengajuan',
                                style: TextStyle(
                                    fontSize: 16, fontWeight: FontWeight.w700)),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _ItemPhotoGallery extends StatefulWidget {
  const _ItemPhotoGallery({required this.item, required this.images});

  final Item item;
  final List<String> images;

  @override
  State<_ItemPhotoGallery> createState() => _ItemPhotoGalleryState();
}

class _ItemPhotoGalleryState extends State<_ItemPhotoGallery> {
  int _selectedIndex = 0;

  @override
  Widget build(BuildContext context) {
    final selected = ImageBase64.decodeOrNull(widget.images[_selectedIndex]);
    final palette = context.palette;
    return Column(
      children: [
        SizedBox(
          height: 280,
          width: double.infinity,
          child: selected == null
              ? PhotoPlaceholder(
                  item: widget.item, height: 280, radius: 0, large: true)
              : Image.memory(
                  selected,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => PhotoPlaceholder(
                      item: widget.item, height: 280, radius: 0, large: true),
                ),
        ),
        Container(
          height: 60,
          width: double.infinity,
          color: palette.surface,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: widget.images.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final bytes = ImageBase64.decodeOrNull(widget.images[index]);
              return Semantics(
                button: true,
                selected: index == _selectedIndex,
                label: 'Foto ${index + 1}${index == 0 ? ', sampul' : ''}',
                child: GestureDetector(
                  onTap: () => setState(() => _selectedIndex = index),
                  child: Container(
                    width: 50,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: index == _selectedIndex
                            ? palette.primary
                            : palette.border,
                        width: index == _selectedIndex ? 2 : 1,
                      ),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: bytes == null
                        ? Icon(Icons.image_outlined, color: palette.textMuted)
                        : Image.memory(
                            bytes,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => Icon(
                                Icons.broken_image_outlined,
                                color: palette.textMuted),
                          ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

/// Lokasi pengambilan dengan aturan privasi:
/// - semua pengguna: kelurahan & kota
/// - pemilik & peminta yang pengajuannya diterima: alamat lengkap
class _PickupLocationSection extends ConsumerWidget {
  const _PickupLocationSection({
    required this.itemId,
    required this.areaLabel,
    required this.isOwner,
  });

  final String itemId;
  final String areaLabel;
  final bool isOwner;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final myRequest = isOwner
        ? null
        : ref.watch(myCloudRequestForItemProvider(itemId)).valueOrNull;
    final accepted = myRequest?.status == 'accepted';
    final canSeeFull = isOwner || accepted;

    // Dokumen privat hanya di-watch bila rules mengizinkan; selain itu
    // listener akan langsung ditolak (permission-denied).
    final fullAddress = canSeeFull
        ? ref.watch(cloudItemPrivateLocationProvider(itemId)).valueOrNull
        : null;

    final String note;
    if (isOwner) {
      note = 'Alamat lengkap dan titik peta hanya terlihat oleh kamu dan '
          'peminta yang pengajuannya kamu terima.';
    } else if (accepted) {
      note = 'Pengajuanmu diterima, alamat lengkap dan titik peta dibagikan '
          'kepadamu.';
    } else {
      note = 'Titik penjemputan persis dibagikan setelah pengajuanmu '
          'diterima pemberi.';
    }

    // Titik GPS hanya tersedia bagi pemilik dan peminta yang disetujui.
    final lat = fullAddress?.latitude;
    final lng = fullAddress?.longitude;
    final hasPin = lat != null && lng != null;
    final fullText = fullAddress?.address.trim() ?? '';
    final mapsQuery = fullText;

    Future<void> openMaps() async {
      final opened = await LocationService.openInGoogleMaps(
        latitude: hasPin ? lat : null,
        longitude: hasPin ? lng : null,
        query: mapsQuery,
      );
      if (!opened && context.mounted) {
        AppMessenger.of(context)
            .error('Tidak ada aplikasi untuk membuka Google Maps.');
      }
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: p.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text('Lokasi Pengambilan',
                style: TextStyle(
                    fontSize: 15, fontWeight: FontWeight.w800, color: p.text)),
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.location_on_outlined, size: 18, color: p.primary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  fullAddress != null && fullAddress.address.isNotEmpty
                      ? fullAddress.address
                      : areaLabel.isNotEmpty
                          ? areaLabel
                          : 'Lokasi belum diatur',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 14.5, height: 1.45, color: p.text),
                ),
              ),
            ],
          ),
          if (hasPin) ...[
            const SizedBox(height: 10),
            PinPreviewMap(
              latitude: lat,
              longitude: lng,
              onTap: openMaps,
              semanticLabel:
                  'Peta titik penjemputan. Ketuk dua kali untuk membuka Google Maps',
            ),
          ],
          const SizedBox(height: 6),
          Text(note, style: TextStyle(fontSize: 12.5, color: p.textMuted)),
          if (hasPin) ...[
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              // 48 dp: ukuran minimal area sentuh (sebelumnya 46).
              height: 48,
              child: OutlinedButton.icon(
                onPressed: openMaps,
                style: OutlinedButton.styleFrom(
                  foregroundColor: p.primary,
                  side: BorderSide(color: p.primary),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                icon: const Icon(Icons.map_outlined, size: 19),
                label: const Text(
                  'Buka Titik di Google Maps',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Ringkasan informasi barang: harga, kondisi, metode pengambilan, tanggal.
class _ItemInfoCard extends StatelessWidget {
  const _ItemInfoCard(
      {required this.item, this.postedAt, this.paymentNote = ''});

  final Item item;
  final DateTime? postedAt;

  /// Status pembayaran (kosong bila tidak berlaku).
  final String paymentNote;

  static const _months = [
    'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni', 'Juli',
    'Agustus', 'September', 'Oktober', 'November', 'Desember', //
  ];

  static String _date(DateTime d) {
    final local = d.toLocal();
    return '${local.day} ${_months[local.month - 1]} ${local.year}';
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final isTebus = item.listingType == ListingType.tebusMurah;
    final rows = <(IconData, String, String, bool)>[
      (
        isTebus ? Icons.sell_rounded : Icons.volunteer_activism_rounded,
        'Harga',
        isTebus
            ? 'Tebus murah ${ShareFormatter.formatRupiah(item.price)}'
            : 'Gratis (Rp0)',
        true,
      ),
      (Icons.verified_outlined, 'Kondisi', item.condition, false),
      if (item.pickupMethods.isNotEmpty)
        (
          Icons.local_shipping_outlined,
          'Metode pengambilan',
          item.pickupMethods.join(', '),
          false,
        ),
      if (paymentNote.isNotEmpty)
        (Icons.payments_outlined, 'Pembayaran', paymentNote, false),
      if (postedAt != null)
        (Icons.event_outlined, 'Diposting', _date(postedAt!), false),
    ];
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.border),
      ),
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) Divider(height: 1, color: p.border),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Semantics(
                container: true,
                label: '${rows[i].$2}: ${rows[i].$3}',
                excludeSemantics: true,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(rows[i].$1, size: 18, color: p.primary),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 5,
                      child: Text(rows[i].$2,
                          style: TextStyle(fontSize: 13, color: p.textMuted)),
                    ),
                    Expanded(
                      flex: 6,
                      child: Text(
                        rows[i].$3,
                        textAlign: TextAlign.end,
                        style: TextStyle(
                          fontSize: rows[i].$4 ? 15 : 13.5,
                          fontWeight:
                              rows[i].$4 ? FontWeight.w800 : FontWeight.w600,
                          color: rows[i].$4 ? p.primary : p.text,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
