import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../core/repositories/auth_repository.dart';
import '../core/widgets/custom_field.dart';
import '../core/widgets/forgot_password_dialog.dart';
import 'auth_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _authRepo = AuthRepository();

  void _showChangePasswordSheet(BuildContext context) {
    final formKey = GlobalKey<FormState>();
    final newPasswordController = TextEditingController();
    final confirmPasswordController = TextEditingController();
    bool isLoading = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) {
          Future<void> handleChangePassword() async {
            if (!formKey.currentState!.validate()) return;

            setSheetState(() => isLoading = true);
            try {
              // Зміна пароля у Firebase Auth
              await _authRepo.updatePassword(newPassword: newPasswordController.text.trim());

              if (context.mounted) {
                Navigator.pop(context); // Закриваємо модальну шторку
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Пароль успішно змінено')),
                );
              }
            } on FirebaseAuthException catch (e) {
              // Обробка вимоги повторного входу[cite: 12, 16]
              if (e.code == 'requires-recent-login') {
                if (context.mounted) {
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Сесія застаріла. Будь ласка, увійдіть в акаунт знову для зміни пароля.'),
                      duration: Duration(seconds: 4),
                    ),
                  );
                  // Виходимо та перенаправляємо на екран авторизації
                  await _authRepo.signOut();
                  if (context.mounted) {
                    Navigator.pushAndRemoveUntil(
                      context,
                      MaterialPageRoute(builder: (_) => const AuthScreen()),
                      (route) => false,
                    );
                  }
                }
              } else {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(e.message ?? 'Не вдалося змінити пароль')),
                  );
                }
              }
            } finally {
              if (context.mounted) setSheetState(() => isLoading = false);
            }
          }

          return Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(context).viewInsets.bottom,
              left: 16,
              right: 16,
              top: 24,
            ),
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Зміна пароля',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 16),
                  CustomField(
                    controller: newPasswordController,
                    label: 'Новий пароль',
                    icon: Icons.lock_reset,
                    isPassword: true,
                    validator: (val) => val == null || val.length < 6 ? 'Пароль має містити щонайменше 6 символів' : null,
                  ),
                  CustomField(
                    controller: confirmPasswordController,
                    label: 'Підтвердіть новий пароль',
                    icon: Icons.check_circle_outline,
                    isPassword: true,
                    validator: (val) {
                      if (val == null || val.isEmpty) return 'Підтвердіть пароль';
                      if (val != newPasswordController.text) return 'Паролі не збігаються';
                      return null;
                    },
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: isLoading
                          ? null
                          : () {
                              Navigator.pop(context);
                              ForgotPasswordDialog.show(context);
                            },
                      child: const Text('Забули пароль?'),
                    ),
                  ),
                  const SizedBox(height: 8),
                  ElevatedButton(
                    onPressed: isLoading ? null : handleChangePassword,
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size.fromHeight(50),
                    ),
                    child: isLoading
                        ? const CircularProgressIndicator()
                        : const Text('Зберегти новий пароль'),
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _logout(BuildContext context) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Вихід'),
        content: const Text('Ви дійсно хочете вийти з акаунту?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Скасувати'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(dialogContext);
              await _authRepo.signOut(); // Вихід з Firebase Auth
              if (context.mounted) {
                Navigator.pushAndRemoveUntil(
                  context,
                  MaterialPageRoute(builder: (_) => const AuthScreen()),
                  (route) => false,
                );
              }
            },
            child: const Text('Вийти', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = _authRepo.currentUser;

    return Scaffold(
      appBar: AppBar(title: const Text('Профіль')),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            const CircleAvatar(
              radius: 40,
              child: Icon(Icons.person, size: 40),
            ),
            const SizedBox(height: 16),
            Text(
              user?.displayName ?? 'Користувач',
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            Text(
              user?.email ?? 'Електронна пошта відсутня',
              style: const TextStyle(color: Colors.grey),
            ),
            const SizedBox(height: 40),
            ListTile(
              leading: const Icon(Icons.lock_outline),
              title: const Text('Змінити пароль'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _showChangePasswordSheet(context),
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.logout, color: Colors.red),
              title: const Text('Вийти з акаунту', style: TextStyle(color: Colors.red)),
              onTap: () => _logout(context),
            ),
          ],
        ),
      ),
    );
  }
}