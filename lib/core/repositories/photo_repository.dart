import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../photo_config.dart';

class UploadedPhoto {
  const UploadedPhoto(this.url, this.path);
  final String url;
  final String path;
}

class PhotoRepository {
  PhotoRepository({this.client});
  final http.Client? client;

  Future<UploadedPhoto> upload(
    String uid,
    String folder,
    Uint8List bytes,
  ) async {
    if (bytes.length > 5 * 1024 * 1024) {
      throw Exception('Фото має бути меншим за 5 МБ.');
    }
    String extension;
    String mime;
    if (bytes.length >= 3 &&
        bytes[0] == 255 &&
        bytes[1] == 216 &&
        bytes[2] == 255) {
      extension = 'jpg';
      mime = 'image/jpeg';
    } else if (bytes.length >= 8 &&
        bytes[0] == 137 &&
        bytes[1] == 80 &&
        bytes[2] == 78 &&
        bytes[3] == 71) {
      extension = 'png';
      mime = 'image/png';
    } else if (bytes.length >= 12 &&
        String.fromCharCodes(bytes.sublist(0, 4)) == 'RIFF' &&
        String.fromCharCodes(bytes.sublist(8, 12)) == 'WEBP') {
      extension = 'webp';
      mime = 'image/webp';
    } else {
      throw Exception('Оберіть зображення JPEG, PNG або WebP.');
    }
    final path =
        'users/$uid/$folder/${DateTime.now().microsecondsSinceEpoch}.$extension';
    final activeClient = client ?? http.Client();
    try {
      final response = await activeClient
          .post(
            Uri.parse(
              '${PhotoConfig.url}/storage/v1/object/${PhotoConfig.bucket}/$path',
            ),
            headers: {
              'apikey': PhotoConfig.key,
              'Content-Type': mime,
              'x-upsert': 'false',
            },
            body: bytes,
          )
          .timeout(const Duration(seconds: 30));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Exception(
          response.statusCode == 403 || response.statusCode == 400
              ? 'Не вдалося завантажити фото. Перевірте Storage Policies у Supabase.'
              : 'Не вдалося завантажити фото. Спробуйте ще раз.',
        );
      }
      return UploadedPhoto(
        '${PhotoConfig.url}/storage/v1/object/public/${PhotoConfig.bucket}/$path',
        path,
      );
    } finally {
      if (client == null) activeClient.close();
    }
  }
}
