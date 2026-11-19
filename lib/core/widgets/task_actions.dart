import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/garden_state.dart';

class TaskActions extends StatelessWidget {
  const TaskActions({super.key, required this.task});
  final Map<String, dynamic> task;

  Future<void> _edit(BuildContext context) async {
    final title = TextEditingController(text: task['title'] as String? ?? '');
    final place = TextEditingController(text: task['place'] as String? ?? '');
    final deadline = TextEditingController(
      text: task['deadline'] as String? ?? '',
    );
    final garden = context.read<GardenState>();
    try {
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Редагувати завдання'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: title,
                  decoration: const InputDecoration(
                    labelText: 'Назва завдання',
                  ),
                ),
                TextField(
                  controller: place,
                  decoration: const InputDecoration(
                    labelText: 'Рослина та ділянка',
                  ),
                ),
                TextField(
                  controller: deadline,
                  decoration: const InputDecoration(
                    labelText: 'Дата виконання',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Скасувати'),
            ),
            TextButton(
              onPressed: () {
                if (title.text.trim().isEmpty) return;
                garden.updateTask(task, {
                  'title': title.text.trim(),
                  'place': place.text.trim(),
                  'deadline': deadline.text.trim(),
                });
                Navigator.pop(dialogContext);
              },
              child: const Text('Зберегти'),
            ),
          ],
        ),
      );
    } finally {
      title.dispose();
      place.dispose();
      deadline.dispose();
    }
  }

  @override
  Widget build(BuildContext context) => PopupMenuButton<String>(
    onSelected: (value) {
      if (value == 'edit') {
        _edit(context);
      }
      if (value == 'delete') {
        context.read<GardenState>().removeTask(task);
      }
    },
    itemBuilder: (_) => const [
      PopupMenuItem(value: 'edit', child: Text('Редагувати')),
      PopupMenuItem(
        value: 'delete',
        child: Text('Видалити', style: TextStyle(color: Colors.red)),
      ),
    ],
  );
}
