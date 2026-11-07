import 'package:flutter/material.dart';
import 'custom_field.dart';

class ForgotPasswordDialog extends StatelessWidget {
  const ForgotPasswordDialog({super.key});

  static void show(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => const ForgotPasswordDialog(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Відновлення пароля'),
      content: const Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('Введіть ваш Email для отримання інструкції з відновлення пароля:'),
          SizedBox(height: 12),
          CustomField(label: 'Email', icon: Icons.email_outlined),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Скасувати'),
        ),
        ElevatedButton(
          onPressed: () {
            Navigator.pop(context);
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Інструкції надіслано на пошту!')),
            );
          },
          child: const Text('Надіслати'),
        ),
      ],
    );
  }
}