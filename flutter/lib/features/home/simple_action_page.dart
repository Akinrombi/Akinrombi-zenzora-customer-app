import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class SimpleActionPage extends StatelessWidget {
  const SimpleActionPage({super.key, required this.title, required this.message});
  final String title;
  final String message;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(title)),
    body: Center(child: Padding(padding: const EdgeInsets.all(24), child: Column(
      mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.hourglass_empty, size: 48),
        const SizedBox(height: 16),
        Text(message, textAlign: TextAlign.center),
        const SizedBox(height: 16),
        FilledButton(onPressed: () => context.go('/'), child: const Text('Back to Home')),
      ],
    ))),
  );
}
