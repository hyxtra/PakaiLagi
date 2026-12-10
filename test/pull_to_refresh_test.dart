import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pakailagi/models/chat_message.dart';
import 'package:pakailagi/models/cloud_notification.dart';
import 'package:pakailagi/models/cloud_pickup_request.dart';
import 'package:pakailagi/models/item_model.dart';
import 'package:pakailagi/providers/auth_provider.dart';
import 'package:pakailagi/providers/chat_provider.dart';
import 'package:pakailagi/providers/cloud_item_provider.dart';
import 'package:pakailagi/providers/notification_provider.dart';
import 'package:pakailagi/providers/wallet_provider.dart';
import 'package:pakailagi/screens/activity_screen.dart';
import 'package:pakailagi/screens/home_screen.dart';
import 'package:pakailagi/screens/inbox_screen.dart';
import 'package:pakailagi/screens/notifications_screen.dart';
import 'package:pakailagi/services/firebase_auth_service.dart';
import 'package:pakailagi/theme/app_palette.dart';

void main() {
  testWidgets('tarik Beranda kosong memuat ulang katalog', (tester) async {
    var loads = 0;
    await tester.pumpWidget(ProviderScope(
      overrides: [
        authProvider.overrideWith((ref) => AuthNotifier.forTest()),
        cloudProfileProvider.overrideWith((ref) => Stream.value(null)),
        cloudNotificationsProvider
            .overrideWith((ref) => Stream.value(const <CloudNotification>[])),
        cloudItemsStreamProvider.overrideWith((ref) {
          loads++;
          return Stream.value(const <ItemModel>[]);
        }),
      ],
      child: MaterialApp(
        theme: ThemeData(extensions: const [AppPalette.light]),
        home: const Scaffold(body: HomeScreen()),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Belum ada barang yang cocok.'), findsOneWidget);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 400));
    await tester.pumpAndSettle();
    expect(loads, 2);
    expect(find.text('Belum ada barang yang cocok.'), findsOneWidget);
  });

  testWidgets('tarik Pesan kosong memuat ulang percakapan', (tester) async {
    var loads = 0;
    await tester.pumpWidget(ProviderScope(
      overrides: [
        currentFirebaseUidProvider.overrideWith((ref) => 'user'),
        cloudItemsStreamProvider
            .overrideWith((ref) => Stream.value(const <ItemModel>[])),
        chatThreadsProvider.overrideWith((ref) {
          loads++;
          return Stream.value(const <ChatThread>[]);
        }),
      ],
      child: MaterialApp(
        theme: ThemeData(extensions: const [AppPalette.light]),
        home: const Scaffold(body: InboxScreen()),
      ),
    ));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 400));
    await tester.pumpAndSettle();
    expect(loads, 2);
    expect(find.text('Belum ada percakapan'), findsOneWidget);
  });

  testWidgets('tarik Notifikasi kosong memuat ulang daftar', (tester) async {
    var loads = 0;
    await tester.pumpWidget(ProviderScope(
      overrides: [
        cloudNotificationsProvider.overrideWith((ref) {
          loads++;
          return Stream.value(const <CloudNotification>[]);
        }),
      ],
      child: MaterialApp(
        theme: ThemeData(extensions: const [AppPalette.light]),
        home: const NotificationsScreen(),
      ),
    ));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 400));
    await tester.pumpAndSettle();
    expect(loads, 2);
  });

  testWidgets('tarik Aktivitas kosong memuat ulang pengajuan', (tester) async {
    var loads = 0;
    await tester.pumpWidget(ProviderScope(
      overrides: [
        minuteTickProvider.overrideWith((ref) => Stream.value(DateTime(2026))),
        cloudItemsStreamProvider
            .overrideWith((ref) => Stream.value(const <ItemModel>[])),
        myCloudItemsStreamProvider
            .overrideWith((ref) => Stream.value(const <ItemModel>[])),
        myIncomingCloudRequestsProvider
            .overrideWith((ref) => Stream.value(const <CloudPickupRequest>[])),
        myOutgoingCloudRequestsProvider.overrideWith((ref) {
          loads++;
          return Stream.value(const <CloudPickupRequest>[]);
        }),
      ],
      child: MaterialApp(
        theme: ThemeData(extensions: const [AppPalette.light]),
        home: const Scaffold(body: ActivityScreen()),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Belum ada pengajuan aktif'), findsOneWidget);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 400));
    await tester.pumpAndSettle();
    expect(loads, 2);
  });
}
