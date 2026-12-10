# P13 — Review dan Persiapan Presentasi Akhir

## Identitas Proyek

| Keterangan | Isi |
| --- | --- |
| **Nama aplikasi** | PakaiLagi |
| **Tujuan** | Mempertemukan pemberi dan penerima barang bekas yang masih layak pakai |
| **Platform yang dikonfigurasi** | Android dan web |
| **Teknologi utama** | Flutter, Dart, Riverpod, Firebase Authentication, Cloud Firestore |
| **Tanggal review** | 10 Desember 2026 |

Dokumen ini membedakan hasil pembacaan kode dan pengujian yang sudah dilakukan dari alur yang masih perlu diverifikasi.

---

## A. Ringkasan Review Proyek

PakaiLagi adalah aplikasi Flutter untuk menawarkan dan menemukan barang layak pakai, mengajukan pengambilan, dan berkoordinasi mengenai serah terima. Kode saat ini juga memiliki pilihan barang berharga sampai Rp50.000. Pilihan metode pengambilan yang benar-benar ada adalah **Antar ke Alamat** dan **Bertemu (COD)**; pilihan bernama **Ambil Sendiri** tidak ada di daftar metode saat ini. Perlu disepakati apakah kedua metode tersebut sudah sesuai dengan istilah *self-pickup* yang digunakan dalam pengarahan proyek.

### 1. Perbaikan yang Dilakukan

| Temuan berdasarkan kode | Perubahan | Verifikasi dan batasnya |
|---|---|---|
| Form menerima judul lebih dari 200 karakter, sementara `firestore.rules` membatasi judul hingga 200. | `ItemValidator.validateTitle` menolak judul terlalu panjang dengan pesan yang sesuai. | Tes batas 200 dan 201 karakter lulus; belum diuji terhadap Firestore Emulator. |
| Timeout `awaitWrite` sebelumnya diperlakukan seolah perubahan pasti tersimpan dan akan dikirim; padahal operasi dapat masih berada pada tahap autentikasi atau pembacaan. Pesan bawaan juga dapat menyertakan teks sukses. | Pesan menyatakan hasil belum dikonfirmasi dan meminta pengguna memeriksa status sebelum mengulang. Tes memastikan timeout tidak membatalkan operasi. | Tes otomatis lulus. Timeout tetap tidak membuktikan apakah operasi akhirnya berhasil; alur pemulihan dan risiko duplikasi masih perlu diuji pada perangkat. |
| Pencatatan pemasukan dapat dibuat ulang menggunakan ID transaksi berbeda setelah pengajuan dibayar. | Penulisan baru menggunakan ID pengajuan; rules lokal mensyaratkan ID tersebut dan perubahan status pembayaran dalam batch yang sama. | **Belum diuji dengan Firestore Emulator dan belum diterapkan ke server.** Perubahan rules ini memerlukan pembaruan aplikasi secara terkoordinasi: aplikasi lama yang memakai ID acak dapat ditolak. Riwayat lama tidak otomatis diperbaiki. |
| Pesan pembayaran atau penarikan dapat menimbulkan kesan uang benar-benar berpindah. | Pesan menyebut pencatatan di aplikasi serta bahwa uang belum berpindah atau dikirim. | Belum ada gateway, webhook, atau transfer bank sungguhan yang ditemukan di kode. Tidak ada pengujian transaksi uang sungguhan. |
| Memilih COD ditampilkan seolah uang sudah dibayar di tempat. | Ringkasan diubah menjadi `Bayar di tempat (COD) dipilih`. | Tes status COD lulus; serah terima dan pembayaran tunai belum diuji di perangkat. |
| Saat pengguna membatalkan pencarian dengan Back, fokus kolom dapat tertinggal; di Beranda aplikasi juga belum memiliki pengaman keluar. | Fokus pencarian dilepas saat keyboard ditutup. Pada Android, Back dari tab lain menuju Beranda; di Beranda, pengguna menekan Back dua kali dalam 2 detik untuk keluar. | Diuji di Infinix X6739 melalui scrcpy: Back menutup keyboard, Back pertama di Beranda menampilkan pesan, Back kedua menutup aplikasi, dan Back dari tab Pesan kembali ke Beranda. Tes router dan halaman detail juga lulus. |

### 2. Temuan yang Masih Terbuka

- Rules lokal mengizinkan pemilik mengubah status barang ke beberapa nilai tanpa memeriksa seluruh transisi bisnis di server. Perlu pengujian rules dan penguatan alur secara menyeluruh.
- Nominal penarikan diperiksa di tampilan berdasarkan saldo yang dibaca, tetapi rules tidak memverifikasi kecukupan saldo. Pencatatan ini tidak aman untuk uang sungguhan; diperlukan backend tepercaya, integrasi penyedia pembayaran, validasi webhook, dan pembukuan atomik sebelum digunakan sebagai pembayaran nyata.
- Kedaluwarsa reservasi dijalankan dari perangkat pemilik saat aplikasi terbuka dan bergantung pada waktu perangkat. Perlu penanganan tepercaya di server jika harus berlaku tepat waktu.
- Data profil, alamat privat, dan chat dapat tersimpan dalam cache Firestore di perangkat. Kajian risiko tersedia di [P12](../p12/P12_01_Identifikasi_Risiko.md).
- Foto disimpan sebagai Base64 dalam dokumen barang dan katalog dibaca melalui stream tanpa paginasi; dampak ukuran unduhan dan biaya perlu diukur saat data bertambah.
- `lib/firebase_options.dart` hanya menyediakan konfigurasi Android dan web. iOS dan desktop belum dikonfigurasi untuk inisialisasi Firebase.
- `README.md` dan `Architecture.md` belum sepenuhnya mengikuti implementasi; `Architecture.md` merencanakan Supabase, sedangkan kode aktual memakai Firebase. `pubspec.lock` tidak dilacak Git dan CI tidak menjalankan `flutter analyze`.

### 3. Hasil Verifikasi

| Perintah | Hasil yang terlihat |
|---|---|
| `flutter analyze --no-pub` | `No issues found! (ran in 45.7s)` setelah perubahan tombol Back. |
| `flutter test --no-pub --reporter expanded` | `+207: All tests passed!` setelah perubahan tombol Back. |
| `flutter run --profile --no-pub -d 102562538U112923` | APK profile berhasil dibangun, dipasang, dan digunakan untuk menguji Back pada Infinix X6739. |
| `flutter build web --no-pub` | Berhasil pada pemeriksaan sebelumnya, sebelum perubahan P13; ada peringatan WebAssembly dari `geolocator_web` dan peringatan font Cupertino. Build ulang setelah P13 belum dilakukan. |
| `flutter build apk --debug --no-pub` | Dicoba pada pemeriksaan sebelumnya, tetapi dihentikan saat Gradle masih berjalan; hasil build tidak terkonfirmasi. |

Tes Flutter di atas tidak membuktikan rules Firestore, autentikasi nyata, GPS, kamera, chat antarakun, pembayaran, atau perilaku offline pada HP. Tes rules dengan emulator, deploy rules, dan UAT belum dijalankan pada review P13 ini. Tidak ada data yang dihapus atau rules yang di-deploy selama review.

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
| Mendukung koordinasi | Chat, notifikasi, riwayat aktivitas, lokasi, dan tautan Google Maps. |

Kode juga menyediakan masuk atau daftar dengan email dan verifikasi, masuk Google, pengelolaan profil, pilihan gratis atau tebus murah, tema terang/gelap, serta cache Firestore.

Target awal pada [Architecture.md](../Architecture.md) mengarah pada alur berbagi, mencari, mengajukan, menyetujui, menyerahkan, dan menyelesaikan barang; komponen untuk alur ini tersedia dalam kode. Rancangan awal menyebut Supabase, tetapi implementasi aktual menggunakan Firebase Authentication dan Cloud Firestore. README lama menyatakan beberapa fitur masih direncanakan, sehingga perlu diperbarui setelah verifikasi langsung.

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

**UAT oleh pengguna akhir:** nama atau jumlah penguji, tanggal, skenario aktual, hasil, dan umpan balik **belum ditemukan atau belum dikonfirmasi**. Pengguna proyek perlu mengisi data nyata berikut setelah melakukan UAT:

| Penguji/peran | Tanggal & perangkat | Skenario | Hasil/temuan | Tindak lanjut |
|---|---|---|---|---|
| Belum diisi | Belum diisi | Posting, mencari, mengajukan, menerima, dan menyelesaikan | Belum diuji dalam P13 | Isi berdasarkan hasil nyata |

---

## C. Fitur Tambahan yang Disetujui

Tiga usulan disatukan dalam tombol **Filter** di Beranda. Panel memuat kategori, kondisi, jenis penawaran Gratis/Tebus Murah, dan pengurutan terbaru/harga terendah. Tombol **Reset semua** mengembalikan pilihan awal dan menghapus pencarian ketika perubahan diterapkan. Panel dapat ditutup tanpa menerapkan perubahan dan tombol filter menunjukkan jumlah pilihan aktif.

Pengujian otomatis mencakup kombinasi filter, pengurutan, reset pencarian, pembatalan, dan ukuran layar 320 × 640. Tampilan dan alur nyata di HP masih perlu diuji langsung.
