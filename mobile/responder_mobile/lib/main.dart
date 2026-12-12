import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app.dart';
import 'config/env_bootstrap.dart';
import 'widgets/manila_map.dart';

Future<void> main() async {
  await bootstrapEnv();
  configureMapbox();
  await SystemChrome.setPreferredOrientations(const [
    DeviceOrientation.portraitUp,
  ]);
  runApp(const ResponderApp());
}
