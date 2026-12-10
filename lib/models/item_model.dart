import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../business/address_privacy.dart';
import '../business/image_base64.dart';
import '../data/pickup_methods.dart';
import 'item.dart' show ItemCondition, ListingType;

// =============================================================================
// FILE 1: item_model.dart
// Model data barang yang tersimpan di koleksi publik `items`.
//
// PRIVASI: dokumen `items` dapat dibaca semua pengguna yang login, sehingga
// hanya menyimpan kelurahan & kota. Alamat lengkap dan koordinat GPS berada
// di `items/{id}/private/location` (lihat [ItemPrivateLocation]).
// =============================================================================

@immutable
class ItemModel {
  const ItemModel({
    required this.id,
    required this.title,
    required this.category,
    required this.description,
    this.kelurahan = '',
    this.kota = '',
    this.pickupMethods = const [],
    this.imageBase64 = '',
    this.additionalImages = const [],
    this.condition = ItemCondition.good,
    this.listingType = ListingType.gratis,
    this.price = 0,
    this.donorId = '',
    this.ownerName = 'Pengguna',
    this.status = 'available',
    this.createdAt,
    this.updatedAt,
    this.reservedUntil,
    this.paid = false,
  });

  final String id;
  final String title;
  final String category;
  final String description;
  final String kelurahan;
  final String kota;

  /// Metode pengambilan yang dipilih pemberi. Kosong untuk barang lama yang
  /// diposting sebelum metode disimpan; gunakan [availablePickupMethods].
  final List<String> pickupMethods;
  final String imageBase64;

  /// Foto selain sampul. Kosong untuk dokumen lama yang hanya punya cover.
  final List<String> additionalImages;
  final String condition;
  final String listingType;
  final int price;
  final String donorId;
  final String ownerName;
  final String status;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  /// Batas waktu pembayaran barang tebus yang sudah disetujui (5 jam sejak
  /// disetujui). Null untuk barang gratis atau yang tidak sedang dipesan.
  final DateTime? reservedUntil;

  /// True bila peminta sudah membayar (atau memilih bayar di tempat).
  final bool paid;

  /// Barang tebus murah yang perlu dibayar peminta.
  bool get needsPayment => listingType == ListingType.tebusMurah && price > 0;

  /// Pesanan yang disetujui tetapi tidak dibayar sampai batas waktu: tidak
  /// sah, barang kembali tampil di katalog.
  bool isReservationExpired(DateTime now) =>
      status == 'reserved' &&
      needsPayment &&
      !paid &&
      reservedUntil != null &&
      now.isAfter(reservedUntil!);

  /// Boleh tampil di katalog dan boleh diajukan: tersedia, atau pesanan
  /// sebelumnya sudah kedaluwarsa.
  bool isListed(DateTime now) =>
      status == 'available' || isReservationExpired(now);

  /// Metode yang boleh dipilih peminta. Barang lama (tanpa data metode)
  /// menawarkan semua metode, seperti perilaku sebelum metode disimpan.
  List<String> get availablePickupMethods =>
      pickupMethods.isEmpty ? kPickupMethodNames : pickupMethods;

  /// Lokasi yang boleh dilihat publik, mis. "Kel. Melati, Jakarta Selatan".
  String get areaLabel =>
      AddressPrivacy.areaLabel(kelurahan: kelurahan, kota: kota);

  /// Membuat model cloud dari dokumen Firestore. ID selalu berasal dari
  /// [DocumentSnapshot.id], bukan dari field data, agar route detail memakai
  /// identitas dokumen yang benar.
  factory ItemModel.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    return ItemModel.fromMap(doc.data() ?? const <String, dynamic>{},
        id: doc.id);
  }

  /// Factory terpisah agar parsing dapat diuji tanpa koneksi Firestore.
  /// Field privat lama (`address`, `latitude`, `longitude`) sengaja diabaikan.
  factory ItemModel.fromMap(Map<String, dynamic> data, {required String id}) {
    final rawCreatedAt = data['createdAt'];
    final rawUpdatedAt = data['updatedAt'];
    final rawReservedUntil = data['reservedUntil'];
    return ItemModel(
      id: id,
      title: data['title'] as String? ?? '',
      category: data['category'] as String? ?? '',
      description: data['description'] as String? ?? '',
      kelurahan: data['kelurahan'] as String? ?? '',
      kota: data['kota'] as String? ?? '',
      pickupMethods: _parsePickupMethods(data['pickupMethods']),
      imageBase64: data['imageBase64'] as String? ?? '',
      additionalImages: _parseAdditionalImages(data['additionalImages']),
      condition: _parseCondition(data['condition']),
      listingType: _parseListingType(data['listingType']),
      price: (data['price'] as num?)?.toInt() ?? 0,
      donorId: data['donorId'] as String? ?? '',
      ownerName: data['ownerName'] as String? ?? 'Pengguna',
      status: data['status'] as String? ?? 'available',
      paid: data['paid'] == true,
      reservedUntil: rawReservedUntil is Timestamp
          ? rawReservedUntil.toDate()
          : rawReservedUntil is DateTime
              ? rawReservedUntil
              : null,
      createdAt: rawCreatedAt is Timestamp
          ? rawCreatedAt.toDate()
          : rawCreatedAt is DateTime
              ? rawCreatedAt
              : null,
      updatedAt: rawUpdatedAt is Timestamp
          ? rawUpdatedAt.toDate()
          : rawUpdatedAt is DateTime
              ? rawUpdatedAt
              : null,
    );
  }

  /// Hanya nama metode yang dikenal aplikasi yang diterima; data rusak atau
  /// bertipe salah menghasilkan daftar kosong (dianggap barang lama).
  static List<String> _parsePickupMethods(Object? raw) {
    if (raw is! List) return const [];
    return raw
        .whereType<String>()
        .where(kPickupMethodNames.contains)
        .toSet()
        .toList(growable: false);
  }

  static List<String> _parseAdditionalImages(Object? raw) {
    if (raw is! List) return const [];
    return raw
        .whereType<String>()
        .where((value) => value.isNotEmpty)
        .take(4)
        .toList(growable: false);
  }

  static String _parseCondition(Object? raw) =>
      raw is String && ItemCondition.all.contains(raw)
          ? raw
          : ItemCondition.good;

  static String _parseListingType(Object? raw) => raw == ListingType.tebusMurah
      ? ListingType.tebusMurah
      : ListingType.gratis;

  /// Map siap disimpan Firestore. ID dokumen tetap dikelola repository.
  /// Timestamp null dipertahankan aman untuk fixture dan data lama.
  Map<String, dynamic> toMap() => {
        'title': title,
        'category': category,
        'description': description,
        'kelurahan': kelurahan,
        'kota': kota,
        'pickupMethods': pickupMethods,
        'imageBase64': imageBase64,
        if (additionalImages.isNotEmpty) 'additionalImages': additionalImages,
        'condition': condition,
        'listingType': listingType,
        'price': price,
        'donorId': donorId,
        'ownerName': ownerName,
        'status': status,
        'createdAt': createdAt,
      };

  /// Sampul lebih dulu, diikuti foto galeri; format lama tetap satu foto.
  List<String> get allImageBase64 => [
        if (imageBase64.isNotEmpty) imageBase64,
        ...additionalImages,
      ];

  /// Bytes gambar untuk Image.memory; null untuk gambar kosong/rusak.
  Uint8List? get imageBytes {
    return ImageBase64.decodeOrNull(imageBase64);
  }

  @override
  String toString() => 'ItemModel(id: $id, title: $title, category: $category)';

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ItemModel &&
          id == other.id &&
          title == other.title &&
          category == other.category &&
          description == other.description &&
          kelurahan == other.kelurahan &&
          kota == other.kota;

  @override
  int get hashCode =>
      Object.hash(id, title, category, description, kelurahan, kota);
}

/// Lokasi lengkap barang di `items/{id}/private/location`.
/// Hanya dapat dibaca pemilik dan peminta yang pengajuannya diterima.
@immutable
class ItemPrivateLocation {
  const ItemPrivateLocation({
    required this.address,
    this.latitude,
    this.longitude,
    this.phone = '',
  });

  final String address;
  final double? latitude;
  final double? longitude;

  /// Nomor HP pemberi. Sama seperti alamat: hanya pemilik dan peminta yang
  /// pengajuannya diterima yang dapat membacanya. Kosong pada barang lama.
  final String phone;

  factory ItemPrivateLocation.fromMap(Map<String, dynamic> data) {
    return ItemPrivateLocation(
      address: data['address'] as String? ?? '',
      latitude: (data['latitude'] as num?)?.toDouble(),
      longitude: (data['longitude'] as num?)?.toDouble(),
      phone: data['phone'] as String? ?? '',
    );
  }
}
