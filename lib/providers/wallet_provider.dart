import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/wallet_transaction.dart';
import '../repositories/firebase_repository.dart';
import '../services/firebase_auth_service.dart';
import 'cloud_item_provider.dart';

/// Riwayat saldo digital milik pengguna aktif (terbaru di atas).
final walletTransactionsProvider =
    StreamProvider<List<WalletTransaction>>((ref) {
  final user = ref.watch(firebaseAuthStateProvider).valueOrNull;
  if (user == null) return Stream.value(const []);
  return ref.watch(firebaseRepositoryProvider).getWalletTransactions(user.uid);
});

/// Saldo digital pengguna aktif (rupiah). Null selama belum termuat.
final walletBalanceProvider = Provider<int?>((ref) {
  final transactions = ref.watch(walletTransactionsProvider).valueOrNull;
  return transactions == null
      ? null
      : WalletTransaction.balanceOf(transactions);
});

/// Detak tiap menit agar hitung mundur batas bayar ikut diperbarui.
final minuteTickProvider = StreamProvider<DateTime>((ref) async* {
  yield DateTime.now();
  yield* Stream.periodic(const Duration(minutes: 1), (_) => DateTime.now());
});

/// Membatalkan pesanan tebus murah yang tidak dibayar sampai batas waktu
/// (barang kembali ke katalog). Dijalankan perangkat pemilik barang selama
/// aplikasi terbuka; saat aplikasi tertutup, katalog tetap menampilkan barang
/// itu karena kedaluwarsa juga dihitung di sisi tampilan.
final reservationExpiryProvider = Provider<void>((ref) {
  final items = ref.watch(myCloudItemsStreamProvider).valueOrNull ?? const [];
  final repository = ref.read(firebaseRepositoryProvider);
  final inFlight = <String>{};

  void check() {
    final now = DateTime.now();
    for (final item in items) {
      if (!item.isReservationExpired(now) || !inFlight.add(item.id)) continue;
      unawaited(repository
          .expireReservation(item.id)
          .then<void>((_) {}, onError: (Object _) {})
          .whenComplete(() => inFlight.remove(item.id)));
    }
  }

  check();
  final timer = Timer.periodic(const Duration(seconds: 30), (_) => check());
  ref.onDispose(timer.cancel);
});
