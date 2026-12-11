import 'package:flutter/material.dart';

import '../core/widgets/task_editor_sheet.dart';
import '../core/garden_dates.dart';
import 'task_details_screen.dart';

import 'package:provider/provider.dart';

import '../core/providers/garden_state.dart';
import '../core/widgets/task_actions.dart';
import '../core/widgets/photo_picker_dialog.dart';
import '../core/photo_config.dart';
import '../core/widgets/confirm_deletion_dialog.dart';

class PlantDetailsScreen extends StatelessWidget {
  const PlantDetailsScreen({
    super.key,
    required this.plant,
    required this.onEdit,
  });
  final Map<String, String> plant;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final garden = context.watch<GardenState>();
    final route = ModalRoute.of(context);
    if (garden.isSaving &&
        !garden.plants.any((item) => item['id'] == plant['id'])) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted && route?.isCurrent == true &&
            !garden.plants.any((item) => item['id'] == plant['id'])) {
          Navigator.of(context).pop();
        }
      });
    }
    return Scaffold(
      appBar: AppBar(
        title: const Text('Картка рослини'),
        actions: [
          IconButton(icon: const Icon(Icons.edit_outlined), onPressed: onEdit),
          IconButton(
            icon: const Icon(Icons.delete_outline, color: Colors.red),
            onPressed: garden.isSaving ? null : () async {
              final confirmed = await confirmDeletion(
                context,
                title: 'Видалити рослину?',
                message:
                    'Видалити «${plant['name']}» та всі пов’язані завдання? Цю дію неможливо скасувати.',
              );
              if (!confirmed || !context.mounted) return;
              final removed = await garden.removePlant(plant);
              if (!context.mounted || route?.isCurrent != true) return;
              final messenger = ScaffoldMessenger.of(context);
              if (!removed) {
                final error = garden.operationError;
                if (error != null) {
                  messenger.showSnackBar(SnackBar(content: Text(error)));
                }
                return;
              }
              Navigator.pop(context);
              messenger.showSnackBar(
                const SnackBar(
                  content: Text('Рослину та її завдання видалено'),
                ),
              );
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Stack(
            alignment: Alignment.bottomRight,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: Image.network(
                  plant['photoUrl']?.isNotEmpty == true
                      ? plant['photoUrl']!
                      : PhotoConfig.plants.first,
                  height: 220,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => Container(
                    height: 200,
                    color: Colors.green.shade100,
                    child: const Icon(
                      Icons.local_florist,
                      size: 80,
                      color: Colors.green,
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(12),
                child: ElevatedButton.icon(
                  onPressed: garden.userId == null
                      ? null
                      : () => PhotoPickerDialog.show(
                          context,
                          uid: garden.userId!,
                          folder: 'plants/${plant['id']}',
                          presets: PhotoConfig.plants,
                          currentUrl: plant['photoUrl'],
                          onSave: (url, path) async {
                            if (!await garden.updatePlantPhoto(
                              plant,
                              url,
                              path,
                            )) {
                              throw Exception(
                                garden.operationError ??
                                    'Не вдалося зберегти фото.',
                              );
                            }
                          },
                        ),
                  icon: const Icon(Icons.photo_camera),
                  label: Text(
                    plant['photoUrl']?.isNotEmpty == true
                        ? 'Оновити фото'
                        : 'Додати фото',
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Text(
            plant['name']!,
            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold),
          ),
          Text(
            '${plant['species']} · ${plant['plot']} (${plant['qty']} шт.)',
            style: const TextStyle(fontSize: 14, color: Colors.grey),
          ),
          const SizedBox(height: 8),
          Text(
            'Посаджено: ${GardenDates.display(plant['date'])}',
            style: const TextStyle(fontSize: 13, color: Colors.black87),
          ),
          const Divider(height: 32),
          const Text(
            'Заплановані роботи',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
          ...garden.tasks
              .where((task) => identical(task['plant'], plant))
              .map(
                (task) => ListTile(
                  leading: const Icon(Icons.eco, color: Colors.green),
                  title: Text(task['title'] as String),
                  subtitle: Text(
                    GardenDates.display(task['deadline'] as String?),
                  ),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => TaskDetailsScreen(task: task),
                    ),
                  ),
                  trailing: TaskActions(task: task),
                ),
              ),
          const SizedBox(height: 20),
          ElevatedButton.icon(
            onPressed: () => TaskEditorSheet.show(context, plant: plant),
            icon: const Icon(Icons.add_task),
            label: const Text('Запланувати роботу'),
            style: ElevatedButton.styleFrom(
              minimumSize: const Size.fromHeight(50),
              backgroundColor: Colors.green.shade700,
              foregroundColor: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}
