import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/garden_dates.dart';
import '../core/providers/garden_state.dart';
import '../core/widgets/task_editor_sheet.dart';
import '../core/widgets/confirm_deletion_dialog.dart';

class TaskDetailsScreen extends StatelessWidget {
  const TaskDetailsScreen({super.key, required this.task});
  final Map<String, dynamic> task;

  @override
  Widget build(BuildContext context) {
    final garden = context.watch<GardenState>();
    final exists = garden.tasks.contains(task);
    return Scaffold(
      appBar: AppBar(title: const Text('Картка завдання')),
      body: !exists
          ? const Center(child: Text('Завдання видалено'))
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  task['title'] as String,
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 16),
                ListTile(
                  leading: Icon(task['icon'] as IconData),
                  title: const Text('Тип роботи'),
                  subtitle: Text(task['type'] as String? ?? 'Не вказано'),
                ),
                ListTile(
                  leading: const Icon(Icons.place_outlined),
                  title: const Text('Рослина та ділянка'),
                  subtitle: Text(task['place'] as String? ?? 'Не вказано'),
                ),
                ListTile(
                  leading: const Icon(Icons.calendar_today),
                  title: const Text('Дата виконання'),
                  subtitle: Text(
                    GardenDates.display(task['deadline'] as String?),
                  ),
                ),
                CheckboxListTile(
                  title: Text(
                    task['done'] == true ? 'Виконано' : 'Ще не виконано',
                  ),
                  value: task['done'] == true,
                  onChanged: (done) => garden.toggleTask(task, done == true),
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: () => TaskEditorSheet.show(context, task: task),
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('Редагувати завдання'),
                ),
                TextButton.icon(
                  onPressed: () async {
                    final confirmed = await confirmDeletion(
                      context,
                      title: 'Видалити завдання?',
                      message:
                          'Видалити «${task['title']}»? Цю дію неможливо скасувати.',
                    );
                    if (!confirmed || !context.mounted) return;
                    final removed = await garden.removeTask(task);
                    if (removed && context.mounted) Navigator.pop(context);
                  },
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Видалити завдання'),
                ),
              ],
            ),
    );
  }
}
