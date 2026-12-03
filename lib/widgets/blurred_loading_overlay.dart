import 'dart:ui';

import 'package:flutter/material.dart';

import '../theme/app_palette.dart';

/// Lapisan loading: latar di-blur (sigma 6) dan kartu berisi indikator serta
/// teks status. Menyerap semua sentuhan sehingga form tidak bisa disentuh
/// dua kali selama proses berjalan.
///
/// Pakai di atas konten dalam [Stack]:
/// `Stack(children: [konten, if (loading) BlurredLoadingOverlay(message: '...')])`
class BlurredLoadingOverlay extends StatelessWidget {
  const BlurredLoadingOverlay({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final card = Container(
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: p.border),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 36,
            height: 36,
            child: CircularProgressIndicator(
              strokeWidth: 3.5,
              color: p.accent,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: p.text,
            ),
          ),
        ],
      ),
    );
    return Positioned.fill(
      child: AbsorbPointer(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 6, sigmaY: 6),
          child: Material(
            type: MaterialType.transparency,
            child: Container(
              color: Colors.black.withValues(alpha: 0.18),
              alignment: Alignment.center,
              padding: const EdgeInsets.all(24),
              child: Semantics(
                liveRegion: true,
                label: message,
                excludeSemantics: true,
                child: card,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
