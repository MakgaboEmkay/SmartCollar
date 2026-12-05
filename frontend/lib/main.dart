import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import 'app.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    SmartCollarApp(
      client: http.Client(),
      apiBaseUrl: const String.fromEnvironment(
        'SMARTCOLLAR_API_BASE_URL',
        defaultValue: 'http://localhost:8080',
      ),
    ),
  );
}
