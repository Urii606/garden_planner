import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_analytics/firebase_analytics.dart';

class AuthRepository {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseAnalytics _analytics = FirebaseAnalytics.instance;

  Future<void> _track(Future<void> Function() action) async {
    try {
      await action();
    } catch (_) {
      /* Аналітика не блокує роботу Auth. */
    }
  }

  // Отримання поточного користувача
  User? get currentUser => _auth.currentUser;

  // Реєстрація
  Future<void> signUp({
    required String email,
    required String password,
    String? name,
  }) async {
    final credential = await _auth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );

    if (name != null && name.isNotEmpty) {
      await credential.user?.updateDisplayName(name);
      await credential.user?.reload();
    }

    unawaited(_track(() => _analytics.logSignUp(signUpMethod: 'email')));
  }

  // Вхід[cite: 16]
  Future<void> signIn({required String email, required String password}) async {
    await _auth.signInWithEmailAndPassword(email: email, password: password);
    unawaited(_track(() => _analytics.logLogin(loginMethod: 'email')));
  }

  // Оновлення імені профілю[cite: 12]
  Future<void> updateDisplayName(String name) async {
    await currentUser?.updateDisplayName(name);
    await currentUser?.reload();
    unawaited(_track(() => _analytics.logEvent(name: 'profile_name_updated')));
  }

  // Оновлення URL фотографії профілю[cite: 12]
  Future<void> updatePhotoURL(String photoUrl) async {
    await currentUser?.updatePhotoURL(photoUrl);
    await currentUser?.reload();
    unawaited(_track(() => _analytics.logEvent(name: 'profile_photo_updated')));
  }

  // Вихід[cite: 10]
  Future<void> signOut() async {
    await _auth.signOut();
    unawaited(_track(() => _analytics.logEvent(name: 'user_logout')));
  }

  // Відновлення пароля
  Future<void> resetPassword({required String email}) async {
    await _auth.sendPasswordResetEmail(email: email);
    unawaited(
      _track(() => _analytics.logEvent(name: 'password_reset_requested')),
    );
  }

  // Зміна пароля[cite: 12]
  Future<void> updatePassword({required String newPassword}) async {
    await currentUser?.updatePassword(newPassword);
    unawaited(_track(() => _analytics.logEvent(name: 'password_updated')));
  }

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final user = currentUser;
    if (user == null || user.email == null) {
      throw FirebaseAuthException(code: 'no-current-user');
    }
    await user.reauthenticateWithCredential(
      EmailAuthProvider.credential(
        email: user.email!,
        password: currentPassword,
      ),
    );
    await user.updatePassword(newPassword);
  }
}
