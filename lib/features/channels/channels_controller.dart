import 'package:flutter/foundation.dart';

import '../../core/network/api_exceptions.dart';
import '../../core/network/connectivity_source.dart';
import '../../core/storage/local_store.dart';
import '../auth/auth_controller.dart';
import 'channels_repository.dart';

class ChannelsController extends ChangeNotifier {
  ChannelsController({
    required this.repository,
    required this.sessionSource,
    this.store,
    this.connectivity,
  });

  final ChannelsRepository repository;
  final SessionSource sessionSource;
  final LocalStore? store;
  final ConnectivitySource? connectivity;

  /// Список каналов уже известен: можно проверить новые сообщения.
  Future<void> Function()? onListReady;

  List<String> channels = const [];
  String? selectedChannel;
  bool isLoading = false;
  bool isRefreshing = false;
  bool showingSaved = false;
  ApiErrorCode? errorCode;
  final Map<String, int> unread = {};
  final Map<String, bool> muted = {};
  final Set<String> cachedChannels = {};
  bool _loaded = false;
  int _serial = 0;

  bool get online => connectivity?.isOnline ?? true;

  /// Вызывается один раз после входа, не из build() и не при повороте.
  Future<void> ensureLoaded() async {
    if (_loaded || isLoading) return;
    await load();
  }

  Future<void> load() async {
    final serial = ++_serial;
    final epoch = sessionSource.epoch;
    final account = sessionSource.session?.username;
    if (store != null && account != null) {
      final states = await store!.readStates(account);
      final mutes = await store!.readMutes(account);
      final withMessages = await store!.channelsWithMessages(account);
      if (!_canApply(serial, epoch)) return;
      unread
        ..clear()
        ..addEntries(
          states.entries.map((e) => MapEntry(e.key, e.value.unread)),
        );
      muted
        ..clear()
        ..addAll(mutes);
      cachedChannels
        ..clear()
        ..addAll(withMessages);
      if (channels.isEmpty) {
        final cached = await store!.readChannels(account);
        if (!_canApply(serial, epoch)) return;
        if (cached.isNotEmpty) {
          channels = cached;
          showingSaved = true;
        }
      }
    }
    if (channels.isEmpty) {
      isLoading = true;
    } else {
      isRefreshing = true;
    }
    errorCode = null;
    notifyListeners();
    if (connectivity != null && !connectivity!.isOnline) {
      if (!_canApply(serial, epoch)) return;
      showingSaved = channels.isNotEmpty;
      errorCode = channels.isEmpty ? ApiErrorCode.network : null;
      isLoading = false;
      isRefreshing = false;
      _loaded = channels.isNotEmpty;
      notifyListeners();
      return;
    }
    try {
      final list = await repository.fetchChannels(
        token: sessionSource.session?.token,
      );
      if (!_canApply(serial, epoch)) return;
      channels = list;
      showingSaved = false;
      _loaded = true;
      if (selectedChannel != null && !list.contains(selectedChannel)) {
        selectedChannel = null;
      }
      if (store != null && account != null) {
        await store!.saveChannels(account, list);
        cachedChannels
          ..clear()
          ..addAll(await store!.channelsWithMessages(account));
      }
      await onListReady?.call();
    } on ApiException catch (error) {
      if (!_canApply(serial, epoch)) return;
      if (error.code == ApiErrorCode.unauthorized) {
        await sessionSource.handleUnauthorized();
        return;
      }
      errorCode = error.code;
      showingSaved = channels.isNotEmpty;
    } catch (_) {
      if (!_canApply(serial, epoch)) return;
      errorCode = ApiErrorCode.unknown;
      showingSaved = channels.isNotEmpty;
    } finally {
      if (serial == _serial && epoch == sessionSource.epoch) {
        isLoading = false;
        isRefreshing = false;
        notifyListeners();
      }
    }
  }

  void select(String name) {
    if (selectedChannel == name) return;
    selectedChannel = name;
    notifyListeners();
  }

  void clearSelection() {
    if (selectedChannel == null) return;
    selectedChannel = null;
    notifyListeners();
  }

  void applyUnread(String channel, int count) {
    if (unread[channel] == count) return;
    unread[channel] = count;
    notifyListeners();
  }

  void onConnectivityChanged() {
    notifyListeners();
  }

  Future<void> toggleMute(String channel) async {
    final account = sessionSource.session?.username;
    final next = !(muted[channel] ?? false);
    muted[channel] = next;
    notifyListeners();
    if (store != null && account != null) {
      await store!.setMuted(account, channel, next);
    }
  }

  void reset() {
    _serial++;
    channels = const [];
    selectedChannel = null;
    isLoading = false;
    isRefreshing = false;
    showingSaved = false;
    errorCode = null;
    unread.clear();
    muted.clear();
    cachedChannels.clear();
    _loaded = false;
    notifyListeners();
  }

  bool _canApply(int serial, int epoch) {
    return serial == _serial &&
        epoch == sessionSource.epoch &&
        sessionSource.isAuthenticated;
  }
}
