import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'firebase_options.dart';
import 'providers/theme_provider.dart';
import 'services/firestore_configuration.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  // SharedPreferences dibaca bersamaan dengan inisialisasi Firebase (bukan
  // berurutan), sehingga layar pertama muncul lebih cepat.
  final prefsFuture = SharedPreferences.getInstance();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  await FirestoreConfiguration.configure();
  // Dimuat sekali di sini lalu dioper ke ProviderScope sebagai override agar
  // ThemeModeNotifier bisa membaca preferensi tema yang tersimpan bahkan
  // sebelum widget pertama dibangun.
  final prefs = await prefsFuture;
  runApp(
    ProviderScope(
      overrides: [
        sharedPrefsProvider.overrideWithValue(prefs),
      ],
      child: const PakaiLagiApp(),
    ),
  );
}
