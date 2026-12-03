import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

/// Mengecilkan foto secara otomatis agar muat dalam satu dokumen Firestore.
///
/// Pengguna cukup memilih foto dari HP; ukuran file diatur di sini, bukan
/// oleh pengguna. Foto yang sudah cukup kecil tidak disentuh.
abstract final class ImageCompressor {
  /// Batas ukuran satu foto (byte) agar hasil Base64-nya di bawah anggaran
  /// 175.000 karakter per foto saat galeri berisi beberapa foto
  /// (4 karakter per 3 byte, jadi 125.000 byte menjadi sekitar 166.700).
  static const int maxPhotoBytes = 125000;

  /// Urutan percobaan (sisi terpanjang px, kualitas JPEG): dari yang paling
  /// tajam sampai yang paling kecil. Berhenti pada percobaan pertama yang muat.
  static const _attempts = <(int, int)>[
    (1024, 80),
    (1024, 65),
    (800, 60),
    (640, 50),
    (480, 45),
    (360, 40),
  ];

  /// Kecilkan [bytes] sampai ≤ [maxBytes]. Dijalankan di isolate terpisah
  /// agar UI tidak tersendat. Bila data bukan gambar yang bisa dibaca atau
  /// tidak ada yang cukup kecil, kembalikan hasil terkecil yang didapat.
  static Future<Uint8List> compressToFit(
    Uint8List bytes, {
    int maxBytes = maxPhotoBytes,
  }) async {
    if (bytes.length <= maxBytes) return bytes;
    return compute(_compress, (bytes, maxBytes));
  }

  @visibleForTesting
  static Uint8List compressSync(Uint8List bytes, int maxBytes) =>
      _compress((bytes, maxBytes));

  static Uint8List _compress((Uint8List, int) args) {
    final (bytes, maxBytes) = args;
    if (bytes.length <= maxBytes) return bytes;
    final decoded = img.decodeImage(bytes);
    if (decoded == null) return bytes;
    // Terapkan rotasi EXIF agar foto kamera tidak berputar setelah diubah.
    final oriented = img.bakeOrientation(decoded);
    Uint8List best = bytes;
    for (final (side, quality) in _attempts) {
      final longest =
          oriented.width > oriented.height ? oriented.width : oriented.height;
      final resized = longest > side
          ? img.copyResize(
              oriented,
              width: oriented.width >= oriented.height ? side : null,
              height: oriented.height > oriented.width ? side : null,
              interpolation: img.Interpolation.average,
            )
          : oriented;
      final out = Uint8List.fromList(img.encodeJpg(resized, quality: quality));
      if (best == bytes || out.length < best.length) best = out;
      if (out.length <= maxBytes) return out;
    }
    return best;
  }
}
