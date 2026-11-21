import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/providers/garden_state.dart';
import '../core/widgets/garden_status.dart';
import '../core/widgets/record_forms.dart';
import 'plot_details_screen.dart';

class PlotsScreen extends StatelessWidget {
  const PlotsScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final garden = context.watch<GardenState>();
    return Scaffold(
      appBar: AppBar(title: const Text('Садові ділянки')),
      body: Column(
        children: [
          const GardenStatus(),
          Expanded(
            child: garden.plots.isEmpty && !garden.isLoading
                ? const Center(child: Text('Ділянок ще немає. Додайте першу.'))
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
                    itemCount: garden.plots.length,
                    itemBuilder: (context, index) {
                      final plot = garden.plots[index];
                      return Card(
                        margin: const EdgeInsets.only(bottom: 12),
                        child: ListTile(
                          contentPadding: const EdgeInsets.all(12),
                          leading: const Icon(
                            Icons.grid_view,
                            color: Colors.green,
                          ),
                          title: Text(
                            plot.name,
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          subtitle: Text(plot.description),
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) =>
                                  PlotDetailsScreen(plotId: plot.id),
                            ),
                          ),
                          trailing: PopupMenuButton<String>(
                            enabled: !garden.isBusy,
                            onSelected: (value) {
                              if (value == 'edit') {
                                showPlotForm(context, plot);
                              } else {
                                performGardenAction(
                                  context,
                                  () => garden.removePlot(plot.id),
                                  success:
                                      'Ділянку видалено. Рослини збережені.',
                                );
                              }
                            },
                            itemBuilder: (_) => const [
                              PopupMenuItem(
                                value: 'edit',
                                child: Text('Редагувати'),
                              ),
                              PopupMenuItem(
                                value: 'delete',
                                child: Text('Видалити'),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: garden.isBusy ? null : () => showPlotForm(context),
        icon: const Icon(Icons.add),
        label: const Text('Додати ділянку'),
      ),
    );
  }
}
