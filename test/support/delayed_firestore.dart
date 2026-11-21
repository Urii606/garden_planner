import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';

/// Keeps old subscriptions delivering while their asynchronous cancel is pending.
/// This makes account-switch races deterministic without timers or network calls.
class DelayedFirestore implements FirebaseFirestore {
  DelayedFirestore(this.backend);
  final FakeFirebaseFirestore backend;
  final cancellationGates = <String, Completer<void>>{};

  @override
  CollectionReference<Map<String, dynamic>> collection(String collectionPath) =>
      _Collection(backend.collection(collectionPath), this);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

// Firestore marks reference interfaces sealed; this test double follows the fake.
// ignore: subtype_of_sealed_class
class _Collection implements CollectionReference<Map<String, dynamic>> {
  _Collection(this.delegate, this.db);
  final CollectionReference<Map<String, dynamic>> delegate;
  final DelayedFirestore db;

  @override
  DocumentReference<Map<String, dynamic>> doc([String? path]) =>
      _Document(delegate.doc(path), db);

  @override
  Query<Map<String, dynamic>> limit(int limit) => delegate.limit(limit);

  @override
  Stream<QuerySnapshot<Map<String, dynamic>>> snapshots({
    bool includeMetadataChanges = false,
    ListenSource source = ListenSource.defaultSource,
  }) {
    final stream = delegate.snapshots(
      includeMetadataChanges: includeMetadataChanges,
      source: source,
    );
    final parts = delegate.path.split('/');
    final gate = parts.length > 1 ? db.cancellationGates[parts[1]] : null;
    return gate == null ? stream : _SlowCancelStream(stream, gate.future);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

// ignore: subtype_of_sealed_class
class _Document implements DocumentReference<Map<String, dynamic>> {
  _Document(this.delegate, this.db);
  final DocumentReference<Map<String, dynamic>> delegate;
  final DelayedFirestore db;

  @override
  CollectionReference<Map<String, dynamic>> collection(String collectionPath) =>
      _Collection(delegate.collection(collectionPath), db);

  @override
  Future<DocumentSnapshot<Map<String, dynamic>>> get([GetOptions? options]) =>
      delegate.get(options);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _SlowCancelStream<T> extends Stream<T> {
  _SlowCancelStream(this.source, this.gate);
  final Stream<T> source;
  final Future<void> gate;

  @override
  StreamSubscription<T> listen(
    void Function(T)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) => _SlowCancelSubscription(
    source.listen(
      onData,
      onError: onError,
      onDone: onDone,
      cancelOnError: cancelOnError,
    ),
    gate,
  );
}

class _SlowCancelSubscription<T> implements StreamSubscription<T> {
  _SlowCancelSubscription(this.delegate, this.gate);
  final StreamSubscription<T> delegate;
  final Future<void> gate;

  @override
  Future<void> cancel() async {
    await gate;
    await delegate.cancel();
  }

  @override
  void onData(void Function(T)? handleData) => delegate.onData(handleData);
  @override
  void onError(Function? handleError) => delegate.onError(handleError);
  @override
  void onDone(void Function()? handleDone) => delegate.onDone(handleDone);
  @override
  void pause([Future<void>? resumeSignal]) => delegate.pause(resumeSignal);
  @override
  void resume() => delegate.resume();
  @override
  bool get isPaused => delegate.isPaused;
  @override
  Future<E> asFuture<E>([E? futureValue]) => delegate.asFuture<E>(futureValue);
}
