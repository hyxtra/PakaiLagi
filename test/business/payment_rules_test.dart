import 'package:flutter_test/flutter_test.dart';
import 'package:pakailagi/business/payment_rules.dart';
import 'package:pakailagi/models/cloud_pickup_request.dart';
import 'package:pakailagi/models/item_model.dart';

void main() {
  test('pilihan COD tidak menyatakan uang sudah dibayarkan', () {
    const request = CloudPickupRequest(
      id: 'request',
      itemId: 'item',
      requesterId: 'requester',
      requesterName: 'Pengguna',
      method: 'Bertemu (COD)',
      status: 'accepted',
      paymentStatus: 'cod',
    );
    const item = ItemModel(
      id: 'item',
      title: 'Buku',
      category: 'Buku',
      description: 'Layak pakai',
      listingType: 'tebus_murah',
      price: 10000,
    );
    final now = DateTime(2026, 12, 10);
    final phase = paymentPhase(request, item, now);
    expect(paymentSummary(phase, request, item, now),
        'Bayar di tempat (COD) dipilih');
  });
}
