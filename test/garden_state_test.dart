import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:garden_planner/core/garden_dates.dart';
import 'package:garden_planner/core/providers/garden_state.dart';

import 'support/memory_garden_storage.dart';

void main() {
  late MemoryGardenStorage storage;
  late GardenState garden;
  final today = DateTime(2026, 12, 31, 23, 59);
  setUp(() {
    storage = MemoryGardenStorage();
    garden = GardenState(storage: storage, now: () => today);
  });
  tearDown(() async {
    await garden.flush();
    garden.dispose();
  });

  Map<String, dynamic> taskFor(Map<String, String> plant, {String? title}) => {
    'title': title ?? 'Полив · ${plant['name']}',
    'place': GardenState.plantPlace(plant),
    'type': 'Полив',
    'deadline': '31.12.2026',
    'icon': Icons.water_drop,
    'done': false,
    'plant': plant,
  };

  test('restores garden data, task links and separate accounts', () async {
    await garden.loadForUser('first');
    garden.addTask(taskFor(garden.plants.first, title: 'Окремий полив'));
    garden.addPlot({'name': 'Нова', 'desc': ''});
    await garden.loadForUser('second');
    expect(garden.plots.any((p) => p['name'] == 'Нова'), isFalse);
    await garden.loadForUser('first');
    expect(garden.plots.any((p) => p['name'] == 'Нова'), isTrue);
    final task = garden.tasks.last;
    expect(identical(task['plant'], garden.plants.first), isTrue);
    expect(task['icon'], Icons.water_drop);
    garden.removeTask(task);
    await garden.loadForUser('first');
    expect(garden.tasks.any((t) => t['title'] == 'Окремий полив'), isFalse);
  });

  test(
    'plant and plot changes refresh task links while preserving custom titles',
    () async {
      await garden.loadForUser('first');
      final plant = garden.plants.first;
      garden.addTask(taskFor(plant, title: 'Мій особливий полив'));
      garden.updatePlant(plant, {'name': 'Нові томати'});
      expect(garden.tasks.first['title'], 'Полив · Нові томати');
      expect(garden.tasks.first['place'], 'Нові томати · Теплиця');
      expect(garden.tasks.last['title'], 'Мій особливий полив');
      garden.updatePlot(garden.plots.first, {'name': 'Нова теплиця'});
      expect(garden.tasks.first['place'], 'Нові томати · Нова теплиця');
      await garden.loadForUser('first');
      expect(garden.tasks.first['place'], 'Нові томати · Нова теплиця');
      expect(
        identical(garden.tasks.first['plant'], garden.plants.first),
        isTrue,
      );
      garden.removePlot(garden.plots.first);
      expect(garden.tasks.first['place'], 'Нові томати');
    },
  );

  test(
    'removing a plant removes its tasks and preserves other links after reload',
    () async {
      await garden.loadForUser('first');
      final removed = garden.plants.first;
      garden.addTask(taskFor(removed));
      garden.removePlant(removed);
      expect(garden.tasks.length, 2);
      expect(
        garden.tasks.any((task) => identical(task['plant'], removed)),
        isFalse,
      );
      await garden.loadForUser('first');
      expect(garden.tasks.length, 2);
      expect(
        identical(garden.tasks.first['plant'], garden.plants.first),
        isTrue,
      );
      expect(garden.tasks.first['type'], 'Обрізка');
    },
  );

  test('today filtering checks the full date and keeps legacy undated tasks accessible', () {
    garden.addTask({...taskFor(garden.plants.first), 'deadline': '01.01.2027'});
    garden.tasks.add({
      'title': 'Старе завдання',
      'deadline': '',
      'done': false,
    });
    expect(garden.tasksForDay(today).length, 3);
    expect(garden.tasksForDay(DateTime(2027, 1, 1)).length, 1);
    expect(garden.tasksForDay(DateTime(2025, 12, 31)), isEmpty);
    expect(garden.tasks.length, 5);
  });

  test('invalid data never changes the model', () {
    final count = garden.plants.length;
    for (final qty in ['', '-1', '0', '1.5', 'abc']) {
      expect(
        () => garden.addPlant({'name': 'Рослина', 'qty': qty, 'date': ''}),
        throwsArgumentError,
      );
    }
    expect(
      () => garden.updatePlant(garden.plants.first, {'date': '31.02.2026'}),
      throwsArgumentError,
    );
    expect(garden.plants.length, count);
    final tasks = garden.tasks.length;
    expect(
      () => garden.addTask({
        ...taskFor(garden.plants.first),
        'deadline': 'завтра',
      }),
      throwsArgumentError,
    );
    expect(
      () => garden.addTask({...taskFor(garden.plants.first), 'deadline': ''}),
      throwsArgumentError,
    );
    expect(garden.tasks.length, tasks);
  });

  test(
    'sorting and search never reorder the stored plants or lose task links',
    () async {
      await garden.loadForUser('first');
      final original = List.of(garden.plants);
      garden.setPlantSort(PlantSort.quantityDescending);
      expect(garden.filteredPlants.map((p) => p['qty']).toList(), [
        '12',
        '8',
        '6',
      ]);
      garden.setQuery('лаванда');
      expect(garden.filteredPlants.single['qty'], '6');
      expect(garden.plants, original);
      expect(
        identical(garden.tasks.first['plant'], garden.plants.first),
        isTrue,
      );
      garden.setQuery('');
      garden.updatePlant(garden.plants.last, {'date': '01.12.2026'});
      garden.setPlantSort(PlantSort.newestFirst);
      expect(garden.filteredPlants.first, garden.plants.last);
    },
  );

  test('valid dates are persisted in one canonical format', () async {
    await garden.loadForUser('first');
    garden.updatePlant(garden.plants.first, {
      'qty': '002',
      'date': '29.02.2024',
    });
    expect(garden.plants.first['qty'], '2');
    expect(garden.plants.first['date'], '2024-02-29');
    garden.addTask(taskFor(garden.plants.first));
    await garden.loadForUser('first');
    expect(garden.tasks.last['deadline'], '2026-12-31');
    expect(GardenDates.display(garden.plants.first['date']), '29.02.2024');
  });

  test('an explicitly unlinked task stays unlinked after reloading', () async {
    await garden.loadForUser('first');
    final task = garden.tasks.first;
    final place = task['place'];
    garden.updateTask(task, {'plant': null, 'place': place});
    await garden.loadForUser('first');
    expect(garden.tasks.first['plant'], isNull);
    expect(garden.tasks.first['place'], place);
  });

  test(
    'legacy records restore plant links and normalize their deadlines',
    () async {
      storage.data['legacy'] = jsonEncode({
        'plots': garden.plots,
        'plants': garden.plants,
        'tasks': [
          {
            'title': 'Старий полив',
            'place': GardenState.plantPlace(garden.plants.first),
            'type': 'Полив',
            'deadline': '31.12.2026',
            'plantIndex': -1,
            'iconType': 'water',
            'done': false,
          },
        ],
      });
      await garden.loadForUser('legacy');
      expect(
        identical(garden.tasks.single['plant'], garden.plants.first),
        isTrue,
      );
      expect(garden.tasks.single['deadline'], '2026-12-31');
      garden.updatePlant(garden.plants.first, {'name': 'Нові томати'});
      expect(garden.tasks.single['place'], 'Нові томати · Теплиця');
    },
  );
}
