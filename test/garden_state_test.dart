import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:garden_planner/core/providers/garden_state.dart';
import 'package:garden_planner/core/repositories/garden_repository.dart';

import 'support/test_garden.dart';

void main() {
  late FakeFirebaseFirestore db;
  late GardenState garden;
  setUp(() async {
    db = FakeFirebaseFirestore();
    garden = await createTestGarden(firestore: db);
  });
  tearDown(() => garden.dispose());
  Future<void> sync() async {
    await pumpEventQueue();
  }

  test('Firestore data is restored and separated by account UID', () async {
    expect(await garden.addPlot({'name': 'Нова', 'desc': 'Опис'}), isTrue);
    await sync();
    expect(garden.plots.any((plot) => plot['name'] == 'Нова'), isTrue);
    await garden.loadForUser('second');
    expect(garden.plots, isEmpty);
    expect(garden.plants, isEmpty);
    await garden.loadForUser('first');
    expect(garden.plots.any((plot) => plot['name'] == 'Нова'), isTrue);
    expect(garden.isLoading, isFalse);
  });

  test(
    'stable IDs keep task links across renames and fresh provider instances',
    () async {
      final plant = garden.plants.first;
      final plantId = plant['id'];
      expect(await garden.updatePlant(plant, {'name': 'Нові томати'}), isTrue);
      await sync();
      expect(identical(plant, garden.plants.first), isTrue);
      expect(garden.tasks.first['title'], 'Полив · Нові томати');
      expect(
        await garden.updatePlot(garden.plots.first, {'name': 'Нова теплиця'}),
        isTrue,
      );
      await sync();
      expect(garden.tasks.first['place'], 'Нові томати · Нова теплиця');
      final fresh = GardenState(repository: GardenRepository(firestore: db));
      await fresh.loadForUser('first');
      expect(fresh.tasks.first['plantId'], plantId);
      expect(identical(fresh.tasks.first['plant'], fresh.plants.first), isTrue);
      fresh.dispose();
    },
  );

  test('deleting a plant also deletes its tasks in Firestore', () async {
    final plant = garden.plants.first;
    final id = plant['id'];
    expect(await garden.removePlant(plant), isTrue);
    await sync();
    expect(garden.tasks.length, 2);
    expect((await db.doc('users/first/plants/$id').get()).exists, isFalse);
    expect((await db.doc('users/first/tasks/task0').get()).exists, isFalse);
    await garden.loadForUser('first');
    expect(garden.plants.length, 2);
    expect(identical(garden.tasks.first['plant'], garden.plants.first), isTrue);
  });

  test('deleting a plot detaches plants and refreshes task places', () async {
    expect(await garden.removePlot(garden.plots.first), isTrue);
    await sync();
    expect(garden.plants.first['plot'], isEmpty);
    expect(garden.tasks.first['place'], 'Томати Чері');
    expect(
      (await db.doc('users/first/plants/plant0').get()).data()!['plotId'],
      isNull,
    );
  });

  test(
    'validation errors are shown in Provider and do not write records',
    () async {
      final count = garden.plants.length;
      for (final quantity in ['', '-1', '0', 'abc', '1.5']) {
        expect(
          await garden.addPlant({
            'name': 'Рослина',
            'qty': quantity,
            'date': '',
          }),
          isFalse,
        );
      }
      expect(garden.operationError, isNotNull);
      expect(garden.isSaving, isFalse);
      expect(garden.plants.length, count);
      expect(
        await garden.updatePlant(garden.plants.first, {'date': '31.02.2026'}),
        isFalse,
      );
      expect((await db.collection('users/first/plants').get()).size, count);
    },
  );

  test('photo URL, date and quantity are saved as model fields', () async {
    final plant = garden.plants.first;
    expect(
      await garden.updatePlant(plant, {'date': '29.02.2024', 'qty': '002'}),
      isTrue,
    );
    await sync();
    expect(
      await garden.updatePlantPhoto(
        plant,
        'https://example.com/photo.jpg',
        null,
      ),
      isTrue,
    );
    await sync();
    final data = (await db.doc('users/first/plants/plant0').get()).data()!;
    expect(data['quantity'], 2);
    expect((data['plantedAt'] as Timestamp).toDate(), DateTime(2024, 2, 29));
    expect(data['photoUrl'], 'https://example.com/photo.jpg');
  });

  test('today keeps completed tasks so they can be reopened', () async {
    final day = DateTime(2026, 12, 31);
    expect(garden.tasksForDay(day).length, 3);
    expect(await garden.toggleTask(garden.tasks.first, true), isTrue);
    await sync();
    final today = garden.tasksForDay(day);
    expect(today.length, 3);
    final completed = today.singleWhere((task) => task['done'] == true);
    expect(await garden.toggleTask(completed, false), isTrue);
    await sync();
    expect(garden.tasksForDay(day).every((task) => task['done'] == false), isTrue);
    expect(garden.tasksForDay(DateTime(2027, 1, 1)), isEmpty);
  });

  test(
    'sorting changes the view without breaking document IDs or task references',
    () {
      final ids = garden.plants.map((plant) => plant['id']).toList();
      garden.setPlantSort(PlantSort.quantityDescending);
      expect(garden.filteredPlants.map((plant) => plant['qty']).toList(), [
        '12',
        '8',
        '6',
      ]);
      garden.setQuery('лаванда');
      expect(garden.filteredPlants.single['id'], 'plant1');
      expect(garden.plants.map((plant) => plant['id']).toList(), ids);
      expect(
        identical(garden.tasks.first['plant'], garden.plants.first),
        isTrue,
      );
    },
  );
}
