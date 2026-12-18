import '../../models/chat_message.dart';
import '../../models/outbox_item.dart';
import '../../models/read_state.dart';

/// Локальные данные одного аккаунта: кэш, прочтение, тихий режим и очередь.
abstract class LocalStore {
  Future<void> saveChannels(String account, List<String> names);

  Future<List<String>> readChannels(String account);

  Future<void> saveMessages(
    String account,
    String channel,
    List<ChatMessage> messages, {
    int? keepNewest,
  });

  Future<List<ChatMessage>> readMessages(String account, String channel);

  Future<Set<String>> channelsWithMessages(String account);

  Future<ReadState> readState(String account, String channel);

  Future<Map<String, ReadState>> readStates(String account);

  Future<void> saveState(String account, ReadState state);

  Future<bool> isMuted(String account, String channel);

  Future<void> setMuted(String account, String channel, bool muted);

  Future<Map<String, bool>> readMutes(String account);

  Future<void> rememberNotified(
    String account,
    String channel,
    List<String> serverIds,
  );

  Future<Set<String>> notifiedIds(String account, String channel);

  Future<void> upsertOutbox(OutboxItem item);

  Future<List<OutboxItem>> readOutbox(String account);

  Future<void> deleteOutbox(String account, String localId);

  /// Удаляет кэш и очередь. Тихий режим, прочтение и уже показанные
  /// уведомления остаются: иначе повторный вход не отличает новое сообщение
  /// от первой загрузки и забывает отключённые каналы.
  Future<void> deleteAccount(String account);
}
