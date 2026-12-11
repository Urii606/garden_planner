import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/plot.dart';
import '../models/plant.dart';
import '../models/garden_task.dart';

class GardenRepository {
  GardenRepository({FirebaseFirestore? firestore}) : _provided = firestore;
  final FirebaseFirestore? _provided;
  FirebaseFirestore get _db => _provided ?? FirebaseFirestore.instance;
  CollectionReference<Map<String, dynamic>> _collection(
    String uid,
    String name,
  ) => _db.collection('users').doc(uid).collection(name);

  String newId(String uid, String collection) =>
      _collection(uid, collection).doc().id;
  Stream<QuerySnapshot<Map<String, dynamic>>> watchPlots(String uid) =>
      _collection(uid, 'plots').snapshots(includeMetadataChanges: true);
  Stream<QuerySnapshot<Map<String, dynamic>>> watchPlants(String uid) =>
      _collection(uid, 'plants').snapshots(includeMetadataChanges: true);
  Stream<QuerySnapshot<Map<String, dynamic>>> watchTasks(String uid) =>
      _collection(uid, 'tasks').snapshots(includeMetadataChanges: true);

  Future<void> savePlot(String uid, Plot plot) => _collection(
    uid,
    'plots',
  ).doc(plot.id).set(plot.toFirestore(), SetOptions(merge: true));
  Future<void> savePlant(
    String uid,
    Plant plant, {
    List<GardenTask> renamedTasks = const [],
  }) async {
    final batch = _db.batch();
    batch.set(
      _collection(uid, 'plants').doc(plant.id),
      plant.toFirestore(),
      SetOptions(merge: true),
    );
    for (final task in renamedTasks) {
      batch.update(_collection(uid, 'tasks').doc(task.id), {
        'title': task.title,
      });
    }
    await batch.commit();
  }

  Future<void> saveTask(String uid, GardenTask task) => _collection(
    uid,
    'tasks',
  ).doc(task.id).set(task.toFirestore(), SetOptions(merge: true));
  Future<void> deleteTask(String uid, String id) =>
      _collection(uid, 'tasks').doc(id).delete();

  Future<void> deletePlant(
    String uid,
    String id,
    Iterable<String> taskIds,
  ) async {
    final batch = _db.batch();
    for (final taskId in taskIds) {
      batch.delete(_collection(uid, 'tasks').doc(taskId));
    }
    batch.delete(_collection(uid, 'plants').doc(id));
    await batch.commit();
  }

  Future<void> deletePlot(
    String uid,
    String id,
    Iterable<String> plantIds,
  ) async {
    final batch = _db.batch();
    for (final plantId in plantIds) {
      batch.update(_collection(uid, 'plants').doc(plantId), {'plotId': null});
    }
    batch.delete(_collection(uid, 'plots').doc(id));
    await batch.commit();
  }
}
