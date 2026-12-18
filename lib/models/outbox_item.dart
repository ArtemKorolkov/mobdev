enum OutboxStatus { queued, sending, uncertain, failed }

/// Исходящее сообщение, которое ещё не подтверждено сервером.
///
/// Хранится отдельно от кэша истории и отдельно для каждого аккаунта.
class OutboxItem {
  const OutboxItem({
    required this.localId,
    required this.account,
    required this.channel,
    required this.author,
    required this.text,
    required this.createdAt,
    required this.status,
    this.serverId,
    this.sequence = 0,
  });

  final String localId;
  final String account;
  final String channel;
  final String author;
  final String text;
  final DateTime createdAt;
  final OutboxStatus status;
  final String? serverId;
  final int sequence;

  bool get canEdit => status == OutboxStatus.queued;

  bool get canDelete =>
      status == OutboxStatus.queued ||
      status == OutboxStatus.uncertain ||
      status == OutboxStatus.failed;

  OutboxItem copyWith({
    String? text,
    OutboxStatus? status,
    String? serverId,
    bool clearServerId = false,
  }) {
    return OutboxItem(
      localId: localId,
      account: account,
      channel: channel,
      author: author,
      text: text ?? this.text,
      createdAt: createdAt,
      status: status ?? this.status,
      serverId: clearServerId ? null : (serverId ?? this.serverId),
      sequence: sequence,
    );
  }
}
