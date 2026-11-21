import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';

/// The package's dummy transaction drops SetOptions and doesn't await writes.
/// Use its in-memory batch so tests observe merge semantics and completed writes.
/// This still does not simulate Firestore transaction retries or security rules.
class TestFirestore extends FakeFirebaseFirestore {
  @override
  Future<T> runTransaction<T>(
    TransactionHandler<T> transactionHandler, {
    Duration timeout = const Duration(seconds: 30),
    int maxAttempts = 5,
  }) async {
    final transaction = _AwaitedTransaction(batch());
    final result = await transactionHandler(transaction);
    await transaction.batch.commit();
    return result;
  }
}

class _AwaitedTransaction implements Transaction {
  _AwaitedTransaction(this.batch);
  final WriteBatch batch;
  bool _hasWrites = false;

  @override
  Future<DocumentSnapshot<T>> get<T extends Object?>(
    DocumentReference<T> reference,
  ) {
    if (_hasWrites) throw StateError('Transaction reads must precede writes');
    return reference.get();
  }

  @override
  Transaction set<T>(
    DocumentReference<T> reference,
    T data, [
    SetOptions? options,
  ]) {
    _hasWrites = true;
    batch.set(reference, data, options);
    return this;
  }

  @override
  Transaction update(DocumentReference reference, Map<Object, Object?> data) {
    _hasWrites = true;
    batch.update(reference, data);
    return this;
  }

  @override
  Transaction delete(DocumentReference reference) {
    _hasWrites = true;
    batch.delete(reference);
    return this;
  }
}
