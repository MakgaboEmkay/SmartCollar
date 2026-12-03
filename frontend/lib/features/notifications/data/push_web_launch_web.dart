import 'package:web/web.dart' as web;

Uri? consumeWebLaunchUri() {
  final uri = Uri.base;
  if (!uri.queryParameters.containsKey('pushNotificationId') ||
      !uri.queryParameters.containsKey('pushFarmId') ||
      !uri.queryParameters.containsKey('pushAlertId')) {
    return null;
  }

  final remainingQuery = uri.query
      .split('&')
      .where((parameter) {
        final key = parameter.split('=').first;
        return parameter.isNotEmpty &&
            key != 'pushNotificationId' &&
            key != 'pushFarmId' &&
            key != 'pushAlertId';
      })
      .join('&');
  final cleanUri = uri.replace(query: remainingQuery);
  web.window.history.replaceState(null, '', cleanUri.toString());
  return uri;
}
