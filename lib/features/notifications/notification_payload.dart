import 'dart:convert';

class NotificationLaunch {
  const NotificationLaunch({
    required this.account,
    required this.channel,
    this.messageId,
  });

  final String account;
  final String channel;
  final String? messageId;
}

class NotificationPayload {
  static String encode({
    required String account,
    required String channel,
    String? messageId,
  }) {
    return jsonEncode({
      'account': account,
      'channel': channel,
      'messageId': messageId,
    });
  }

  static NotificationLaunch? decode(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      final account = decoded['account']?.toString() ?? '';
      final channel = decoded['channel']?.toString() ?? '';
      if (account.isEmpty || channel.isEmpty) return null;
      final messageId = decoded['messageId']?.toString();
      return NotificationLaunch(
        account: account,
        channel: channel,
        messageId: messageId == null || messageId.isEmpty ? null : messageId,
      );
    } catch (_) {
      return null;
    }
  }
}
