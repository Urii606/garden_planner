import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:garden_planner/core/models/garden_task.dart';
import 'package:garden_planner/core/models/plant.dart';
import 'package:garden_planner/core/models/plot.dart';

void main() {
  test('plot roundtrip preserves document ID, description and legacy data', () {
    const plot = Plot(
      id: 'plot-42',
      name: 'North',
      description: 'Sunny',
      legacyData: {'desc': 'Original', 'extra': 7},
    );
    final data = plot.toFirestore();
    expect(data, isNot(contains('id')));
    final restored = Plot.fromFirestore(plot.id, data);
    expect(restored.id, plot.id);
    expect(restored.name, plot.name);
    expect(restored.description, plot.description);
    expect(restored.legacyData, plot.legacyData);
    expect(restored.toFirestore(), data);
    final minimal = Plot.fromFirestore('minimal', {'name': 'Empty'});
    expect(minimal.description, '');
    expect(minimal.legacyData, isNull);
    expect(minimal.toFirestore(), isNot(contains('legacyData')));
  });

  test(
    'plant roundtrip uses Timestamp and preserves relationships and photo',
    () {
      final date = DateTime.utc(2026, 4, 12, 9, 30, 10, 123, 456);
      final plant = Plant(
        id: 'plant-7',
        name: 'Tomato',
        species: 'Cherry',
        quantity: 12,
        plotId: 'plot-42',
        plantedAt: date,
        photoUrl: 'https://example.invalid/photo.jpg',
        photoPath: 'users/u/plants/p',
        legacyData: const {'date': '12.04.2026'},
      );
      final data = plant.toFirestore();
      expect(data['plantedAt'], isA<Timestamp>());
      expect((data['plantedAt'] as Timestamp).toDate().toUtc(), date);
      expect(data, isNot(contains('id')));
      final restored = Plant.fromFirestore(plant.id, data);
      expect(restored.id, plant.id);
      expect(restored.plantedAt!.toUtc(), date);
      expect(restored.toFirestore(), data);
    },
  );

  test('plant nullable fields survive roundtrip and absent fields default', () {
    const plant = Plant(id: 'p', name: 'Seedling');
    final data = plant.toFirestore();
    for (final key in ['plotId', 'plantedAt', 'photoUrl', 'photoPath']) {
      expect(data, containsPair(key, null));
    }
    final restored = Plant.fromFirestore('p', data);
    expect(restored.toFirestore(), data);
    expect(restored.legacyData, isNull);
    final minimal = Plant.fromFirestore('p', {'name': 'Seedling'});
    expect(minimal.species, '');
    expect(minimal.quantity, 1);
    expect(minimal.plotId, isNull);
    expect(minimal.plantedAt, isNull);
    expect(minimal.photoUrl, isNull);
    expect(minimal.photoPath, isNull);
  });

  test('task roundtrip uses Timestamp and preserves done and legacy data', () {
    final date = DateTime.utc(2026, 5, 1, 18, 45);
    final task = GardenTask(
      id: 'task-9',
      title: 'Water',
      type: 'Watering',
      plantId: 'plant-7',
      dueAt: date,
      done: true,
      legacyData: const {'deadline': '01.05.2026', 'place': 'North'},
    );
    final data = task.toFirestore();
    expect(data['dueAt'], isA<Timestamp>());
    expect(data, isNot(contains('id')));
    final restored = GardenTask.fromFirestore(task.id, data);
    expect(restored.id, task.id);
    expect(restored.dueAt!.toUtc(), date);
    expect(restored.toFirestore(), data);
  });

  test(
    'task nullable fields survive roundtrip and missing done defaults false',
    () {
      const task = GardenTask(id: 't', title: 'Inspect', type: 'Care');
      final data = task.toFirestore();
      expect(data, containsPair('plantId', null));
      expect(data, containsPair('dueAt', null));
      expect(GardenTask.fromFirestore('t', data).toFirestore(), data);
      final minimal = GardenTask.fromFirestore('t', {
        'title': 'Inspect',
        'type': 'Care',
      });
      expect(minimal.done, isFalse);
      expect(minimal.dueAt, isNull);
      expect(minimal.plantId, isNull);
      expect(minimal.legacyData, isNull);
    },
  );
}
