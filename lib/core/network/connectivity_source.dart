import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';

import '../../data/mock_messenger_api.dart';

/// Есть ли у приложения путь к серверу.
///
/// Это не гарантия, что сервер ответит. Обрыв уже начатого POST по-прежнему
/// может быть неопределённым результатом.
abstract class ConnectivitySource {
  bool get isOnline;

  Stream<bool> get changes;
}

class DeviceConnectivity extends ChangeNotifier implements ConnectivitySource {
  DeviceConnectivity({Connectivity? connectivity, MockMessengerApi? mock})
    : _connectivity = connectivity ?? Connectivity() {
    _mock = mock;
  }

  final Connectivity _connectivity;
  MockMessengerApi? _mock;
  final _controller = StreamController<bool>.broadcast();
  StreamSubscription<List<ConnectivityResult>>? _subscription;
  bool _deviceOnline = true;

  void attachMock(MockMessengerApi mock) {
    _mock?.removeListener(_emit);
    _mock = mock;
    mock.addListener(_emit);
  }

  Future<void> start() async {
    _deviceOnline = _isOnline(await _connectivity.checkConnectivity());
    _subscription ??= _connectivity.onConnectivityChanged.listen((results) {
      _deviceOnline = _isOnline(results);
      _emit();
    });
  }

  Future<void> close() async {
    _mock?.removeListener(_emit);
    await _subscription?.cancel();
    await _controller.close();
  }

  @override
  bool get isOnline {
    if (_mock?.simulateOffline == true) return false;
    return _deviceOnline;
  }

  @override
  Stream<bool> get changes => _controller.stream;

  void _emit() {
    notifyListeners();
    if (!_controller.isClosed) _controller.add(isOnline);
  }

  static bool _isOnline(List<ConnectivityResult> results) {
    if (results.isEmpty) return false;
    return results.any((result) => result != ConnectivityResult.none);
  }
}

/// Для тестов и мест, где сеть не проверяется.
class FixedConnectivity implements ConnectivitySource {
  FixedConnectivity(this.online);

  bool online;
  final _controller = StreamController<bool>.broadcast();

  @override
  bool get isOnline => online;

  @override
  Stream<bool> get changes => _controller.stream;

  void setOnline(bool value) {
    online = value;
    if (!_controller.isClosed) _controller.add(value);
  }
}
