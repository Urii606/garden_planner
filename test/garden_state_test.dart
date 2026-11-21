import 'dart:async';
import 'dart:convert';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:garden_planner/core/models/garden_task.dart';
import 'package:garden_planner/core/models/plant.dart';
import 'package:garden_planner/core/models/plot.dart';
import 'package:garden_planner/core/providers/garden_state.dart';
import 'package:garden_planner/core/repositories/garden_task_repository.dart';
import 'package:garden_planner/core/repositories/plant_repository.dart';
import 'package:garden_planner/core/repositories/plot_repository.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'support/delayed_firestore.dart';
import 'support/memory_garden_storage.dart';
import 'support/test_firestore.dart';

Future<void> flushEvents() async {
  for (var i = 0; i < 20; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

Future<void> seedGarden(FakeFirebaseFirestore db, String uid) async {
  await PlotRepository(db, uid).create(Plot(id: 'plot', name: '$uid plot'));
  await PlantRepository(db, uid).create(
    Plant(id: 'plant', name: '$uid plant', species: 'Cherry', plotId: 'plot'),
  );
  await GardenTaskRepository(db, uid).create(
    GardenTask(
      id: 'task',
      title: '$uid task',
      type: 'Care',
      plantId: 'plant',
      dueAt: DateTime(2026, 11, 21, 10),
    ),
  );
}

class DelayedMemoryStorage extends MemoryGardenStorage {
  final loads = <String, Completer<Map<String, dynamic>?>>{};

  @override
  Future<Map<String, dynamic>?> load(String userId) =>
      loads[userId]?.future ?? super.load(userId);
}

void main() {
  setUpAll(() => initializeDateFormatting('uk'));
  late FakeFirebaseFirestore db;
  late MemoryGardenStorage storage;
  late GardenState garden;

  setUp(() {
    db = TestFirestore();
    storage = MemoryGardenStorage();
    garden = GardenState(firestore: db, storage: storage);
    addTearDown(garden.dispose);
  });

  test(
    'loads typed data and live changes, and clears all user state',
    () async {
      await seedGarden(db, 'first');
      await garden.loadForUser('first');
      await flushEvents();
      expect(garden.userId, 'first');
      expect(garden.isLoading, isFalse);
      expect(garden.error, isNull);
      expect(garden.plots.single.name, 'first plot');
      expect(garden.plants.single.name, 'first plant');
      expect(garden.tasks.single.title, 'first task');
      expect(garden.plotName('plot'), 'first plot');
      expect(garden.taskPlace(garden.tasks.single), 'first plant · first plot');
      garden.setQuery('CHERRY');
      expect(garden.filteredPlants, hasLength(1));
      garden.setQuery('unknown');
      expect(garden.filteredPlants, isEmpty);
      await garden.addPlant(const Plant(id: 'new', name: 'Basil'));
      await flushEvents();
      expect(garden.plants, hasLength(2));
      expect(() => garden.plots.clear(), throwsUnsupportedError);
      expect(() => garden.plants.clear(), throwsUnsupportedError);
      expect(() => garden.tasks.clear(), throwsUnsupportedError);
      final clearing = garden.clearUser();
      expect(garden.userId, isNull);
      expect(garden.plots, isEmpty);
      expect(garden.plants, isEmpty);
      expect(garden.tasks, isEmpty);
      expect(garden.query, '');
      expect(garden.isLoading, isFalse);
      expect(garden.isBusy, isFalse);
      expect(garden.error, isNull);
      expect(garden.migrationPlan, isNull);
      expect(garden.migrationError, isNull);
      await clearing;
      await PlotRepository(
        db,
        'first',
      ).create(const Plot(id: 'late', name: 'Late'));
      await flushEvents();
      expect(garden.plots, isEmpty);
      await expectLater(
        garden.addPlot(const Plot(id: 'blocked', name: 'Blocked')),
        throwsStateError,
      );
      expect(await PlotRepository(db, 'first').getById('blocked'), isNull);
      expect(storage.saveCalls, 0);
    },
  );

  test('switching users clears old data and subscriptions and can reload either owner', () async {
    await seedGarden(db, 'first');
    await seedGarden(db, 'second');
    await garden.loadForUser('first');
    await flushEvents();
    garden.setQuery('first');
    final switching = garden.loadForUser('second');
    expect(garden.userId, isNull);
    expect(garden.plots, isEmpty);
    expect(garden.plants, isEmpty);
    expect(garden.tasks, isEmpty);
    await switching;
    await flushEvents();
    expect(garden.query, '');
    expect(garden.userId, 'second');
    expect(garden.plots.single.name, 'second plot');
    expect(garden.plants.single.name, 'second plant');
    expect(garden.tasks.single.title, 'second task');
    await PlantRepository(
      db,
      'first',
    ).patch('plant', {'name': 'Old account update'});
    await flushEvents();
    expect(garden.plants.single.name, 'second plant');
    await garden.loadForUser('first');
    await flushEvents();
    expect(garden.plants.single.name, 'Old account update');
  });

  test(
    'delayed cancellation and old stream events cannot overwrite a newer user',
    () async {
      await seedGarden(db, 'first');
      await seedGarden(db, 'third');
      final delayed = DelayedFirestore(db);
      final gate = Completer<void>();
      delayed.cancellationGates['first'] = gate;
      final state = GardenState(firestore: delayed, storage: storage);
      addTearDown(() {
        if (!gate.isCompleted) gate.complete();
        state.dispose();
      });
      await state.loadForUser('first');
      await flushEvents();
      expect(state.plants.single.name, 'first plant');
      final supersededLoad = state.loadForUser('second');
      expect(state.userId, isNull);
      expect(state.plants, isEmpty);
      await state.loadForUser('third');
      await flushEvents();
      await PlotRepository(db, 'first').patch('plot', {'name': 'Stale plot'});
      await PlantRepository(
        db,
        'first',
      ).patch('plant', {'name': 'Stale plant'});
      await GardenTaskRepository(
        db,
        'first',
      ).patch('task', {'title': 'Stale task'});
      await flushEvents();
      expect(state.userId, 'third');
      expect(state.plots.single.name, 'third plot');
      expect(state.plants.single.name, 'third plant');
      expect(state.tasks.single.title, 'third task');
      expect(state.error, isNull);
      gate.complete();
      await supersededLoad;
      await flushEvents();
      expect(state.userId, 'third');
      expect(state.isLoading, isFalse);
      expect(state.plants.single.name, 'third plant');
    },
  );

  test(
    'late local migration check cannot leak its plan across a user switch',
    () async {
      final delayed = DelayedMemoryStorage();
      final pending = Completer<Map<String, dynamic>?>();
      delayed.loads['first'] = pending;
      final state = GardenState(firestore: db, storage: delayed);
      addTearDown(state.dispose);
      await state.loadForUser('first');
      await flushEvents();
      await state.loadForUser('second');
      await flushEvents();
      pending.complete({
        'plots': [
          {'name': 'Private first-user snapshot'},
        ],
        'plants': [],
        'tasks': [],
      });
      await flushEvents();
      expect(state.userId, 'second');
      expect(state.migrationPlan, isNull);
      expect(state.migrationError, isNull);
      expect(state.plots, isEmpty);
    },
  );

  test(
    'late migration error after dispose cannot restore errors or notify',
    () async {
      final delayed = DelayedMemoryStorage();
      final pending = Completer<Map<String, dynamic>?>();
      delayed.loads['first'] = pending;
      final state = GardenState(firestore: db, storage: delayed);
      await state.loadForUser('first');
      await flushEvents();
      state.dispose();
      pending.completeError(StateError('Old storage error'));
      await flushEvents();
      expect(state.userId, isNull);
      expect(state.migrationError, isNull);
      expect(state.plots, isEmpty);
    },
  );

  test('tasksOn filters by year, month and day, omits null dates and sorts by time', () async {
    final tasks = GardenTaskRepository(db, 'u');
    final dates = <String, DateTime?>{
      'late': DateTime(2026, 11, 21, 23, 59, 59),
      'early': DateTime(2026, 11, 21),
      'done': DateTime(2026, 11, 21, 12),
      'previous': DateTime(2026, 11, 20, 23, 59),
      'next': DateTime(2026, 11, 22),
      'other-month': DateTime(2026, 10, 21),
      'other-year': DateTime(2025, 11, 21),
      'undated': null,
    };
    for (final entry in dates.entries) {
      await tasks.create(
        GardenTask(
          id: entry.key,
          title: entry.key,
          type: 'Care',
          dueAt: entry.value,
          done: entry.key == 'done',
        ),
      );
    }
    await garden.loadForUser('u');
    await flushEvents();
    expect(garden.tasksOn(DateTime(2026, 11, 21, 16, 40)).map((t) => t.id), [
      'early',
      'done',
      'late',
    ]);
    expect(garden.tasksOn(DateTime(2026, 11, 23)), isEmpty);
    expect(garden.tasksOn(DateTime(2026, 11, 22)).single.id, 'next');
  });

  test('editing a stale task preserves a newer remote completion', () async {
    await seedGarden(db, 'u');
    await garden.loadForUser('u');
    await flushEvents();
    final stale = garden.tasks.single;
    expect(stale.done, isFalse);
    await GardenTaskRepository(db, 'u').patch(stale.id, {'done': true});
    await garden.updateTask(
      GardenTask(
        id: stale.id,
        title: 'Edited after completion',
        type: stale.type,
        plantId: stale.plantId,
        dueAt: stale.dueAt,
        done: stale.done,
        legacyData: stale.legacyData,
      ),
    );
    final saved = (await garden.taskRepository.getById(stale.id))!;
    expect(saved.toFirestore(), {
      ...stale.toFirestore(),
      'title': 'Edited after completion',
      'done': true,
    });
    await flushEvents();
    expect(garden.taskById(stale.id)!.done, isTrue);
    expect(garden.taskById(stale.id)!.title, 'Edited after completion');
  });

  test('editing a stale plant preserves newer remote photo metadata', () async {
    await seedGarden(db, 'u');
    final remote = PlantRepository(db, 'u');
    await remote.patch('plant', {
      'photoUrl': 'https://example.invalid/old.jpg',
      'photoPath': 'users/u/old.jpg',
    });
    await garden.loadForUser('u');
    await flushEvents();
    final stale = garden.plants.single;
    const newUrl = 'https://example.invalid/new.jpg';
    const newPath = 'users/u/new.jpg';
    await remote.patch(stale.id, {'photoUrl': newUrl, 'photoPath': newPath});
    await garden.updatePlant(
      Plant(
        id: stale.id,
        name: 'Edited after photo upload',
        species: stale.species,
        quantity: stale.quantity,
        plotId: stale.plotId,
        plantedAt: stale.plantedAt,
        photoUrl: stale.photoUrl,
        photoPath: stale.photoPath,
        legacyData: stale.legacyData,
      ),
    );
    final saved = (await remote.getById(stale.id))!;
    expect(saved.toFirestore(), {
      ...stale.toFirestore(),
      'name': 'Edited after photo upload',
      'photoUrl': newUrl,
      'photoPath': newPath,
    });
    await flushEvents();
    expect(garden.plantById(stale.id)!.photoUrl, newUrl);
    expect(garden.plantById(stale.id)!.photoPath, newPath);
  });

  test('migration is offered explicitly, dismissed, retried and imported without local writes', () async {
    await storage.save(
      'u',
      jsonEncode({
        'plots': [
          {'name': 'Local'},
        ],
        'plants': [],
        'tasks': [],
      }),
    );
    final original = storage.data['u'];
    await garden.loadForUser('u');
    await flushEvents();
    expect(garden.plots, isEmpty);
    expect(garden.migrationPlan?.count, 1);
    garden.dismissMigration();
    expect(garden.migrationPlan, isNull);
    await garden.retry();
    await flushEvents();
    expect(garden.migrationPlan?.count, 1);
    await garden.migrateLocalData();
    await flushEvents();
    expect(garden.plots.single.name, 'Local');
    expect(garden.migrationPlan, isNull);
    expect(garden.migrationError, isNull);
    expect(garden.isBusy, isFalse);
    expect(storage.data['u'], original);
    expect(storage.saveCalls, 1);
  });
}
