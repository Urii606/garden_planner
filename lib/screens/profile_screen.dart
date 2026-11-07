import 'package:flutter/material.dart';
import '../core/widgets/custom_field.dart';
import '../core/widgets/forgot_password_dialog.dart';
import 'auth_screen.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  void _showChangePasswordSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
          left: 16,
          right: 16,
          top: 24,
        ),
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
            const CustomField(label: 'Поточний пароль', icon: Icons.lock_outline, isPassword: true),
            const CustomField(label: 'Новий пароль', icon: Icons.lock_reset, isPassword: true),
            const CustomField(label: 'Підтвердіть новий пароль', icon: Icons.check_circle_outline, isPassword: true),
            
            // Кнопка відновлення якщо забув поточний пароль
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () {
                  Navigator.pop(context); // Закриваємо нижню шторку
                  ForgotPasswordDialog.show(context); // Відкриваємо спільний діалог
                },
                child: const Text('Забули пароль?'),
              ),
            ),
            const SizedBox(height: 8),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Пароль успішно змінено')),
                );
              },
              style: ElevatedButton.styleFrom(
                minimumSize: const Size.fromHeight(50),
              ),
              child: const Text('Зберегти новий пароль'),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  void _logout(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Вихід'),
        content: const Text('Ви дійсно хочете вийти з акаунту?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Скасувати'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pushAndRemoveUntil(
                context,
                MaterialPageRoute(builder: (_) => const AuthScreen()),
                (route) => false,
              );
            },
            child: const Text('Вийти', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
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
            const Text('Олена', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
            const Text('olena3458@gmail.com', style: TextStyle(color: Colors.grey)),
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