# Architecture: PakaiLagi Mobile Application

## Purpose
PakaiLagi mempertemukan pemberi dan penerima barang layak pakai melalui alur MVP **Share -> Find -> Request -> Approve -> Handover -> Complete**. Barang dapat ditawarkan gratis atau tebus murah. Implementasi saat ini menggunakan **Flutter** untuk Android dan web, **Firebase Authentication**, serta **Cloud Firestore**; Supabase tidak digunakan.

## Tech Stack
*   **Frontend:** Flutter SDK + Dart
*   **Styling:** Widget bawaan Flutter (`ThemeData`, `TextStyle`) — tanpa library styling tambahan
*   **State Management:** Riverpod (`StateNotifierProvider`/`Notifier` untuk state UI, `FutureProvider`/`AsyncNotifierProvider` untuk data server)
*   **Routing:** go_router (mendukung nested route, tab, dan deep link — juga kompatibel dengan Flutter Web)
*   **Backend & Auth:** Firebase Authentication (Google dan email/password)
*   **Database:** Cloud Firestore dan Firestore Security Rules; foto disimpan sebagai Base64 dalam dokumen
*   **Form Validation:** Validasi input melalui validator dan aturan bisnis aplikasi
*   **Image Handling:** `image_picker` dan package `image` untuk kompresi foto
*   **Realtime:** Riverpod providers/notifiers dan stream Firestore
*   **Build:** `flutter build apk --release` untuk Android dan `flutter build web` untuk web

## Code Rules
*   Gunakan Dart dengan *null safety* diaktifkan penuh.
*   Gunakan `PascalCase` untuk nama Class, Screen (Widget), Model, dan Enum.
*   Gunakan `camelCase` untuk variabel lokal, fungsi, method, dan nama file (`snake_case` untuk nama file sesuai konvensi Dart, misal `login_screen.dart`).
*   Pisahkan secara tegas antara komponen UI (*Screens/Widgets*) dengan logika pemanggilan data (*Services/Providers*).
*   Gunakan Bahasa Indonesia untuk semua label UI, tombol, pesan *error*, dan validasi.

## Main Entities (Database Models)

Data aplikasi disimpan di Cloud Firestore. Dokumen dan koleksi di bawah ini mengikuti `FirebaseRepository` dan `firestore.rules`.

1. **Profile** di `profiles/{uid}` menyimpan data profil, foto Base64, alamat, kontak, dan koordinat.
2. **Item** di `items/{itemId}` menyimpan informasi barang, foto Base64, area umum, harga, dan status. Alamat lengkap berada di subkoleksi `items/{itemId}/private/location`.
3. **Pickup request** di `pickupRequests/{itemId}_{uid}` menyimpan pemilik, peminta, metode, status pengajuan, dan status pembayaran.
4. **Chat dan notifikasi** berada di `chats/{chatId}/messages/{messageId}` dan `notifications/{id}`.
5. **Saldo** dicatat di `walletTransactions/{id}`; ini hanya catatan aplikasi, bukan uang yang berpindah.

## Database Rules & Security (Firestore)
Aturan akses ada di `firestore.rules`. Data barang dapat dibaca pengguna terautentikasi; data alamat lengkap hanya dapat dibaca pemilik dan peminta yang pengajuannya diterima. Profil dibatasi kepada pemiliknya, sedangkan pengajuan/chat/notifikasi membatasi akses berdasarkan hubungan pengguna terkait. Rules terakhir tercatat di-deploy ke project `pakailagi-caf56` pada 17 Desember 2026. Pada 18 Desember, 11 skenario lokal dijalankan dengan Firestore Emulator dan project demo `demo-pakailagi`; dua skenario menemukan rules mengizinkan status dibayar tanpa catatan pemasukan serta penarikan tanpa validasi saldo. Tidak ada rules yang di-deploy selama tes tersebut. Detail ada di [review P13](reviewer/p13/P13_Review_dan_Presentasi.md).

## Frontend Screens (UI Requirements)

1. **Auth Flow**
   *   Layar masuk dan pendaftaran mendukung email/password serta Google Sign-In.
   *   Email memerlukan verifikasi; tersedia alur lupa kata sandi melalui Firebase Authentication.

2. **Navigasi tab utama**
   *   Beranda menampilkan katalog, pencarian, filter, dan pengurutan.
   *   Posting menyediakan form barang dengan foto.
   *   Aktivitas menampilkan pengajuan dan barang pengguna.
   *   Profil menyediakan edit akun, saldo tercatat, bantuan, dan keluar.

3. **Detail & aksi**
   *   Detail barang menampilkan informasi barang dan aksi yang tersedia bagi pemilik atau peminta.
   *   Pengajuan memilih metode pengambilan yang tersedia: Antar ke Alamat atau Bertemu (COD).
   *   Pemilik dapat menerima/menolak pengajuan dan menandai barang selesai; tersedia pula chat dan notifikasi dalam aplikasi.

## Operasi Data (FirebaseRepository)

`FirebaseRepository` membaca dan menulis data ke Cloud Firestore. Posting menyimpan foto Base64 dan alamat privat. Pengajuan, keputusan pemilik, pembayaran tercatat, pesan chat, notifikasi, dan perubahan status barang ditulis melalui repository. Katalog memakai stream Firestore dan filter/pengurutan dilakukan di aplikasi. Pencatatan pembayaran/saldo tidak memindahkan uang.

## Transaksi, pembayaran, dan reservasi
Penerimaan pengajuan mengubah status pengajuan dan barang melalui batch Firestore. Barang tebus murah memiliki tenggat pembayaran lima jam; pembatalan kedaluwarsa dijalankan oleh perangkat pemilik saat aplikasi berjalan. Saldo dan pembayaran hanya berupa catatan aplikasi, bukan transaksi uang sungguhan. Emulator mengonfirmasi dua kelemahan rules: status pembayaran dapat tercatat tanpa catatan pemasukan dan penarikan tidak membandingkan jumlahnya dengan saldo. Keduanya belum diperbaiki.

## Platform dan batasan web
Firebase dikonfigurasi untuk Android dan web; iOS/desktop belum dikonfigurasi untuk inisialisasi Firebase. Web memerlukan localhost atau HTTPS untuk fitur lokasi. Alamat tidak otomatis di-geocode dari koordinat pada web, sehingga pengguna mengisinya manual.

## Project Structure

Struktur aplikasi berbasis Flutter (single-package).

```text
pakailagi/
+-- android/                # Konfigurasi Android
+-- web/                    # Konfigurasi Flutter Web
+-- reviewer/               # Dokumentasi P4–P13 dan presentasi akhir
+-- assets/                 # Gambar dan aset aplikasi
+-- lib/
|   +-- main.dart            # Entry point
|   +-- router/              # Navigasi go_router
|   +-- screens/             # Layar aplikasi
|   +-- widgets/             # Komponen UI yang digunakan ulang
|   +-- models/              # Model data
|   +-- providers/           # State, stream Firestore, dan aksi UI
|   +-- repositories/        # FirebaseRepository dan akses data
|   +-- services/            # Autentikasi, lokasi, dan layanan pendukung
|   +-- business/            # Aturan bisnis, filter, pemformatan
|   +-- validators/          # Validasi input
|   +-- data/                # Data referensi aplikasi
+-- test/                    # Tes unit dan widget
+-- firestore.rules          # Aturan akses Firestore
+-- firebase.json            # Konfigurasi Firebase CLI
+-- pubspec.yaml             # Paket Flutter/Dart
+-- analysis_options.yaml    # Aturan lint
```

## Pengujian dan rilis

Tes unit dan widget berada di `test/`. Pada 18 Desember 2026, `flutter analyze` selesai tanpa temuan dan `flutter test` melaporkan 207 tes lulus. Sebelas skenario Security Rules lokal dijalankan dengan Firestore Emulator pada project demo `demo-pakailagi`; pengujian mengungkap dua celah pencatatan saldo yang masih terbuka. Emulator lokal tidak mengubah rules di Firebase produksi. Rincian cakupan dan batas pengujian ada di [P13](reviewer/p13/P13_Review_dan_Presentasi.md).

APK release versi 1.0.0 (versionCode 1) tercatat dibuat pada 17 Desember 2026. Instalasi dan uji seluruh alur APK release setelah build belum dikonfirmasi.
