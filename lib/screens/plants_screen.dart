import 'package:flutter/material.dart';

import 'plant_details_screen.dart';
import '../core/widgets/custom_field.dart';

import 'package:provider/provider.dart';

import '../core/providers/garden_state.dart';

class PlantsScreen extends StatelessWidget {
  const PlantsScreen({super.key});

  static void showPlantDialog(
    BuildContext context, [
    Map<String, String>? plant,
  ]) {
    final name = TextEditingController(text: plant?['name']);
    final species = TextEditingController(text: plant?['species']);
    final qty = TextEditingController(text: plant?['qty']);
    final date = TextEditingController(text: plant?['date']);
    final plot = TextEditingController(text: plant?['plot']);
    final garden = context.read<GardenState>();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
          left: 16,
          right: 16,
          top: 24,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                plant == null ? 'Додати нову рослину' : 'Редагувати рослину',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 16),
              CustomField(
                controller: name,
                label: 'Назва рослини (напр. Томати Чері)',
                icon: Icons.yard_outlined,
              ),
              CustomField(
                controller: species,
                label: 'Вид / сорт (латинська назва)',
                icon: Icons.eco_outlined,
              ),
              CustomField(
                controller: qty,
                label: 'Кількість (шт.)',
                icon: Icons.numbers,
              ),
              CustomField(
                controller: date,
                label: 'Дата посадки',
                icon: Icons.calendar_today,
              ),
              CustomField(
                controller: plot,
                label: 'Ділянка (Теплиця, Клумба)',
                icon: Icons.grid_view,
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: () {
                  if (name.text.trim().isEmpty) return;
                  final matchingPlots = garden.plots.where(
                    (item) =>
                        item['name']!.toLowerCase() ==
                        plot.text.trim().toLowerCase(),
                  );
                  if (plot.text.trim().isNotEmpty && matchingPlots.isEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Вкажіть назву наявної ділянки'),
                      ),
                    );
                    return;
                  }
                  final values = {
                    'name': name.text.trim(),
                    'species': species.text.trim(),
                    'qty': qty.text.trim(),
                    'date': date.text.trim(),
                    'plot': matchingPlots.isEmpty
                        ? ''
                        : matchingPlots.first['name']!,
                  };
                  if (plant == null) {
                    garden.addPlant(values);
                  } else {
                    garden.updatePlant(plant, values);
                  }
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Рослину успішно додано!')),
                  );
                },
                icon: const Icon(Icons.check),
                label: const Text('Зберегти рослину'),
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size.fromHeight(50),
                  backgroundColor: Colors.green.shade700,
                  foregroundColor: Colors.white,
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final garden = context.watch<GardenState>();
    final plants = garden.plants
        .where(
          (plant) => plant.values.any(
            (value) => value.toLowerCase().contains(garden.query.toLowerCase()),
          ),
        )
        .toList();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Мої рослини'),
        actions: [
          IconButton(
            icon: const Icon(Icons.search),
            onPressed: () {
              showDialog(
                context: context,
                builder: (dialogContext) => AlertDialog(
                  title: const Text('Пошук рослин'),
                  content: TextField(
                    controller: TextEditingController(text: garden.query),
                    onChanged: garden.setQuery,
                    decoration: const InputDecoration(
                      labelText: 'Назва, вид або ділянка',
                    ),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () {
                        garden.setQuery('');
                        Navigator.pop(dialogContext);
                      },
                      child: const Text('Очистити'),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(dialogContext),
                      child: const Text('Готово'),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
      body: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: plants.length,
        itemBuilder: (context, index) {
          final plant = plants[index];
          return Card(
            elevation: 0,
            margin: const EdgeInsets.only(bottom: 12),
            shape: RoundedRectangleBorder(
              side: BorderSide(color: Colors.grey.shade300),
              borderRadius: BorderRadius.circular(16),
            ),
            child: ListTile(
              contentPadding: const EdgeInsets.all(10),
              leading: Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(
                  color: Colors.green.shade100,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.local_florist,
                  color: Colors.green,
                  size: 30,
                ),
              ),
              title: Text(
                plant['name']!,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
              subtitle: Text(
                '${plant['species']!}\n${plant['plot']!} • ${plant['qty']!} шт.',
              ),
              isThreeLine: true,
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => PlantDetailsScreen(
                    plant: plant,
                    onEdit: () => showPlantDialog(context, plant),
                  ),
                ),
              ),
            ),
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showPlantDialog(context),
        icon: const Icon(Icons.add),
        label: const Text('Додати рослину'),
      ),
    );
  }
}
