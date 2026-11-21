import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:garden_planner/core/models/plot.dart';
import 'package:garden_planner/core/repositories/garden_migration.dart';
import 'package:garden_planner/core/repositories/garden_task_repository.dart';
import 'package:garden_planner/core/repositories/plant_repository.dart';
import 'package:garden_planner/core/repositories/plot_repository.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'support/memory_garden_storage.dart';
import 'support/test_firestore.dart';

Map<String, dynamic> legacySnapshot() => {
  'plots': [
    {'name': 'North', 'desc': 'Sunny', 'unknown': 'keep plot field'},
    {'name': 'South', 'desc': 'Shaded'},
  ],
  'plants': [
    {
      'name': 'Tomato',
      'species': 'Cherry',
      'qty': '4',
      'plot': 'North',
      'date': '12.04.2026',
      'unknown': 'keep plant field',
    },
    {
      'name': 'Rose',
      'species': 'Rose',
      'qty': 2,
      'plot': 'South',
      'date': '3 травня 2026 р.',
    },
  ],
  'tasks': [
    {
      'title': 'Water',
      'type': 'Watering',
      'plantIndex': 0,
      'deadline': '13.04.2026',
      'done': true,
      'place': 'Tomato · North',
      'unknown': 'keep task field',
    },
  ],
};

void main() {
  setUpAll(() => initializeDateFormatting('uk'));
  late FakeFirebaseFirestore db;
  late MemoryGardenStorage storage;
  late GardenMigration migration;

  setUp(() {
    db = TestFirestore();
    storage = MemoryGardenStorage();
    migration = GardenMigration(db, storage);
  });

  test(
    'conversion preserves original rows and resolves typed relationships',
    () {
      final snapshot = legacySnapshot();
      final original = jsonEncode(snapshot);
      final plan = migration.convert('u', snapshot);
      expect(plan.count, 5);
      expect(plan.warnings, isEmpty);
      final tomato = plan.plants.first;
      expect(tomato.name, 'Tomato');
      expect(tomato.species, 'Cherry');
      expect(tomato.quantity, 4);
      expect(tomato.plotId, plan.plots.first.id);
      expect(tomato.plantedAt, DateTime(2026, 4, 12));
      expect(plan.plants.last.plantedAt, DateTime(2026, 5, 3));
      expect(plan.tasks.single.plantId, tomato.id);
      expect(plan.tasks.single.dueAt, DateTime(2026, 4, 13));
      expect(plan.tasks.single.done, isTrue);
      expect(plan.plots.first.legacyData, (snapshot['plots'] as List).first);
      expect(tomato.legacyData, (snapshot['plants'] as List).first);
      expect(plan.tasks.single.legacyData, (snapshot['tasks'] as List).single);
      expect(jsonEncode(snapshot), original);
    },
  );

  test('IDs are deterministic across repeats and insertion/reordering, not list indexes', () {
    final original = legacySnapshot();
    final first = migration.convert('u', original);
    final repeated = migration.convert(
      'u',
      jsonDecode(jsonEncode(original)) as Map<String, dynamic>,
    );
    expect(repeated.plots.map((p) => p.id), first.plots.map((p) => p.id));
    expect(repeated.plants.map((p) => p.id), first.plants.map((p) => p.id));
    expect(repeated.tasks.map((t) => t.id), first.tasks.map((t) => t.id));
    expect(repeated.fingerprint, first.fingerprint);
    final reordered = {
      'plots': [
        {'name': 'New', 'desc': ''},
        ...(original['plots'] as List).reversed,
      ],
      'plants': [
        {'name': 'New plant', 'qty': '1', 'plot': 'New'},
        ...(original['plants'] as List).reversed,
      ],
      'tasks': <Map<String, dynamic>>[],
    };
    final changed = migration.convert('u', reordered);
    for (final plot in first.plots) {
      expect(changed.plots.singleWhere((p) => p.name == plot.name).id, plot.id);
    }
    for (final plant in first.plants) {
      final after = changed.plants.singleWhere((p) => p.name == plant.name);
      expect(after.id, plant.id);
      expect(after.plotId, plant.plotId);
    }
    final otherOwner = migration.convert('other', original);
    expect(otherOwner.plants.first.id, isNot(first.plants.first.id));
  });

  test('identical duplicate rows get distinct but repeatable IDs', () {
    final snapshot = {
      'plots': <Map<String, dynamic>>[],
      'plants': [
        {'name': 'Mint', 'qty': '1'},
        {'name': 'Mint', 'qty': '1'},
      ],
      'tasks': <Map<String, dynamic>>[],
    };
    final first = migration.convert('u', snapshot);
    final repeated = migration.convert('u', snapshot);
    expect(first.plants.map((p) => p.id).toSet(), hasLength(2));
    expect(repeated.plants.map((p) => p.id), first.plants.map((p) => p.id));
  });

  test(
    'invalid dates, quantities and missing links warn and preserve legacyData',
    () async {
      final snapshot = {
        'plots': <Map<String, dynamic>>[],
        'plants': [
          {
            'name': 'Mint',
            'qty': 'many',
            'date': '31.02.2026',
            'plot': 'Missing',
          },
        ],
        'tasks': [
          {
            'title': 'Water',
            'deadline': 'yesterday-ish',
            'plantIndex': 99,
            'place': 'Old place',
          },
        ],
      };
      await storage.save('u', jsonEncode(snapshot));
      final original = storage.data['u'];
      final plan = migration.convert('u', snapshot);
      expect(plan.plants.single.plantedAt, isNull);
      expect(plan.plants.single.quantity, 0);
      expect(plan.plants.single.plotId, isNull);
      expect(plan.tasks.single.dueAt, isNull);
      expect(plan.tasks.single.plantId, isNull);
      expect(plan.warnings, hasLength(5));
      expect(plan.warnings.join('\n'), contains('31.02.2026'));
      expect(plan.warnings.join('\n'), contains('yesterday-ish'));
      await migration.migrate('u', plan);
      final plant = (await PlantRepository(db, 'u').getAll()).single;
      final task = (await GardenTaskRepository(db, 'u').getAll()).single;
      expect(plant.legacyData, (snapshot['plants'] as List).single);
      expect(task.legacyData, (snapshot['tasks'] as List).single);
      expect(storage.data['u'], original);
      expect(storage.saveCalls, 1);
    },
  );

  test('empty dates remain null without invalid-date warnings', () {
    final plan = migration.convert('u', {
      'plots': <Map<String, dynamic>>[],
      'plants': [
        {'name': 'Mint', 'qty': '1', 'date': ''},
      ],
      'tasks': [
        {'title': 'Water', 'plantIndex': 0, 'deadline': ''},
      ],
    });
    expect(plan.warnings, isEmpty);
    expect(plan.plants.single.plantedAt, isNull);
    expect(plan.tasks.single.dueAt, isNull);
  });

  test(
    'impossible ISO calendar dates warn instead of silently rolling over',
    () {
      const rawPlantDate = '2026-02-31';
      const rawDeadline = '2026-13-01';
      final plan = migration.convert('u', {
        'plots': <Map<String, dynamic>>[],
        'plants': [
          {'name': 'Mint', 'qty': '1', 'date': rawPlantDate},
        ],
        'tasks': [
          {'title': 'Water', 'plantIndex': 0, 'deadline': rawDeadline},
        ],
      });
      expect(plan.plants.single.plantedAt, isNull);
      expect(plan.tasks.single.dueAt, isNull);
      expect(plan.warnings, hasLength(2));
      expect(plan.warnings.join('\n'), contains(rawPlantDate));
      expect(plan.warnings.join('\n'), contains(rawDeadline));
      expect(plan.plants.single.legacyData?['date'], rawPlantDate);
      expect(plan.tasks.single.legacyData?['deadline'], rawDeadline);
    },
  );

  test(
    'ambiguous plot names reject conversion without changing local snapshot',
    () async {
      final snapshot = legacySnapshot();
      (snapshot['plots'] as List).add({'name': 'North', 'desc': 'Duplicate'});
      await storage.save('u', jsonEncode(snapshot));
      final original = storage.data['u'];
      expect(() => migration.convert('u', snapshot), throwsStateError);
      expect(storage.data['u'], original);
      expect(db.dump(), '{}');
    },
  );

  test(
    'repeated migration is idempotent, retains edits and preserves local bytes',
    () async {
      final serialized = const JsonEncoder.withIndent('  ')
          .convert(legacySnapshot());
      await storage.save('u', serialized);
      await db.collection('users').doc('u').set({
        'displayName': 'Gardener',
        'revision': 7,
      });
      final plan = (await migration.available('u'))!;
      await migration.migrate('u', plan);
      final owner = (await db.collection('users').doc('u').get()).data()!;
      expect(owner['migrationCompleted'], isTrue);
      expect(owner['migrationFingerprint'], plan.fingerprint);
      expect(owner['migrationCompletedAt'], isA<Timestamp>());
      expect(owner['displayName'], 'Gardener');
      expect(owner['revision'], 8);
      expect(await PlotRepository(db, 'u').getAll(), hasLength(2));
      expect(await PlantRepository(db, 'u').getAll(), hasLength(2));
      expect(await GardenTaskRepository(db, 'u').getAll(), hasLength(1));
      await PlotRepository(
        db,
        'u',
      ).patch(plan.plots.first.id, {'name': 'Edited after import'});
      final beforeRepeat = db.dump();
      await migration.migrate('u', plan);
      await migration.migrate('u', plan);
      expect(db.dump(), beforeRepeat);
      expect(await migration.available('u'), isNull);
      expect(storage.data['u'], serialized);
      expect(storage.saveCalls, 1);
      expect(await migration.available('another'), isNull);
    },
  );

  test('no local snapshot, empty local data and completed migration are unavailable', () async {
    expect(await migration.available('absent'), isNull);
    await storage.save(
      'empty',
      jsonEncode({'plots': [], 'plants': [], 'tasks': []}),
    );
    expect(await migration.available('empty'), isNull);
    await storage.save('done', jsonEncode(legacySnapshot()));
    await db.collection('users').doc('done').set({'migrationCompleted': true});
    expect(await migration.available('done'), isNull);
    expect((await db.collection('users').doc('empty').get()).exists, isFalse);
  });

  for (final collection in ['plots', 'plants', 'tasks']) {
    test(
      'nonempty cloud $collection blocks availability and import atomically',
      () async {
        await storage.save('u', jsonEncode(legacySnapshot()));
        final original = storage.data['u'];
        final plan = (await migration.available('u'))!;
        await db
            .collection('users')
            .doc('u')
            .collection(collection)
            .doc('existing')
            .set({'sentinel': 'Keep existing cloud data'});
        await db
            .collection('users')
            .doc('other')
            .collection('plots')
            .doc('other')
            .set({'name': 'Other user'});
        final before = db.dump();
        expect(await migration.available('u'), isNull);
        await expectLater(migration.migrate('u', plan), throwsStateError);
        expect(db.dump(), before);
        expect(storage.data['u'], original);
        expect(storage.saveCalls, 1);
      },
    );
  }

  test(
    'more than 400 records rejects the whole migration before any write',
    () async {
      final snapshot = {
        'plots': [
          {'name': 'North', 'desc': ''},
        ],
        'plants': List.generate(
          200,
          (i) => {'name': 'Plant $i', 'qty': '1', 'plot': 'North'},
        ),
        'tasks': List.generate(
          200,
          (i) => {'title': 'Task $i', 'plantIndex': i},
        ),
      };
      await storage.save('u', jsonEncode(snapshot));
      final original = storage.data['u'];
      await db.collection('users').doc('u').set({
        'displayName': 'Keep',
        'revision': 6,
      });
      await PlotRepository(
        db,
        'other',
      ).create(const Plot(id: 'other', name: 'Other'));
      final before = db.dump();
      final plan = migration.convert('u', snapshot);
      expect(plan.count, 401);
      await expectLater(migration.migrate('u', plan), throwsStateError);
      expect(db.dump(), before);
      expect(storage.data['u'], original);
      expect(storage.saveCalls, 1);
      for (final collection in ['plots', 'plants', 'tasks']) {
        expect(
          (await db.collection('users').doc('u').collection(collection).get())
              .docs,
          isEmpty,
        );
      }
    },
  );

  test('the 400-record boundary imports completely', () async {
    final plan = migration.convert('u', {
      'plots': List.generate(400, (i) => {'name': 'Plot $i'}),
      'plants': [],
      'tasks': [],
    });
    await migration.migrate('u', plan);
    expect(await PlotRepository(db, 'u').getAll(), hasLength(400));
    expect(
      (await db.collection('users').doc('u').get())
          .data()?['migrationCompleted'],
      isTrue,
    );
  });

  group('parseLegacyDate', () {
    test('valid leap days and ISO offsets keep their original instant', () {
      expect(parseLegacyDate('2024-02-29'), DateTime(2024, 2, 29));
      expect(parseLegacyDate('2026-02-29'), isNull);
      expect(parseLegacyDate('2026-04-12T00:30:00+03:00')!.toUtc(), DateTime.utc(2026, 4, 11, 21, 30));
      expect(parseLegacyDate('2026-04-12T24:00:00Z'), isNull);
      expect(parseLegacyDate('2026-04-12T09:60:00Z'), isNull);
    });
    for (final value in [
      '12.04.2026',
      '12/4/2026',
      '12 квітня 2026 р.',
      '12 квітня 2026',
    ]) {
      test(
        'parses $value',
        () => expect(parseLegacyDate(value), DateTime(2026, 4, 12)),
      );
    }
    test(
      'parses ISO timestamps and returns null for invalid or empty input',
      () {
        expect(
          parseLegacyDate('2026-04-12T09:30:00Z'),
          DateTime.utc(2026, 4, 12, 9, 30),
        );
        expect(parseLegacyDate('31.02.2026'), isNull);
        expect(parseLegacyDate('unknown'), isNull);
        expect(parseLegacyDate(''), isNull);
        expect(parseLegacyDate('   '), isNull);
      },
    );
  });
}
