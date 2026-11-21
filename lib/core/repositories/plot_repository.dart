import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/plot.dart';
import 'firestore_repository.dart';

class PlotRepository extends FirestoreRepository<Plot> {
  PlotRepository(FirebaseFirestore db, String userId)
    : super(db, userId, 'plots');
  @override
  Plot decode(String id, Map<String, dynamic> data) =>
      Plot.fromFirestore(id, data);
  @override
  Map<String, dynamic> encode(Plot item) => item.toFirestore();
  @override
  String idOf(Plot item) => item.id;
  @override
  Future<void> delete(String id) => deleteAndDetach(id, 'plants', 'plotId');
}
