import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/garden_task.dart';
import 'firestore_repository.dart';

class GardenTaskRepository extends FirestoreRepository<GardenTask> {
  GardenTaskRepository(FirebaseFirestore db, String userId)
    : super(db, userId, 'tasks');
  @override
  Future<void> validate(Transaction tx, GardenTask item) async {
    if (item.plantId != null &&
        !(await tx.get(owner.collection('plants').doc(item.plantId))).exists) {
      throw StateError('Рослина більше не існує');
    }
  }

  @override
  GardenTask decode(String id, Map<String, dynamic> data) =>
      GardenTask.fromFirestore(id, data);
  @override
  Map<String, dynamic> encode(GardenTask item) => item.toFirestore();
  @override
  String idOf(GardenTask item) => item.id;
  Future<void> updateDetails(GardenTask item) =>
      updateFields(item, item.toFirestore()..remove('done'));
}
