import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:garden_planner/core/models/garden_task.dart';
import 'package:garden_planner/core/models/plant.dart';
import 'package:garden_planner/core/models/plot.dart';
import 'package:garden_planner/core/providers/garden_state.dart';
import 'package:garden_planner/core/widgets/record_forms.dart';
import 'package:garden_planner/core/widgets/task_actions.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';

import 'support/memory_garden_storage.dart';
import 'support/test_firestore.dart';

Widget testApp(GardenState garden, Widget child) =>
    ChangeNotifierProvider.value(
      value: garden,
      child: MaterialApp(home: Scaffold(body: child)),
    );

Finder field(String label) => find.byWidgetPredicate(
  (widget) => widget is TextField && widget.decoration?.labelText == label,
);

void main() {
  setUpAll(() => initializeDateFormatting('uk'));
  late TestFirestore db;
  late GardenState garden;

  setUp(() {
    db = TestFirestore();
    garden = GardenState(firestore: db, storage: MemoryGardenStorage());
    addTearDown(garden.dispose);
  });

  Future<void> seedTask() async {
    await garden.loadForUser('u');
    await garden.addPlot(const Plot(id: 'plot', name: 'North'));
    await garden.addPlant(
      const Plant(id: 'plant', name: 'Tomato', plotId: 'plot'),
    );
    await garden.addTask(
      GardenTask(
        id: 'task',
        title: 'Water tomatoes',
        type: 'Полив',
        plantId: 'plant',
        dueAt: DateTime(2026, 4, 12),
        done: true,
      ),
    );
  }

  testWidgets(
    'task tile shows linked plant, plot, formatted date and completion',
    (tester) async {
      await seedTask();
      await tester.pumpWidget(
        testApp(
          garden,
          Consumer<GardenState>(
            builder: (_, state, _) => Column(
              children: state.tasks
                  .map((task) => GardenTaskTile(task: task))
                  .toList(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Water tomatoes'), findsOneWidget);
      expect(find.text('Tomato · North\n12.04.2026'), findsOneWidget);
      expect(find.byIcon(Icons.water_drop), findsOneWidget);
      expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, isTrue);
      expect(
        tester.widget<Text>(find.text('Water tomatoes')).style?.decoration,
        TextDecoration.lineThrough,
      );
      await tester.tap(find.byType(Checkbox));
      await tester.pumpAndSettle();
      expect((await garden.taskRepository.getById('task'))!.done, isFalse);
      expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, isFalse);
      expect(
        tester.widget<Text>(find.text('Water tomatoes')).style?.decoration,
        isNull,
      );
    },
  );

  testWidgets(
    'unlinked legacy task shows original place and invalid deadline',
    (tester) async {
      const task = GardenTask(
        id: 'legacy',
        title: 'Inspect',
        type: 'Care',
        legacyData: {'place': 'Old greenhouse', 'deadline': 'after the rain'},
      );
      await tester.pumpWidget(
        testApp(garden, const GardenTaskTile(task: task)),
      );
      expect(find.text('Inspect'), findsOneWidget);
      expect(
        find.text('Old greenhouse\nНе вказано (after the rain)'),
        findsOneWidget,
      );
      expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, isFalse);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('task menu deletes the task and keeps its plant', (tester) async {
    await seedTask();
    await tester.pumpWidget(
      testApp(
        garden,
        Consumer<GardenState>(
          builder: (_, state, _) => Column(
            children: state.tasks
                .map((task) => GardenTaskTile(task: task))
                .toList(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Видалити'));
    await tester.pumpAndSettle();
    expect(await garden.taskRepository.getById('task'), isNull);
    expect(await garden.plantRepository.getById('plant'), isNotNull);
    expect(find.text('Water tomatoes'), findsNothing);
    expect(find.text('Завдання видалено'), findsOneWidget);
  });

  testWidgets('plot form requires a name and saves a typed plot', (
    tester,
  ) async {
    await garden.loadForUser('u');
    await tester.pumpWidget(
      testApp(
        garden,
        Builder(
          builder: (context) => TextButton(
            onPressed: () => showPlotForm(context),
            child: const Text('Open plot form'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open plot form'));
    await tester.pumpAndSettle();
    expect(find.text('Додати ділянку'), findsOneWidget);
    await tester.tap(find.text('Зберегти'));
    await tester.pumpAndSettle();
    expect(find.text('Заповніть поле'), findsOneWidget);
    expect(await garden.plotRepository.getAll(), isEmpty);
    await tester.enterText(field('Назва'), '  Kitchen garden  ');
    await tester.enterText(field('Опис / розмір'), '  Sunny  ');
    await tester.tap(find.text('Зберегти'));
    await tester.pumpAndSettle();
    final plot = (await garden.plotRepository.getAll()).single;
    expect(plot.name, 'Kitchen garden');
    expect(plot.description, 'Sunny');
    expect(plot.id, isNotEmpty);
    expect(find.text('Додати ділянку'), findsNothing);
    expect(find.text('Зміни збережено у хмарі'), findsOneWidget);
  });

  testWidgets('editing an undated task keeps it undated after saving', (
    tester,
  ) async {
    await garden.loadForUser('u');
    const task = GardenTask(
      id: 'undated',
      title: 'Inspect later',
      type: 'Догляд',
      legacyData: {'deadline': 'after the rain'},
    );
    await garden.addTask(task);
    await tester.pumpWidget(
      testApp(
        garden,
        Builder(
          builder: (context) => TextButton(
            onPressed: () => showTaskForm(context, task: task),
            child: const Text('Edit undated task'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit undated task'));
    await tester.pumpAndSettle();
    expect(find.text('Редагувати завдання'), findsOneWidget);
    expect(find.text('Не вказано'), findsOneWidget);
    await tester.enterText(field('Назва'), 'Inspect after the rain');
    await tester.ensureVisible(find.text('Зберегти'));
    await tester.tap(find.text('Зберегти'));
    await tester.pumpAndSettle();
    final saved = (await garden.taskRepository.getById(task.id))!;
    expect(saved.toFirestore(), {
      ...task.toFirestore(),
      'title': 'Inspect after the rain',
    });
    expect(saved.dueAt, isNull);
    expect(find.text('Редагувати завдання'), findsNothing);
    expect(find.text('Зміни збережено у хмарі'), findsOneWidget);
  });

  testWidgets(
    'plant form rejects negative quantity and preserves existing record',
    (tester) async {
      await seedTask();
      final plant = (await garden.plantRepository.getById('plant'))!;
      await tester.pumpWidget(
        testApp(
          garden,
          Builder(
            builder: (context) => TextButton(
              onPressed: () => showPlantForm(context, plant),
              child: const Text('Edit plant'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit plant'));
      await tester.pumpAndSettle();
      await tester.enterText(field('Кількість (шт.)'), '-1');
      await tester.ensureVisible(find.text('Зберегти'));
      await tester.tap(find.text('Зберегти'));
      await tester.pumpAndSettle();
      expect(find.text('Введіть цілу невід’ємну кількість'), findsOneWidget);
      expect(
        (await garden.plantRepository.getById('plant'))!.toFirestore(),
        plant.toFirestore(),
      );
      expect(find.text('Редагувати рослину'), findsOneWidget);
      await tester.tap(find.text('Скасувати'));
      await tester.pumpAndSettle();
      expect(find.text('Редагувати рослину'), findsNothing);
    },
  );
}
