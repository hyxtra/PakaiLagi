# P12 · 01 Identifikasi Risiko — PakaiLagi

## Risiko yang dipilih

- **Kategori Risiko:** Penyimpanan sensitif
- **Nama Risiko:** Alamat rumah, koordinat GPS, dan nomor HP tersimpan di cache HP dan tidak dihapus saat logout

## Fitur yang terkait

- Profil pengguna (alamat jemput, titik GPS, nomor HP)
- Alamat jemput lengkap milik barang
- Chat, pengajuan ambil barang, dan notifikasi

File kodenya:

- `lib/services/firestore_configuration.dart`
- `lib/repositories/firebase_repository.dart`
- `lib/services/firebase_auth_service.dart`
- `android/app/src/main/AndroidManifest.xml`

## Pemicu

1. Pengguna memakai aplikasi seperti biasa. Firestore otomatis menyimpan salinan data yang dibaca ke dalam penyimpanan HP.
2. Pengguna logout di HP yang dipakai bareng orang lain atau mau dijual. Logout hanya mengeluarkan akun, salinan data di HP tidak dihapus.
3. HP dibackup otomatis oleh Android, atau HP hilang dan diperiksa orang lain.

## Data yang terpapar

- Alamat lengkap rumah dan titik GPS-nya
- Nomor HP, nama, dan email
- Alamat jemput lengkap milik barang orang lain (kalau pengajuan kita sudah diterima)
- Isi chat

Di server, alamat lengkap sudah dilindungi `firestore.rules`: hanya pemilik dan peminta yang diterima yang boleh baca. Tapi begitu datanya sudah ada di HP, aturan server itu tidak berlaku lagi untuk salinan di HP.

## Bukti di kode

1. **Cache sengaja dinyalakan.**
   `lib/services/firestore_configuration.dart` baris 6:
   ```dart
   static const bool persistenceEnabled = true;
   ```
   Fungsi ini dipanggil di `lib/main.dart` baris 18 saat aplikasi mulai.

2. **Data sensitif memang dibaca, jadi masuk cache.**
   Di `lib/repositories/firebase_repository.dart`:
   - `getMyProfile` (baris 528) membaca `phone`, `address`, `latitude`, `longitude` dari `profiles/{uid}`.
   - `getItemPrivateLocation` (baris 195) membaca alamat dan koordinat jemput barang.
   - `getMyChatThreads` dan `getChatMessages` (baris 600 dan 629) membaca chat.

3. **Logout tidak menghapus cache.**
   `lib/services/firebase_auth_service.dart` baris 211:
   ```dart
   Future<void> signOut() async {
     await _auth.signOut();
     ...
     await GoogleSignIn.instance.signOut();
   ```
   Saya cari kata `clearPersistence` dan `terminate(` di seluruh folder `lib/`, hasilnya kosong. Jadi memang tidak ada kode yang membersihkan cache.

4. **Backup Android tidak dimatikan.**
   Di `AndroidManifest.xml` tidak ada pengaturan `android:allowBackup`, jadi pakai bawaan Android (backup aktif).

## Dampak kalau dibiarkan

- Orang yang memakai HP itu setelah kita logout bisa melihat data lama kita (alamat, nomor HP, chat).
- Kalau HP hilang atau di-root, alamat rumah dan titik GPS bisa dibaca langsung dari file di HP.
- Bahaya terbesarnya ada di alamat rumah, karena aplikasi ini mempertemukan orang yang tidak saling kenal untuk ambil barang.

## Kenapa bukan kategori lain

- **Log:** saya cari `print(`, `debugPrint(`, dan `developer.log` di folder `lib/`, hasilnya kosong. Belum ada kebocoran lewat log.
- **Izin perangkat:** izin yang dipakai hanya kamera dan lokasi, dan keduanya wajar untuk fitur foto dan GPS.

## Yang belum saya cek

Saya baru membaca kode, belum membuka file cache langsung di HP. Soal backup Android juga saya pakai aturan bawaan Android, belum dites di HP.
