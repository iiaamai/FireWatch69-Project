import 'package:flutter/material.dart';

class MapOutageNotice extends StatelessWidget {
  const MapOutageNotice({super.key, required this.onRetry, this.message = 'Map unavailable. Check your connection and retry.'});

  final VoidCallback onRetry;
  final String message;

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(12),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.map_outlined),
        Text(message, textAlign: TextAlign.center),
        TextButton(onPressed: onRetry, child: const Text('Retry Map')),
      ]),
    ),
  );
}
