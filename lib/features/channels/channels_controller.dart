import 'package:flutter/foundation.dart';

import '../../core/network/api_exceptions.dart';
import '../auth/auth_controller.dart';
import 'channels_repository.dart';

class ChannelsController extends ChangeNotifier {
  ChannelsController({required this.repository, required this.sessionSource});

  final ChannelsRepository repository;
  final SessionSource sessionSource;

  List<String> channels = const [];
  String? selectedChannel;
  bool isLoading = false;
  bool isRefreshing = false;
  ApiErrorCode? errorCode;
  bool _loaded = false;
  int _serial = 0;

  /// Вызывается один раз после входа, не из build() и не при повороте.
  Future<void> ensureLoaded() async {
    if (_loaded || isLoading) return;
    await load();
  }

  Future<void> load() async {
    final serial = ++_serial;
    final epoch = sessionSource.epoch;
    if (channels.isEmpty) {
      isLoading = true;
    } else {
      isRefreshing = true;
    }
    errorCode = null;
    notifyListeners();
    try {
      final list = await repository.fetchChannels(
        token: sessionSource.session?.token,
      );
      if (!_canApply(serial, epoch)) return;
      channels = list;
      _loaded = true;
      if (selectedChannel != null && !list.contains(selectedChannel)) {
        selectedChannel = null;
      }
    } on ApiException catch (error) {
      if (!_canApply(serial, epoch)) return;
      if (error.code == ApiErrorCode.unauthorized) {
        await sessionSource.handleUnauthorized();
        return;
      }
      errorCode = error.code;
    } catch (_) {
      if (!_canApply(serial, epoch)) return;
      errorCode = ApiErrorCode.unknown;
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

  void reset() {
    _serial++;
    channels = const [];
    selectedChannel = null;
    isLoading = false;
    isRefreshing = false;
    errorCode = null;
    _loaded = false;
    notifyListeners();
  }

  bool _canApply(int serial, int epoch) {
    return serial == _serial &&
        epoch == sessionSource.epoch &&
        sessionSource.isAuthenticated;
  }
}
