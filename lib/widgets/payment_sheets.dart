import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../business/payment_rules.dart';
import '../business/share_formatter.dart';
import '../repositories/firebase_repository.dart';
import '../services/user_messages.dart';
import '../theme/app_palette.dart';
import 'accessible_tap.dart';
import 'progress_dialog.dart';

IconData _methodIcon(String method) {
  if (method == 'QRIS') return Icons.qr_code_2_rounded;
  if (method.startsWith('Transfer')) return Icons.account_balance_rounded;
  if (method == kPaymentCod) return Icons.handshake_rounded;
  return Icons.account_balance_wallet_rounded;
}

/// Lembar pembayaran barang tebus murah. Mengembalikan true bila berhasil.
Future<bool> showPaymentSheet(
  BuildContext context,
  WidgetRef ref, {
  required String itemId,
  required String itemTitle,
  required int amount,
}) async {
  final p = context.palette;
  final messenger = AppMessenger.of(context);
  final repository = ref.read(firebaseRepositoryProvider);
  final paid = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: p.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetContext) {
      String? selected;
      return StatefulBuilder(
        builder: (sheetContext, setSheet) {
          final sp = sheetContext.palette;
          Future<void> pay() async {
            final method = selected;
            if (method == null) return;
            try {
              final outcome = await runWithProgress(
                sheetContext,
                message: 'Memproses pembayaran...',
                task: () async {
                  return awaitWrite(
                    repository.payForRequest(itemId: itemId, method: method),
                    timeout: const Duration(seconds: 15),
                  );
                },
              );
              messenger.result(outcome,
                  done: method == kPaymentCod
                      ? 'Metode COD berhasil dipilih.'
                      : 'Pembayaran berhasil dicatat.',
                  queued:
                      'Pembayaran belum dikonfirmasi server. $queuedSuffix');
              if (sheetContext.mounted) Navigator.pop(sheetContext, true);
            } catch (error) {
              showAppSnackBar(
                  messenger,
                  friendlyError(error,
                      fallback: 'Pembayaran gagal. Coba lagi.'),
                  isError: true);
            }
          }

          return SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: sp.border,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Semantics(
                    header: true,
                    child: Text('Pembayaran',
                        style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: sp.text)),
                  ),
                  const SizedBox(height: 4),
                  Text(
                      'Hanya tercatat di aplikasi; tidak ada uang yang berpindah.',
                      style: TextStyle(fontSize: 13, color: sp.textMuted)),
                  const SizedBox(height: 4),
                  Text(itemTitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 13.5, color: sp.textMuted)),
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: sp.primarySoft,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text('Total bayar',
                              style: TextStyle(
                                  fontSize: 13.5, color: sp.textMuted)),
                        ),
                        Text(ShareFormatter.formatRupiah(amount),
                            style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                                color: sp.primary)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text('Pilih metode pembayaran',
                      style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: sp.text)),
                  const SizedBox(height: 8),
                  for (final method in kPaymentMethods)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: AccessibleTap(
                        onTap: () => setSheet(() => selected = method),
                        label: 'Metode pembayaran $method',
                        selected: selected == method,
                        radio: true,
                        borderRadius: BorderRadius.circular(14),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 12),
                          decoration: BoxDecoration(
                            color: selected == method
                                ? sp.primarySoft
                                : sp.surface,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                                color:
                                    selected == method ? sp.primary : sp.border,
                                width: selected == method ? 1.5 : 1),
                          ),
                          child: Row(
                            children: [
                              Icon(_methodIcon(method),
                                  size: 22,
                                  color: selected == method
                                      ? sp.primary
                                      : sp.textMuted),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(method,
                                    style: TextStyle(
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w600,
                                        color: sp.text)),
                              ),
                              Icon(
                                selected == method
                                    ? Icons.radio_button_checked
                                    : Icons.radio_button_off,
                                size: 20,
                                color: selected == method
                                    ? sp.primary
                                    : sp.textMuted,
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
                      onPressed: selected == null ? null : pay,
                      style: ElevatedButton.styleFrom(
                        minimumSize: const Size.fromHeight(52),
                        disabledBackgroundColor: sp.surfaceAlt,
                        disabledForegroundColor: sp.textMuted,
                      ),
                      child: Text(
                          'Bayar ${ShareFormatter.formatRupiah(amount)}',
                          style: const TextStyle(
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
  return paid ?? false;
}

/// Lembar tarik saldo ke bank.
Future<void> showWithdrawSheet(
  BuildContext context,
  WidgetRef ref, {
  required int balance,
}) async {
  final p = context.palette;
  final messenger = AppMessenger.of(context);
  final repository = ref.read(firebaseRepositoryProvider);
  final controller = TextEditingController(text: '$balance');
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: p.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetContext) {
      String? bank;
      String? error;
      return StatefulBuilder(
        builder: (sheetContext, setSheet) {
          final sp = sheetContext.palette;
          Future<void> withdraw() async {
            final amount = int.tryParse(controller.text.trim()) ?? 0;
            if (bank == null) {
              setSheet(() => error = 'Pilih bank tujuan');
              return;
            }
            if (amount <= 0) {
              setSheet(() => error = 'Masukkan nominal penarikan');
              return;
            }
            if (amount > balance) {
              setSheet(() => error = 'Nominal melebihi saldo kamu');
              return;
            }
            final chosenBank = bank!;
            try {
              final outcome = await runWithProgress(
                sheetContext,
                message: 'Memproses penarikan...',
                task: () async {
                  return awaitWrite(
                    repository.withdrawBalance(
                        amount: amount, bank: chosenBank),
                    timeout: const Duration(seconds: 15),
                  );
                },
              );
              messenger.result(outcome,
                  done:
                      'Penarikan berhasil dicatat. Belum ada uang yang dikirim.',
                  queued: 'Penarikan belum dikonfirmasi server. $queuedSuffix');
              if (sheetContext.mounted) Navigator.pop(sheetContext);
            } catch (e) {
              showAppSnackBar(messenger,
                  friendlyError(e, fallback: 'Penarikan gagal. Coba lagi.'),
                  isError: true);
            }
          }

          return Padding(
            padding: EdgeInsets.only(
                bottom: MediaQuery.of(sheetContext).viewInsets.bottom),
            child: SafeArea(
              top: false,
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: sp.border,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Semantics(
                      header: true,
                      child: Text('Tarik Saldo',
                          style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: sp.text)),
                    ),
                    const SizedBox(height: 4),
                    Text(
                        'Hanya tercatat di aplikasi; belum ada uang yang dikirim.',
                        style: TextStyle(fontSize: 13, color: sp.textMuted)),
                    const SizedBox(height: 4),
                    Text(
                        'Saldo tersedia ${ShareFormatter.formatRupiah(balance)}',
                        style: TextStyle(fontSize: 13.5, color: sp.textMuted)),
                    const SizedBox(height: 16),
                    Text('Bank tujuan',
                        style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: sp.text)),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final b in kWithdrawBanks)
                          AccessibleTap(
                            onTap: () => setSheet(() {
                              bank = b;
                              error = null;
                            }),
                            label: 'Bank $b',
                            selected: bank == b,
                            radio: true,
                            borderRadius: BorderRadius.circular(30),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 18, vertical: 10),
                              decoration: BoxDecoration(
                                color: bank == b ? sp.primarySoft : sp.surface,
                                borderRadius: BorderRadius.circular(30),
                                border: Border.all(
                                    color: bank == b ? sp.primary : sp.border),
                              ),
                              child: Text(b,
                                  style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: bank == b ? sp.primary : sp.text)),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Text('Nominal penarikan',
                        style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: sp.text)),
                    const SizedBox(height: 8),
                    TextField(
                      controller: controller,
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(9),
                      ],
                      onChanged: (_) => setSheet(() => error = null),
                      style: TextStyle(color: sp.text),
                      decoration: const InputDecoration(prefixText: 'Rp '),
                    ),
                    if (error != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Semantics(
                          liveRegion: true,
                          child: Text(error!,
                              style: TextStyle(fontSize: 13, color: sp.danger)),
                        ),
                      ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: withdraw,
                        style: ElevatedButton.styleFrom(
                            minimumSize: const Size.fromHeight(52)),
                        child: const Text('Tarik Saldo',
                            style: TextStyle(
                                fontSize: 16, fontWeight: FontWeight.w700)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      );
    },
  );
  // Controller sengaja tidak di-dispose manual: kolom nominal masih tampil
  // selama animasi tutup, dan controller ini tidak memegang sumber daya native.
}
