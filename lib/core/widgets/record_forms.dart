import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';

import '../models/plot.dart';
import '../models/plant.dart';
import '../models/garden_task.dart';
import '../providers/garden_state.dart';
import '../providers/record_operation_state.dart';

String formatGardenDate(DateTime? date) =>
    date == null ? 'Не вказано' : DateFormat('dd.MM.yyyy').format(date);

Future<void> showPlotForm(BuildContext context, [Plot? plot]) =>
    _show(context, _RecordEditor(plot: plot, kind: 'plot'));
Future<void> showPlantForm(BuildContext context, [Plant? plant]) =>
    _show(context, _RecordEditor(plant: plant, kind: 'plant'));
Future<void> showTaskForm(
  BuildContext context, {
  GardenTask? task,
  String? plantId,
}) => _show(context, _RecordEditor(task: task, plantId: plantId, kind: 'task'));

Future<void> _show(BuildContext context, _RecordEditor editor) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      isDismissible: false,
      enableDrag: false,
      builder: (_) => ChangeNotifierProvider<RecordOperationState>(
        create: (_) =>
            editor.isEditing ? UpdateRecordState() : CreateRecordState(),
        child: editor,
      ),
    );

Future<bool> performGardenAction(
  BuildContext context,
  Future<void> Function() action, {
  String? success,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    await action();
    if (context.mounted && success != null) {
      messenger.showSnackBar(SnackBar(content: Text(success)));
    }
    return true;
  } catch (e) {
    if (context.mounted) {
      messenger.showSnackBar(SnackBar(content: Text(readableError(e))));
    }
    return false;
  }
}

class _RecordEditor extends StatefulWidget {
  const _RecordEditor({
    required this.kind,
    this.plot,
    this.plant,
    this.task,
    this.plantId,
  });
  final String kind;
  final Plot? plot;
  final Plant? plant;
  final GardenTask? task;
  final String? plantId;
  bool get isEditing => plot != null || plant != null || task != null;
  @override
  State<_RecordEditor> createState() => _RecordEditorState();
}

class _RecordEditorState extends State<_RecordEditor> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _description;
  late final TextEditingController _quantity;
  late final String _id;
  late final String? _owner;
  String? _plotId;
  String? _plantId;
  DateTime? _date;
  String _type = 'Полив';
  static const _types = [
    'Полив',
    'Обрізка',
    'Збір врожаю',
    'Підживлення',
    'Догляд',
  ];
  @override
  void initState() {
    super.initState();
    final garden = context.read<GardenState>();
    _owner = garden.userId;
    _id = switch (widget.kind) {
      'plot' => widget.plot?.id ?? garden.plotRepository.newId(),
      'plant' => widget.plant?.id ?? garden.plantRepository.newId(),
      _ => widget.task?.id ?? garden.taskRepository.newId(),
    };
    _name = TextEditingController(
      text: widget.plot?.name ?? widget.plant?.name ?? widget.task?.title ?? '',
    );
    _description = TextEditingController(
      text: widget.plot?.description ?? widget.plant?.species ?? '',
    );
    _quantity = TextEditingController(text: '${widget.plant?.quantity ?? 1}');
    _plotId = widget.plant?.plotId;
    _plantId = widget.task?.plantId ?? widget.plantId;
    _date =
        widget.plant?.plantedAt ??
        widget.task?.dueAt ??
        (widget.kind == 'task' && !widget.isEditing ? DateTime.now() : null);
    _type = widget.task?.type ?? 'Полив';
  }

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _quantity.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final garden = context.read<GardenState>();
    final operation = context.read<RecordOperationState>();
    final messenger = ScaffoldMessenger.of(context);
    final ok = await operation.run(() async {
      if (_owner == null || garden.userId != _owner) {
        throw StateError('Акаунт змінився. Відкрийте форму знову.');
      }
      switch (widget.kind) {
        case 'plot':
          final value = Plot(
            id: _id,
            name: _name.text.trim(),
            description: _description.text.trim(),
            legacyData: widget.plot?.legacyData,
          );
          await (widget.isEditing
              ? garden.updatePlot(value)
              : garden.addPlot(value));
        case 'plant':
          if (_plotId != null && garden.plotById(_plotId) == null) {
            throw StateError('Ділянку видалено. Оберіть іншу.');
          }
          final value = Plant(
            id: _id,
            name: _name.text.trim(),
            species: _description.text.trim(),
            quantity: int.parse(_quantity.text),
            plotId: _plotId,
            plantedAt: _date,
            photoUrl: garden.plantById(_id)?.photoUrl,
            photoPath: garden.plantById(_id)?.photoPath,
            legacyData: widget.plant?.legacyData,
          );
          await (widget.isEditing
              ? garden.updatePlant(value)
              : garden.addPlant(value));
        default:
          if (!widget.isEditing && garden.plantById(_plantId) == null) {
            throw StateError('Оберіть рослину');
          }
          if (_date == null && !widget.isEditing) {
            throw StateError('Оберіть дату виконання');
          }
          final value = GardenTask(
            id: _id,
            title: _name.text.trim().isEmpty
                ? '$_type · ${garden.plantById(_plantId)?.name ?? 'Догляд'}'
                : _name.text.trim(),
            type: _type,
            plantId: _plantId,
            dueAt: _date,
            done: widget.task?.done ?? false,
            legacyData: widget.task?.legacyData,
          );
          await (widget.isEditing
              ? garden.updateTask(value)
              : garden.addTask(value));
      }
    });
    if (ok && mounted) {
      Navigator.pop(context);
      messenger.showSnackBar(
        const SnackBar(content: Text('Зміни збережено у хмарі')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final operation = context.watch<RecordOperationState>();
    final garden = context.watch<GardenState>();
    final busy = operation.isLoading;
    final title = switch (widget.kind) {
      'plot' => 'ділянку',
      'plant' => 'рослину',
      _ => 'завдання',
    };
    Widget textField(
      TextEditingController controller,
      String label, {
      bool required = false,
      bool number = false,
    }) => Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextFormField(
        controller: controller,
        enabled: !busy,
        keyboardType: number ? TextInputType.number : null,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
        ),
        validator: (value) {
          if (required && (value == null || value.trim().isEmpty)) {
            return 'Заповніть поле';
          }
          if (number &&
              (int.tryParse(value ?? '') == null || int.parse(value!) < 0)) {
            return 'Введіть цілу невід’ємну кількість';
          }
          return null;
        },
      ),
    );
    return PopScope(
      canPop: !busy,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          20,
          20,
          MediaQuery.viewInsetsOf(context).bottom + 20,
        ),
        child: SingleChildScrollView(
          child: Form(
            key: _form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${widget.isEditing ? 'Редагувати' : 'Додати'} $title',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 20),
                textField(_name, 'Назва', required: widget.kind != 'task'),
                if (widget.kind != 'task')
                  textField(
                    _description,
                    widget.kind == 'plot' ? 'Опис / розмір' : 'Вид / сорт',
                  ),
                if (widget.kind == 'plant') ...[
                  textField(_quantity, 'Кількість (шт.)', number: true),
                  DropdownButtonFormField<String>(
                    initialValue: garden.plotById(_plotId)?.id ?? '',
                    decoration: const InputDecoration(labelText: 'Ділянка'),
                    items: [
                      const DropdownMenuItem(
                        value: '',
                        child: Text('Без ділянки'),
                      ),
                      ...garden.plots.map(
                        (p) =>
                            DropdownMenuItem(value: p.id, child: Text(p.name)),
                      ),
                    ],
                    onChanged: busy
                        ? null
                        : (id) =>
                              setState(() => _plotId = id == '' ? null : id),
                  ),
                ],
                if (widget.kind == 'task') ...[
                  DropdownButtonFormField<String>(
                    initialValue: garden.plantById(_plantId)?.id ?? '',
                    decoration: const InputDecoration(labelText: 'Рослина'),
                    items: [
                      const DropdownMenuItem(
                        value: '',
                        child: Text('Без рослини'),
                      ),
                      ...garden.plants.map(
                        (p) =>
                            DropdownMenuItem(value: p.id, child: Text(p.name)),
                      ),
                    ],
                    onChanged: busy
                        ? null
                        : (id) =>
                              setState(() => _plantId = id == '' ? null : id),
                  ),
                  DropdownButtonFormField<String>(
                    initialValue: _type,
                    decoration: const InputDecoration(labelText: 'Тип роботи'),
                    items: {..._types, _type}
                        .map(
                          (type) =>
                              DropdownMenuItem(value: type, child: Text(type)),
                        )
                        .toList(),
                    onChanged: busy
                        ? null
                        : (value) => setState(() => _type = value!),
                  ),
                ],
                if (widget.kind != 'plot')
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.calendar_today),
                    title: Text(
                      widget.kind == 'plant'
                          ? 'Дата посадки'
                          : 'Дата виконання',
                    ),
                    subtitle: Text(formatGardenDate(_date)),
                    trailing: widget.kind == 'plant' && _date != null
                        ? IconButton(
                            onPressed: busy
                                ? null
                                : () => setState(() => _date = null),
                            icon: const Icon(Icons.clear),
                          )
                        : null,
                    onTap: busy
                        ? null
                        : () async {
                            final value = await showDatePicker(
                              context: context,
                              initialDate: _date ?? DateTime.now(),
                              firstDate: DateTime(1900),
                              lastDate: DateTime(2200),
                            );
                            if (mounted && value != null) {
                              setState(() => _date = value);
                            }
                          },
                  ),
                if (operation.error != null)
                  Padding(
                    padding: const EdgeInsets.all(8),
                    child: Text(
                      operation.error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                if (busy)
                  const Padding(
                    padding: EdgeInsets.all(8),
                    child: Text(
                      'Очікуємо підтвердження сервера. Для запису потрібен інтернет.',
                    ),
                  ),
                Row(
                  children: [
                    TextButton(
                      onPressed: busy ? null : () => Navigator.pop(context),
                      child: const Text('Скасувати'),
                    ),
                    const Spacer(),
                    FilledButton(
                      onPressed: busy || garden.isBusy ? null : _save,
                      child: busy
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Зберегти'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
