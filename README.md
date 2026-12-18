# ♻️ PakaiLagi

> **Berbagi barang yang masih layak pakai, agar dapat digunakan kembali oleh mereka yang membutuhkan.**

## About

**PakaiLagi** adalah platform yang mempertemukan orang yang memiliki barang layak pakai dengan orang yang membutuhkannya. Barang dapat ditawarkan gratis atau dengan harga tebus murah.

PakaiLagi dapat digunakan oleh:

* Individu
* Rumah tangga
* Kantor
* Sekolah
* Organisasi
* Komunitas

Platform ini membantu memperpanjang masa guna barang dengan mempertemukan **pemberi barang** dan **penerima barang** dalam proses berbagi yang sederhana.

## Problem

Banyak barang yang masih layak digunakan berhenti terpakai karena pemiliknya sudah tidak membutuhkannya. Di sisi lain, ada orang lain yang sedang membutuhkan barang tersebut.

Tanpa wadah yang tepat, barang yang sebenarnya masih bernilai guna dapat tersimpan begitu saja atau akhirnya dibuang.

## Solution

PakaiLagi menyediakan ruang untuk:

* Membagikan barang yang sudah tidak digunakan secara gratis atau dengan harga tebus murah.
* Menemukan barang yang sedang dibutuhkan.
* Mengatur proses pengambilan dan serah terima antara pemberi dan penerima.
* Menunjukkan titik penjemputan secara presisi tanpa membuka alamat rumah ke semua orang.

Dengan begitu, barang yang masih layak pakai memiliki kesempatan untuk **dipakai kembali oleh orang lain**.

## How It Works

### Memberikan Barang

```mermaid
flowchart TD
    A[Atur Alamat & Pinpoint GPS di Profil] --> B[Post Barang + Foto]
    B --> C[Barang Ditemukan]
    C --> D[Ajukan Pengambilan]
    D --> E[Pemilik Menyetujui]
    E --> F[Peminta Membuka Titik di Google Maps]
    F --> G[Barang Diserahkan]
    G --> H[Selesai]
```

### Mencari dan Mengajukan Barang

```mermaid
flowchart TD
    A[Cari barang di katalog] --> B[Buka detail barang]
    B --> C[Ajukan pengambilan]
    C --> D[Pemilik menerima atau menolak]
    D --> E[Koordinasi serah terima]
    E --> F[Pemilik menandai selesai]
```

## Pengambilan Barang

Setelah menemukan barang yang dibutuhkan, pengguna dapat mengajukan **Pengambilan**. Pemilik barang kemudian dapat melihat dan mengelola pengajuan tersebut.

Pemilik dapat:

* Melihat pengajuan.
* Menerima pengajuan.
* Menolak pengajuan.
* Memilih penerima apabila terdapat beberapa pengajuan.

Satu pengguna hanya dapat mengajukan satu kali untuk barang yang sama, dan hanya satu pengajuan yang dapat diterima per barang.

### Metode Pengambilan

| Metode | Penjelasan |
| --- | --- |
| **Antar ke Alamat** | Barang diantar ke alamat penerima, ongkir sesuai kesepakatan. |
| **Bertemu (COD)** | Pemberi dan penerima menentukan lokasi pertemuan yang disepakati bersama. |

## Lokasi & Privasi

Pemberi mendaftarkan alamat pengambilan sekali di **Profil → Alamat Pengambilan**:

1. Tekan **Pinpoint Lokasi di Peta (GPS)**. Peta langsung mencari posisi GPS dengan akurasi terbaik dan menampilkan lingkaran akurasinya.
2. Geser peta sampai pin tepat di titik penjemputan.
3. Tekan **Pilih Titik Ini**. Alamat lengkap, kelurahan, dan kota terisi otomatis pada target Android.
4. Lengkapi nomor rumah atau RT/RW, lalu **Simpan**.

Setiap barang yang di-posting memakai alamat profil ini. Siapa yang melihat apa:

| Pengguna | Yang terlihat di Detail Barang |
| --- | --- |
| Pengguna umum | Kelurahan & kota, tombol **Lihat Area di Google Maps** |
| Pemilik barang | Alamat lengkap, peta mini, tombol **Buka Titik di Google Maps** |
| Peminta yang pengajuannya diterima | Alamat lengkap, peta mini, tombol **Buka Titik di Google Maps** |

Pembatasan ini ditegakkan oleh Firestore Security Rules di server ([`firestore.rules`](firestore.rules)).

## Features

| Fitur | Status |
| --- | --- |
| Login dan pendaftaran | Tersedia melalui Firebase Authentication: Google dan email/password, termasuk verifikasi email dan lupa kata sandi |
| Profil pengguna | Tersedia, termasuk edit profil, foto profil, dan alamat pengambilan |
| Alamat pengambilan dan titik GPS | Alamat lengkap privat; geocoding dari titik peta pada target Android |
| Tambah barang dengan foto | Kamera/galeri, hingga lima foto |
| Edit dan hapus barang | Barang milik sendiri; edit hanya saat status tersedia |
| Kategori, pencarian, filter, dan urutan | Tersedia di katalog |
| Detail barang dan area peta | Alamat lengkap hanya untuk pemilik dan peminta yang pengajuannya diterima |
| Ajukan pengambilan dan pilih metode | Antar ke Alamat dan Bertemu (COD) |
| Terima atau tolak pengajuan | Tersedia untuk pemilik barang |
| Tandai serah terima selesai | Pemilik dapat memperbarui status barang |
| Chat dan notifikasi aktivitas | Disimpan di Firestore dan tampil dalam aplikasi; push notification Android tidak digunakan |
| Riwayat aktivitas | Pengajuan dan barang milik pengguna |
| Mode offline | Data Firestore yang pernah dimuat dapat tersedia dari cache |
| Mode gelap dan tarik untuk refresh | Tersedia pada halaman yang mendukung data yang dapat diperbarui |
| Permintaan barang yang sedang dicari | Belum ditemukan pada implementasi saat ini |

### Pembayaran dan saldo

Pembayaran tebus murah, saldo, dan penarikan hanya dicatat di dalam aplikasi. Tidak ada gateway pembayaran, verifikasi pembayaran, atau transfer bank; jangan gunakan pencatatan ini untuk transaksi uang sungguhan. Hasil uji Firestore menemukan dua kekurangan aturan terkait konsistensi catatan pembayaran dan pemeriksaan saldo; rinciannya ada di [P13](reviewer/p13/P13_Review_dan_Presentasi.md).

## Status Barang

| Status | Deskripsi |
| --- | --- |
| `available` | Barang tersedia dan dapat diajukan untuk diambil. |
| `reserved` | Salah satu pengajuan telah diterima; barang disiapkan untuk penerima. |
| `completed` | Pemilik menandai bahwa proses serah terima barang telah selesai. |

## Categories

PakaiLagi mendukung berbagai jenis barang yang masih layak digunakan, seperti:

* 👕 Pakaian
* 📚 Buku
* 🪑 Furniture
* 📱 Elektronik
* 🍳 Peralatan Rumah Tangga
* 🧸 Mainan
* 🍼 Perlengkapan Bayi & Anak
* 🎒 Perlengkapan Sekolah
* 💼 Perlengkapan Kantor

## MVP

MVP berfokus pada alur inti:

**Share → Find → Request → Approve → Handover → Complete**

Implementasi saat ini mencakup posting gratis maupun tebus murah. Pencatatan pembayaran tebus murah, saldo, dan penarikan hanya terjadi di aplikasi; tidak ada uang sungguhan yang berpindah. Rules Firestore dan alur saldo masih memiliki temuan yang dicatat pada P13.

Tiga *advanced feature* utama:

1. **Kamera & Media** (`image_picker`) — foto barang langsung dari kamera atau galeri.
2. **GPS & Lokasi** (`geolocator`, `geocoding`, `flutter_map`, `url_launcher`) — pinpoint presisi dan tombol Google Maps di Detail.
3. **Mode Offline** (Firestore Persistence) — katalog dan riwayat tetap terbuka dari cache saat tidak ada internet.

Dokumentasi proyek akhir P4–P13 dan presentasi disusun di folder [`reviewer`](reviewer/README.md): [`P4`](reviewer/p4/Report.md), [`P5`](reviewer/p5/P5_Local_Data_Persistence.md), [`P6`](reviewer/p6/P6_Review_MVP.md), [`P7`](reviewer/p7/P7_Review_MVP_Lengkap.md), [`P8`](reviewer/p8/P8_UIUX_Polish_Adaptivity.md), [`P9`](reviewer/p9/P9_Test_Refactor.md), [`P10`](reviewer/p10/P10_GitHub_Issues.md), [`P11`](reviewer/p11/P11_Laporan_CICD.md), [`P12`](reviewer/p12/P12_01_Identifikasi_Risiko.md), dan [`P13`](reviewer/p13/P13_Review_dan_Presentasi.md).

## Tech Stack

```text
Frontend   : Flutter (Dart), Material 3, Riverpod, go_router
Backend    : Firebase Authentication (Google dan email/password)
Database   : Cloud Firestore + Offline Persistence + Security Rules
Media      : image_picker (foto disimpan sebagai Base64 di Firestore)
Lokasi     : geolocator (GPS), geocoding (alamat dari koordinat),
             flutter_map + OpenStreetMap (peta pinpoint), url_launcher (Google Maps)
Deployment : Android APK (flutter build apk), Web (flutter build web)
```

## Menjalankan Proyek

```powershell
flutter pub get
flutter devices
flutter run -d <device_id>           # pilih ID dari flutter devices
flutter run -d chrome                # Web
flutter analyze
flutter test
```

Catatan: di Web, fitur lokasi memerlukan `localhost` atau HTTPS. Pengisian alamat dari koordinat tidak didukung oleh geocoding proyek ini sehingga alamat diisi manual.

## Pengujian dan rilis

Pada 18 Desember 2026, `flutter analyze` selesai tanpa temuan dan 207 tes Flutter lulus. Sebelas skenario Security Rules lokal diuji dengan Firestore Emulator pada project demo `demo-pakailagi`; dua skenario mengonfirmasi bahwa rules masih mengizinkan status dibayar tanpa catatan pemasukan dan penarikan tanpa validasi saldo. Temuan tersebut belum diperbaiki atau di-deploy. Rincian dan batas pengujian ada di [P13](reviewer/p13/P13_Review_dan_Presentasi.md).

APK release versi 1.0.0 (versionCode 1) tercatat dibuat pada 17 Desember 2026. Instalasi dan uji seluruh alur APK release pada perangkat belum dikonfirmasi.

## Status

**Versi proyek akhir 1.0.0**

---

**PakaiLagi — Berbagi hari ini, digunakan kembali esok.**
