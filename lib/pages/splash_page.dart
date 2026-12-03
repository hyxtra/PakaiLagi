import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../providers/auth_provider.dart';
import '../router/app_router.dart';
import '../theme/app_palette.dart';

/// Layar pembuka: ikon + judul masuk dengan Slide + Fade, lalu otomatis
/// pindah ke Beranda (sudah login) atau Masuk (belum login).
class SplashPage extends ConsumerStatefulWidget {
  const SplashPage(
      {super.key, this.duration = const Duration(milliseconds: 1800)});

  /// Total waktu tampil sebelum berpindah halaman.
  final Duration duration;

  @override
  ConsumerState<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends ConsumerState<SplashPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fade;
  late final Animation<Offset> _slide;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..forward();
    final curve = CurvedAnimation(parent: _controller, curve: Curves.easeOut);
    _fade = curve;
    _slide = Tween<Offset>(begin: const Offset(0, 0.15), end: Offset.zero)
        .animate(curve);
    _timer = Timer(widget.duration, _next);
  }

  void _next() {
    if (!mounted) return;
    final loggedIn = ref.read(authProvider) != null;
    context.go(loggedIn ? AppRoutes.home : AppRoutes.signIn);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.bg,
      body: Center(
        child: Semantics(
          label:
              'PakaiLagi. Bagikan, temukan, dan jemput barang layak pakai di sekitar kamu',
          excludeSemantics: true,
          child: FadeTransition(
            opacity: _fade,
            child: SlideTransition(
              position: _slide,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(32),
                      child: Image.asset(
                        'assets/logo/pakailagi_logo.png',
                        width: 132,
                        height: 132,
                        cacheWidth: 400,
                        excludeFromSemantics: true,
                      ),
                    ),
                    const SizedBox(height: 24),
                    Text(
                      'PakaiLagi',
                      style: TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.w800,
                        color: p.text,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Bagikan, temukan, dan jemput barang layak pakai di sekitar kamu',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.4,
                        color: p.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
