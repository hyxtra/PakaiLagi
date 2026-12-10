import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pakailagi/services/user_messages.dart';

void main() {
  test('penulisan yang selesai sebelum batas waktu dikonfirmasi', () async {
    expect(await awaitWrite(Future<void>.value()), WriteOutcome.synced);
  });

  test('timeout tidak menghentikan operasi yang masih berjalan', () async {
    final operation = Completer<void>();
    final result = await awaitWrite(
      operation.future,
      timeout: const Duration(milliseconds: 10),
    );
    expect(result, WriteOutcome.queued);
    expect(operation.isCompleted, isFalse);
    operation.complete();
    await operation.future;
  });
}
