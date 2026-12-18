# P13 — Review dan Persiapan Presentasi Akhir

## Identitas Proyek

| Keterangan | Isi |
| --- | --- |
| **Nama aplikasi** | PakaiLagi |
| **Penyusun** | Pius Petra Lovinno |
| **NIM** | 2410101012 |
| **Program studi** | Pemprograman Mobile |
| **Tujuan** | Mempertemukan pemberi dan penerima barang bekas yang masih layak pakai |
| **Platform yang dikonfigurasi** | Android dan web |
| **Teknologi utama** | Flutter, Dart, Riverpod, Firebase Authentication, Cloud Firestore |
| **Tanggal review** | 10 Desember 2026 |

Dokumen ini membedakan hasil pembacaan kode dan pengujian yang sudah dilakukan dari alur yang masih perlu diverifikasi.

## Pembaruan Status — 17 Desember 2026

Catatan ini memperbarui status setelah review 10 Desember; hasil tes pada Bagian A tetap merujuk pada tanggal review tersebut.

- Kode menyediakan lupa kata sandi melalui Firebase Authentication, edit dan hapus barang milik sendiri (edit hanya saat barang `available`), serta edit foto profil.
- Notifikasi yang digunakan adalah notifikasi dalam aplikasi yang disimpan di Firestore. Push notification Android, Firebase Messaging, dan Cloud Functions tidak digunakan; rencana deploy Functions yang memerlukan paket Blaze dibatalkan.
- `firestore.rules` berhasil dikompilasi dan di-deploy ke project `pakailagi-caf56` pada 17 Desember. Pengujian lanjutan di Firestore Emulator memakai project demo lokal dan tidak mengubah deployment tersebut.
- APK release `build/app/outputs/flutter-apk/app-release.apk` tercatat dibuat 17 Desember 2026 pukul 16:40. Metadata menyebut versi `1.0.0` dan versionCode `1`; salinan APK di jalur Flutter dan Gradle memiliki SHA-256 yang sama. Instalasi dan uji end-to-end terhadap APK release setelah build belum dikonfirmasi, jadi kelancaran di perangkat tidak dapat dipastikan dari build saja.
- 207 tes pada Bagian A mencatat hasil 10 Desember. Setelah penghapusan integrasi push/dependency, `flutter analyze` dijalankan ulang pada 18 Desember dan menghasilkan `No issues found! (ran in 200.7s)`. Pada tanggal yang sama, `flutter test` menghasilkan `+207: All tests passed!`.

## Pengujian Firestore Emulator — 18 Desember 2026

Security Rules lokal diuji dengan Firestore Emulator menggunakan project demo `demo-pakailagi`; tidak ada deploy ke Firebase produksi dalam pengujian ini. Hasil Node test runner: **11 skenario lulus, 0 gagal**. Dua skenario sengaja memeriksa perilaku yang berpotensi menjadi celah; assertion lulus karena rules saat ini memang mengizinkan perilaku tersebut.

| Skenario | Hasil yang diharapkan dan diperoleh |
| --- | --- |
| Membaca katalog | Pengguna login diizinkan; tanpa login ditolak. |
| Profil | Pemilik dapat membaca dan mengubah; pengguna lain ditolak. |
| Alamat privat barang | Pemilik dan peminta yang diterima diizinkan; peminta pending dan pengguna lain ditolak. |
| Pengajuan | Pemilik dan peminta dapat membaca; pengguna lain ditolak. |
| Notifikasi | Penerima dapat membaca; pengguna lain ditolak. |
| Chat dan pesan | Peserta chat dapat membaca; pengguna lain ditolak. |
| Perubahan status barang | Pemilik diizinkan; pengguna lain ditolak. |
| Batch pembuatan barang dan alamat privat | Pembuatan keduanya dalam satu batch diizinkan; menerima pengajuan tanpa mengubah status barang ditolak; perubahan pengajuan dan status barang bersama diizinkan. |
| Reservasi tebus murah kedaluwarsa | Pemilik dapat menandai pengajuan kedaluwarsa dan peminta baru dapat mengajukan; pengajuan baru sebelum batas waktu ditolak. |
| Pembayaran dan catatan saldo | Pembaruan pengajuan, barang, dan catatan pemasukan dengan nominal sesuai diizinkan; nominal berbeda dan pembayaran setelah tenggat ditolak. |

**Temuan yang perlu ditindaklanjuti:** rules mengizinkan status pengajuan/barang menjadi dibayar tanpa membuat catatan pemasukan di `walletTransactions`. Rules juga mengizinkan pencatatan penarikan positif tanpa membandingkannya dengan saldo. Jadi angka saldo yang ditampilkan belum terlindungi terhadap ketidakkonsistenan atau manipulasi oleh pengguna login. Kode aplikasi menyebut pembayaran dan saldo belum memindahkan uang sungguhan; jangan menyajikan pengujian ini sebagai bukti pembayaran nyata.

Pengujian ini belum mencakup semua cabang rules, pembuatan/edit/penghapusan barang, maupun seluruh kemungkinan perubahan status. Dua temuan di atas masih terbuka dan belum diperbaiki atau di-deploy.

---

## A. Ringkasan Review Proyek

PakaiLagi adalah aplikasi Flutter untuk menawarkan dan menemukan barang layak pakai, mengajukan pengambilan, dan berkoordinasi mengenai serah terima. Kode saat ini juga memiliki pilihan barang berharga sampai Rp50.000. Metode pengambilan yang tersedia adalah **Antar ke Alamat** dan **Bertemu (COD)**.

### 1. Perbaikan yang Dilakukan

| Temuan berdasarkan kode | Perubahan | Verifikasi dan batasnya |
|---|---|---|
| Form menerima judul lebih dari 200 karakter, sementara `firestore.rules` membatasi judul hingga 200. | `ItemValidator.validateTitle` menolak judul terlalu panjang dengan pesan yang sesuai. | Tes batas 200 dan 201 karakter lulus; belum diuji terhadap Firestore Emulator. |
| Timeout `awaitWrite` sebelumnya diperlakukan seolah perubahan pasti tersimpan dan akan dikirim; padahal operasi dapat masih berada pada tahap autentikasi atau pembacaan. Pesan bawaan juga dapat menyertakan teks sukses. | Pesan menyatakan hasil belum dikonfirmasi dan meminta pengguna memeriksa status sebelum mengulang. Tes memastikan timeout tidak membatalkan operasi. | Tes otomatis lulus. Timeout tetap tidak membuktikan apakah operasi akhirnya berhasil; alur pemulihan dan risiko duplikasi masih perlu diuji pada perangkat. |
| Pencatatan pemasukan menggunakan ID transaksi tetap untuk mencegah entri pemasukan ganda. | Rules memeriksa ID transaksi dan kecocokan nominal. | Emulator mengonfirmasi catatan dengan nominal yang sesuai diizinkan dan nominal berbeda ditolak. Namun, emulator juga mengonfirmasi status pembayaran dapat diperbarui tanpa membuat catatan pemasukan; perlindungan transaksi masih belum utuh. |
| Pesan pembayaran atau penarikan dapat menimbulkan kesan uang benar-benar berpindah. | Pesan menyebut pencatatan di aplikasi serta bahwa uang belum berpindah atau dikirim. | Belum ada gateway, webhook, atau transfer bank sungguhan yang ditemukan di kode. Tidak ada pengujian transaksi uang sungguhan. |
| Memilih COD ditampilkan seolah uang sudah dibayar di tempat. | Ringkasan diubah menjadi `Bayar di tempat (COD) dipilih`. | Tes status COD lulus; serah terima dan pembayaran tunai belum diuji di perangkat. |
| Saat pengguna membatalkan pencarian dengan Back, fokus kolom dapat tertinggal; di Beranda aplikasi juga belum memiliki pengaman keluar. | Fokus pencarian dilepas saat keyboard ditutup. Pada Android, Back dari tab lain menuju Beranda; di Beranda, pengguna menekan Back dua kali dalam 2 detik untuk keluar. | Diuji di Infinix X6739 melalui scrcpy: Back menutup keyboard, Back pertama di Beranda menampilkan pesan, Back kedua menutup aplikasi, dan Back dari tab Pesan kembali ke Beranda. Tes router dan halaman detail juga lulus. |

### 2. Temuan yang Masih Terbuka

- Rules lokal mengizinkan pemilik mengubah status barang ke beberapa nilai tanpa memeriksa seluruh transisi bisnis di server. Perlu pengujian rules dan penguatan alur secara menyeluruh.
- Emulator mengonfirmasi rules mengizinkan perubahan status menjadi dibayar tanpa catatan pemasukan dan menerima penarikan positif tanpa validasi saldo. Nominal penarikan yang ditampilkan aplikasi diperiksa di sisi aplikasi, tetapi rules tidak memastikan kecukupan saldo. Pencatatan ini tidak aman untuk uang sungguhan; perlu rancangan backend tepercaya dan pembukuan atomik sebelum digunakan untuk transaksi nyata.
- Kedaluwarsa reservasi dijalankan dari perangkat pemilik saat aplikasi terbuka dan bergantung pada waktu perangkat. Perlu penanganan tepercaya di server jika harus berlaku tepat waktu.
- Data profil, alamat privat, dan chat dapat tersimpan dalam cache Firestore di perangkat. Kajian risiko tersedia di [P12](../p12/P12_01_Identifikasi_Risiko.md).
- Foto disimpan sebagai Base64 dalam dokumen barang dan katalog dibaca melalui stream tanpa paginasi; dampak ukuran unduhan dan biaya perlu diukur saat data bertambah.
- `lib/firebase_options.dart` hanya menyediakan konfigurasi Android dan web. iOS dan desktop belum dikonfigurasi untuk inisialisasi Firebase.
- Pada saat review 10 Desember, `README.md` dan `Architecture.md` belum sepenuhnya mengikuti implementasi Firebase. Keduanya diperbarui setelah review ini; `pubspec.lock` tetap tidak dilacak Git dan CI tidak menjalankan `flutter analyze`.

### 3. Hasil Verifikasi

| Perintah | Hasil yang terlihat |
|---|---|
| `flutter analyze --no-pub` | `No issues found! (ran in 45.7s)` setelah perubahan tombol Back. |
| `flutter test --no-pub --reporter expanded` | `+207: All tests passed!` setelah perubahan tombol Back. |
| `flutter run --profile --no-pub -d 102562538U112923` | APK profile berhasil dibangun, dipasang, dan digunakan untuk menguji Back pada Infinix X6739. |
| `flutter build web --no-pub` | Berhasil pada pemeriksaan sebelumnya, sebelum perubahan P13; ada peringatan WebAssembly dari `geolocator_web` dan peringatan font Cupertino. Build ulang setelah P13 belum dilakukan. |
| `flutter build apk --debug --no-pub` | Dicoba pada pemeriksaan sebelumnya, tetapi dihentikan saat Gradle masih berjalan; hasil build tidak terkonfirmasi. |

Tes Flutter di atas tidak membuktikan autentikasi nyata, GPS, kamera, chat antarakun, pembayaran sungguhan, atau perilaku offline pada HP. Uji emulator ini hanya menguji aturan akses Firestore lokal; tidak ada data yang dihapus atau rules yang di-deploy selama pengujian.

---

## B. Materi Presentasi Akhir

### 1. Masalah dan Pengguna Sasaran

Barang yang masih layak pakai sering tidak lagi digunakan pemiliknya, sementara orang lain membutuhkannya. PakaiLagi membantu mempertemukan **pemberi barang** dan **penerima** melalui katalog, pengajuan, serta koordinasi serah terima.

Sasaran yang disebut di README mencakup individu, rumah tangga, kantor, sekolah, organisasi, dan komunitas. Belum ada data riset pengguna atau angka dampak yang dapat diverifikasi dalam dokumen ini.

### 2. Fitur yang Tersedia dan Perbandingan Target

Fitur berikut **terimplementasi di kode**; keberhasilan ujung-ke-ujung pada perangkat dan Firebase tetap perlu dibuktikan dalam demo:

| Target awal | Implementasi yang ditemukan di kode |
| --- | --- |
| Membagikan barang | Form posting dengan foto, judul, kategori, kondisi, deskripsi, dan metode pengambilan. |
| Menemukan barang | Beranda, pencarian, filter, pengurutan, detail barang, dan tampilan area umum. |
| Mengajukan dan memilih penerima | Pengajuan oleh penerima serta penerimaan atau penolakan oleh pemilik. |
| Menyelesaikan serah terima | Status barang dapat ditandai selesai melalui aplikasi. |
| Mendukung koordinasi | Chat, notifikasi dalam aplikasi berbasis Firestore, riwayat aktivitas, lokasi, dan tautan Google Maps. Push notification Android tidak dipakai. |

Kode juga menyediakan masuk atau daftar dengan email dan verifikasi, masuk Google, pengelolaan profil, pilihan gratis atau tebus murah, tema terang/gelap, serta cache Firestore.

Target awal mencakup alur berbagi, mencari, mengajukan, menyetujui, menyerahkan, dan menyelesaikan barang; komponen untuk alur ini tersedia dalam kode. Rancangan awal menyebut Supabase, tetapi implementasi aktual menggunakan Firebase Authentication dan Cloud Firestore. [README](../README.md) dan [Architecture.md](../Architecture.md) menjelaskan kondisi saat ini.

Pencatatan pembayaran dan saldo yang terlihat dalam kode **belum memindahkan uang sungguhan**. Jangan mendemonstrasikannya sebagai pembayaran nyata.

### 3. Arsitektur Aplikasi

```mermaid
flowchart LR
    U[Pengguna] --> UI[Flutter screens dan widgets]
    UI --> P[Riverpod providers dan notifiers]
    P --> R[FirebaseRepository]
    P --> A[FirebaseAuthService]
    A --> FA[Firebase Authentication]
    R --> DB[Cloud Firestore]
    DB --> CACHE[Cache Firestore pada perangkat]
    UI --> IMG[image_picker: kamera dan galeri]
    IMG --> R
    UI --> LOC[LocationService dan geolocator]
    UI --> MAP[flutter_map dan OpenStreetMap]
    LOC --> GEO[geocoding pada Android dan iOS]
    LOC --> GM[Google Maps melalui url_launcher]
    UI --> PREF[SharedPreferences: tema]
```

Foto barang dikompresi dan disimpan sebagai Base64 di dokumen Firestore. Lokasi lengkap disimpan terpisah di `items/{itemId}/private/location`; rules lokal membatasi pembacaannya kepada pemilik dan peminta yang diterima. Peta dan layanan lokasi memerlukan pengujian pada perangkat serta koneksi/izin yang sesuai.

### 4. Skenario Demo Langsung

**Persiapan:** dua akun yang dapat masuk, koneksi internet, dan data yang memang boleh digunakan untuk demo. Pastikan rules/index yang sesuai sudah diterapkan ke lingkungan demo dan masing-masing akun memiliki akses yang diperlukan. Jangan gunakan uang sungguhan pada alur pembayaran saat ini.

1. Akun pemberi masuk, membuka **Profil**, lalu mengisi alamat pengambilan; gunakan titik peta jika tersedia.
2. Buka **Posting**, pilih foto dan lengkapi judul, kategori, kondisi, deskripsi, serta minimal satu metode. Pilih **Gratis**, lalu tekan **Post**. Tunjukkan hasil di Beranda setelah server mengonfirmasi.
3. Masuk dengan akun penerima, temukan barang dan buka detailnya. Tunjukkan area yang tersedia untuk pengguna umum, lalu ajukan pengambilan dengan metode yang ditawarkan.
4. Kembali ke akun pemberi, buka pengajuan barang dan pilih **Terima**. Pada akun penerima, tunjukkan status dan alamat yang tersedia setelah diterima. Jika kondisi lapangan memungkinkan, tunjukkan chat.
5. Setelah serah terima yang sesungguhnya atau peragaan yang dijelaskan sebagai peragaan, pemilik menandai selesai dan menunjukkan riwayat.

**Skenario gagal:** pada form Posting, biarkan judul kosong dan tekan **Post**. Form harus menampilkan pesan `Judul wajib diisi`; isi data wajib lain untuk memperlihatkan validasi tersebut dengan jelas. Demo ini adalah rencana berdasarkan kode, belum dibuktikan dalam sesi P13 di HP.

### 5. Pengujian dan UAT

**Pengujian yang benar-benar dilakukan:** pemeriksaan statis Flutter dan 207 tes otomatis oleh asisten pada workspace ini, dengan hasil pada tabel verifikasi. Tes mencakup validator, model, filter, tombol Back, widget, serta sebagian logika transaksi dan chat dengan data pengujian. Perilaku Back dan keyboard juga dicoba secara langsung pada Infinix X6739 melalui scrcpy; ini belum mencakup seluruh alur aplikasi.

**Temuan dan tindak lanjut:** judul lebih dari batas server sebelumnya lolos validasi form; validator diperbaiki dan tes 200/201 karakter lulus. Pembuktian terhadap rules pada emulator masih diperlukan.

**Umpan balik reviewer yang diterima:** reviewer menilai UI bagus dan rapi, tidak menemukan bug, serta menyebut aplikasi berjalan lancar. Komentar ini merupakan kesan reviewer, bukan bukti bahwa seluruh aplikasi bebas bug. Nama reviewer, tanggal, perangkat, dan skenario rinci belum dicatat; UAT alur dua akun sampai serah terima juga masih perlu dilengkapi.

| Penguji/peran | Tanggal & perangkat | Skenario | Hasil/temuan | Tindak lanjut |
|---|---|---|---|---|
| Reviewer (nama belum dicatat) | Belum dicatat | Penilaian UI dan kelancaran aplikasi; skenario rinci belum dicatat | UI dinilai bagus dan rapi; reviewer tidak menemukan bug dan menilai aplikasi lancar | Lengkapi identitas reviewer, tanggal, perangkat, dan UAT alur dua akun |

---

## C. Fitur Tambahan yang Disetujui

Tiga usulan disatukan dalam tombol **Filter** di Beranda. Panel memuat kategori, kondisi, jenis penawaran Gratis/Tebus Murah, dan pengurutan terbaru/harga terendah. Tombol **Reset semua** mengembalikan pilihan awal dan menghapus pencarian ketika perubahan diterapkan. Panel dapat ditutup tanpa menerapkan perubahan dan tombol filter menunjukkan jumlah pilihan aktif.

Pengujian otomatis mencakup kombinasi filter, pengurutan, reset pencarian, pembatalan, dan ukuran layar 320 × 640. Tampilan dan alur nyata di HP masih perlu diuji langsung.
