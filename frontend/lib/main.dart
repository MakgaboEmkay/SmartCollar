import 'package:flutter/widgets.dart';

import 'app/smartcollar_app.dart';
import 'features/notifications/data/push_messaging_gateway.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final pushMessaging = await FirebasePushMessagingGateway.initialize();
  runApp(SmartCollarApp(pushMessaging: pushMessaging));
}
