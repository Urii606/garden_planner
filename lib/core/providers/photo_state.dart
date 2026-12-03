import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';

import '../repositories/photo_repository.dart';

class PhotoState extends ChangeNotifier {
  PhotoState({PhotoRepository? repository, ImagePicker? picker})
    : _repository = repository ?? PhotoRepository(),
      _picker = picker ?? ImagePicker();
  final PhotoRepository _repository;
  final ImagePicker _picker;
  bool isLoading = false;
  String? error;

  Future<bool> savePreset(
    String url,
    Future<void> Function(String, String?) save,
  ) => _run(() async {
    await save(url, null);
    return true;
  });

  Future<bool> fromGallery(
    String uid,
    String folder,
    Future<void> Function(String, String?) save,
  ) => _run(() async {
    final file = await _picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1600,
      maxHeight: 1600,
      imageQuality: 85,
    );
    if (file == null) return false;
    final uploaded = await _repository.upload(
      uid,
      folder,
      await file.readAsBytes(),
    );
    await save(uploaded.url, uploaded.path);
    return true;
  });

  Future<bool> _run(Future<bool> Function() action) async {
    if (isLoading) return false;
    isLoading = true;
    error = null;
    notifyListeners();
    try {
      return await action();
    } catch (e) {
      error = e.toString().replaceFirst('Exception: ', '');
      return false;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }
}
