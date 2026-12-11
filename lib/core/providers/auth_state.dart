import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../repositories/auth_repository.dart';

class AuthState extends ChangeNotifier {
  AuthState({AuthRepository? repository}) : _providedRepository = repository;
  AuthRepository? _providedRepository;
  AuthRepository get _repository => _providedRepository ??= AuthRepository();
  bool isLoading = false;
  User? get currentUser => _repository.currentUser;

  Future<void> _run(Future<void> Function() action) async {
    isLoading = true;
    notifyListeners();
    try {
      await action();
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<void> signIn({required String email, required String password}) =>
      _run(() => _repository.signIn(email: email, password: password));
  Future<void> signUp({
    required String email,
    required String password,
    String? name,
  }) => _run(
    () => _repository.signUp(email: email, password: password, name: name),
  );
  Future<void> updateDisplayName(String name) =>
      _run(() => _repository.updateDisplayName(name));
  Future<void> updatePhotoURL(String url) =>
      _run(() => _repository.updatePhotoURL(url));
  Future<void> updatePassword({required String newPassword}) =>
      _run(() => _repository.updatePassword(newPassword: newPassword));
  Future<void> signOut() => _run(_repository.signOut);
  Future<void> changePassword({required String currentPassword, required String newPassword}) =>
    _run(() => _repository.changePassword(currentPassword: currentPassword, newPassword: newPassword));
}
