import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/providers/garden_state.dart';
import '../core/widgets/garden_status.dart';
import '../core/widgets/record_forms.dart';
import '../core/widgets/task_actions.dart';
import '../core/widgets/plant_photo_editor.dart';

class PlantDetailsScreen extends StatelessWidget {
  const PlantDetailsScreen({super.key, required this.plantId});
  final String plantId;
  @override
  Widget build(BuildContext context) {
    final garden = context.watch<GardenState>();
    final plant = garden.plantById(plantId);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Картка рослини'),
        actions: [
          if (plant != null) ...[
            IconButton(
              icon: const Icon(Icons.edit_outlined),
              onPressed: garden.isBusy
                  ? null
                  : () => showPlantForm(context, plant),
            ),
            IconButton(
              icon: const Icon(Icons.delete_outline, color: Colors.red),
              onPressed: garden.isBusy
                  ? null
                  : () async {
                      if (await performGardenAction(
                            context,
                            () => garden.removePlant(plant.id),
                            success: 'Рослину видалено',
                          ) &&
                          context.mounted) {
                        Navigator.pop(context);
                      }
                    },
            ),
          ],
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const GardenStatus(),
          if (plant == null)
            const Text('Рослину видалено або вона недоступна.')
          else ...[
            PlantPhotoEditor(
              key: ValueKey('${garden.userId}:${plant.id}'),
              plant: plant,
            ),
            const SizedBox(height: 20),
            Text(plant.name, style: Theme.of(context).textTheme.headlineMedium),
            Text(
              '${plant.species} · ${garden.plotName(plant.plotId)} (${plant.quantity} шт.)',
            ),
            Text('Посаджено: ${formatGardenDate(plant.plantedAt)}'),
            if (plant.plantedAt == null && plant.legacyData?['date'] != null)
              Text('Оригінальна дата: ${plant.legacyData!['date']}'),
            const Divider(height: 32),
            Text(
              'Заплановані роботи',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            if (!garden.tasks.any((t) => t.plantId == plant.id))
              const Text('Запланованих робіт ще немає.'),
            ...garden.tasks
                .where((t) => t.plantId == plant.id)
                .map((task) => GardenTaskTile(task: task)),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: garden.isBusy
                  ? null
                  : () => showTaskForm(context, plantId: plant.id),
              icon: const Icon(Icons.add_task),
              label: const Text('Запланувати роботу'),
            ),
          ],
        ],
      ),
    );
  }
}
