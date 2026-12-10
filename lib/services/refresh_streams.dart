import 'dart:async';

/// Buka ulang stream yang ditampilkan, lalu tunggu data pertama atau error.
/// Data pertama dapat berasal dari cache Firestore saat perangkat offline.
Future<void> refreshStreams(List<Future<Object?> Function()> streams) async {
  await Future.wait(streams.map((open) async {
    try {
      await open().timeout(const Duration(seconds: 12));
    } catch (_) {
      // Provider menampilkan error-nya sendiri. Timeout hanya menghentikan
      // indikator; stream tetap dapat menerima data setelahnya.
    }
  }));
}
