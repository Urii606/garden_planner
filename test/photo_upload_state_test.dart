import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:garden_planner/core/providers/photo_upload_state.dart';
import 'package:garden_planner/core/repositories/photo_repository.dart';
import 'package:garden_planner/core/repositories/supabase_photo_repository.dart';

const _old = 'users/alice/plants/rose/old.png';
const _new = 'users/alice/plants/rose/new.png';
const _uploaded = UploadedPhoto(
  url: 'https://example.test/new.png',
  path: _new,
);
final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+aA1cAAAAASUVORK5CYII=',
);

class _Picker extends ImagePicker {
  _Picker(this.bytes);
  final Uint8List bytes;

  @override
  Future<XFile?> pickImage({
    required ImageSource source,
    double? maxWidth,
    double? maxHeight,
    int? imageQuality,
    CameraDevice preferredCameraDevice = CameraDevice.rear,
    bool requestFullMetadata = true,
  }) async => XFile.fromData(bytes, name: 'photo.png', mimeType: 'image/png');
}

class _Repository implements PhotoRepository {
  int uploads = 0;
  final removed = <String>[];
  bool cleanupFails = false;
  Completer<UploadedPhoto>? pendingUpload;
  Object? uploadError;

  @override
  Future<UploadedPhoto> upload(
    String userId,
    String plantId,
    Uint8List bytes,
    String contentType,
    void Function(double) progress,
  ) async {
    uploads++;
    if (uploadError case final error?) throw error;
    progress(0.5);
    return pendingUpload == null ? _uploaded : await pendingUpload!.future;
  }

  @override
  Future<void> remove(String userId, String plantId, String path) async {
    if (cleanupFails) throw StateError('Storage unavailable');
    removed.add(path);
  }
}

Future<PhotoUploadState> _select(_Repository repository) async {
  final state = PhotoUploadState(repository: repository, picker: _Picker(_png));
  await state.selectImage(ImageSource.gallery);
  expect(state.hasPreview, isTrue);
  return state;
}

Future<bool> _confirm(
  PhotoUploadState state,
  Future<void> Function(String, String) save, {
  bool Function()? isCurrent,
}) => state.confirmUpload(
  userId: 'alice',
  plantId: 'rose',
  oldPhotoPath: _old,
  savePhoto: save,
  isCurrent: isCurrent,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('shows the underlying Supabase error when cleanup also fails', () async {
    final repository = _Repository()
      ..uploadError = const PhotoUploadCleanupException(
        uploadError: SupabasePhotoException('upload', 403),
        cleanupError: SupabasePhotoException('delete', 403),
        path: 'supabase:plant-photos/example',
      );
    final state = await _select(repository);
    addTearDown(state.dispose);
    expect(await _confirm(state, (_, _) async {}), isFalse);
    expect(state.error, contains('upload, HTTP 403'));
    expect(state.warning, isNotNull);
  });

  test('selection waits for confirmation and preserves old file until save commits', () async {
    final repository = _Repository();
    final state = await _select(repository);
    addTearDown(state.dispose);
    expect(repository.uploads, 0);
    final saved = Completer<void>();
    final saving = Completer<void>();
    final result = _confirm(state, (url, path) {
      expect(url, _uploaded.url);
      expect(path, _new);
      saving.complete();
      return saved.future;
    });
    await saving.future;
    expect(state.isSaving, isTrue);
    expect(repository.removed, isEmpty);
    saved.complete();
    expect(await result, isTrue);
    expect(repository.removed, [_old]);
    expect(state.previewBytes, isNull);
  });

  test(
    'save failure retains old file and retries without a duplicate upload',
    () async {
      final repository = _Repository();
      final state = await _select(repository);
      addTearDown(state.dispose);
      expect(
        await _confirm(
          state,
          (_, _) async => throw StateError('Firestore failed'),
        ),
        isFalse,
      );
      expect(state.error, isNotNull);
      expect(state.hasPreview, isTrue);
      expect(repository.removed, isEmpty);
      expect(await _confirm(state, (_, _) async {}), isTrue);
      expect(repository.uploads, 1);
      expect(repository.removed, [_old]);
    },
  );

  test('cancel after save failure deletes only the new orphan', () async {
    final repository = _Repository();
    final state = await _select(repository);
    addTearDown(state.dispose);
    await _confirm(state, (_, _) async => throw StateError('Save failed'));
    await state.cancel();
    expect(repository.removed, [_new]);
    expect(state.hasPreview, isFalse);
    expect(state.error, isNull);
  });

  test(
    'dispose during upload cleans its result and never writes metadata',
    () async {
      final repository = _Repository()
        ..pendingUpload = Completer<UploadedPhoto>();
      final state = await _select(repository);
      var saves = 0;
      final result = _confirm(state, (_, _) async {
        saves++;
      });
      state.dispose();
      repository.pendingUpload!.complete(_uploaded);
      expect(await result, isFalse);
      expect(saves, 0);
      expect(repository.removed, [_new]);
    },
  );

  test(
    'dispose during successful save never deletes the committed new file',
    () async {
      final repository = _Repository();
      final state = await _select(repository);
      final saving = Completer<void>();
      final saved = Completer<void>();
      final result = _confirm(state, (_, _) {
        saving.complete();
        return saved.future;
      });
      await saving.future;
      state.dispose();
      saved.complete();
      expect(await result, isTrue);
      expect(repository.removed, [_old]);
    },
  );

  test(
    'dispose during failed save cleans new file and preserves old file',
    () async {
      final repository = _Repository();
      final state = await _select(repository);
      final saving = Completer<void>();
      final saved = Completer<void>();
      final result = _confirm(state, (_, _) {
        saving.complete();
        return saved.future;
      });
      await saving.future;
      state.dispose();
      saved.completeError(StateError('Save failed'));
      expect(await result, isFalse);
      expect(repository.removed, [_new]);
    },
  );

  test('stale owner after upload cannot save photo metadata', () async {
    final repository = _Repository()
      ..pendingUpload = Completer<UploadedPhoto>();
    final state = await _select(repository);
    addTearDown(state.dispose);
    var current = true;
    var saves = 0;
    final result = _confirm(state, (_, _) async {
      saves++;
    }, isCurrent: () => current);
    current = false;
    repository.pendingUpload!.complete(_uploaded);
    expect(await result, isFalse);
    expect(saves, 0);
    expect(repository.removed, [_new]);
  });

  test(
    'cleanup failure warns explicitly without misreporting a committed save',
    () async {
      final repository = _Repository()..cleanupFails = true;
      final warnings = <String>[];
      final state = PhotoUploadState(
        repository: repository,
        picker: _Picker(_png),
        onCleanupWarning: warnings.add,
      );
      addTearDown(state.dispose);
      await state.selectImage(ImageSource.gallery);
      expect(await _confirm(state, (_, _) async {}), isTrue);
      expect(state.warning, isNotEmpty);
      expect(warnings, hasLength(1));
      expect(state.error, isNull);
      expect(state.hasPreview, isFalse);
    },
  );

  test('invalid image cannot be confirmed', () async {
    final repository = _Repository();
    final state = PhotoUploadState(
      repository: repository,
      picker: _Picker(Uint8List(10)),
    );
    addTearDown(state.dispose);
    await state.selectImage(ImageSource.gallery);
    expect(state.hasPreview, isFalse);
    expect(state.error, isNotNull);
    expect(await _confirm(state, (_, _) async {}), isFalse);
    expect(repository.uploads, 0);
  });

  test('Firebase deletion rejects foreign or nested paths without initializing Firebase', () async {
    final repository = FirebasePhotoRepository();
    for (final path in [
      'users/bob/plants/rose/a.png',
      'users/alice/plants/rose2/a.png',
      '$_old/extra',
      'users/alice/plants/rose/..',
    ]) {
      await expectLater(
        repository.remove('alice', 'rose', path),
        throwsArgumentError,
      );
    }
  });
}
