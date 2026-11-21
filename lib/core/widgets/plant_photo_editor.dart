import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../models/plant.dart';
import '../providers/garden_state.dart';
import '../providers/photo_upload_state.dart';
import '../repositories/photo_repository.dart';
import '../repositories/supabase_photo_repository.dart';
import 'plant_photo.dart';

/// A self-contained editor. GardenState must be provided by the parent.
class PlantPhotoEditor extends StatefulWidget {
  const PlantPhotoEditor({
    super.key,
    required this.plant,
    this.repository,
    this.picker,
  });

  final Plant plant;
  final PhotoRepository? repository;
  final ImagePicker? picker;

  @override
  State<PlantPhotoEditor> createState() => _PlantPhotoEditorState();
}

class _PlantPhotoEditorState extends State<PlantPhotoEditor> {
  PhotoUploadState? _upload;
  GardenState? _garden;
  String? _ownerId;
  String? _plantId;
  ScaffoldMessengerState? _messenger;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _messenger = ScaffoldMessenger.maybeOf(context);
    final garden = Provider.of<GardenState>(context);
    if (_upload == null ||
        !identical(_garden, garden) ||
        _ownerId != garden.userId) {
      _replaceState(garden);
    }
  }

  @override
  void didUpdateWidget(covariant PlantPhotoEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.plant.id != widget.plant.id ||
        oldWidget.repository != widget.repository ||
        oldWidget.picker != widget.picker) {
      final garden = _garden;
      if (garden != null) _replaceState(garden);
    }
  }

  void _replaceState(GardenState garden) {
    _upload?.dispose();
    _garden = garden;
    _ownerId = garden.userId;
    _plantId = widget.plant.id;
    _upload = PhotoUploadState(
      repository: widget.repository ?? configuredPhotoRepository(),
      picker: widget.picker,
      onCleanupWarning: _showCleanupWarning,
    );
  }

  void _showCleanupWarning(String message) {
    // Cleanup can finish after an account/plant change or route disposal.
    // Keep the ancestor messenger so warnings survive this editor's disposal.
    final messenger = _messenger;
    if (messenger == null) {
      debugPrint(message);
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (messenger.mounted) {
        messenger.showSnackBar(SnackBar(content: Text(message)));
      }
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  Future<void> _confirm(GardenState garden, PhotoUploadState upload) async {
    final userId = garden.userId;
    final plantId = widget.plant.id;
    final plant = garden.plantById(plantId);
    if (userId == null || plant == null) return;
    await upload.confirmUpload(
      userId: userId,
      plantId: plantId,
      oldPhotoPath: plant.photoPath,
      isCurrent: () =>
          mounted &&
          identical(_upload, upload) &&
          _plantId == plantId &&
          garden.userId == userId &&
          garden.plantById(plantId) != null,
      savePhoto: (url, path) => garden.updatePlantPhoto(plantId, url, path),
    );
  }

  @override
  void dispose() {
    _upload?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final garden = context.watch<GardenState>();
    final plant = garden.plantById(widget.plant.id) ?? widget.plant;
    final canEdit = garden.userId != null && garden.plantById(plant.id) != null;
    return ChangeNotifierProvider<PhotoUploadState>.value(
      value: _upload!,
      child: Consumer<PhotoUploadState>(
        builder: (context, upload, _) {
          final colors = Theme.of(context).colorScheme;
          final photoUrl = plant.photoUrl;
          final hasSavedPhoto = photoUrl != null && photoUrl.isNotEmpty;
          return Card(
            clipBehavior: Clip.antiAlias,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.photo_camera_outlined,
                        color: Colors.green.shade700,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Фото рослини',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (hasSavedPhoto) ...[
                    const Text('Збережене фото'),
                    const SizedBox(height: 6),
                    _photoFrame(
                      PlantPhoto(
                        plant: plant,
                        repository: upload.repository,
                        placeholder: _placeholder(
                          'Не вдалося показати збережене фото',
                        ),
                      ),
                    ),
                  ] else if (!upload.hasPreview)
                    _photoFrame(_placeholder('Додайте фото вашої рослини')),
                  if (upload.previewBytes case final bytes?) ...[
                    if (hasSavedPhoto) const SizedBox(height: 12),
                    const Text('Нове фото — попередній перегляд'),
                    const SizedBox(height: 6),
                    _photoFrame(
                      Image.memory(
                        bytes,
                        fit: BoxFit.cover,
                        gaplessPlayback: true,
                        semanticLabel: 'Попередній перегляд фото ${plant.name}',
                        errorBuilder: (context, error, stackTrace) =>
                            _placeholder('Це зображення неможливо показати'),
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Натисніть «Зберегти фото», щоб підтвердити зміну.',
                    ),
                  ],
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: canEdit && !upload.isBusy
                            ? () => upload.selectImage(ImageSource.gallery)
                            : null,
                        icon: const Icon(Icons.photo_library_outlined),
                        label: const Text('Галерея'),
                      ),
                      if (upload.canUseCamera)
                        OutlinedButton.icon(
                          onPressed: canEdit && !upload.isBusy
                              ? () => upload.selectImage(ImageSource.camera)
                              : null,
                          icon: const Icon(Icons.camera_alt_outlined),
                          label: const Text('Камера'),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'JPEG, PNG, GIF або WebP · до 5 МБ',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  if (!canEdit) ...[
                    const SizedBox(height: 8),
                    const Text(
                      'Увійдіть у свій обліковий запис і відкрийте збережену рослину, щоб додати фото.',
                    ),
                  ],
                  if (upload.isBusy) ...[
                    const SizedBox(height: 12),
                    LinearProgressIndicator(
                      value: upload.isUploading ? upload.progress : null,
                      color: Colors.green.shade700,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      upload.isSaving
                          ? 'Збереження змін…'
                          : upload.isUploading
                          ? 'Завантаження: ${(upload.progress * 100).round()}%'
                          : 'Підготовка фото…',
                    ),
                  ],
                  if (upload.error case final error?) ...[
                    const SizedBox(height: 12),
                    Semantics(
                      liveRegion: true,
                      child: Text(error, style: TextStyle(color: colors.error)),
                    ),
                  ],
                  if (upload.warning case final warning?) ...[
                    const SizedBox(height: 12),
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        warning,
                        style: TextStyle(color: Colors.orange.shade900),
                      ),
                    ),
                  ],
                  if (upload.hasPreview) ...[
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        FilledButton.icon(
                          onPressed: canEdit && !upload.isBusy
                              ? () => _confirm(garden, upload)
                              : null,
                          style: FilledButton.styleFrom(
                            backgroundColor: Colors.green.shade700,
                            foregroundColor: Colors.white,
                          ),
                          icon: Icon(
                            upload.error == null ? Icons.check : Icons.refresh,
                          ),
                          label: Text(
                            upload.error == null
                                ? 'Зберегти фото'
                                : 'Спробувати ще раз',
                          ),
                        ),
                        TextButton(
                          onPressed: upload.isBusy ? null : upload.cancel,
                          child: const Text('Скасувати'),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _photoFrame(Widget child) => ClipRRect(
    borderRadius: BorderRadius.circular(16),
    child: SizedBox(
      width: double.infinity,
      height: 200,
      child: ColoredBox(color: Colors.green.shade50, child: child),
    ),
  );

  Widget _placeholder(String text) => Center(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.local_florist_outlined,
            size: 40,
            color: Colors.green.shade700,
          ),
          const SizedBox(height: 8),
          Text(text, textAlign: TextAlign.center),
        ],
      ),
    ),
  );
}
