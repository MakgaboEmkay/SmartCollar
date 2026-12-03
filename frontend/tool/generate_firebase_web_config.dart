import 'dart:convert';
import 'dart:io';

const _inputPath = 'firebase.local.json';
const _outputPath = 'web/firebase-messaging-config.js';

Future<void> main() async {
  final Map<String, dynamic> defines;
  try {
    final decoded = jsonDecode(await File(_inputPath).readAsString());
    if (decoded is! Map<String, dynamic>) {
      stderr.writeln('$_inputPath must contain a JSON object.');
      exitCode = 1;
      return;
    }
    defines = decoded;
  } on FormatException {
    stderr.writeln('$_inputPath must contain valid JSON.');
    exitCode = 1;
    return;
  } on FileSystemException {
    stderr.writeln('Could not read $_inputPath.');
    exitCode = 1;
    return;
  }

  String requiredDefine(String name) {
    final value = defines[name];
    if (value is! String || value.trim().isEmpty) {
      throw FormatException('Missing or empty required define: $name');
    }
    return value.trim();
  }

  final firebaseConfig = <String, String>{
    'apiKey': requiredDefine('SMARTCOLLAR_FIREBASE_API_KEY'),
    'authDomain': requiredDefine('SMARTCOLLAR_FIREBASE_WEB_AUTH_DOMAIN'),
    'projectId': requiredDefine('SMARTCOLLAR_FIREBASE_PROJECT_ID'),
    'messagingSenderId': requiredDefine(
      'SMARTCOLLAR_FIREBASE_MESSAGING_SENDER_ID',
    ),
    'appId': requiredDefine('SMARTCOLLAR_FIREBASE_WEB_APP_ID'),
  };
  requiredDefine('SMARTCOLLAR_FIREBASE_WEB_VAPID_KEY');

  final measurementId = defines['SMARTCOLLAR_FIREBASE_WEB_MEASUREMENT_ID'];
  if (measurementId != null) {
    if (measurementId is! String) {
      stderr.writeln(
        'SMARTCOLLAR_FIREBASE_WEB_MEASUREMENT_ID must be a string.',
      );
      exitCode = 1;
      return;
    }
    if (measurementId.trim().isNotEmpty) {
      firebaseConfig['measurementId'] = measurementId.trim();
    }
  }

  await File(_outputPath).writeAsString(
    'self.SMARTCOLLAR_FIREBASE_CONFIG = '
    '${jsonEncode(firebaseConfig)};\n',
    flush: true,
  );
  stdout.writeln('Generated $_outputPath; Firebase values were not displayed.');
}
