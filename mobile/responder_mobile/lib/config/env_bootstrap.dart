import 'package:flutter/widgets.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

/// Loads bundled [.env.example] then merges optional [.env] overrides (same keys as client/.env).
Future<void> bootstrapEnv() async {
  WidgetsFlutterBinding.ensureInitialized();
  await dotenv.load(fileName: '.env.example');
  await dotenv.load(
    fileName: '.env',
    mergeWith: Map<String, String>.of(dotenv.env),
    isOptional: true,
  );
}
