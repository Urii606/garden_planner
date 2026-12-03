import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/providers/garden_state.dart';
import 'plant_details_screen.dart';
import 'plants_screen.dart';

class PlotDetailsScreen extends StatelessWidget {
  const PlotDetailsScreen({super.key, required this.plot});

  final Map<String, String> plot;

  @override
  Widget build(BuildContext context) {
    final garden = context.watch<GardenState>();
    final plants = garden.plants
        .where((plant) => plant['plot'] == plot['name'])
        .toList();
    return Scaffold(
      appBar: AppBar(title: Text(plot['name'] ?? 'Ділянка')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            plot['desc'] ?? '',
            style: TextStyle(color: Colors.grey.shade700),
          ),
          const SizedBox(height: 24),
          const Text(
            'Рослини на ділянці',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          if (plants.isEmpty) const Text('На цій ділянці ще немає рослин.'),
          ...plants.map(
            (plant) => Card(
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
                  plant['name'] ?? '',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
                subtitle: Text('${plant['species']} • ${plant['qty']} шт.'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => PlantDetailsScreen(
                      plant: plant,
                      onEdit: () =>
                          PlantsScreen.showPlantDialog(context, plant),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
