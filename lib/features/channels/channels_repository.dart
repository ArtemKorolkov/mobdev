import '../../data/messenger_api.dart';

abstract class ChannelsRepository {
  Future<List<String>> fetchChannels({String? token});
}

class ApiChannelsRepository implements ChannelsRepository {
  ApiChannelsRepository({required this.api});

  final MessengerApi api;

  @override
  Future<List<String>> fetchChannels({String? token}) async {
    final names = await api.getChannels(token: token);
    final unique = <String>[];
    for (final name in names) {
      final trimmed = name.trim();
      if (trimmed.isEmpty || unique.contains(trimmed)) continue;
      unique.add(trimmed);
    }
    return unique;
  }
}
