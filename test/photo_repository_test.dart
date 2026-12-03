import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:garden_planner/core/photo_config.dart';
import 'package:garden_planner/core/repositories/photo_repository.dart';
import 'package:garden_planner/core/providers/photo_state.dart';

void main() {
  final jpeg = Uint8List.fromList([255, 216, 255, 224, 0, 0]);
  test(
    'Supabase upload uses the configured bucket and returns a public URL',
    () async {
      final client = MockClient((request) async {
        expect(request.method, 'POST');
        expect(
          request.url.path,
          contains('/storage/v1/object/plant-photos/users/test/plants/plant1/'),
        );
        expect(request.headers['apikey'], PhotoConfig.key);
        expect(request.headers['content-type'], 'image/jpeg');
        expect(request.headers['authorization'], isNull);
        expect(request.bodyBytes, jpeg);
        return http.Response('{}', 200);
      });
      final photo = await PhotoRepository(client: client)
          .upload('test', 'plants/plant1', jpeg);
      expect(
        photo.url,
        contains('/object/public/plant-photos/users/test/plants/plant1/'),
      );
      expect(photo.path, endsWith('.jpg'));
      client.close();
    },
  );

  test('Upload rejects non-images and reports a policy error', () async {
    final client = MockClient((_) async => http.Response('{}', 403));
    final repository = PhotoRepository(client: client);
    await expectLater(
      repository.upload('test', 'profile', Uint8List(3)),
      throwsException,
    );
    await expectLater(
      repository.upload('test', 'profile', jpeg),
      throwsA(
        predicate((error) => error.toString().contains('Storage Policies')),
      ),
    );
    client.close();
  });

  test('Photo Provider reports save success and errors', () async {
    final state = PhotoState();
    String? saved;
    expect(
      await state.savePreset(PhotoConfig.plants.first, (url, _) async {
        saved = url;
      }),
      isTrue,
    );
    expect(saved, PhotoConfig.plants.first);
    expect(state.isLoading, isFalse);
    expect(
      await state.savePreset(PhotoConfig.plants.first, (_, _) async {
        throw Exception('Не вдалося зберегти фото');
      }),
      isFalse,
    );
    expect(state.error, 'Не вдалося зберегти фото');
    state.dispose();
  });
}
