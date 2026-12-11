import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../garden_dates.dart';
import '../garden_validators.dart';
import '../providers/garden_state.dart';
import 'custom_field.dart';
import 'garden_date_field.dart';

class TaskEditorSheet extends StatefulWidget {
  const TaskEditorSheet({super.key, this.task, this.plant});
  final Map<String, dynamic>? task;
  final Map<String, String>? plant;

  static Future<void> show(
    BuildContext context, {
    Map<String, dynamic>? task,
    Map<String, String>? plant,
  }) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => TaskEditorSheet(task: task, plant: plant),
    );
    if (saved == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            task == null ? 'Завдання додано до розкладу' : 'Завдання оновлено',
          ),
        ),
      );
    }
  }

  @override
  State<TaskEditorSheet> createState() => _TaskEditorSheetState();
}

class _TaskEditorSheetState extends State<TaskEditorSheet> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _title;
  late final TextEditingController _deadline;
  late final TextEditingController _place;
  late Map<String, String>? _plant;
  late String _type;
  String get _generatedTitle => '$_type · ${_plant?['name'] ?? ''}';

  @override
  void initState() {
    super.initState();
    _plant = widget.plant ?? widget.task?['plant'] as Map<String, String>?;
    _type = widget.task?['type'] as String? ?? 'Полив';
    _title = TextEditingController(
      text: widget.task?['title'] as String? ?? _generatedTitle,
    );
    final deadline = widget.task?['deadline'] as String?;
    _deadline = TextEditingController(
      text: deadline?.isNotEmpty == true ? GardenDates.display(deadline) : '',
    );
    _place = TextEditingController(
      text: widget.task?['place'] as String? ?? '',
    );
  }

  @override
  void dispose() {
    _title.dispose();
    _deadline.dispose();
    _place.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final garden = context.read<GardenState>();
    final values = <String, dynamic>{
      'title': _title.text.trim(),
      'type': _type,
      'deadline': _deadline.text.trim(),
      'plant': _plant,
      'place': _plant == null
          ? _place.text.trim()
          : GardenState.plantPlace(_plant!),
      'done': widget.task?['done'] ?? false,
    };
    final saved = widget.task == null
        ? await garden.addTask(values)
        : await garden.updateTask(widget.task!, values);
    if (saved && mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final garden = context.watch<GardenState>();
    final types = {'Полив', 'Обрізка', 'Збір врожаю', 'Підживлення', _type};
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          16,
          24,
          16,
          MediaQuery.of(context).viewInsets.bottom + 24,
        ),
        child: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.task == null
                    ? 'Запланувати роботу'
                    : 'Редагувати завдання',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<Map<String, String>>(
                initialValue: _plant,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Рослина'),
                items: [
                  const DropdownMenuItem(
                    value: null,
                    child: Text('Без рослини'),
                  ),
                  ...garden.plants.map(
                    (plant) => DropdownMenuItem(
                      value: plant,
                      child: Text(
                        GardenState.plantPlace(plant),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ],
                onChanged: (plant) {
                  final generated = _title.text == _generatedTitle;
                  setState(() {
                    _plant = plant;
                    if (generated) _title.text = _generatedTitle;
                  });
                },
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                children: types
                    .map(
                      (type) => ChoiceChip(
                        label: Text(type),
                        selected: type == _type,
                        onSelected: (_) {
                          final generated = _title.text == _generatedTitle;
                          setState(() {
                            _type = type;
                            if (generated) _title.text = _generatedTitle;
                          });
                        },
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: 16),
              CustomField(
                controller: _title,
                label: 'Назва завдання',
                validator: GardenValidators.name,
              ),
              if (_plant == null)
                CustomField(controller: _place, label: 'Місце виконання'),
              GardenDateField(
                controller: _deadline,
                label: 'Дата виконання',
                requiredDate: true,
              ),
              ElevatedButton(
                onPressed: garden.isSaving ? null : _save,
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size.fromHeight(50),
                  backgroundColor: Colors.green.shade700,
                  foregroundColor: Colors.white,
                ),
                child: Text(
                  widget.task == null
                      ? 'Створити завдання'
                      : 'Зберегти завдання',
                ),
              ),
              if (garden.isSaving) const LinearProgressIndicator(),
              if (garden.operationError != null)
                Text(
                  garden.operationError!,
                  style: const TextStyle(color: Colors.red),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
