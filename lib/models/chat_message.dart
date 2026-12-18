/// Статус локальной отправки. Серверные сообщения всегда [sent].
enum SendStatus { queued, sending, sent, failed, unconfirmed }

enum MessageKind { text, image, unsupported }

/// Неизменяемое содержимое сообщения.
class MessageBody {
  const MessageBody.text(this.text) : kind = MessageKind.text, imageLink = null;

  const MessageBody.image(String link)
    : kind = MessageKind.image,
      text = '',
      imageLink = link;

  const MessageBody.unsupported()
    : kind = MessageKind.unsupported,
      text = '',
      imageLink = null;

  final MessageKind kind;
  final String text;
  final String? imageLink;
}

/// Сообщение чата.
///
/// [serverId] есть только у сообщений, которые сервер уже подтвердил.
/// [localId] нужен, чтобы обновлять ту же карточку, а не создавать копию.
class ChatMessage {
  const ChatMessage({
    required this.localId,
    required this.sequence,
    required this.from,
    required this.to,
    required this.body,
    this.serverId,
    this.sentAt,
    this.status = SendStatus.sent,
    this.uncertain = false,
  });

  final String localId;
  final int sequence;
  final String? serverId;
  final String from;
  final String to;
  final MessageBody body;
  final DateTime? sentAt;
  final SendStatus status;
  final bool uncertain;

  bool get isPending => serverId == null;

  ChatMessage copyWith({
    String? serverId,
    SendStatus? status,
    bool? uncertain,
    MessageBody? body,
    DateTime? sentAt,
    bool clearServerId = false,
  }) {
    return ChatMessage(
      localId: localId,
      sequence: sequence,
      serverId: clearServerId ? null : (serverId ?? this.serverId),
      from: from,
      to: to,
      body: body ?? this.body,
      sentAt: sentAt ?? this.sentAt,
      status: status ?? this.status,
      uncertain: uncertain ?? this.uncertain,
    );
  }

  factory ChatMessage.fromJson(Map<String, dynamic> json, {int sequence = 0}) {
    final serverId = readServerId(json['id']);
    return ChatMessage(
      localId: serverId == null ? 'local-$sequence' : 'server-$serverId',
      sequence: sequence,
      serverId: serverId,
      from: json['from']?.toString() ?? '',
      to: json['to']?.toString() ?? '',
      body: bodyFromJson(json['data']),
      sentAt: readTime(json['time']),
      status: SendStatus.sent,
    );
  }

  static String? readServerId(dynamic value) {
    if (value == null) return null;
    if (value is int) return value.toString();
    if (value is double) return value.toInt().toString();
    final text = value.toString().trim();
    if (text.isEmpty || text == 'null') return null;
    return text;
  }

  /// В живых ответах сервера время — UNIX в миллисекундах.
  /// Короткое число из документации трактуется как секунды.
  static DateTime? readTime(dynamic value) {
    if (value == null) return null;
    int? raw;
    if (value is int) {
      raw = value;
    } else if (value is double) {
      raw = value.toInt();
    } else {
      raw = int.tryParse(value.toString());
    }
    if (raw == null) return null;
    final millis = raw.abs() >= 100000000000 ? raw : raw * 1000;
    return DateTime.fromMillisecondsSinceEpoch(millis, isUtc: true).toLocal();
  }

  static MessageBody bodyFromJson(dynamic data) {
    if (data is! Map) return const MessageBody.unsupported();
    final map = Map<String, dynamic>.from(data);
    if (map.containsKey('Text')) {
      final node = map['Text'];
      if (node is Map && node['text'] != null) {
        return MessageBody.text(node['text'].toString());
      }
      if (node is String) return MessageBody.text(node);
      return const MessageBody.unsupported();
    }
    if (map.containsKey('Image')) {
      final node = map['Image'];
      if (node is Map && node['link'] != null) {
        final link = node['link'].toString().trim();
        if (link.isEmpty) return const MessageBody.unsupported();
        return MessageBody.image(link);
      }
      if (node is String && node.trim().isNotEmpty) {
        return MessageBody.image(node.trim());
      }
      return const MessageBody.unsupported();
    }
    return const MessageBody.unsupported();
  }

  /// Серверные сообщения идут по числовому id. Локальные, ещё без id, — в конце.
  static int compare(ChatMessage a, ChatMessage b) {
    final aId = int.tryParse(a.serverId ?? '');
    final bId = int.tryParse(b.serverId ?? '');
    if (aId != null && bId != null) return aId.compareTo(bId);
    if (aId != null) return -1;
    if (bId != null) return 1;
    final bySequence = a.sequence.compareTo(b.sequence);
    if (bySequence != 0) return bySequence;
    return a.localId.compareTo(b.localId);
  }
}
