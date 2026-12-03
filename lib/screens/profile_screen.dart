import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/providers/auth_state.dart';
import '../core/widgets/custom_field.dart';
import '../core/widgets/forgot_password_dialog.dart';
import 'auth_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  AuthState get _authRepo => context.read<AuthState>();
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;

  bool _isSaving = false;

  // Набір готових HTTPS-посилань для вибору аватара (вимога ЛР №4)[cite: 15]
  final List<String> _presetAvatars = [
    'https://images.unsplash.com/photo-1534528741775-53994a69daeb?w=300',
    'https://images.unsplash.com/photo-1507003211169-0a1dd7228f2d?w=300',
    'https://images.unsplash.com/photo-1438761681033-6461ffad8d80?w=300',
    'https://images.unsplash.com/photo-1500648767791-00dcc994a43e?w=300',
  ];

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(
      text: _authRepo.currentUser?.displayName ?? '',
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  // Генерація ініціалів (наприклад, "Олена Коваленко" -> "ОК")
  String _getInitials(String? name) {
    if (name == null || name.trim().isEmpty) return 'К';
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return parts[0][0].toUpperCase();
  }

  // Збереження нового імені[cite: 12]
  Future<void> _saveProfileChanges() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);
    try {
      await _authRepo.updateDisplayName(_nameController.text.trim());
      if (mounted) {
        setState(() {}); // Оновлюємо заголовок імені та ініціали на екрані
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Зміни профілю збережено')),
        );
      }
    } on FirebaseAuthException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message ?? 'Помилка оновлення профілю')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  // Діалог вибору фото профілю (готові HTTPS-варіанти або власний URL)[cite: 15]
  void _showAvatarPickerDialog() {
    final urlController = TextEditingController(
      text: _authRepo.currentUser?.photoURL ?? '',
    );
    String previewUrl = urlController.text;
    bool isUpdatingPhoto = false;

    showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          Future<void> applyPhoto(String url) async {
            if (!url.startsWith('https://')) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Посилання має починатися з https://'),
                ),
              );
              return;
            }
            setDialogState(() => isUpdatingPhoto = true);
            try {
              await _authRepo.updatePhotoURL(url.trim());
              if (mounted && dialogContext.mounted) {
                setState(() {});
                Navigator.pop(dialogContext);
                ScaffoldMessenger.of(this.context).showSnackBar(
                  const SnackBar(content: Text('Фото профілю оновлено')),
                );
              }
            } catch (e) {
              if (mounted) {
                ScaffoldMessenger.of(this.context).showSnackBar(
                  const SnackBar(content: Text('Не вдалося оновити фото')),
                );
              }
            } finally {
              if (context.mounted) {
                setDialogState(() => isUpdatingPhoto = false);
              }
            }
          }

          return AlertDialog(
            title: const Text('Фото профілю'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Попередній перегляд
                  CircleAvatar(
                    radius: 40,
                    backgroundColor: const Color(0xFFD6EAD2),
                    backgroundImage: previewUrl.startsWith('https://')
                        ? NetworkImage(previewUrl)
                        : null,
                    child: !previewUrl.startsWith('https://')
                        ? const Icon(
                            Icons.person,
                            size: 40,
                            color: Color(0xFF235D27),
                          )
                        : null,
                  ),
                  const SizedBox(height: 16),
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Оберіть із готових:',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: _presetAvatars.map((url) {
                      return GestureDetector(
                        onTap: () {
                          setDialogState(() {
                            previewUrl = url;
                            urlController.text = url;
                          });
                        },
                        child: Container(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: previewUrl == url
                                  ? const Color(0xFF2E7D32)
                                  : Colors.transparent,
                              width: 2.5,
                            ),
                          ),
                          child: CircleAvatar(
                            radius: 22,
                            backgroundImage: NetworkImage(url),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: urlController,
                    decoration: InputDecoration(
                      labelText: 'Або вставте HTTPS-посилання',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onChanged: (val) =>
                        setDialogState(() => previewUrl = val.trim()),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: isUpdatingPhoto
                    ? null
                    : () => Navigator.pop(dialogContext),
                child: const Text('Скасувати'),
              ),
              ElevatedButton(
                onPressed: isUpdatingPhoto
                    ? null
                    : () => applyPhoto(urlController.text),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2E7D32),
                  foregroundColor: Colors.white,
                ),
                child: isUpdatingPhoto
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('Обрати'),
              ),
            ],
          );
        },
      ),
    );
  }

  void _showChangePasswordSheet(BuildContext context) {
    final sheetFormKey = GlobalKey<FormState>();
    final newPasswordController = TextEditingController();
    final confirmPasswordController = TextEditingController();
    bool isLoading = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) {
          Future<void> handleChangePassword() async {
            if (!sheetFormKey.currentState!.validate()) return;

            setSheetState(() => isLoading = true);
            try {
              await _authRepo.updatePassword(
                newPassword: newPasswordController.text.trim(),
              );

              if (context.mounted) {
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Пароль успішно змінено')),
                );
              }
            } on FirebaseAuthException catch (e) {
              if (e.code == 'requires-recent-login') {
                if (context.mounted) {
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Сесія застаріла. Будь ласка, увійдіть в акаунт знову для зміни пароля.',
                      ),
                      duration: Duration(seconds: 4),
                    ),
                  );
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
                    SnackBar(
                      content: Text(e.message ?? 'Не вдалося змінити пароль'),
                    ),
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
              key: sheetFormKey,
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
                    validator: (val) => val == null || val.length < 6
                        ? 'Пароль має містити щонайменше 6 символів'
                        : null,
                  ),
                  CustomField(
                    controller: confirmPasswordController,
                    label: 'Підтвердіть новий пароль',
                    icon: Icons.check_circle_outline,
                    isPassword: true,
                    validator: (val) {
                      if (val == null || val.isEmpty) {
                        return 'Підтвердіть пароль';
                      }
                      if (val != newPasswordController.text) {
                        return 'Паролі не збігаються';
                      }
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
                      backgroundColor: const Color(0xFF2E7D32),
                      foregroundColor: Colors.white,
                    ),
                    child: isLoading
                        ? const CircularProgressIndicator(color: Colors.white)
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
              await _authRepo.signOut();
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
    final user = context.watch<AuthState>().currentUser;
    final displayName =
        (user?.displayName != null && user!.displayName!.isNotEmpty)
        ? user.displayName!
        : 'Користувач';
    final photoUrl = user?.photoURL;

    return Scaffold(
      backgroundColor: const Color(0xFFF6F8F4),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        title: const Text(
          'Мій профіль',
          style: TextStyle(fontWeight: FontWeight.w500, color: Colors.black87),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Аватар з іконкою камери
              Center(
                child: GestureDetector(
                  onTap: _showAvatarPickerDialog,
                  child: Stack(
                    children: [
                      CircleAvatar(
                        radius: 48,
                        backgroundColor: const Color(0xFFD6EAD2),
                        backgroundImage:
                            (photoUrl != null && photoUrl.isNotEmpty)
                            ? NetworkImage(photoUrl)
                            : null,
                        child: (photoUrl == null || photoUrl.isEmpty)
                            ? Text(
                                _getInitials(displayName),
                                style: const TextStyle(
                                  fontSize: 32,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF235D27),
                                ),
                              )
                            : null,
                      ),
                      Positioned(
                        bottom: 0,
                        right: 0,
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: const BoxDecoration(
                            color: Color(0xFF2E7D32),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.camera_alt,
                            color: Colors.white,
                            size: 18,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Ім'я та Email під аватаром
              Text(
                displayName,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                user?.email ?? 'Електронна пошта відсутня',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.grey, fontSize: 14),
              ),
              const SizedBox(height: 28),

              // Секція "Особисті дані"
              const Text(
                'Особисті дані',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _nameController,
                validator: (val) =>
                    val == null || val.trim().isEmpty ? "Введіть ім'я" : null,
                decoration: InputDecoration(
                  hintText: "Ім'я",
                  prefixIcon: const Icon(
                    Icons.person_outline,
                    color: Colors.black54,
                  ),
                  filled: true,
                  fillColor: Colors.white.withValues(alpha: 0.6),
                  contentPadding: const EdgeInsets.symmetric(vertical: 16),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: Colors.black38),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: Colors.black38),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(
                      color: Color(0xFF2E7D32),
                      width: 1.5,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 24),

              // Секція "Безпека"
              const Text(
                'Безпека',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
              ),
              const SizedBox(height: 10),
              Material(
                color: const Color(0xFFECEFE9),
                borderRadius: BorderRadius.circular(14),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => _showChangePasswordSheet(context),
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                    child: Row(
                      children: [
                        Icon(Icons.shield_outlined, color: Colors.black54),
                        SizedBox(width: 14),
                        Expanded(
                          child: Text(
                            'Змінити пароль',
                            style: TextStyle(
                              fontSize: 15,
                              color: Colors.black87,
                            ),
                          ),
                        ),
                        Icon(Icons.chevron_right, color: Colors.black54),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 32),

              // Кнопка "Зберегти зміни"
              ElevatedButton(
                onPressed: _isSaving ? null : _saveProfileChanges,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2E7D32),
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(52),
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(26),
                  ),
                ),
                child: _isSaving
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: Colors.white,
                        ),
                      )
                    : const Text(
                        'Зберегти зміни',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
              ),
              const SizedBox(height: 12),

              // Кнопка "Вийти з акаунту"
              OutlinedButton.icon(
                onPressed: () => _logout(context),
                icon: const Icon(
                  Icons.logout,
                  color: Color(0xFFD32F2F),
                  size: 20,
                ),
                label: const Text(
                  'Вийти з акаунту',
                  style: TextStyle(
                    color: Color(0xFFD32F2F),
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                  side: const BorderSide(color: Colors.black38),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(26),
                  ),
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}
