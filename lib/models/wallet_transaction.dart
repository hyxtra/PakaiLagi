import 'package:cloud_firestore/cloud_firestore.dart';

/// Satu catatan saldo digital di koleksi `walletTransactions`.
/// `payment_in` menambah saldo pemberi, `withdraw` menguranginya.
class WalletTransaction {
  const WalletTransaction({
    required this.id,
    required this.type,
    required this.amount,
    this.itemTitle = '',
    this.counterpartName = '',
    this.method = '',
    this.createdAt,
  });

  static const paymentIn = 'payment_in';
  static const withdraw = 'withdraw';

  final String id;
  final String type;
  final int amount;
  final String itemTitle;
  final String counterpartName;
  final String method;
  final DateTime? createdAt;

  bool get isIncome => type == paymentIn;

  factory WalletTransaction.fromFirestore(
      DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? const <String, dynamic>{};
    final raw = data['createdAt'];
    return WalletTransaction(
      id: doc.id,
      type: data['type'] as String? ?? paymentIn,
      amount: (data['amount'] as num?)?.toInt() ?? 0,
      itemTitle: data['itemTitle'] as String? ?? '',
      counterpartName: data['counterpartName'] as String? ?? '',
      method: data['method'] as String? ?? '',
      createdAt: raw is Timestamp ? raw.toDate() : null,
    );
  }

  /// Saldo = total pemasukan dikurangi total penarikan.
  static int balanceOf(Iterable<WalletTransaction> transactions) =>
      transactions.fold<int>(
          0, (total, t) => t.isIncome ? total + t.amount : total - t.amount);
}
