import 'package:flutter/material.dart';

import 'plant_details_screen.dart';
import '../core/widgets/plant_editor_sheet.dart';

import 'package:provider/provider.dart';

import '../core/providers/garden_state.dart';

class PlantsScreen extends StatelessWidget {
  const PlantsScreen({super.key});

  static Future<void> showPlantDialog(
    BuildContext context, [
    Map<String, String>? plant,
  ]) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => PlantEditorSheet(plant: plant),
    );
    if (saved == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            plant == null ? 'Рослину додано' : 'Зміни рослини збережено',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final garden = context.watch<GardenState>();
    final plants = garden.filteredPlants;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Мої рослини'),
        actions: [
          PopupMenuButton<PlantSort>(
            tooltip: 'Сортувати рослини',
            icon: const Icon(Icons.sort),
            initialValue: garden.plantSort,
            onSelected: garden.setPlantSort,
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: PlantSort.nameAscending,
                child: Text('За назвою: А–Я'),
              ),
              PopupMenuItem(
                value: PlantSort.nameDescending,
                child: Text('За назвою: Я–А'),
              ),
              PopupMenuItem(
                value: PlantSort.quantityDescending,
                child: Text('За кількістю: спочатку більше'),
              ),
              PopupMenuItem(
                value: PlantSort.newestFirst,
                child: Text('За датою посадки: спочатку нові'),
              ),
            ],
          ),
          IconButton(
            icon: const Icon(Icons.search),
            onPressed: () {
              showDialog(
                context: context,
                builder: (dialogContext) => AlertDialog(
                  title: const Text('Пошук рослин'),
                  content: TextFormField(
                    initialValue: garden.query,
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
      body: plants.isEmpty
          ? const Center(child: Text('Рослин не знайдено'))
          : ListView.builder(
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
