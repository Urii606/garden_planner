import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:garden_planner/core/providers/garden_state.dart';
import 'package:garden_planner/core/widgets/task_actions.dart';
import 'package:garden_planner/screens/plant_details_screen.dart';
import 'package:garden_planner/screens/plots_screen.dart';
import 'package:garden_planner/screens/task_details_screen.dart';

import 'support/memory_garden_storage.dart';

void main() {
  late GardenState garden;
  setUp(() => garden = GardenState(storage: MemoryGardenStorage()));
  tearDown(() => garden.dispose());

  Future<void> open(WidgetTester tester, Widget screen) async {
    await tester.pumpWidget(
      ChangeNotifierProvider<GardenState>.value(
        value: garden,
        child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => screen),
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
  }

  Future<void> checkConfirmation(
    WidgetTester tester,
    Future<void> Function() request,
    bool Function() exists,
  ) async {
    await request();
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(exists(), isTrue);
    await tester.tap(find.text('Скасувати'));
    await tester.pumpAndSettle();
    expect(exists(), isTrue);
    await request();
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Видалити'));
    await tester.pumpAndSettle();
    expect(exists(), isFalse);
    expect(tester.takeException(), isNull);
  }

  Future<void> requestFromMenu(WidgetTester tester) async {
    await tester.tap(find.byType(PopupMenuButton<String>).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Видалити'));
  }

  testWidgets('Task menu waits for confirmation and honors cancellation', (
    tester,
  ) async {
    final task = garden.tasks.first;
    await open(tester, Scaffold(body: TaskActions(task: task)));
    await checkConfirmation(
      tester,
      () => requestFromMenu(tester),
      () => garden.tasks.contains(task),
    );
  });

  testWidgets('Task detail deletion waits for confirmation', (tester) async {
    final task = garden.tasks.first;
    await open(tester, TaskDetailsScreen(task: task));
    await checkConfirmation(tester, () async {
      await tester.ensureVisible(find.text('Видалити завдання'));
      await tester.tap(find.text('Видалити завдання'));
    }, () => garden.tasks.contains(task));
  });

  testWidgets(
    'Plant deletion and its task cascade both wait for confirmation',
    (tester) async {
      final plant = garden.plants.first;
      final task = garden.tasks.first;
      await open(tester, PlantDetailsScreen(plant: plant, onEdit: () {}));
      await checkConfirmation(tester, () async {
        await tester.tap(find.byIcon(Icons.delete_outline));
      }, () => garden.plants.contains(plant) && garden.tasks.contains(task));
      expect(garden.plants.contains(plant), isFalse);
      expect(garden.tasks.contains(task), isFalse);
    },
  );

  testWidgets('Plot deletion and unlinking plants both wait for confirmation', (
    tester,
  ) async {
    final plot = garden.plots.first;
    final plant = garden.plants.first;
    await open(tester, const PlotsScreen());
    await checkConfirmation(
      tester,
      () => requestFromMenu(tester),
      () => garden.plots.contains(plot) && plant['plot'] == plot['name'],
    );
    expect(garden.plots.contains(plot), isFalse);
    expect(plant['plot'], isEmpty);
  });
}
