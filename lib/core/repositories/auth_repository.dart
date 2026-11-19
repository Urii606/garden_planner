import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_analytics/firebase_analytics.dart';

class AuthRepository {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseAnalytics _analytics = FirebaseAnalytics.instance;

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

    await _analytics.logSignUp(signUpMethod: 'email');
  }

  // Вхід[cite: 16]
  Future<void> signIn({required String email, required String password}) async {
    await _auth.signInWithEmailAndPassword(email: email, password: password);
    await _analytics.logLogin(loginMethod: 'email');
  }

  // Оновлення імені профілю[cite: 12]
  Future<void> updateDisplayName(String name) async {
    await currentUser?.updateDisplayName(name);
    await currentUser?.reload();
    await _analytics.logEvent(name: 'profile_name_updated');
  }

  // Оновлення URL фотографії профілю[cite: 12]
  Future<void> updatePhotoURL(String photoUrl) async {
    await currentUser?.updatePhotoURL(photoUrl);
    await currentUser?.reload();
    await _analytics.logEvent(name: 'profile_photo_updated');
  }

  // Вихід[cite: 10]
  Future<void> signOut() async {
    await _analytics.logEvent(name: 'user_logout');
    await _auth.signOut();
  }

  // Відновлення пароля
  Future<void> resetPassword({required String email}) async {
    await _auth.sendPasswordResetEmail(email: email);
    await _analytics.logEvent(name: 'password_reset_requested');
  }

  // Зміна пароля[cite: 12]
  Future<void> updatePassword({required String newPassword}) async {
    await currentUser?.updatePassword(newPassword);
    await _analytics.logEvent(name: 'password_updated');
  }
}