import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/garden_state.dart';
import '../../screens/task_details_screen.dart';
import 'task_editor_sheet.dart';
import 'confirm_deletion_dialog.dart';

class TaskActions extends StatelessWidget {
  const TaskActions({super.key, required this.task});
  final Map<String, dynamic> task;

  @override
  Widget build(BuildContext context) => PopupMenuButton<String>(
    onSelected: (value) async {
      if (value == 'view') {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => TaskDetailsScreen(task: task)),
        );
      } else if (value == 'edit') {
        TaskEditorSheet.show(context, task: task);
      } else if (value == 'delete') {
        final garden = context.read<GardenState>();
        final confirmed = await confirmDeletion(
          context,
          title: 'Видалити завдання?',
          message: 'Видалити «${task['title']}»? Цю дію неможливо скасувати.',
        );
        if (confirmed && context.mounted) await garden.removeTask(task);
      }
    },
    itemBuilder: (_) => const [
      PopupMenuItem(value: 'view', child: Text('Переглянути')),
      PopupMenuItem(value: 'edit', child: Text('Редагувати')),
      PopupMenuItem(
        value: 'delete',
        child: Text('Видалити', style: TextStyle(color: Colors.red)),
      ),
    ],
  );
}
