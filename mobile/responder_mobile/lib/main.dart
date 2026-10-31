import 'package:flutter/material.dart';

import 'app.dart';
import 'config/env_bootstrap.dart';

Future<void> main() async {
  await bootstrapEnv();
  runApp(const ResponderApp());
}
