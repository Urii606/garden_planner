import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/providers/garden_state.dart';
import '../core/widgets/garden_status.dart';
import '../core/widgets/record_forms.dart';
import '../core/widgets/plant_photo.dart';
import 'plant_details_screen.dart';

class PlantsScreen extends StatelessWidget {
  const PlantsScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final garden = context.watch<GardenState>();
    final plants = garden.filteredPlants;
    return Scaffold(
      appBar: AppBar(title: const Text('Мої рослини')),
      body: Column(
        children: [
          const GardenStatus(),
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextFormField(
              initialValue: garden.query,
              onChanged: garden.setQuery,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                labelText: 'Назва, вид або ділянка',
                border: OutlineInputBorder(),
              ),
            ),
          ),
          Expanded(
            child: plants.isEmpty && !garden.isLoading
                ? Center(
                    child: Text(
                      garden.query.isEmpty
                          ? 'Рослин ще немає. Додайте першу.'
                          : 'Нічого не знайдено',
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 90),
                    itemCount: plants.length,
                    itemBuilder: (context, index) {
                      final plant = plants[index];
                      return Card(
                        margin: const EdgeInsets.only(bottom: 12),
                        child: ListTile(
                          leading: SizedBox(
                            width: 54,
                            height: 54,
                            child: PlantPhoto(
                              plant: plant,
                              placeholder: const Icon(
                                Icons.local_florist,
                                color: Colors.green,
                                size: 36,
                              ),
                            ),
                          ),
                          title: Text(
                            plant.name,
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          subtitle: Text(
                            '${plant.species}\n${garden.plotName(plant.plotId)} • ${plant.quantity} шт.',
                          ),
                          isThreeLine: true,
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) =>
                                  PlantDetailsScreen(plantId: plant.id),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: garden.isBusy ? null : () => showPlantForm(context),
        icon: const Icon(Icons.add),
        label: const Text('Додати рослину'),
      ),
    );
  }
}
