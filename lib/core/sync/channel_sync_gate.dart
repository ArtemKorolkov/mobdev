/// Не даёт двум проверкам одного канала идти одновременно.
///
/// Поворот экрана этот замок не трогает: он живёт в [AppScope], а не в виджете.
class ChannelSyncGate {
  final Set<String> _busy = {};

  bool tryAcquire(String channel) => _busy.add(channel);

  void release(String channel) => _busy.remove(channel);

  bool isBusy(String channel) => _busy.contains(channel);
}
