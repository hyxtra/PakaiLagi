import '../models/cloud_pickup_request.dart';
import '../models/item_model.dart';

/// Aturan pembayaran untuk barang "Tebus murah". Tidak ada uang
/// sungguhan: pembayaran hanya mencatat saldo di dalam aplikasi.

/// Waktu yang diberikan kepada peminta untuk membayar sejak disetujui.
const Duration kPaymentWindow = Duration(hours: 5);

/// Metode bayar di tempat. Tidak menambah saldo pemberi karena uang
/// diserahkan langsung saat bertemu.
const String kPaymentCod = 'Bayar di tempat (COD)';

/// Pilihan metode pembayaran yang ditampilkan kepada peminta.
const List<String> kPaymentMethods = [
  'QRIS',
  'Transfer Bank BCA',
  'Transfer Bank BRI',
  'Transfer Bank Mandiri',
  'GoPay',
  'OVO',
  'DANA',
  kPaymentCod,
];

/// Bank tujuan penarikan saldo.
const List<String> kWithdrawBanks = ['BCA', 'BRI', 'Mandiri', 'BNI', 'BSI'];

/// Teks sisa waktu, mis. "4 j 20 m" atau "35 m".
String remainingLabel(Duration remaining) {
  if (remaining.isNegative || remaining == Duration.zero) return '0 m';
  final hours = remaining.inHours;
  final minutes = remaining.inMinutes.remainder(60);
  if (hours == 0) return '${remaining.inMinutes.clamp(1, 59)} m';
  return '$hours j $minutes m';
}

/// Status pembayaran sebuah pengajuan yang sudah disetujui.
enum PaymentPhase { notRequired, awaiting, paid, expired }

/// Menentukan fase pembayaran untuk [request] pada [item].
/// Hanya berlaku bagi pengajuan yang disetujui pada barang tebus murah.
PaymentPhase paymentPhase(
  CloudPickupRequest? request,
  ItemModel? item,
  DateTime now,
) {
  if (request == null || item == null || !item.needsPayment) {
    return PaymentPhase.notRequired;
  }
  if (request.isPaid) return PaymentPhase.paid;
  if (request.paymentStatus == 'expired') return PaymentPhase.expired;
  if (request.status != 'accepted') return PaymentPhase.notRequired;
  final until = item.reservedUntil;
  if (until != null && now.isAfter(until)) return PaymentPhase.expired;
  return PaymentPhase.awaiting;
}

/// Teks ringkas status pembayaran untuk ditampilkan di kartu/detail.
String paymentSummary(
  PaymentPhase phase,
  CloudPickupRequest? request,
  ItemModel? item,
  DateTime now,
) {
  switch (phase) {
    case PaymentPhase.notRequired:
      return '';
    case PaymentPhase.paid:
      return request?.paymentStatus == 'cod'
          ? 'Bayar di tempat (COD) dipilih'
          : 'Sudah dibayar via ${request?.paymentMethod ?? '-'}';
    case PaymentPhase.expired:
      return 'Waktu pembayaran habis';
    case PaymentPhase.awaiting:
      final until = item?.reservedUntil;
      return until == null
          ? 'Belum dibayar'
          : 'Belum dibayar, sisa ${remainingLabel(until.difference(now))}';
  }
}
