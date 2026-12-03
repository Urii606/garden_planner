import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/auth_state.dart';
import 'custom_field.dart';

class PasswordDialog extends StatefulWidget {
  const PasswordDialog({super.key});
  @override
  State<PasswordDialog> createState() => _PasswordDialogState();
}

class _PasswordDialogState extends State<PasswordDialog> {
  final _form = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _saving = false;
  String? _error;
  @override
  void dispose() {
    _current.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || !_form.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await context.read<AuthState>().changePassword(
        currentPassword: _current.text,
        newPassword: _password.text,
      );
      if (mounted) Navigator.pop(context, true);
    } on FirebaseAuthException catch (error) {
      if (mounted) {
        setState(
          () => _error = switch (error.code) {
            'invalid-credential' ||
            'wrong-password' => 'Неправильний поточний пароль.',
            'weak-password' => 'Новий пароль надто простий.',
            'network-request-failed' => 'Перевірте підключення до інтернету.',
            'too-many-requests' => 'Забагато спроб. Зачекайте й повторіть.',
            _ => 'Не вдалося змінити пароль. Увійдіть повторно та спробуйте ще раз.',
          },
        );
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Не вдалося змінити пароль. Спробуйте ще раз.');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving,
    child: AlertDialog(
      title: const Text('Зміна пароля'),
      content: SingleChildScrollView(
        child: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Підтвердьте вхід поточним паролем.'),
              const SizedBox(height: 12),
              CustomField(
                controller: _current,
                label: 'Поточний пароль',
                isPassword: true,
                validator: (value) => value?.isNotEmpty == true
                    ? null
                    : 'Введіть поточний пароль',
              ),
              CustomField(
                controller: _password,
                label: 'Новий пароль',
                isPassword: true,
                validator: (value) =>
                    value != null &&
                        value.length >= 6 &&
                        value.trim().isNotEmpty
                    ? null
                    : 'Мінімум 6 символів',
              ),
              CustomField(
                controller: _confirm,
                label: 'Підтвердіть новий пароль',
                isPassword: true,
                validator: (value) =>
                    value == _password.text ? null : 'Паролі не збігаються',
              ),
              if (_error != null)
                Text(_error!, style: const TextStyle(color: Colors.red)),
              if (_saving) const LinearProgressIndicator(),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: const Text('Скасувати'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: const Text('Змінити пароль'),
        ),
      ],
    ),
  );
}
