import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:garden_planner/main.dart';
import 'package:garden_planner/screens/auth_screen.dart';
import 'package:garden_planner/core/providers/auth_state.dart';
import 'package:garden_planner/core/providers/garden_state.dart';
import 'package:garden_planner/core/widgets/plant_editor_sheet.dart';
import 'package:garden_planner/core/widgets/task_editor_sheet.dart';
import 'package:garden_planner/screens/plants_screen.dart';
import 'package:garden_planner/screens/task_details_screen.dart';

import 'support/test_garden.dart';

void main() {
  late GardenState garden;
  setUp(() async => garden = await createTestGarden());
  tearDown(() => garden.dispose());

  Widget withGarden(Widget child) => ChangeNotifierProvider<GardenState>.value(
    value: garden,
    child: MaterialApp(home: Scaffold(body: child)),
  );

  testWidgets('App smoke test uses Providers and does not contact Firebase', (
    tester,
  ) async {
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => AuthState()),
          ChangeNotifierProvider<GardenState>.value(value: garden),
        ],
        child: const GardenPlannerApp(
          navigatorObservers: [],
          home: AuthScreen(),
        ),
      ),
    );
    expect(find.text('Увійти'), findsOneWidget);
    expect(find.text('Електронна пошта'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Plant form rejects invalid numbers and calendar dates before saving',
    (tester) async {
      final count = garden.plants.length;
      await tester.pumpWidget(withGarden(const PlantEditorSheet()));
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'Нова рослина');
      await tester.enterText(fields.at(2), '-2');
      await tester.enterText(fields.at(3), '31.02.2026');
      await tester.ensureVisible(find.text('Зберегти рослину'));
      await tester.tap(find.text('Зберегти рослину'));
      await tester.pumpAndSettle();
      expect(find.text('Введіть ціле число більше нуля'), findsOneWidget);
      expect(find.textContaining('Введіть дійсну дату'), findsOneWidget);
      expect(garden.plants.length, count);
    },
  );

  testWidgets('Plant form creates valid data through Provider', (tester) async {
    await tester.pumpWidget(
      withGarden(
        Builder(
          builder: (context) => TextButton(
            onPressed: () => PlantsScreen.showPlantDialog(context),
            child: const Text('Додати'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Додати'));
    await tester.pumpAndSettle();
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Нова рослина');
    await tester.enterText(fields.at(2), '4');
    await tester.enterText(fields.at(3), '03.12.2026');
    await tester.ensureVisible(find.byType(DropdownButtonFormField<String>));
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Теплиця').last);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Зберегти рослину'));
    await tester.tap(find.text('Зберегти рослину'));
    await tester.pumpAndSettle();
    expect(garden.plants.last['date'], '2026-12-03');
    expect(garden.plants.last['qty'], '4');
    expect(garden.plants.last['plot'], 'Теплиця');
    expect(find.text('Рослину додано'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Task form requires a real deadline and saves its plant link', (
    tester,
  ) async {
    final count = garden.tasks.length;
    await tester.pumpWidget(
      withGarden(
        Builder(
          builder: (context) => TextButton(
            onPressed: () =>
                TaskEditorSheet.show(context, plant: garden.plants.first),
            child: const Text('Запланувати'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Запланувати'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Створити завдання'));
    await tester.tap(find.text('Створити завдання'));
    await tester.pumpAndSettle();
    expect(find.text('Вкажіть дату виконання'), findsOneWidget);
    expect(garden.tasks.length, count);
    await tester.enterText(find.byType(TextFormField).last, '03.12.2026');
    await tester.ensureVisible(find.text('Створити завдання'));
    await tester.tap(find.text('Створити завдання'));
    await tester.pumpAndSettle();
    expect(garden.tasks.last['deadline'], '2026-12-03');
    expect(identical(garden.tasks.last['plant'], garden.plants.first), isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Task detail view shows its data and updates completion through Provider',
    (tester) async {
      final task = garden.tasks.first;
      await tester.pumpWidget(withGarden(TaskDetailsScreen(task: task)));
      expect(find.text('Тип роботи'), findsOneWidget);
      expect(find.text('Дата виконання'), findsOneWidget);
      expect(find.text('Ще не виконано'), findsOneWidget);
      await tester.tap(find.byType(CheckboxListTile));
      await tester.pumpAndSettle();
      expect(task['done'], isTrue);
      expect(find.text('Виконано'), findsOneWidget);
    },
  );

  testWidgets('Plant list exposes sorting and updates Provider selection', (
    tester,
  ) async {
    await tester.pumpWidget(withGarden(const PlantsScreen()));
    await tester.tap(find.byTooltip('Сортувати рослини'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('За кількістю: спочатку більше'));
    await tester.pumpAndSettle();
    expect(garden.plantSort, PlantSort.quantityDescending);
    expect(garden.filteredPlants.map((plant) => plant['qty']).toList(), [
      '12',
      '8',
      '6',
    ]);
  });
}
