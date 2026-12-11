import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/auth_state.dart';
import '../providers/photo_state.dart';

class PhotoPickerDialog extends StatefulWidget {
  const PhotoPickerDialog({
    super.key,
    required this.uid,
    required this.folder,
    required this.presets,
    required this.onSave,
    this.currentUrl,
  });
  final String uid;
  final String folder;
  final List<String> presets;
  final String? currentUrl;
  final Future<void> Function(String, String?) onSave;

  static Future<void> show(
    BuildContext context, {
    required String uid,
    required String folder,
    required List<String> presets,
    String? currentUrl,
    required Future<void> Function(String, String?) onSave,
  }) async {
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => PhotoPickerDialog(
        uid: uid,
        folder: folder,
        presets: presets,
        currentUrl: currentUrl,
        onSave: onSave,
      ),
    );
    if (saved == true && context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Фото оновлено')));
    }
  }

  @override
  State<PhotoPickerDialog> createState() => _PhotoPickerDialogState();
}

class _PhotoPickerDialogState extends State<PhotoPickerDialog> {
  String? _selected;
  @override
  void initState() {
    super.initState();
    _selected = widget.currentUrl;
  }

  Future<void> _saveUrl(String url, String? path) async {
    if (!mounted || context.read<AuthState>().currentUser?.uid != widget.uid) {
      throw Exception('Сеанс завершився. Увійдіть знову.');
    }
    await widget.onSave(url, path);
  }

  Future<void> _save(bool gallery) async {
    final state = context.read<PhotoState>();
    final saved = gallery
        ? await state.fromGallery(widget.uid, widget.folder, _saveUrl)
        : await state.savePreset(_selected!, _saveUrl);
    if (saved && mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<PhotoState>();
    return PopScope(
      canPop: !state.isLoading,
      child: AlertDialog(
        title: const Text('Оберіть фото'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_selected?.isNotEmpty == true)
                Image.network(
                  _selected!,
                  width: 180,
                  height: 140,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) =>
                      const Icon(Icons.broken_image_outlined, size: 80),
                ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: widget.presets
                    .map(
                      (url) => InkWell(
                        onTap: state.isLoading
                            ? null
                            : () => setState(() => _selected = url),
                        child: Container(
                          padding: const EdgeInsets.all(2),
                          decoration: BoxDecoration(
                            border: Border.all(
                              color: _selected == url
                                  ? Colors.green
                                  : Colors.transparent,
                              width: 2,
                            ),
                          ),
                          child: Image.network(
                            url,
                            width: 64,
                            height: 64,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) =>
                                const Icon(Icons.image_outlined, size: 64),
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: state.isLoading ? null : () => _save(true),
                icon: const Icon(Icons.photo_library_outlined),
                label: const Text('Обрати з галереї'),
              ),
              if (state.isLoading)
                const Padding(
                  padding: EdgeInsets.all(12),
                  child: CircularProgressIndicator(),
                ),
              if (state.error != null)
                Text(
                  state.error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: state.isLoading ? null : () => Navigator.pop(context),
            child: const Text('Скасувати'),
          ),
          FilledButton(
            onPressed: state.isLoading || _selected?.isNotEmpty != true
                ? null
                : () => _save(false),
            child: const Text('Зберегти фото'),
          ),
        ],
      ),
    );
  }
}
