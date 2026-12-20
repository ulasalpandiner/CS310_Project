import 'package:flutter/material.dart';

import 'market_ui.dart';

class DataStatus extends StatelessWidget {
  const DataStatus({super.key, required this.message, this.retry});

  final String message;
  final VoidCallback? retry;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 24),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (retry == null)
          CircularProgressIndicator(semanticsLabel: message)
        else ...[
          EmptyState(message: message, icon: Icons.error_outline),
          TextButton(onPressed: retry, child: const Text('Try again')),
        ],
      ],
    ),
  );
}

void marketFeedback(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}
