import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/plant.dart';
import 'firestore_repository.dart';

class PlantRepository extends FirestoreRepository<Plant> {
  PlantRepository(FirebaseFirestore db, String userId)
    : super(db, userId, 'plants');
  @override
  Future<void> validate(Transaction tx, Plant item) async {
    if (item.plotId != null &&
        !(await tx.get(owner.collection('plots').doc(item.plotId))).exists) {
      throw StateError('Ділянка більше не існує');
    }
  }

  @override
  Plant decode(String id, Map<String, dynamic> data) =>
      Plant.fromFirestore(id, data);
  @override
  Map<String, dynamic> encode(Plant item) => item.toFirestore();
  @override
  String idOf(Plant item) => item.id;
  Future<void> updateDetails(Plant item) => updateFields(
    item,
    item.toFirestore()
      ..remove('photoUrl')
      ..remove('photoPath'),
  );
  @override
  Future<void> delete(String id) => deleteAndDetach(id, 'tasks', 'plantId');
}
