import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../core/widgets/custom_field.dart';
import '../core/widgets/forgot_password_dialog.dart';

import 'package:provider/provider.dart';

import '../core/providers/auth_state.dart';
import '../core/providers/garden_state.dart';
import 'main_navigation_screen.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});
  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _formKey = GlobalKey<FormState>(); // Ключ для валідації[cite: 13]

  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _nameController = TextEditingController();

  bool isLogin = true;
  bool _loadingGarden = false;

  Future<void> _submit() async {
    if (_loadingGarden) return;
    if (!_formKey.currentState!.validate()) return;

    final auth = context.read<AuthState>();
    final garden = context.read<GardenState>();
    setState(() => _loadingGarden = true);

    try {
      if (isLogin) {
        // Вхід[cite: 16]
        await auth.signIn(
          email: _emailController.text.trim(),
          password: _passwordController.text.trim(),
        );
      } else {
        // Реєстрація з передачею імені[cite: 16]
        await auth.signUp(
          email: _emailController.text.trim(),
          password: _passwordController.text.trim(),
          name: _nameController.text.trim(),
        );
      }

      await garden.loadForUser(auth.currentUser!.uid);

      // Якщо все успішно — переходимо на головний екран
      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const MainNavigationScreen()),
        );
      }
    } on FirebaseAuthException catch (e) {
      // Обробка помилок (наприклад, невірний пароль)[cite: 15]
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message ?? 'Помилка авторизації')),
        );
      }
    } catch (e, stackTrace) {
      debugPrint('Помилка завантаження даних саду: $e\n$stackTrace');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Не вдалося завантажити дані з пристрою'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _loadingGarden = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isLoading = context.watch<AuthState>().isLoading || _loadingGarden;
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey, // Обгортка форми
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.eco, size: 72, color: Colors.green),
                const SizedBox(height: 12),
                const Text(
                  'Garden Planner',
                  style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 32),
                if (!isLogin)
                  CustomField(
                    controller: _nameController,
                    label: "Ім'я та прізвище",
                    icon: Icons.person_outline,
                    validator: (val) =>
                        val == null || val.isEmpty ? 'Введіть ім\'я' : null,
                  ),
                CustomField(
                  controller: _emailController,
                  label: 'Електронна пошта',
                  icon: Icons.email_outlined,
                  validator: (val) => val == null || !val.contains('@')
                      ? 'Введіть коректний email'
                      : null, // Валідація[cite: 16]
                ),
                CustomField(
                  controller: _passwordController,
                  label: 'Пароль',
                  icon: Icons.lock_outline,
                  isPassword: true,
                  validator: (val) => val == null || val.length < 6
                      ? 'Мінімум 6 символів'
                      : null,
                ),
                if (isLogin)
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () => ForgotPasswordDialog.show(context),
                      child: const Text('Забули пароль?'),
                    ),
                  ),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: isLoading ? null : _submit,
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size.fromHeight(50),
                    backgroundColor: Colors.green.shade700,
                    foregroundColor: Colors.white,
                  ),
                  child: isLoading
                      ? const CircularProgressIndicator(color: Colors.white)
                      : Text(isLogin ? 'Увійти' : 'Зареєструватися'),
                ),
                const SizedBox(height: 12),
                TextButton(
                  onPressed: () => setState(() => isLogin = !isLogin),
                  child: Text(
                    isLogin
                        ? 'Немає акаунту? Зареєструватися'
                        : 'Вже є акаунт? Увійти',
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
