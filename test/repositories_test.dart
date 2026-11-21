import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:garden_planner/core/models/garden_task.dart';
import 'package:garden_planner/core/models/plant.dart';
import 'package:garden_planner/core/models/plot.dart';
import 'package:garden_planner/core/repositories/firestore_repository.dart';
import 'package:garden_planner/core/repositories/garden_task_repository.dart';
import 'package:garden_planner/core/repositories/plant_repository.dart';
import 'package:garden_planner/core/repositories/plot_repository.dart';

import 'support/test_firestore.dart';

void repositoryContract<T extends Object>(
  String collection,
  FirestoreRepository<T> Function(FakeFirebaseFirestore, String) repository,
  T Function(String) original,
  T Function(String) edited,
) {
  group('$collection repository', () {
    late FakeFirebaseFirestore db;
    late FirestoreRepository<T> first;
    late FirestoreRepository<T> second;

    setUp(() async {
      db = TestFirestore();
      first = repository(db, 'first');
      second = repository(db, 'second');
      for (final uid in ['first', 'second']) {
        final owner = db.collection('users').doc(uid);
        if (collection == 'plants') {
          await owner.collection('plots').doc('north').set({'name': 'North'});
          await owner.collection('plots').doc('south').set({'name': 'South'});
        } else if (collection == 'tasks') {
          await owner.collection('plants').doc('p').set({
            'name': 'Parent plant',
          });
        }
      }
    });

    test('CRUD, getById and watchAll stay within their owner', () async {
      expect(await first.getAll(), isEmpty);
      expect(await first.getById('shared-id'), isNull);
      expect(await first.watchAll().first, isEmpty);
      final item = original('shared-id');
      final other = edited('shared-id');
      await second.create(other);
      expect(await first.getById('shared-id'), isNull);
      expect(await first.getAll(), isEmpty);
      final created = expectLater(
        first.watchAll(),
        emitsThrough(
          predicate<List<T>>(
            (rows) =>
                rows.length == 1 &&
                equals(first.encode(item))
                    .matches(first.encode(rows.single), {}),
          ),
        ),
      );
      await first.create(item);
      await created;
      expect(
        first.encode((await first.getById('shared-id'))!),
        first.encode(item),
      );
      expect((await first.getAll()).map(first.idOf), ['shared-id']);

      final updated = expectLater(
        first.watchAll(),
        emitsThrough(
          predicate<List<T>>(
            (rows) =>
                rows.length == 1 &&
                equals(first.encode(other))
                    .matches(first.encode(rows.single), {}),
          ),
        ),
      );
      await first.update(other);
      await updated;
      expect(
        first.encode((await first.getById('shared-id'))!),
        first.encode(other),
      );
      expect(
        second.encode((await second.getById('shared-id'))!),
        second.encode(other),
      );

      final deleted = expectLater(first.watchAll(), emitsThrough(isEmpty));
      await first.delete('shared-id');
      await deleted;
      expect(await first.getById('shared-id'), isNull);
      expect(await first.getAll(), isEmpty);
      expect((await second.getAll()).map(second.idOf), ['shared-id']);
      expect(
        (await db.collection('users').doc('first').get()).data()?['revision'],
        3,
      );
      expect(
        (await db.collection('users').doc('second').get()).data()?['revision'],
        1,
      );
    });

    test(
      'duplicate create rejects without overwriting existing data',
      () async {
        await first.create(original('same'));
        await expectLater(first.create(edited('same')), throwsStateError);
        expect(
          first.encode((await first.getById('same'))!),
          first.encode(original('same')),
        );
        expect(
          (await db.collection('users').doc('first').get()).data()?['revision'],
          1,
        );
      },
    );

    test(
      'patch preserves fields that were not changed and is scoped',
      () async {
        await first.create(original('same'));
        await second.create(original('same'));
        final fields = first.encode(edited('same'));
        final key = fields.containsKey('title') ? 'title' : 'name';
        await first.patch('same', {key: fields[key]});
        final expected = {...first.encode(original('same')), key: fields[key]};
        expect(first.encode((await first.getById('same'))!), expected);
        expect(
          second.encode((await second.getById('same'))!),
          second.encode(original('same')),
        );
      },
    );

    test('generated IDs are unique and invalid owner paths are rejected', () {
      final ids = List.generate(30, (_) => first.newId());
      expect(ids.toSet(), hasLength(ids.length));
      expect(ids.every((id) => id.isNotEmpty && !id.contains('/')), isTrue);
      expect(() => repository(db, ''), throwsArgumentError);
      expect(() => repository(db, 'user/nested'), throwsArgumentError);
    });

    test(
      'update of a missing record rejects without creating anything',
      () async {
        final ownerBefore = (await first.owner.get()).data();
        await expectLater(first.update(original('missing')), throwsStateError);
        expect(await first.getById('missing'), isNull);
        expect(await first.getAll(), isEmpty);
        expect((await first.owner.get()).data(), ownerBefore);
      },
    );
  });
}

void main() {
  repositoryContract<Plot>(
    'plots',
    PlotRepository.new,
    (id) => Plot(id: id, name: 'North', description: 'Original'),
    (id) => Plot(id: id, name: 'Renamed', description: 'Updated'),
  );
  repositoryContract<Plant>(
    'plants',
    PlantRepository.new,
    (id) => Plant(id: id, name: 'Tomato', plotId: 'north', quantity: 3),
    (id) => Plant(id: id, name: 'Cherry', plotId: 'south', quantity: 8),
  );
  repositoryContract<GardenTask>(
    'tasks',
    GardenTaskRepository.new,
    (id) => GardenTask(id: id, title: 'Water', type: 'Care', plantId: 'p'),
    (id) => GardenTask(id: id, title: 'Harvest', type: 'Harvest', done: true),
  );

  test('plant create and update reject another owner\'s plot without partial writes', () async {
    final db = TestFirestore();
    await PlotRepository(
      db,
      'other',
    ).create(const Plot(id: 'private', name: 'Private'));
    final plants = PlantRepository(db, 'u');
    const invalid = Plant(id: 'p', name: 'Mint', plotId: 'private');
    await expectLater(plants.create(invalid), throwsStateError);
    expect(await plants.getById('p'), isNull);
    expect(await plants.getAll(), isEmpty);
    expect((await plants.owner.get()).exists, isFalse);
    expect(
      (await PlotRepository(db, 'other').getById('private'))!.name,
      'Private',
    );
    await plants.create(const Plant(id: 'p', name: 'Original'));
    final beforeUpdate = db.dump();
    await expectLater(plants.update(invalid), throwsStateError);
    expect(db.dump(), beforeUpdate);
    expect((await plants.getById('p'))!.name, 'Original');
  });

  test('task create and update reject another owner\'s plant without partial writes', () async {
    final db = TestFirestore();
    await PlantRepository(
      db,
      'other',
    ).create(const Plant(id: 'private', name: 'Private'));
    final tasks = GardenTaskRepository(db, 'u');
    const invalid = GardenTask(
      id: 't',
      title: 'Inspect',
      type: 'Care',
      plantId: 'private',
    );
    await expectLater(tasks.create(invalid), throwsStateError);
    expect(await tasks.getById('t'), isNull);
    expect(await tasks.getAll(), isEmpty);
    expect((await tasks.owner.get()).exists, isFalse);
    expect(
      (await PlantRepository(db, 'other').getById('private'))!.name,
      'Private',
    );
    await tasks.create(
      const GardenTask(id: 't', title: 'Original', type: 'Care'),
    );
    final beforeUpdate = db.dump();
    await expectLater(tasks.update(invalid), throwsStateError);
    expect(db.dump(), beforeUpdate);
    expect((await tasks.getById('t'))!.title, 'Original');
  });

  test(
    'renaming a plot preserves plant plotId and every other plant field',
    () async {
      final db = TestFirestore();
      final plots = PlotRepository(db, 'u');
      final plants = PlantRepository(db, 'u');
      await plots.create(const Plot(id: 'north', name: 'North'));
      const plant = Plant(
        id: 'p',
        name: 'Tomato',
        plotId: 'north',
        quantity: 7,
      );
      await plants.create(plant);
      await plots.update(const Plot(id: 'north', name: 'Kitchen garden'));
      expect((await plots.getById('north'))!.name, 'Kitchen garden');
      expect((await plants.getById('p'))!.toFirestore(), plant.toFirestore());
    },
  );

  test('deleting a plot detaches its plants, retaining plants, tasks and other owners', () async {
    final db = TestFirestore();
    final plots = PlotRepository(db, 'u');
    final plants = PlantRepository(db, 'u');
    final tasks = GardenTaskRepository(db, 'u');
    await plots.create(const Plot(id: 'north', name: 'North'));
    await plots.create(const Plot(id: 'south', name: 'South'));
    const attached = Plant(
      id: 'linked',
      name: 'Tomato',
      plotId: 'north',
      quantity: 7,
      photoUrl: 'https://example.invalid/photo',
      legacyData: {'plot': 'North'},
    );
    await plants.create(attached);
    await plants.create(
      const Plant(id: 'other', name: 'Rose', plotId: 'south'),
    );
    await plants.create(const Plant(id: 'free', name: 'Basil'));
    const task = GardenTask(
      id: 'task',
      title: 'Water',
      type: 'Care',
      plantId: 'linked',
    );
    await tasks.create(task);
    await PlotRepository(
      db,
      'another',
    ).create(const Plot(id: 'north', name: 'Other owner'));
    await PlantRepository(db, 'another').create(attached);
    await plots.delete('north');
    expect(await plots.getById('north'), isNull);
    expect((await plots.getAll()).map((p) => p.id), ['south']);
    expect(await plants.getAll(), hasLength(3));
    expect((await plants.getById('linked'))!.toFirestore(), {
      ...attached.toFirestore(),
      'plotId': null,
    });
    expect((await plants.getById('other'))!.plotId, 'south');
    expect((await plants.getById('free'))!.plotId, isNull);
    expect((await tasks.getById('task'))!.toFirestore(), task.toFirestore());
    expect(
      (await PlantRepository(db, 'another').getById('linked'))!.plotId,
      'north',
    );
    expect(await PlotRepository(db, 'another').getById('north'), isNotNull);
  });

  test(
    'deleting a plant detaches its tasks, retaining tasks and other owners',
    () async {
      final db = TestFirestore();
      final plants = PlantRepository(db, 'u');
      final tasks = GardenTaskRepository(db, 'u');
      await PlotRepository(
        db,
        'u',
      ).create(const Plot(id: 'north', name: 'North'));
      await plants.create(
        const Plant(id: 'p', name: 'Tomato', plotId: 'north'),
      );
      await plants.create(const Plant(id: 'other', name: 'Rose'));
      final task = GardenTask(
        id: 'linked',
        title: 'Water',
        type: 'Care',
        plantId: 'p',
        dueAt: DateTime.utc(2026, 6, 1),
        done: true,
        legacyData: const {'place': 'North'},
      );
      await tasks.create(task);
      await tasks.create(
        const GardenTask(
          id: 'other',
          title: 'Inspect',
          type: 'Care',
          plantId: 'other',
        ),
      );
      await tasks.create(
        const GardenTask(id: 'free', title: 'Plan', type: 'Care'),
      );
      await PlantRepository(
        db,
        'another',
      ).create(const Plant(id: 'p', name: 'Other owner'));
      await GardenTaskRepository(db, 'another').create(task);
      await plants.delete('p');
      expect(await plants.getById('p'), isNull);
      expect((await plants.getAll()).map((p) => p.id), ['other']);
      expect(await tasks.getAll(), hasLength(3));
      expect((await tasks.getById('linked'))!.toFirestore(), {
        ...task.toFirestore(),
        'plantId': null,
      });
      expect((await tasks.getById('other'))!.plantId, 'other');
      expect((await tasks.getById('free'))!.plantId, isNull);
      expect(
        (await GardenTaskRepository(db, 'another').getById('linked'))!.plantId,
        'p',
      );
      expect(await PlantRepository(db, 'another').getById('p'), isNotNull);
    },
  );

  for (final deletingPlot in [true, false]) {
    test(
      'more than 400 linked ${deletingPlot ? 'plants' : 'tasks'} rejects deletion atomically',
      () async {
        final db = TestFirestore();
        final owner = db.collection('users').doc('u');
        final collection = deletingPlot ? 'plots' : 'plants';
        final linkedCollection = deletingPlot ? 'plants' : 'tasks';
        final field = deletingPlot ? 'plotId' : 'plantId';
        final batch = db.batch();
        batch.set(owner, {'revision': 9});
        batch.set(owner.collection(collection).doc('parent'), {
          'name': 'Parent',
        });
        for (var i = 0; i < 401; i++) {
          batch.set(owner.collection(linkedCollection).doc('child-$i'), {
            field: 'parent',
          });
        }
        await batch.commit();
        final operation = deletingPlot
            ? PlotRepository(db, 'u').delete('parent')
            : PlantRepository(db, 'u').delete('parent');
        await expectLater(operation, throwsStateError);
        expect(
          (await owner.collection(collection).doc('parent').get()).exists,
          isTrue,
        );
        final linked = await owner.collection(linkedCollection).get();
        expect(linked.docs, hasLength(401));
        expect(
          linked.docs.every((doc) => doc.data()[field] == 'parent'),
          isTrue,
        );
        expect((await owner.get()).data()?['revision'], 9);
      },
    );
  }
}
