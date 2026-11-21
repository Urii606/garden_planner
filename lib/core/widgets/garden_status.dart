import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/garden_state.dart';

class GardenStatus extends StatelessWidget {
  const GardenStatus({super.key});
  @override
  Widget build(BuildContext context) {
    final garden = context.watch<GardenState>();
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (garden.isLoading) const LinearProgressIndicator(),
        if (garden.isBusy)
          const Padding(
            padding: EdgeInsets.all(8),
            child: Text('Збереження… Очікуємо сервер; перевірте інтернет.'),
          ),
        if (garden.error != null)
          MaterialBanner(
            content: Text(garden.error!),
            actions: [
              TextButton(
                onPressed: garden.retry,
                child: const Text('Повторити'),
              ),
            ],
          ),
        if (garden.migrationError != null)
          MaterialBanner(
            content: Text(garden.migrationError!),
            actions: [
              TextButton(
                onPressed: garden.retry,
                child: const Text('Повторити'),
              ),
            ],
          ),
      ],
    );
  }
}
