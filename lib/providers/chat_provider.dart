import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/chat_message.dart';
import '../repositories/firebase_repository.dart';
import '../services/firebase_auth_service.dart';
import '../services/stream_retry.dart';

// =============================================================================
// chat_provider.dart
// Provider Riverpod berbasis Cloud Firestore untuk fitur Chat & Inbox.
// Memantau firebaseAuthStateProvider agar pergantian akun otomatis membatalkan
// stream akun lama dan memuat percakapan akun baru.
// =============================================================================

/// Daftar seluruh percakapan user Firebase aktif, terbaru di urutan teratas.
final chatThreadsProvider = StreamProvider<List<ChatThread>>((ref) {
  final firebaseUser = ref.watch(firebaseAuthStateProvider).valueOrNull;
  if (firebaseUser == null) return Stream.value(const []);
  return ref
      .watch(firebaseRepositoryProvider)
      .getMyChatThreads(firebaseUser.uid);
});

/// Detail metadata satu room chat `{itemId}_{requesterId}`.
/// Bernilai null bila percakapan belum pernah dimulai.
final chatThreadByIdProvider =
    StreamProvider.autoDispose.family<ChatThread?, String>((ref, chatId) {
  final firebaseUser = ref.watch(firebaseAuthStateProvider).valueOrNull;
  if (firebaseUser == null) return Stream.value(null);
  final repository = ref.watch(firebaseRepositoryProvider);
  return retryOnPermissionDenied(() => repository.getChatThreadById(chatId));
});

/// Stream pesan realtime di dalam satu room chat.
final chatMessagesProvider =
    StreamProvider.autoDispose.family<List<ChatMessage>, String>((ref, chatId) {
  final firebaseUser = ref.watch(firebaseAuthStateProvider).valueOrNull;
  if (firebaseUser == null) return Stream.value(const []);
  // Room chat baru ada setelah pesan pertama terkirim. Selama belum ada,
  // aturan server menolak pembacaan subkoleksi pesannya ("akses ditolak").
  // Maka pesan baru dibaca setelah dokumen room-nya benar-benar ada.
  final roomExists = ref.watch(chatThreadByIdProvider(chatId)
      .select((thread) => thread.valueOrNull != null));
  if (!roomExists) return Stream.value(const []);
  final repository = ref.watch(firebaseRepositoryProvider);
  return retryOnPermissionDenied(() => repository.getChatMessages(
        chatId,
        currentUserId: firebaseUser.uid,
      ));
});

/// Total pesan belum dibaca di seluruh percakapan user aktif (badge nav bar).
final unreadCountProvider = Provider<int>((ref) {
  final uid = ref.watch(currentFirebaseUidProvider);
  if (uid == null) return 0;
  return ref.watch(chatThreadsProvider).maybeWhen(
        data: (threads) =>
            threads.fold<int>(0, (sum, t) => sum + t.unreadFor(uid)),
        orElse: () => 0,
      );
});
