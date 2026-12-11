import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/garden_state.dart';

class GardenStatus extends StatelessWidget {
  const GardenStatus({super.key});
  @override
  Widget build(BuildContext context) {
    final garden = context.watch<GardenState>();
    final error = garden.loadError ?? garden.operationError;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (garden.isLoading || garden.isSaving)
          const LinearProgressIndicator(),
        if (garden.hasPendingWrites)
          const Padding(
            padding: EdgeInsets.all(8),
            child: Text(
              'Зміни очікують синхронізації. Після підключення Firestore надішле їх автоматично.',
            ),
          ),
        if (!garden.hasPendingWrites && garden.isFromCache)
          const Padding(
            padding: EdgeInsets.all(8),
            child: Text('Показано дані з локального кешу.'),
          ),
        if (error != null)
          MaterialBanner(
            content: Text(error),
            actions: [
              TextButton(
                onPressed: () async {
                  try {
                    await garden.retrySave();
                  } catch (_) {
                    /* Повідомлення міститься у стані. */
                  }
                },
                child: const Text('Повторити'),
              ),
            ],
          ),
      ],
    );
  }
}
