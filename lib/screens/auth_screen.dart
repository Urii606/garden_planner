import 'package:flutter/material.dart';
import '../core/widgets/custom_field.dart';
import '../core/widgets/forgot_password_dialog.dart';
import 'main_navigation_screen.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  bool isLogin = true;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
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
                const CustomField(label: "Ім'я та прізвище", icon: Icons.person_outline),
              const CustomField(label: 'Електронна пошта', icon: Icons.email_outlined),
              const CustomField(label: 'Пароль', icon: Icons.lock_outline, isPassword: true),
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
                onPressed: () {
                  Navigator.pushReplacement(
                    context,
                    MaterialPageRoute(builder: (_) => const MainNavigationScreen()),
                  );
                },
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size.fromHeight(50),
                  backgroundColor: Colors.green.shade700,
                  foregroundColor: Colors.white,
                ),
                child: Text(isLogin ? 'Увійти' : 'Зареєструватися'),
              ),
              const SizedBox(height: 12),
              TextButton(
                onPressed: () => setState(() => isLogin = !isLogin),
                child: Text(
                  isLogin ? 'Немає акаунту? Зареєструватися' : 'Вже є акаунт? Увійти',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}