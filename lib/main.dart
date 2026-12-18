import 'dart:async';

import 'package:flutter/widgets.dart';

import 'app.dart';
import 'core/app_scope.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final scope = await AppScope.create();
  runApp(ChannelMessengerApp(scope: scope));
  await scope.auth.restore();
  unawaited(scope.prepareNotifications());
}
