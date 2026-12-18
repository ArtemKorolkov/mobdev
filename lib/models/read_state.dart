/// Локальное состояние прочтения одного канала.
class ReadState {
  const ReadState({
    required this.channel,
    required this.unread,
    this.lastReadId,
    this.baselineId,
  });

  final String channel;
  final int unread;
  final String? lastReadId;

  /// Самый новый id, увиденный при первой загрузке.
  /// Пока его нет, старая история не считается непрочитанной и не уведомляет.
  final String? baselineId;

  bool get baselineEstablished => baselineId != null && baselineId!.isNotEmpty;

  ReadState copyWith({
    int? unread,
    String? lastReadId,
    String? baselineId,
    bool clearLastRead = false,
  }) {
    return ReadState(
      channel: channel,
      unread: unread ?? this.unread,
      lastReadId: clearLastRead ? null : (lastReadId ?? this.lastReadId),
      baselineId: baselineId ?? this.baselineId,
    );
  }
}
