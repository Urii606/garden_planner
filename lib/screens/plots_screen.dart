import 'package:flutter/material.dart';

import '../core/widgets/custom_field.dart';

import 'package:provider/provider.dart';

import '../core/providers/garden_state.dart';
import 'plot_details_screen.dart';
import '../core/widgets/confirm_deletion_dialog.dart';

class PlotsScreen extends StatelessWidget {
  const PlotsScreen({super.key});

  void _showAddPlotDialog(BuildContext context, [Map<String, String>? plot]) {
    final name = TextEditingController(text: plot?['name']);
    final desc = TextEditingController(text: plot?['desc']);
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
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              plot == null ? 'Створити нову ділянку' : 'Редагувати ділянку',
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            CustomField(
              controller: name,
              label: 'Назва ділянки (напр. Теплиця)',
              icon: Icons.grid_view,
            ),
            CustomField(
              controller: desc,
              label: 'Опис / розмір (напр. 3x6м)',
              icon: Icons.description_outlined,
            ),
            const SizedBox(height: 16),
            if (context.watch<GardenState>().isSaving)
              const LinearProgressIndicator(),
            if (context.watch<GardenState>().operationError != null)
              Text(
                garden.operationError!,
                style: const TextStyle(color: Colors.red),
              ),
            ElevatedButton(
              onPressed: context.watch<GardenState>().isSaving
                  ? null
                  : () async {
                      if (name.text.trim().isEmpty) return;
                      if (garden.plots.any(
                        (other) =>
                            !identical(other, plot) &&
                            other['name']!.toLowerCase() ==
                                name.text.trim().toLowerCase(),
                      )) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Ділянка з такою назвою вже існує'),
                          ),
                        );
                        return;
                      }
                      final values = {
                        'name': name.text.trim(),
                        'desc': desc.text.trim(),
                      };
                      final saved = plot == null
                          ? await garden.addPlot(values)
                          : await garden.updatePlot(plot, values);
                      if (!saved || !context.mounted) return;
                      Navigator.pop(context);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            plot == null
                                ? 'Ділянку створено'
                                : 'Зміни ділянки збережено',
                          ),
                        ),
                      );
                    },
              style: ElevatedButton.styleFrom(
                minimumSize: const Size.fromHeight(50),
                backgroundColor: Colors.green.shade700,
                foregroundColor: Colors.white,
              ),
              child: const Text('Зберегти ділянку'),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final garden = context.watch<GardenState>();
    final plots = garden.plots;
    return Scaffold(
      appBar: AppBar(title: const Text('Садові ділянки')),
      body: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: plots.length,
        itemBuilder: (context, index) {
          final plot = plots[index];
          return Card(
            elevation: 0,
            margin: const EdgeInsets.only(bottom: 12),
            shape: RoundedRectangleBorder(
              side: BorderSide(color: Colors.grey.shade300),
              borderRadius: BorderRadius.circular(16),
            ),
            child: ListTile(
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => PlotDetailsScreen(plot: plot),
                ),
              ),
              contentPadding: const EdgeInsets.all(12),
              leading: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.green.shade100,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.grid_view, color: Colors.green),
              ),
              title: Text(
                plot['name']!,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
              subtitle: Text(plot['desc']!),
              trailing: PopupMenuButton<String>(
                onSelected: (value) async {
                  if (value == 'Редагувати') {
                    _showAddPlotDialog(context, plot);
                  } else {
                    final confirmed = await confirmDeletion(
                      context,
                      title: 'Видалити ділянку?',
                      message:
                          'Видалити «${plot['name']}»? Рослини залишаться без ділянки. Цю дію неможливо скасувати.',
                    );
                    if (confirmed && context.mounted) {
                      await garden.removePlot(plot);
                    }
                  }
                },
                itemBuilder: (context) => [
                  const PopupMenuItem(
                    value: 'Редагувати',
                    child: Text('Редагувати'),
                  ),
                  const PopupMenuItem(
                    value: 'Видалити',
                    child: Text(
                      'Видалити',
                      style: TextStyle(color: Colors.red),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showAddPlotDialog(context),
        icon: const Icon(Icons.add),
        label: const Text('Додати ділянку'),
      ),
    );
  }
}
