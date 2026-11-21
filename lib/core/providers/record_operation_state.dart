import 'package:flutter/foundation.dart';
import 'package:firebase_core/firebase_core.dart';

enum OperationStatus { idle, loading, success, error }

String readableError(Object error) {
  if (error is FirebaseException) {
    return switch (error.code) {
      'permission-denied' ||
      'unauthorized' => 'Немає доступу. Перевірте акаунт і правила Firebase.',
      'unavailable' || 'network-request-failed' =>
        'Немає з’єднання із сервером. Перевірте інтернет.',
      'failed-precondition' =>
        'Перевірте налаштування Firestore та індекси у Firebase Console.',
      _ => 'Помилка ${error.code}: ${error.message ?? 'Спробуйте ще раз'}',
    };
  }
  return error.toString();
}

class RecordOperationState extends ChangeNotifier {
  OperationStatus status = OperationStatus.idle;
  String? error;
  bool _disposed = false;
  bool get isLoading => status == OperationStatus.loading;
  Future<bool> run(Future<void> Function() action) async {
    if (isLoading || _disposed) return false;
    status = OperationStatus.loading;
    error = null;
    notifyListeners();
    try {
      await action();
      status = OperationStatus.success;
      return true;
    } catch (e) {
      error = readableError(e);
      status = OperationStatus.error;
      return false;
    } finally {
      if (!_disposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

/// Separate notifiers for create/edit forms, as required by laboratory 6.
class CreateRecordState extends RecordOperationState {}

class UpdateRecordState extends RecordOperationState {}
