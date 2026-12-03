import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

/// Membuka ulang stream Firestore bila server menolak dengan
/// `permission-denied` tepat setelah login.
///
/// Sesaat setelah sesi Firebase dibuat, SDK Firestore kadang belum memasang
/// token login pada kueri pertama, sehingga server menjawab "akses ditolak"
/// dan stream berhenti dengan error. Kueri yang sama berhasil beberapa
/// ratus milidetik kemudian. Fungsi ini mengulangnya otomatis, jadi
/// pengguna tidak perlu menekan "Coba lagi".
///
/// Penolakan yang sungguhan tetap diteruskan setelah [maxRetries] percobaan.
Stream<T> retryOnPermissionDenied<T>(
  Stream<T> Function() open, {
  int maxRetries = 3,
  Duration delay = const Duration(milliseconds: 600),
}) async* {
  var attempt = 0;
  while (true) {
    try {
      await for (final value in open()) {
        yield value;
      }
      return;
    } on FirebaseException catch (e) {
      if (e.code != 'permission-denied' || attempt >= maxRetries) rethrow;
      attempt++;
      await Future<void>.delayed(delay * attempt);
    }
  }
}
