import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/providers/garden_state.dart';
import '../core/widgets/garden_status.dart';
import 'plant_details_screen.dart';

class PlotDetailsScreen extends StatelessWidget {
  const PlotDetailsScreen({super.key, required this.plotId});
  final String plotId;
  @override
  Widget build(BuildContext context) {
    final garden = context.watch<GardenState>();
    final plot = garden.plotById(plotId);
    final plants = garden.plants.where((p) => p.plotId == plotId);
    return Scaffold(
      appBar: AppBar(title: Text(plot?.name ?? 'Ділянка недоступна')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const GardenStatus(),
          if (plot == null)
            const Text('Ділянку видалено або вона недоступна.')
          else ...[
            Text(plot.description),
            const SizedBox(height: 24),
            Text(
              'Рослини на ділянці',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            if (plants.isEmpty) const Text('На цій ділянці ще немає рослин.'),
            ...plants.map(
              (p) => Card(
                child: ListTile(
                  leading: const Icon(Icons.local_florist, color: Colors.green),
                  title: Text(p.name),
                  subtitle: Text('${p.species} • ${p.quantity} шт.'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => PlantDetailsScreen(plantId: p.id),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
