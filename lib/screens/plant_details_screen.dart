import 'package:flutter/material.dart';

import '../core/widgets/custom_field.dart';

import 'package:provider/provider.dart';

import '../core/providers/garden_state.dart';
import '../core/widgets/task_actions.dart';

class PlantDetailsScreen extends StatelessWidget {
  const PlantDetailsScreen({
    super.key,
    required this.plant,
    required this.onEdit,
  });
  final Map<String, String> plant;
  final VoidCallback onEdit;

  void showTaskSheet(BuildContext context) {
    String type = 'Полив';
    final deadline = TextEditingController();
    final garden = context.read<GardenState>();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheetState) => Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom,
            left: 20,
            right: 20,
            top: 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Запланувати роботу',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Text(
                'для: ${plant['name']}',
                style: const TextStyle(color: Colors.grey),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                children: [
                  ChoiceChip(
                    label: const Text('Полив'),
                    selected: type == 'Полив',
                    onSelected: (v) => setSheetState(() => type = 'Полив'),
                  ),
                  ChoiceChip(
                    label: const Text('Обрізка'),
                    selected: type == 'Обрізка',
                    onSelected: (v) => setSheetState(() => type = 'Обрізка'),
                  ),
                  ChoiceChip(
                    label: const Text('Збір врожаю'),
                    selected: type == 'Збір врожаю',
                    onSelected: (v) =>
                        setSheetState(() => type = 'Збір врожаю'),
                  ),
                  ChoiceChip(
                    label: const Text('Підживлення'),
                    selected: type == 'Підживлення',
                    onSelected: (v) =>
                        setSheetState(() => type = 'Підживлення'),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              CustomField(
                controller: deadline,
                label: 'Дата виконання (дедлайн)',
                trailing: Icons.calendar_today,
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () {
                  garden.addTask({
                    'title': '$type · ${plant['name']}',
                    'place': '${plant['name']} · ${plant['plot']}',
                    'type': type,
                    'deadline': deadline.text.trim(),
                    'plant': plant,
                    'icon': Icons.eco,
                    'done': false,
                  });
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Завдання додано до розкладу!'),
                    ),
                  );
                },
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size.fromHeight(50),
                  backgroundColor: Colors.green.shade700,
                  foregroundColor: Colors.white,
                ),
                child: const Text('Створити завдання'),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final garden = context.watch<GardenState>();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Картка рослини'),
        actions: [
          IconButton(icon: const Icon(Icons.edit_outlined), onPressed: onEdit),
          IconButton(
            icon: const Icon(Icons.delete_outline, color: Colors.red),
            onPressed: () {
              garden.removePlant(plant);
              Navigator.pop(context);
              ScaffoldMessenger.of(
                context,
              ).showSnackBar(const SnackBar(content: Text('Рослину видалено')));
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
                  'https://images.unsplash.com/photo-1592841200221-a6898f307baa?w=800',
                  height: 220,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(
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
                  onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Виберіть нове фото з галереї'),
                    ),
                  ),
                  icon: const Icon(Icons.photo_camera),
                  label: const Text('Оновити фото'),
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
            'Посаджено: ${plant['date']}',
            style: const TextStyle(fontSize: 13, color: Colors.black87),
          ),
          const Divider(height: 32),
          const Text(
            'Заплановані роботи (FR5)',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
          ...garden.tasks
              .where((task) => identical(task['plant'], plant))
              .map(
                (task) => ListTile(
                  leading: const Icon(Icons.eco, color: Colors.green),
                  title: Text(task['title'] as String),
                  subtitle: Text(task['deadline'] as String? ?? ''),
                  trailing: TaskActions(task: task),
                ),
              ),
          const SizedBox(height: 20),
          ElevatedButton.icon(
            onPressed: () => showTaskSheet(context),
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
