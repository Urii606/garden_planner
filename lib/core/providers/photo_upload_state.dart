import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';

import '../repositories/photo_repository.dart';
import '../repositories/supabase_photo_repository.dart';

/// Local to a single photo editor; never replaces the saved photo before the
/// caller's metadata write succeeds. Retains successful uploads for save retry.
class PhotoUploadState extends ChangeNotifier {
  PhotoUploadState({
    required this.repository,
    ImagePicker? picker,
    this.onCleanupWarning,
  }) : _picker = picker ?? ImagePicker();

  final PhotoRepository repository;
  final ImagePicker _picker;
  final ValueChanged<String>? onCleanupWarning;
  bool _disposed = false;
  int _generation = 0;
  Uint8List? _previewBytes;
  String? _contentType;
  UploadedPhoto? _uploaded;
  String? _uploadedUserId;
  String? _uploadedPlantId;
  bool _selecting = false;
  bool _uploading = false;
  bool _saving = false;
  double _progress = 0;
  String? _error;
  String? _warning;

  Uint8List? get previewBytes => _previewBytes;
  bool get isSelecting => _selecting;
  bool get isUploading => _uploading;
  bool get isSaving => _saving;
  bool get isBusy => _selecting || _uploading || _saving;
  double get progress => _progress;
  String? get error => _error;
  String? get warning => _warning;
  bool get hasPreview => _previewBytes != null;
  bool get canUseCamera =>
      kIsWeb ||
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;

  bool _active(int generation) => !_disposed && generation == _generation;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  void _cleanupWarning() {
    const message =
        'Не вдалося видалити зайвий файл зі сховища. '
        'Він може залишитися у вашому Storage.';
    _warning = message;
    if (onCleanupWarning != null) {
      onCleanupWarning!(message);
    } else if (_disposed) {
      debugPrint(message);
    }
    _notify();
  }

  Future<void> _remove(String userId, String plantId, String path) async {
    try {
      await repository.remove(userId, plantId, path);
    } catch (_) {
      _cleanupWarning();
    }
  }

  Future<void> _discardUploaded() async {
    final uploaded = _uploaded;
    final userId = _uploadedUserId;
    final plantId = _uploadedPlantId;
    _uploaded = null;
    _uploadedUserId = null;
    _uploadedPlantId = null;
    if (uploaded != null && userId != null && plantId != null) {
      await _remove(userId, plantId, uploaded.path);
    }
  }

  Future<void> selectImage(ImageSource source) async {
    if (_disposed || isBusy) return;
    if (source == ImageSource.camera && !canUseCamera) return;
    final generation = ++_generation;
    _selecting = true;
    _error = null;
    _notify();
    try {
      final file = await _picker.pickImage(
        source: source,
        maxWidth: 2048,
        maxHeight: 2048,
        imageQuality: 85,
      );
      if (!_active(generation) || file == null) return;
      if (await file.length() > maxPlantPhotoBytes) {
        throw const FormatException('Оберіть зображення розміром до 5 МБ.');
      }
      final bytes = await file.readAsBytes();
      if (!_active(generation)) return;
      if (bytes.isEmpty || bytes.length > maxPlantPhotoBytes) {
        throw const FormatException('Оберіть зображення розміром до 5 МБ.');
      }
      final contentType = _imageContentType(bytes);
      if (contentType == null) {
        throw const FormatException(
          'Підтримуються фото JPEG, PNG, GIF та WebP.',
        );
      }
      await _discardUploaded();
      if (!_active(generation)) return;
      _previewBytes = bytes;
      _contentType = contentType;
      _progress = 0;
    } on FormatException catch (error) {
      if (_active(generation)) _error = error.message;
    } catch (_) {
      if (_active(generation)) {
        _error =
            'Не вдалося відкрити фото. Перевірте дозвіл на камеру або галерею.';
      }
    } finally {
      if (_active(generation)) {
        _selecting = false;
        _notify();
      }
    }
  }

  /// Returns true only after persistence succeeds. On persistence failure the
  /// old object is kept, and the new object remains available for a save retry.
  Future<bool> confirmUpload({
    required String userId,
    required String plantId,
    required Future<void> Function(String url, String path) savePhoto,
    String? oldPhotoPath,
    bool Function()? isCurrent,
  }) async {
    if (_disposed || isBusy || !hasPreview) return false;
    final generation = ++_generation;
    bool current() => _active(generation) && (isCurrent?.call() ?? true);
    if (!current()) return false;
    _error = null;
    _uploading = true;
    _notify();
    var committed = false;
    UploadedPhoto? candidate;
    try {
      if (_uploaded != null &&
          (_uploadedUserId != userId || _uploadedPlantId != plantId)) {
        await _discardUploaded();
      }
      if (!current()) {
        await _discardUploaded();
        return false;
      }
      candidate = _uploaded;
      if (candidate == null) {
        candidate = await repository.upload(
          userId,
          plantId,
          _previewBytes!,
          _contentType!,
          (value) {
            if (current()) {
              _progress = value.clamp(0, 1);
              _notify();
            }
          },
        );
        if (!current()) {
          await _remove(userId, plantId, candidate.path);
          return false;
        }
        _uploaded = candidate;
        _uploadedUserId = userId;
        _uploadedPlantId = plantId;
      }
      if (!current()) {
        await _discardUploaded();
        return false;
      }
      _uploading = false;
      _saving = true;
      _progress = 1;
      _notify();
      if (!current()) {
        await _discardUploaded();
        return false;
      }
      await savePhoto(candidate.url, candidate.path);
      committed = true;
      // Detach the saved object before cleanup, including when disposed during
      // the write. It must never be deleted as an abandoned upload.
      _uploaded = null;
      _uploadedUserId = null;
      _uploadedPlantId = null;
      if (oldPhotoPath != null &&
          oldPhotoPath.isNotEmpty &&
          oldPhotoPath != candidate.path) {
        await _remove(userId, plantId, oldPhotoPath);
      }
      if (_active(generation)) {
        _previewBytes = null;
        _contentType = null;
      }
      return true;
    } catch (error) {
      if (error is PhotoUploadCleanupException) _cleanupWarning();
      if (!current()) {
        if (!committed) await _discardUploaded();
      } else {
        final uploadError = error is PhotoUploadCleanupException
            ? error.uploadError
            : error;
        _error = _saving
            ? 'Фото завантажено, але зміни не збережено. Попереднє фото збережено. '
                  'Спробуйте зберегти ще раз.'
            : uploadError is SupabasePhotoException
            ? 'Помилка Supabase Storage (${uploadError.operation}, HTTP ${uploadError.statusCode}'
                  '${uploadError.code == null ? '' : ', ${uploadError.code}'}). '
                  'Перевірте налаштування сховища та доступу.'
            : 'Не вдалося завантажити фото. Перевірте з’єднання та спробуйте ще раз.';
      }
      return false;
    } finally {
      if (_active(generation)) {
        _uploading = false;
        _saving = false;
        _notify();
      }
    }
  }

  Future<void> cancel() async {
    if (_disposed || isBusy) return;
    ++_generation;
    _previewBytes = null;
    _contentType = null;
    _error = null;
    _progress = 0;
    _selecting = true;
    _notify();
    await _discardUploaded();
    _selecting = false;
    _notify();
  }

  @override
  void dispose() {
    _disposed = true;
    ++_generation;
    // A running confirmation owns cleanup until its save result is known.
    if (!_uploading && !_saving) unawaited(_discardUploaded());
    super.dispose();
  }

  static String? _imageContentType(Uint8List bytes) {
    bool starts(List<int> signature) =>
        bytes.length >= signature.length &&
        List.generate(
          signature.length,
          (index) => bytes[index] == signature[index],
        ).every((matches) => matches);
    if (starts([0xff, 0xd8, 0xff])) return 'image/jpeg';
    if (starts([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a])) {
      return 'image/png';
    }
    if (starts([0x47, 0x49, 0x46, 0x38, 0x37, 0x61]) ||
        starts([0x47, 0x49, 0x46, 0x38, 0x39, 0x61])) {
      return 'image/gif';
    }
    if (bytes.length >= 12 &&
        starts([0x52, 0x49, 0x46, 0x46]) &&
        bytes[8] == 0x57 &&
        bytes[9] == 0x45 &&
        bytes[10] == 0x42 &&
        bytes[11] == 0x50) {
      return 'image/webp';
    }
    return null;
  }
}
