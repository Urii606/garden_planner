import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import 'package:firebase_storage/firebase_storage.dart';

const maxPlantPhotoBytes = 5 * 1024 * 1024;

class UploadedPhoto {
  const UploadedPhoto({required this.url, required this.path});

  final String url;
  final String path;
}

abstract class PhotoRepository {
  Future<UploadedPhoto> upload(
    String userId,
    String plantId,
    Uint8List bytes,
    String contentType,
    void Function(double) progress,
  );

  Future<void> remove(String userId, String plantId, String path);
}

/// Optional capability for private backends whose download URLs expire.
abstract interface class PhotoUrlResolver {
  bool canResolve(String path);
  Duration get refreshInterval;
  Future<String> resolveUrl(String userId, String plantId, String path);
}

/// An upload failed and its potentially created object could not be removed.
class PhotoUploadCleanupException implements Exception {
  const PhotoUploadCleanupException({
    required this.uploadError,
    required this.cleanupError,
    required this.path,
  });

  final Object uploadError;
  final Object cleanupError;
  final String path;

  @override
  String toString() => 'Photo upload failed; Storage cleanup also failed.';
}

/// Stores each replacement separately, so failed metadata writes cannot
/// overwrite the currently saved image. Uses bytes on every platform.
class FirebasePhotoRepository implements PhotoRepository {
  FirebasePhotoRepository({this.storage});

  final FirebaseStorage? storage;
  final Random _random = Random.secure();

  static const _extensions = {
    'image/jpeg': 'jpg',
    'image/png': 'png',
    'image/gif': 'gif',
    'image/webp': 'webp',
  };

  static String _prefix(String userId, String plantId) {
    for (final segment in [userId, plantId]) {
      if (segment.isEmpty ||
          segment == '.' ||
          segment == '..' ||
          segment.contains(RegExp(r'[/\\\x00-\x1f\x7f]'))) {
        throw ArgumentError('Invalid photo owner or plant ID.');
      }
    }
    return 'users/$userId/plants/$plantId/';
  }

  @override
  Future<UploadedPhoto> upload(
    String userId,
    String plantId,
    Uint8List bytes,
    String contentType,
    void Function(double) progress,
  ) async {
    final prefix = _prefix(userId, plantId);
    final extension = _extensions[contentType];
    if (extension == null ||
        bytes.isEmpty ||
        bytes.length > maxPlantPhotoBytes) {
      throw ArgumentError('Choose a JPEG, PNG, GIF or WebP image up to 5 MB.');
    }
    final nonce = List.generate(
      16,
      (_) => _random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
    final path =
        '$prefix${DateTime.now().microsecondsSinceEpoch}_$nonce.$extension';
    final reference = (storage ?? FirebaseStorage.instance).ref(path);
    final task = reference.putData(
      bytes,
      SettableMetadata(
        contentType: contentType,
        cacheControl: 'private,max-age=3600',
      ),
    );
    StreamSubscription<TaskSnapshot>? subscription;
    try {
      subscription = task.snapshotEvents.listen(
        (snapshot) {
          final total = snapshot.totalBytes;
          progress(
            total == 0 ? 0 : (snapshot.bytesTransferred / total).clamp(0, 1),
          );
        },
        // The awaited task below is the single source of upload errors.
        onError: (Object _) {},
      );
      await task;
      final url = await reference.getDownloadURL();
      progress(1);
      return UploadedPhoto(url: url, path: path);
    } catch (uploadError, stackTrace) {
      try {
        await remove(userId, plantId, path);
      } catch (cleanupError) {
        throw PhotoUploadCleanupException(
          uploadError: uploadError,
          cleanupError: cleanupError,
          path: path,
        );
      }
      Error.throwWithStackTrace(uploadError, stackTrace);
    } finally {
      await subscription?.cancel();
    }
  }

  @override
  Future<void> remove(String userId, String plantId, String path) async {
    final prefix = _prefix(userId, plantId);
    final filename = path.startsWith(prefix)
        ? path.substring(prefix.length)
        : '';
    if (filename.isEmpty ||
        filename == '.' ||
        filename == '..' ||
        filename.contains(RegExp(r'[/\\\x00-\x1f\x7f]'))) {
      throw ArgumentError('Photo path does not belong to this user and plant.');
    }
    try {
      await (storage ?? FirebaseStorage.instance).ref(path).delete();
    } on FirebaseException catch (error) {
      if (error.code != 'object-not-found') rethrow;
    }
  }
}
