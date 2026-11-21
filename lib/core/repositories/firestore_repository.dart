import 'package:cloud_firestore/cloud_firestore.dart';

/// A repository instance is permanently scoped to a single authenticated UID.
abstract class FirestoreRepository<T> {
  FirestoreRepository(this.db, this.userId, String collection) {
    if (userId.isEmpty || userId.contains('/')) {
      throw ArgumentError('Invalid UID');
    }
    documents = owner.collection(collection);
  }
  final FirebaseFirestore db;
  final String userId;
  DocumentReference<Map<String, dynamic>> get owner =>
      db.collection('users').doc(userId);
  late final CollectionReference<Map<String, dynamic>> documents;
  T decode(String id, Map<String, dynamic> data);
  Map<String, dynamic> encode(T item);
  String idOf(T item);
  Future<void> validate(Transaction tx, T item) async {}
  String newId() => documents.doc().id;
  Stream<List<T>> watchAll() => documents.snapshots().map(
    (snapshot) =>
        snapshot.docs.map((doc) => decode(doc.id, doc.data())).toList(),
  );
  Future<List<T>> getAll() async => (await documents.get()).docs
      .map((doc) => decode(doc.id, doc.data()))
      .toList();
  Future<T?> getById(String id) async {
    final doc = await documents.doc(id).get();
    return doc.exists ? decode(doc.id, doc.data()!) : null;
  }

  Future<void> create(T item) => db.runTransaction((tx) async {
    final metadata = await tx.get(owner);
    final ref = documents.doc(idOf(item));
    if ((await tx.get(ref)).exists) throw StateError('Запис уже існує');
    await validate(tx, item);
    tx.set(ref, encode(item));
    tx.set(owner, {
      'revision': ((metadata.data()?['revision'] as num?)?.toInt() ?? 0) + 1,
    }, SetOptions(merge: true));
  });
  Future<void> update(T item) => updateFields(item, encode(item));
  Future<void> updateFields(
    T item,
    Map<String, dynamic> fields,
  ) => db.runTransaction((tx) async {
    final metadata = await tx.get(owner);
    final ref = documents.doc(idOf(item));
    if (!(await tx.get(ref)).exists) throw StateError('Запис більше не існує');
    await validate(tx, item);
    tx.update(ref, fields);
    tx.set(owner, {
      'revision': ((metadata.data()?['revision'] as num?)?.toInt() ?? 0) + 1,
    }, SetOptions(merge: true));
  });
  Future<void> patch(
    String id,
    Map<String, dynamic> fields,
  ) => db.runTransaction((tx) async {
    final metadata = await tx.get(owner);
    final ref = documents.doc(id);
    if (!(await tx.get(ref)).exists) throw StateError('Запис більше не існує');
    tx.update(ref, fields);
    tx.set(owner, {
      'revision': ((metadata.data()?['revision'] as num?)?.toInt() ?? 0) + 1,
    }, SetOptions(merge: true));
  });

  Future<void> delete(String id) => db.runTransaction((tx) async {
    final metadata = await tx.get(owner);
    tx.delete(documents.doc(id));
    tx.set(owner, {
      'revision': ((metadata.data()?['revision'] as num?)?.toInt() ?? 0) + 1,
    }, SetOptions(merge: true));
  });

  /// Serializes relationship cleanup with all mutations made by this client.
  Future<void> deleteAndDetach(
    String id,
    String linkedCollection,
    String field,
  ) async {
    final before = await owner.get(const GetOptions(source: Source.server));
    final linked = await owner
        .collection(linkedCollection)
        .where(field, isEqualTo: id)
        .get(const GetOptions(source: Source.server));
    if (linked.docs.length > 400) {
      throw StateError('Забагато пов’язаних записів для безпечного видалення');
    }
    await db.runTransaction((tx) async {
      final current = await tx.get(owner);
      if (current.data()?['revision'] != before.data()?['revision']) {
        throw StateError(
          'Дані змінилися на іншому пристрої. Повторіть видалення',
        );
      }
      for (final doc in linked.docs) {
        tx.update(doc.reference, {field: null});
      }
      tx.delete(documents.doc(id));
      tx.set(owner, {
        'revision': ((current.data()?['revision'] as num?)?.toInt() ?? 0) + 1,
      }, SetOptions(merge: true));
    });
  }
}
