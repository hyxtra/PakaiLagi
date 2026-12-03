# P10 — Post-Deployment QA & Bug Fixing (PakaiLagi)

Dokumen ini berisi draf 10 GitHub Issues yang siap disalin, hasil audit master prompt P10 terhadap kode, dan contoh perintah `git commit` untuk menutup issue otomatis.

## 0. Cara membaca dokumen ini

- **Master prompt P10 memuat 10 poin bug.** Setelah dicocokkan dengan kode, hanya sebagian yang benar-benar bug. Hasil audit ada di [Bagian 1](#1-hasil-audit-master-prompt-p10).
- **Issue 1–10** di [Bagian 2](#2-draf-github-issues) adalah 10 perbaikan yang **benar-benar dikerjakan**. Empat berasal dari master prompt (#1, #2, #6, #9) dan enam dari audit kode.
- Setiap issue diberi label **bukti**:
  - `[Terverifikasi kode]` : terbukti dari membaca kode dan analisis statis.
  - `[Terverifikasi tes]` : terbukti oleh tes otomatis (tes sementara, tidak disimpan di repositori).
  - `[Perlu konfirmasi di HP]` : belum pernah dijalankan di perangkat fisik atau dengan Firebase sungguhan.
- **Tidak ada bug di sini yang teramati langsung di APK release di HP.** Kolom "Langkah Reproduksi" menjelaskan cara memicu masalah berdasarkan perilaku kode. Sebelum menempel ke GitHub, ubah kolom itu menjadi pengamatan nyata bila Anda sudah mencobanya di perangkat.

## 1. Hasil audit master prompt P10

| # | Poin master prompt | Hasil audit | Tindakan |
|---|---|---|---|
| 1 | Izin `ACCESS_NETWORK_STATE` (selain `INTERNET`) | `INTERNET` sudah ada, `ACCESS_NETWORK_STATE` belum | **Dikerjakan** → Issue 1 |
| 2 | `<queries>` untuk skema `https` dan `geo` | `https` sudah ada, `geo` belum. Format prompt (dua `scheme` dalam satu `<intent>`) tidak valid | **Dikerjakan** (blok terpisah) → Issue 2 |
| 3 | Cek GPS aktif sebelum `getCurrentPosition()` | `LocationService.currentPosition()` sudah memanggil `isLocationServiceEnabled()` lalu menampilkan SnackBar | Sudah ada, tidak diubah |
| 4 | Fallback teks "Koordinat: …" saat geocoding gagal | `try-catch` sudah ada dan koordinat tetap tersimpan. Teks fallback belum ada | **Tidak dikerjakan**, menunggu keputusan (lihat 1.1) |
| 5 | `pickImage`: 1024 px, kualitas 75 | Kode sekarang 600 px, kualitas 70, sudah lebih ketat | **Tidak diterapkan** (lihat 1.2) |
| 6 | Guard `if (_isLoading) return;` | Ada celah double-submit (variabel `_isLoading` tidak ada) | **Dikerjakan** → Issue 3 |
| 7 | `maxLines: 2` + elipsis pada teks alamat | Beranda tidak menampilkan alamat. Di Detail, teks sudah di dalam `Expanded` | **Tidak diterapkan** (lihat 1.3) |
| 8 | Tombol Maps hanya jika `item.latitude != null` | Properti itu sudah tidak ada. Koordinat sengaja dipindah ke dokumen privat | **Tidak diterapkan** (lihat 1.4) |
| 9 | `errorBuilder` pada `Image.file` / `Image.network` | Ada di `PhotoPlaceholder`, tetapi belum ada di pratinjau foto form Posting | **Dikerjakan** → Issue 4 |
| 10 | Reset form setelah posting sukses | `_resetForm()` sudah membersihkan semua isian. Koordinat bukan lagi bagian form Posting | Sudah ada, tidak diubah |

### 1.1 Poin 4 — fallback "Koordinat: …"
Posting tetap mewajibkan Alamat, Kelurahan, dan Kota terisi. Teks "Koordinat: -6.12345, 106.82345" hanya akan mengisi kolom Alamat, sehingga pengguna tetap harus mengetik Kelurahan dan Kota sendiri. Risikonya, teks itu ikut tersimpan sebagai alamat yang tidak berguna bagi peminta. Aplikasi ini sebelumnya sengaja tidak menyimpan koordinat mentah sebagai alamat. Bila Anda tetap menginginkannya, fallback bisa dipasang sebagai teks awal yang dapat diedit.

### 1.2 Poin 5 — kompresi foto
Aturan keamanan Firestore menolak `imageBase64` di atas 900.000 karakter, dan satu dokumen Firestore dibatasi 1 MiB. Foto 1024 px dapat mendekati batas itu, sehingga posting gagal. Setelan sekarang (600 px, kualitas 70) sudah memenuhi tujuan "mencegah Out-Of-Memory". Sebagai gantinya, Issue 6 menambahkan pengecekan ukuran sebelum foto dikirim.

### 1.3 Poin 7 — `maxLines: 2` pada alamat
Beranda hanya menampilkan judul, kategori, dan nama pemberi. Di halaman Detail, alamat lengkap tampil untuk pemilik dan peminta yang sudah diterima, dan mereka perlu membacanya utuh. Memotongnya menjadi dua baris menghilangkan informasi penting (nomor rumah, RT/RW). Teks tersebut sudah berada di dalam `Expanded` sehingga tidak dapat overflow.

### 1.4 Poin 8 — null-check `item.latitude`
Koordinat disimpan di `items/{id}/private/location` agar tidak terbaca semua pengguna. Mengembalikan `latitude` dan `longitude` ke dokumen publik membatalkan keputusan privasi tersebut dan ditolak oleh `firestore.rules`. Penjagaan null yang diminta sudah ada: tombol **Buka Titik di Google Maps** hanya muncul bila koordinat tidak null, dan pengguna lain mendapat **Lihat Area di Google Maps**.

## 2. Draf GitHub Issues

> Nomor issue ditentukan GitHub saat issue dibuat. Pada contoh commit di Bagian 3, `#1` sampai `#10` hanya benar bila repositori belum punya issue atau pull request lain. **Buat issue dulu, catat nomor aslinya, baru sesuaikan commit.**

---

### Issue 1

**Judul:** `[BUG] Izin ACCESS_NETWORK_STATE tidak dideklarasikan eksplisit di manifest utama`

**Label disarankan:** `bug`, `android`, `release-build` · **Bukti:** `[Terverifikasi kode]` · **Asal:** master prompt #1

**Deskripsi Masalah**
`android/app/src/main/AndroidManifest.xml` (manifest yang dipakai build release) hanya mendeklarasikan `INTERNET`. `ACCESS_NETWORK_STATE` tidak ditulis eksplisit, padahal Firestore dan plugin jaringan membutuhkannya untuk mendeteksi status koneksi. Ketergantungan pada manifest merger dari library membuat perilakunya sulit diprediksi.

**Langkah Reproduksi**
1. Buka `android/app/src/main/AndroidManifest.xml`.
2. Cari `uses-permission`. Hanya `INTERNET`, `CAMERA`, `ACCESS_COARSE_LOCATION`, dan `ACCESS_FINE_LOCATION` yang ada.
3. (Perlu konfirmasi di HP) Bangun APK release lalu periksa *merged manifest* pada `build/app/intermediates/merged_manifests/`.

**Perilaku yang Diharapkan:** `INTERNET` dan `ACCESS_NETWORK_STATE` tertulis eksplisit.
**Perilaku Aktual:** hanya `INTERNET`.

**Solusi Perbaikan**
Tambahkan `<uses-permission android:name="android.permission.ACCESS_NETWORK_STATE"/>` di bawah izin `INTERNET`.

---

### Issue 2

**Judul:** `[BUG] Tautan lokasi (geo:) tidak terdaftar di <queries>, Android 11+ dapat gagal membuka peta`

**Label disarankan:** `bug`, `android`, `maps` · **Bukti:** `[Terverifikasi kode]` · **Asal:** master prompt #2

**Deskripsi Masalah**
Di Android 11 (API 30) ke atas, aplikasi hanya dapat menemukan aplikasi lain yang dideklarasikan di `<queries>` (package visibility). Manifest hanya mendaftarkan `VIEW` dengan skema `https`. Skema `geo:` belum terdaftar, sehingga aplikasi peta yang menangani `geo:` tidak terlihat bila fitur membukanya dipakai.

**Langkah Reproduksi**
1. Buka `<queries>` pada `AndroidManifest.xml`.
2. Hanya ada intent `PROCESS_TEXT` dan `VIEW` + `https`.
3. (Perlu konfirmasi di HP) Pada Android 11+, panggil `canLaunchUrl` dengan URI `geo:`; hasilnya `false` bila tidak terdaftar.

**Perilaku yang Diharapkan:** `https` dan `geo` sama-sama terdaftar.
**Perilaku Aktual:** hanya `https`.

**Solusi Perbaikan**
Tambahkan intent `VIEW` + `<data android:scheme="geo"/>` sebagai blok `<intent>` **terpisah** dari blok `https`. Dokumentasi package visibility Android menyatakan atribut `scheme` hanya boleh muncul sekali dalam satu `<intent>`, jadi menaruh `https` dan `geo` dalam satu blok tidak valid.

**Catatan:** tombol Google Maps saat ini memakai tautan `https://www.google.com/maps/...`, yang sudah tercakup. Skema `geo` adalah penguatan, bukan perbaikan atas kegagalan yang teramati.

---

### Issue 3

**Judul:** `[BUG] Mengetuk tombol Post dua kali dengan cepat dapat membuat dokumen barang ganda`

**Label disarankan:** `bug`, `data-integrity` · **Bukti:** `[Terverifikasi tes]` · **Asal:** master prompt #6

**Deskripsi Masalah**
Tombol Post baru dinonaktifkan setelah state `PublishLoading` terpasang. State itu baru diatur di dalam `publishItem`, **sesudah** `await readAsBytes()`. Pada jeda itu tombol masih aktif, sehingga ketukan kedua melewati validasi dan memanggil `publishItem` lagi. Setelah posting sukses, provider juga menunggu 300 ms sebelum kembali ke `Idle`, dan formulir baru dikosongkan sesudahnya.

**Langkah Reproduksi**
1. Isi form Posting dengan lengkap (foto, judul, kategori, deskripsi, metode).
2. Ketuk **Post** dua kali berturut-turut dengan sangat cepat.
3. Periksa koleksi `items` di Firestore.

**Perilaku yang Diharapkan:** satu dokumen barang.
**Perilaku Aktual (sebelum perbaikan):** `publishItem` dapat terpanggil dua kali sehingga muncul dua dokumen.

**Solusi Perbaikan**
Tambahkan flag lokal `_submitting` pada `PostItemScreen`:
- `if (_submitting) return;` sebagai baris pertama `_handlePublishToCloud`.
- Flag diaktifkan sebelum `await` pertama dan dilepas setelah seluruh proses selesai, apa pun hasilnya.
- Tombol dinonaktifkan juga saat `_submitting` aktif.

**Bukti setelah perbaikan:** tes widget sementara mengetuk **Post** dua kali tanpa jeda frame; `publishItem` terpanggil **1 kali**.

---

### Issue 4

**Judul:** `[BUG] Pratinjau foto di form Posting menampilkan layar error bila berkas cache sudah dihapus sistem`

**Label disarankan:** `bug`, `ui`, `android` · **Bukti:** `[Terverifikasi tes]` · **Asal:** master prompt #9

**Deskripsi Masalah**
Pratinjau foto memakai `Image.file` (Android/iOS) atau `Image.network` (web) tanpa `errorBuilder`. Foto dari kamera atau galeri berada di direktori cache sementara. Bila Android membersihkan cache saat form masih terbuka, pratinjau menampilkan widget error bawaan, bukan antarmuka yang rapi.

**Langkah Reproduksi**
1. Pilih foto dari kamera di form Posting.
2. Biarkan aplikasi di latar belakang hingga sistem membersihkan cache (atau hapus berkas foto secara manual).
3. Kembali ke form Posting.

**Perilaku yang Diharapkan:** ikon pengganti dengan pesan ajakan memilih ulang foto.
**Perilaku Aktual (sebelum perbaikan):** widget error bawaan Flutter.

**Solusi Perbaikan**
Tambahkan `errorBuilder` pada kedua `Image`, yang menampilkan ikon `broken_image_outlined` dan teks *"Foto tidak dapat ditampilkan. Ketuk untuk memilih ulang."* Bila pengguna tetap menekan Post, pembacaan berkas gagal dan sudah ditangani dengan pesan *"Gagal membaca foto. Pilih ulang foto lalu coba lagi."*

**Bukti setelah perbaikan:** tes widget dengan berkas foto yang tidak ada menampilkan teks pengganti tanpa exception.

---

### Issue 5

**Judul:** `[BUG] Data foto Base64 yang rusak dapat membuat tampilan crash saat build`

**Label disarankan:** `bug`, `robustness` · **Bukti:** `[Terverifikasi kode]` · **Asal:** audit kode

**Deskripsi Masalah**
Beranda dan Katalog memanggil `base64Decode(...)` langsung di dalam `build`. `errorBuilder` pada `Image.memory` hanya menangkap kegagalan men-decode **gambar**, bukan `FormatException` dari decode Base64. Dokumen `items` dengan `imageBase64` yang terpotong atau rusak akan melempar exception saat widget dibangun.

**Langkah Reproduksi**
1. Ubah manual field `imageBase64` sebuah dokumen `items` di Firebase Console menjadi teks acak.
2. Buka Beranda atau Katalog.

**Perilaku yang Diharapkan:** kartu tetap tampil dengan placeholder emoji kategori.
**Perilaku Aktual (sebelum perbaikan):** `FormatException` saat build.

**Solusi Perbaikan**
Gunakan `ImageBase64.decodeOrNull(...)` (yang menangkap `FormatException`) dan tampilkan placeholder bila hasilnya `null`. Kini tidak ada panggilan `base64Decode` mentah di lapisan layar; `PhotoPlaceholder` sudah memiliki `on FormatException`.

**Catatan:** setelah pengembangan P11, kartu Beranda memakai `ItemCard`, sehingga kartu Base64 khusus yang dijaga di sini sudah tidak ada. Penjagaan di Katalog masih berlaku.

---

### Issue 6

**Judul:** `[BUG] Foto yang terlalu besar ditolak server dengan pesan menyesatkan "Akses ditolak"`

**Label disarankan:** `bug`, `ux` · **Bukti:** `[Terverifikasi tes]` (logika), `[Perlu konfirmasi di HP]` (alur lengkap) · **Asal:** audit kode

**Deskripsi Masalah**
`firestore.rules` menolak dokumen `items` dengan `imageBase64` ≥ 900.000 karakter. Aplikasi tidak memeriksa ukuran foto sebelum mengirim, sehingga pelanggaran batas itu muncul sebagai kegagalan `permission-denied`, yang diterjemahkan menjadi *"Akses ditolak server"*. Pesan ini membuat pengguna mengira masalahnya pada izin akun.

**Langkah Reproduksi**
1. Pilih foto yang hasil kompresinya melebihi sekitar 675 KB (Base64 ≥ 900.000 karakter).
2. Isi form dan tekan Post.

**Perilaku yang Diharapkan:** pesan jelas bahwa foto terlalu besar, sebelum ada permintaan jaringan.
**Perilaku Aktual (sebelum perbaikan):** "Akses ditolak server".

**Solusi Perbaikan**
- Tambah `ImageBase64.maxEncodedLength`, `encodedLength(n)`, dan `fitsFirestoreLimit(n)`.
- `FirebaseRepository.addItemToCloud` memeriksa ukuran byte sebelum meng-encode dan melempar pesan *"Foto terlalu besar (X KB). Ambil ulang foto atau pilih foto dengan ukuran lebih kecil."*

**Bukti setelah perbaikan:** tes sementara memastikan `encodedLength` sama dengan panjang `base64Encode` sebenarnya, dan batas tepat berada di 675.000 byte (900.000 karakter tidak lolos, 899.996 lolos).

---

### Issue 7

**Judul:** `[BUG] Metode pengambilan yang dipilih pemberi tidak disimpan; peminta selalu melihat semua metode`

**Label disarankan:** `bug`, `functional` · **Bukti:** `[Terverifikasi tes]` (parsing), `[Perlu konfirmasi di HP]` (alur Firestore) · **Asal:** audit kode

**Deskripsi Masalah**
Form Posting mewajibkan pemberi memilih minimal satu metode (Antar ke Alamat, Bertemu (COD)), tetapi pilihan itu dibuang dan tidak pernah ditulis ke Firestore. Sheet pengajuan selalu menampilkan semua metode, sehingga pemberi yang hanya mau COD tetap menerima pengajuan "Antar ke Alamat".

**Langkah Reproduksi**
1. Posting barang dengan hanya memilih **Bertemu (COD)**.
2. Dari akun lain, buka detail barang lalu tekan **Ajukan Pengambilan**.

**Perilaku yang Diharapkan:** sheet hanya menawarkan **Bertemu (COD)**.
**Perilaku Aktual (sebelum perbaikan):** kedua metode tampil.

**Solusi Perbaikan**
- Simpan field `pickupMethods` pada dokumen `items`.
- `ItemModel.pickupMethods` membaca daftar itu dan hanya menerima nama metode yang dikenal. Barang lama tanpa field ini tetap menawarkan semua metode (`availablePickupMethods`).
- `firestore.rules`: `pickupMethods` ditambahkan ke daftar field yang diizinkan, bersifat opsional, dan harus berupa daftar berisi 1–5 item.

> **Wajib deploy rules sebelum memakai build baru:** `firebase deploy --only firestore:rules`. Tanpa itu, setiap posting ditolak karena field `pickupMethods` belum dikenal.

---

### Issue 8

**Judul:** `[FEATURE-GAP] Status "Selesai" tidak pernah dapat diatur; alur serah terima tidak lengkap`

**Label disarankan:** `bug`, `functional` · **Bukti:** `[Terverifikasi kode]` · **Asal:** audit kode

**Deskripsi Masalah**
Alur utama aplikasi adalah Share → Find → Request → Approve → Handover → Complete. Status `completed` terdaftar di model dan aturan, tetapi tidak ada tombol yang mengubah barang ke status itu. Statistik "Diberikan" di Profil dan label "SELESAI" tidak pernah terisi.

**Langkah Reproduksi**
1. Posting barang, ajukan dari akun lain, lalu terima.
2. Barang berstatus `reserved`. Cari cara menandainya selesai.

**Perilaku yang Diharapkan:** pemilik dapat menandai serah terima selesai.
**Perilaku Aktual (sebelum perbaikan):** tidak ada cara di antarmuka.

**Solusi Perbaikan**
- Tombol **Tandai Serah Terima Selesai** di halaman Detail, hanya untuk pemilik dan hanya saat status `reserved`, dengan dialog konfirmasi dan dialog progres.
- `updateItemStatus(..., from:)` memvalidasi transisi lewat `ItemStatusRules.canTransition` (satu arah: `reserved` → `completed`).
- Tidak butuh perubahan rules: aturan update pemilik sudah mengizinkan perubahan `status`.

---

### Issue 9

**Judul:** `[BUG] Menerima satu pengajuan tidak menolak pengajuan lain; pengajuan menggantung selamanya`

**Label disarankan:** `bug`, `functional` · **Bukti:** `[Terverifikasi kode]`, `[Perlu konfirmasi di HP]` · **Asal:** audit kode

**Deskripsi Masalah**
Saat pemilik menerima satu pengajuan, hanya dokumen itu dan status barang yang diubah. Pengajuan lain untuk barang yang sama tetap `pending` selamanya. Peminta lain tidak mendapat kejelasan, dan daftar "Menunggu Persetujuan" mereka tidak pernah berakhir.

**Langkah Reproduksi**
1. Dua akun berbeda mengajukan barang yang sama.
2. Pemilik menerima pengajuan akun pertama.
3. Periksa status pengajuan akun kedua.

**Perilaku yang Diharapkan:** pengajuan kedua otomatis `rejected` dan peminta diberi tahu.
**Perilaku Aktual (sebelum perbaikan):** tetap `pending`.

**Solusi Perbaikan**
Pada `decidePickupRequest(accepted: true)`, ambil pengajuan `pending` lain untuk barang itu (filter `itemId` dan `ownerId`, tanpa indeks tambahan), tolak dalam batch yang sama dengan penerimaan, lalu kirim notifikasi ke masing-masing peminta tanpa menunggu hasilnya.

**Catatan:** aturan `pickupRequests` sudah mengizinkan pemilik mengubah `pending` → `rejected`. Notifikasi dikirim di luar batch agar pengajuan lama berID acak tidak menggagalkan keputusan.

---

### Issue 10

**Judul:** `[BUG] Beranda overflow di HP landscape dan layar kecil dengan ukuran font besar`

**Label disarankan:** `bug`, `ui`, `accessibility` · **Bukti:** `[Terverifikasi tes]` · **Asal:** audit P8

**Deskripsi Masalah**
Header Beranda (sapaan, pencarian, chip kategori) menetap di atas daftar. Pada layar pendek, tingginya tidak menyisakan ruang untuk daftar, dan `Column` melimpah ke bawah (terukur 25 px sampai 56 px).

**Langkah Reproduksi**
1. Putar HP ke landscape (tinggi sekitar 360 dp), atau atur ukuran font sistem ke terbesar pada HP 320 × 568 dp.
2. Buka Beranda.

**Perilaku yang Diharapkan:** tidak ada overflow; daftar tetap dapat dijangkau.
**Perilaku Aktual (sebelum perbaikan):** overflow pada 3 kombinasi (320 × 568 font 2×; 800 × 360 font 2× dengan barang maupun daftar kosong).

**Solusi Perbaikan**
Seluruh Beranda berada dalam satu `SingleChildScrollView` (sapaan, pencarian, banner, ringkasan, kategori, filter, lalu daftar barang). Header tidak lagi disematkan, sehingga tinggi layar dan ukuran font tidak mempengaruhi overflow. (Versi awal memakai mode disematkan/menggulir berdasarkan ukuran terukur; mode itu dihapus ketika Beranda didesain ulang karena header menjadi lebih tinggi.)
**Bukti setelah perbaikan:** 9 kombinasi layar × ukuran font × tema terang/gelap diuji tanpa overflow, termasuk menggulir sampai bawah (360 × 800, 320 × 568, 800 × 360, 768 × 1024, 1200 × 800; font 1× sampai 2×).
---

**Temuan sampingan dari pengujian Issue 3 dan 10:** teks pada tombol proses ("Memposting barang…", "Menyimpan…", "Mengirim pengajuan…") dapat melimpah pada font sangat besar. Ketiganya dibungkus `Flexible` dengan `maxLines: 1` dan elipsis.

## 3. Contoh perintah `git commit`

GitHub menutup issue otomatis bila pesan commit memuat kata kunci seperti `Fixes #n`, `Closes #n`, atau `Resolves #n`, **dan** commit itu masuk ke cabang default repositori. Commit di cabang lain baru menutup issue setelah di-*merge* ke cabang default.

> Ganti `#1` … `#10` dengan nomor issue asli. Satu commit boleh memuat beberapa `Fixes`.

**Satu commit per issue (disarankan, riwayat mudah ditelusuri):**

```powershell
git add android/app/src/main/AndroidManifest.xml
git commit -m "fix(android): tambah ACCESS_NETWORK_STATE di manifest utama" -m "Fixes #1"

git add android/app/src/main/AndroidManifest.xml
git commit -m "fix(android): daftarkan skema geo di queries" -m "Fixes #2"

git add lib/screens/post_item_screen.dart
git commit -m "fix(post): cegah double-submit dengan flag _submitting" -m "Fixes #3"

git add lib/screens/post_item_screen.dart
git commit -m "fix(post): errorBuilder untuk pratinjau foto" -m "Fixes #4"

git add lib/screens/public_feed_screen.dart lib/business/image_base64.dart
git commit -m "fix(ui): jaga decode Base64 foto agar tidak crash" -m "Fixes #5"

git add lib/business/image_base64.dart lib/repositories/firebase_repository.dart
git commit -m "fix(post): cek ukuran foto sebelum kirim" -m "Fixes #6"

git add lib/models/item_model.dart lib/repositories/firebase_repository.dart lib/providers/cloud_item_provider.dart lib/screens firestore.rules
git commit -m "feat(post): simpan metode pengambilan pilihan pemberi" -m "Fixes #7"

git add lib/screens/item_detail_screen.dart lib/repositories/firebase_repository.dart
git commit -m "feat(detail): tombol Tandai Serah Terima Selesai" -m "Fixes #8"

git add lib/repositories/firebase_repository.dart
git commit -m "fix(request): tolak otomatis pengajuan lain saat satu diterima" -m "Fixes #9"

git add lib/screens/home_screen.dart
git commit -m "fix(home): header Beranda tidak overflow di layar pendek" -m "Fixes #10"
```

> Beberapa file muncul di lebih dari satu commit (mis. `post_item_screen.dart`, `firebase_repository.dart`). Bila perubahan Anda sudah tercampur, gunakan `git add -p` agar tiap commit hanya memuat bagiannya.

**Satu commit untuk semua issue:**

```powershell
git add -A
git commit -m "fix: perbaikan P10 (manifest, double-submit, foto, metode, status selesai, header Beranda)" `
  -m "Fixes #1" -m "Fixes #2" -m "Fixes #3" -m "Fixes #4" -m "Fixes #5" `
  -m "Fixes #6" -m "Fixes #7" -m "Fixes #8" -m "Fixes #9" -m "Fixes #10"
git push origin <nama-cabang>   # cabang aktif saat ini: v1.0_dev
```

**Urutan yang aman:**
1. Buat 10 issue di GitHub, catat nomornya.
2. `firebase deploy --only firestore:rules` (wajib untuk Issue 7).
3. Commit dengan nomor yang benar, lalu `git push`.
4. Cabang aktif repositori ini adalah `v1.0_dev`. Issue baru tertutup otomatis setelah commit-nya masuk ke **cabang default** GitHub; bila cabang default adalah `main`, lakukan merge atau pull request dari `v1.0_dev` ke `main`.
5. Riwayat commit sebelumnya memuat teks literal `Fixes #nomor` (bukan nomor asli), sehingga tidak menutup issue apa pun.

## 4. Hasil verifikasi

| Pemeriksaan | Hasil |
|---|---|
| `flutter analyze` | No issues found |
| `flutter test` | **186 tes lulus** |
| Kompilasi `firestore.rules` (`firebase deploy --only firestore:rules --dry-run`) | Berhasil, **belum di-deploy** |
| Double-submit (dua ketukan Post beruntun) | `publishItem` terpanggil 1 kali |
| Pratinjau foto dengan berkas hilang | Menampilkan teks pengganti, tanpa exception |
| Beranda pada 15 kombinasi layar × font | Seluruhnya tanpa overflow |
| `encodedLength` dibandingkan `base64Encode` pada 10 ukuran | Selalu sama |
| `flutter build apk --release` | **Tidak dapat dijalankan di komputer ini** (Android SDK tidak terpasang) |

Pengujian di tabel selain `analyze` dan `flutter test` memakai tes widget sementara yang tidak disimpan di repositori. Perilaku yang membutuhkan Firebase sungguhan (Issue 7, 8, 9) hanya terbukti lewat analisis kode, kompilasi rules, dan tes logika.

## 5. Yang masih terbuka

- **APK release belum dibangun dan belum diuji di HP.** Bangun dengan `flutter build apk --release` di mesin yang memiliki Android SDK.
- **Penandatanganan release** masih memakai kunci debug (`TODO` di `android/app/build.gradle.kts`). Ini tidak memengaruhi 10 issue di atas, tetapi perlu diganti sebelum distribusi.
- **Login** masih tiruan dan belum terhubung ke Firebase Authentication.
- **Poin master prompt #4** (fallback koordinat) menunggu keputusan.
