import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:garden_planner/core/providers/garden_state.dart';
import 'package:garden_planner/core/repositories/garden_repository.dart';

Future<GardenState> createTestGarden({FakeFirebaseFirestore? firestore}) async {
  final db = firestore ?? FakeFirebaseFirestore();
  final user = db.collection('users').doc('first');
  final batch = db.batch();
  final plots = ['Теплиця', 'Клумба біля входу', 'Грядка №2'];
  final names = ['Томати Чері', 'Лаванда вузьколиста', 'Базилік зелений'];
  final quantities = [12, 6, 8];
  final types = ['Полив', 'Обрізка', 'Збір врожаю'];
  for (var i = 0; i < 3; i++) {
    batch.set(user.collection('plots').doc('plot$i'), {
      'name': plots[i],
      'description': '',
    });
    batch.set(user.collection('plants').doc('plant$i'), {
      'name': names[i],
      'species': '',
      'quantity': quantities[i],
      'plotId': 'plot$i',
      'plantedAt': Timestamp.fromDate(DateTime(2026, 4, 12)),
      'photoUrl': null,
      'photoPath': null,
    });
    batch.set(user.collection('tasks').doc('task$i'), {
      'title': '${types[i]} · ${names[i]}',
      'type': types[i],
      'plantId': 'plant$i',
      'dueAt': Timestamp.fromDate(DateTime(2026, 12, 31)),
      'done': false,
    });
  }
  await batch.commit();
  final garden = GardenState(repository: GardenRepository(firestore: db));
  await garden.loadForUser('first');
  return garden;
}
