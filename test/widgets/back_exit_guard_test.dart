import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:pakailagi/widgets/back_exit_guard.dart';

void main() {
  testWidgets('Back terlindungi pada StatefulShellRoute', (tester) async {
    final router = GoRouter(
      initialLocation: '/home',
      routes: [
        StatefulShellRoute.indexedStack(
          builder: (context, state, shell) => BackExitGuard(
            isHome: shell.currentIndex == 0,
            goHome: () => shell.goBranch(0),
            child: Scaffold(body: shell),
          ),
          branches: [
            StatefulShellBranch(routes: [
              GoRoute(path: '/home', builder: (_, __) => const Text('Beranda')),
            ]),
          ],
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(find.text('Beranda'), findsOneWidget);
    expect(find.text('Tekan sekali lagi untuk keluar'), findsOneWidget);
  });

  testWidgets('Back ketika keyboard tampil tidak meminta keluar',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: MediaQuery(
        data: const MediaQueryData(viewInsets: EdgeInsets.only(bottom: 300)),
        child: BackExitGuard(
          isHome: true,
          goHome: () {},
          child: const Scaffold(body: Text('Pencarian')),
        ),
      ),
    ));
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(find.text('Pencarian'), findsOneWidget);
    expect(find.text('Tekan sekali lagi untuk keluar'), findsNothing);
  });

  testWidgets('Back dua kali di Beranda meminta aplikasi ditutup',
      (tester) async {
    final calls = <MethodCall>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        calls.add(call);
        return null;
      },
    );
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null));

    await tester.pumpWidget(MaterialApp(
      home: BackExitGuard(
        isHome: true,
        goHome: () {},
        child: const Scaffold(body: Text('Beranda')),
      ),
    ));
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Tekan sekali lagi untuk keluar'), findsOneWidget);
    expect(calls.where((c) => c.method == 'SystemNavigator.pop'), isEmpty);
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(calls.where((c) => c.method == 'SystemNavigator.pop'), hasLength(1));
  });

  testWidgets('Back dari tab lain kembali ke Beranda', (tester) async {
    var wentHome = false;
    await tester.pumpWidget(MaterialApp(
      home: BackExitGuard(
        isHome: false,
        goHome: () => wentHome = true,
        child: const Scaffold(body: Text('Pesan')),
      ),
    ));
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(wentHome, isTrue);
    expect(find.text('Tekan sekali lagi untuk keluar'), findsNothing);
  });

  testWidgets('Back dari halaman detail kembali tanpa memicu keluar',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: BackExitGuard(
        isHome: true,
        goHome: () {},
        child: Scaffold(
            body: Builder(
                builder: (context) => TextButton(
                      onPressed: () =>
                          Navigator.of(context).push(MaterialPageRoute<void>(
                        builder: (_) => const Scaffold(body: Text('Detail')),
                      )),
                      child: const Text('Buka'),
                    ))),
      ),
    ));
    await tester.tap(find.text('Buka'));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Detail'), findsNothing);
    expect(find.text('Tekan sekali lagi untuk keluar'), findsNothing);
  });
}
