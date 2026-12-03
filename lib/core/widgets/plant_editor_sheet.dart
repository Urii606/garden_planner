import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../garden_dates.dart';
import '../garden_validators.dart';
import '../providers/garden_state.dart';
import 'custom_field.dart';
import 'garden_date_field.dart';

class PlantEditorSheet extends StatefulWidget {
  const PlantEditorSheet({super.key, this.plant});
  final Map<String, String>? plant;
  @override
  State<PlantEditorSheet> createState() => _PlantEditorSheetState();
}

class _PlantEditorSheetState extends State<PlantEditorSheet> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _species;
  late final TextEditingController _quantity;
  late final TextEditingController _date;
  String _selectedPlot = '';

  @override
  void initState() {
    super.initState();
    final plant = widget.plant;
    _name = TextEditingController(text: plant?['name']);
    _species = TextEditingController(text: plant?['species']);
    _quantity = TextEditingController(text: plant?['qty']);
    _date = TextEditingController(
      text: plant?['date']?.isNotEmpty == true
          ? GardenDates.display(plant!['date'])
          : '',
    );
    final plotName = plant?['plot'] ?? '';
    if (context.read<GardenState>().plots.any(
      (plot) => plot['name'] == plotName,
    )) {
      _selectedPlot = plotName;
    }
  }

  @override
  void dispose() {
    for (final controller in [_name, _species, _quantity, _date]) {
      controller.dispose();
    }
    super.dispose();
  }

  String? _validatePlot(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    return context.read<GardenState>().plots.any(
          (plot) => plot['name'] == value,
        )
        ? null
        : 'Вкажіть назву наявної ділянки';
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final garden = context.read<GardenState>();
    final plot = garden.plots.where((plot) => plot['name'] == _selectedPlot);
    final values = {
      'name': _name.text.trim(),
      'species': _species.text.trim(),
      'qty': _quantity.text.trim(),
      'date': _date.text.trim(),
      'plot': plot.isEmpty ? '' : plot.first['name']!,
    };
    final saved = widget.plant == null
        ? await garden.addPlant(values)
        : await garden.updatePlant(widget.plant!, values);
    if (saved && mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) => SafeArea(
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
              widget.plant == null
                  ? 'Додати нову рослину'
                  : 'Редагувати рослину',
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            CustomField(
              controller: _name,
              label: 'Назва рослини',
              icon: Icons.yard_outlined,
              validator: GardenValidators.name,
            ),
            CustomField(
              controller: _species,
              label: 'Вид / сорт (латинська назва)',
              icon: Icons.eco_outlined,
            ),
            CustomField(
              controller: _quantity,
              label: 'Кількість (шт.)',
              icon: Icons.numbers,
              keyboardType: TextInputType.number,
              validator: GardenValidators.quantity,
            ),
            GardenDateField(controller: _date, label: 'Дата посадки'),
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: DropdownButtonFormField<String>(
                initialValue: _selectedPlot,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: 'Ділянка',
                  prefixIcon: const Icon(Icons.grid_view),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  filled: true,
                  fillColor: Theme.of(context).colorScheme.surface,
                ),
                items: [
                  const DropdownMenuItem(value: '', child: Text('Без ділянки')),
                  ...context.watch<GardenState>().plots.map(
                    (plot) => DropdownMenuItem(
                      value: plot['name']!,
                      child: Text(
                        plot['name']!,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ],
                onChanged: (value) =>
                    setState(() => _selectedPlot = value ?? ''),
                validator: _validatePlot,
              ),
            ),
            ElevatedButton.icon(
              onPressed: context.watch<GardenState>().isSaving ? null : _save,
              style: ElevatedButton.styleFrom(
                minimumSize: const Size.fromHeight(50),
                backgroundColor: Colors.green.shade700,
                foregroundColor: Colors.white,
              ),
              icon: const Icon(Icons.check),
              label: const Text('Зберегти рослину'),
            ),
            if (context.watch<GardenState>().isSaving)
              const LinearProgressIndicator(),
            if (context.watch<GardenState>().operationError != null)
              Text(
                context.watch<GardenState>().operationError!,
                style: const TextStyle(color: Colors.red),
              ),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Скасувати'),
            ),
          ],
        ),
      ),
    ),
  );
}
