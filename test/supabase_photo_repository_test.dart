import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:garden_planner/core/repositories/photo_repository.dart';
import 'package:garden_planner/core/repositories/supabase_photo_repository.dart';

const _storedPath = 'supabase:plant-photos/users/alice/plants/rose/photo.png';

SupabasePhotoRepository _repository(
  Future<http.Response> Function(http.Request) handler, {
  Future<String> Function(String)? tokenProvider,
}) => SupabasePhotoRepository(
  url: 'https://example.supabase.co',
  anonKey: 'sb_publishable_test',
  client: MockClient(handler),
  idTokenProvider: tokenProvider ?? (_) async => 'firebase-id-token',
);

http.Response _signed(http.Request request) => http.Response(
  jsonEncode({
    'signedURL':
        '${request.url.path.replaceFirst('/storage/v1', '')}?token=test',
  }),
  200,
);

void main() {
  test(
    'exposes a known storage error code without leaking response details',
    () async {
      final repo = _repository(
        (request) async => request.method == 'DELETE'
            ? http.Response('[]', 200)
            : http.Response(
                '{"code":"InvalidRequest","message":"private detail"}',
                400,
              ),
      );
      await expectLater(
        repo.upload('alice', 'rose', Uint8List(1), 'image/png', (_) {}),
        throwsA(
          isA<SupabasePhotoException>()
              .having((error) => error.code, 'code', 'InvalidRequest')
              .having(
                (error) => error.toString(),
                'description',
                isNot(contains('private detail')),
              ),
        ),
      );
    },
  );

  test('private upload, signing, renewal and delete use owner token and exact path', () async {
    final requests = <http.Request>[];
    var tokens = 0;
    final repo = _repository(
      (request) async {
        requests.add(request);
        if (request.url.path.contains('/object/sign/')) return _signed(request);
        return http.Response(request.method == 'DELETE' ? '[]' : '{}', 200);
      },
      tokenProvider: (userId) async {
        expect(userId, 'alice');
        return 'token-${++tokens}';
      },
    );
    final progress = <double>[];
    final photo = await repo.upload(
      'alice',
      'rose',
      Uint8List.fromList([1, 2, 3]),
      'image/png',
      progress.add,
    );
    expect(progress, [0, 1]);
    expect(
      photo.path,
      startsWith('supabase:plant-photos/users/alice/plants/rose/'),
    );
    expect(
      photo.url,
      startsWith('https://example.supabase.co/storage/v1/object/sign/'),
    );
    expect(photo.url, contains('?token=test'));
    expect(requests.first.method, 'POST');
    expect(requests.first.bodyBytes, [1, 2, 3]);
    expect(requests.first.headers['x-upsert'], 'false');
    expect(requests.first.headers['content-type'], 'image/png');
    expect(jsonDecode(requests[1].body), {'expiresIn': 3600});
    await repo.resolveUrl('alice', 'rose', photo.path);
    await repo.remove('alice', 'rose', photo.path);
    expect(requests.last.method, 'DELETE');
    expect(requests.last.url.path, '/storage/v1/object/plant-photos');
    expect(jsonDecode(requests.last.body), {
      'prefixes': [photo.path.substring('supabase:plant-photos/'.length)],
    });
    for (var index = 0; index < requests.length; index++) {
      expect(
        requests[index].headers['authorization'],
        'Bearer token-${index + 1}',
      );
      expect(requests[index].headers['apikey'], 'sb_publishable_test');
      expect(requests[index].followRedirects, isFalse);
    }
    expect(tokens, 4);
  });

  test(
    'invalid owners, paths, types and size are rejected before HTTP',
    () async {
      var calls = 0;
      final repo = _repository((request) async {
        calls++;
        return http.Response('{}', 200);
      });
      for (final path in [
        _storedPath.replaceFirst('/alice/', '/bob/'),
        _storedPath.replaceFirst('/rose/', '/tree/'),
        'users/alice/plants/rose/photo.png',
        'supabase:other/users/alice/plants/rose/photo.png',
        '$_storedPath/nested',
        'supabase:plant-photos/users/alice/plants/rose/..',
      ]) {
        await expectLater(
          repo.remove('alice', 'rose', path),
          throwsArgumentError,
        );
        await expectLater(
          repo.resolveUrl('alice', 'rose', path),
          throwsArgumentError,
        );
      }
      await expectLater(
        repo.upload('alice/other', 'rose', Uint8List(1), 'image/png', (_) {}),
        throwsArgumentError,
      );
      await expectLater(
        repo.upload('alice', 'rose', Uint8List(1), 'text/plain', (_) {}),
        throwsArgumentError,
      );
      await expectLater(
        repo.upload(
          'alice',
          'rose',
          Uint8List(maxPlantPhotoBytes + 1),
          'image/png',
          (_) {},
        ),
        throwsArgumentError,
      );
      expect(calls, 0);
    },
  );

  test(
    'sign failure removes newly uploaded object before reporting failure',
    () async {
      final methods = <String>[];
      final repo = _repository((request) async {
        methods.add(request.method);
        return http.Response(
          '{}',
          request.url.path.contains('/sign/') ? 403 : 200,
        );
      });
      await expectLater(
        repo.upload('alice', 'rose', Uint8List(1), 'image/png', (_) {}),
        throwsA(isA<SupabasePhotoException>()),
      );
      expect(methods, ['POST', 'POST', 'DELETE']);
    },
  );

  test('cleanup failure is explicit and carries the abandoned path', () async {
    final repo = _repository(
      (request) async => http.Response(
        '{}',
        request.method == 'DELETE'
            ? 500
            : request.url.path.contains('/sign/')
            ? 403
            : 200,
      ),
    );
    await expectLater(
      repo.upload('alice', 'rose', Uint8List(1), 'image/png', (_) {}),
      throwsA(
        isA<PhotoUploadCleanupException>().having(
          (error) => error.path,
          'path',
          startsWith('supabase:plant-photos/'),
        ),
      ),
    );
  });

  test(
    'cross-origin signed URLs are rejected and uploaded object cleaned',
    () async {
      var removed = false;
      final repo = _repository((request) async {
        if (request.method == 'DELETE') removed = true;
        return http.Response(
          request.url.path.contains('/sign/')
              ? '{"signedURL":"https://untrusted.example/object?token=test"}'
              : '{}',
          200,
        );
      });
      await expectLater(
        repo.upload('alice', 'rose', Uint8List(1), 'image/png', (_) {}),
        throwsFormatException,
      );
      expect(removed, isTrue);
    },
  );

  test('each replacement has a unique object path', () async {
    final repo = _repository(
      (request) async => request.url.path.contains('/sign/')
          ? _signed(request)
          : http.Response('{}', 200),
    );
    final first = await repo.upload(
      'alice',
      'rose',
      Uint8List(1),
      'image/png',
      (_) {},
    );
    final second = await repo.upload(
      'alice',
      'rose',
      Uint8List(1),
      'image/png',
      (_) {},
    );
    expect(first.path, isNot(second.path));
  });

  test('rejects secret keys and insecure origins', () {
    final serviceKey =
        'header.${base64Url.encode(utf8.encode('{"role":"service_role"}'))}.signature';
    for (final key in ['sb_secret_example', serviceKey]) {
      expect(
        () => SupabasePhotoRepository(
          url: 'https://example.supabase.co',
          anonKey: key,
        ),
        throwsArgumentError,
      );
    }
    expect(
      () => SupabasePhotoRepository(
        url: 'http://example.supabase.co',
        anonKey: 'anon',
      ),
      throwsArgumentError,
    );
  });

  test('missing token cannot send an anonymous storage request', () async {
    var requests = 0;
    final repo = _repository((_) async {
      requests++;
      return http.Response('{}', 200);
    }, tokenProvider: (_) async => '');
    await expectLater(
      repo.resolveUrl('alice', 'rose', _storedPath),
      throwsStateError,
    );
    expect(requests, 0);
  });
}
