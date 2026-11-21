import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/garden_task.dart';
import '../providers/garden_state.dart';
import 'record_forms.dart';

class TaskActions extends StatelessWidget {
  const TaskActions({super.key, required this.task});
  final GardenTask task;
  @override
  Widget build(BuildContext context) {
    final garden = context.watch<GardenState>();
    return PopupMenuButton<String>(
      enabled: !garden.isBusy,
      onSelected: (value) {
        if (value == 'edit') {
          showTaskForm(context, task: task);
        } else {
          performGardenAction(
            context,
            () => garden.removeTask(task.id),
            success: 'Завдання видалено',
          );
        }
      },
      itemBuilder: (_) => const [
        PopupMenuItem(value: 'edit', child: Text('Редагувати')),
        PopupMenuItem(value: 'delete', child: Text('Видалити')),
      ],
    );
  }
}

class GardenTaskTile extends StatelessWidget {
  const GardenTaskTile({super.key, required this.task});
  final GardenTask task;
  @override
  Widget build(BuildContext context) {
    final garden = context.watch<GardenState>();
    final icon = switch (task.type) {
      'Полив' => Icons.water_drop,
      'Обрізка' => Icons.content_cut,
      _ => Icons.eco,
    };
    return Card(
      child: ListTile(
        leading: Icon(icon, color: Colors.green),
        title: Text(
          task.title,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            decoration: task.done ? TextDecoration.lineThrough : null,
          ),
        ),
        subtitle: Text(
          '${garden.taskPlace(task)}\n${formatGardenDate(task.dueAt)}${task.dueAt == null && task.legacyData?['deadline'] != null ? ' (${task.legacyData!['deadline']})' : ''}',
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Checkbox(
              value: task.done,
              onChanged: garden.isBusy
                  ? null
                  : (value) => performGardenAction(
                      context,
                      () => garden.toggleTask(task, value == true),
                    ),
            ),
            TaskActions(task: task),
          ],
        ),
      ),
    );
  }
}
