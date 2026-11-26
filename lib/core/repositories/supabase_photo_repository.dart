import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

import 'photo_repository.dart';

PhotoRepository? _configuredRepository;

/// Opt-in at build time. An incomplete Supabase configuration fails explicitly
/// instead of silently uploading to another provider.
PhotoRepository configuredPhotoRepository() => _configuredRepository ??= () {
  const url = String.fromEnvironment('SUPABASE_URL');
  const key = String.fromEnvironment('SUPABASE_ANON_KEY');
  if (url.isEmpty && key.isEmpty) return FirebasePhotoRepository();
  return SupabasePhotoRepository(url: url, anonKey: key);
}();

class SupabasePhotoException implements Exception {
  const SupabasePhotoException(this.operation, this.statusCode, {this.code});
  final String operation;
  final int statusCode;
  final String? code;

  // Never include response bodies, JWTs, signed URLs or API keys in logs.
  @override
  String toString() => 'Supabase photo $operation failed (HTTP $statusCode).';
}

/// Private Storage REST adapter. Supabase must trust the Firebase project's
/// issuer; Firebase users need the trusted custom claim role=authenticated.
/// Injected clients are owned by the caller; otherwise each request owns one.
class SupabasePhotoRepository implements PhotoRepository, PhotoUrlResolver {
  SupabasePhotoRepository({
    required String url,
    required this.anonKey,
    this.client,
    this.idTokenProvider,
    this.bucket = 'plant-photos',
    this.signedUrlLifetime = const Duration(hours: 1),
  }) : _base = Uri.parse(url) {
    if (_base.scheme != 'https' ||
        _base.host.isEmpty ||
        _base.userInfo.isNotEmpty ||
        (_base.path.isNotEmpty && _base.path != '/') ||
        _base.hasQuery ||
        _base.hasFragment) {
      throw ArgumentError('SUPABASE_URL must be an HTTPS project origin.');
    }
    _checkSegment(bucket);
    if (anonKey.isEmpty || anonKey.startsWith('sb_secret_')) {
      throw ArgumentError(
        'Use a Supabase anon/publishable key, never a secret.',
      );
    }
    // Legacy service-role keys are JWTs, unlike modern sb_secret_* keys.
    final parts = anonKey.split('.');
    if (parts.length == 3) {
      final payload = jsonDecode(
        utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
      );
      if (payload is! Map || payload['role'] != 'anon') {
        throw ArgumentError(
          'Only the legacy anon key may be used in this app.',
        );
      }
    }
    if (signedUrlLifetime.inSeconds < 60 ||
        signedUrlLifetime.inSeconds > 86400) {
      throw ArgumentError(
        'Signed URL lifetime must be between 1 minute and 1 day.',
      );
    }
  }

  final Uri _base;
  final String anonKey;
  final String bucket;
  final http.Client? client;
  final Future<String> Function(String userId)? idTokenProvider;
  final Duration signedUrlLifetime;
  final Random _random = Random.secure();

  String get _marker => 'supabase:$bucket/';

  @override
  Duration get refreshInterval => signedUrlLifetime ~/ 2;

  @override
  bool canResolve(String path) => path.startsWith(_marker);

  static void _checkSegment(String segment) {
    if (segment.isEmpty ||
        segment == '.' ||
        segment == '..' ||
        segment.contains(RegExp(r'[/\\\x00-\x1f\x7f]'))) {
      throw ArgumentError('Invalid photo path segment.');
    }
  }

  static String _prefix(String userId, String plantId) {
    _checkSegment(userId);
    _checkSegment(plantId);
    return 'users/$userId/plants/$plantId/';
  }

  String _objectPath(String userId, String plantId, String path) {
    final prefix = _prefix(userId, plantId);
    if (!canResolve(path)) {
      throw ArgumentError('This photo is not stored in this Supabase bucket.');
    }
    final objectPath = path.substring(_marker.length);
    if (!objectPath.startsWith(prefix)) {
      throw ArgumentError('Photo does not belong to this user and plant.');
    }
    _checkSegment(objectPath.substring(prefix.length));
    return objectPath;
  }

  Uri _endpoint(String operation, [String? objectPath]) => _base.replace(
    pathSegments: [
      'storage',
      'v1',
      ...operation.split('/'),
      bucket,
      if (objectPath != null) ...objectPath.split('/'),
    ],
  );

  Future<String> _firebaseIdToken(String userId) async {
    final auth = FirebaseAuth.instance;
    final user = auth.currentUser;
    if (user == null || user.uid != userId) {
      throw StateError('The photo owner is no longer signed in.');
    }
    final token = await user.getIdToken();
    if (token == null || token.isEmpty || auth.currentUser?.uid != userId) {
      throw StateError(
        'The Firebase session changed while requesting a token.',
      );
    }
    return token;
  }

  Future<http.Response> _request(
    String userId,
    String method,
    Uri uri, {
    Uint8List? bytes,
    Object? json,
    String contentType = 'application/json',
  }) async {
    final token = await (idTokenProvider ?? _firebaseIdToken)(userId);
    if (token.isEmpty) throw StateError('Firebase ID token is missing.');
    final request = http.Request(method, uri)
      ..followRedirects = false
      ..headers.addAll({
        'apikey': anonKey,
        'Authorization': 'Bearer $token',
        'Content-Type': contentType,
        if (bytes != null) 'x-upsert': 'false',
        if (bytes != null) 'cache-control': 'max-age=3600',
      });
    if (bytes != null) request.bodyBytes = bytes;
    if (json != null) request.body = jsonEncode(json);
    final activeClient = client ?? http.Client();
    try {
      final response = await activeClient
          .send(request)
          .timeout(const Duration(seconds: 60));
      return await http.Response.fromStream(response)
          .timeout(const Duration(seconds: 60));
    } finally {
      if (client == null) activeClient.close();
    }
  }

  static void _requireSuccess(http.Response response, String operation) {
    if (response.statusCode < 200 || response.statusCode >= 300) {
      String? code;
      try {
        final body = jsonDecode(response.body);
        if (body is Map) {
          const knownCodes = {
            'NoSuchBucket',
            'InvalidJWT',
            'InvalidRequest',
            'AccessDenied',
            'EntityTooLarge',
            'InvalidMimeType',
            'ResourceAlreadyExists',
            'DatabaseError',
            'MissingParameter',
            'unauthorized',
            'not_found',
            'already_exists',
          };
          if (knownCodes.contains(body['code'])) code = body['code'] as String;
          if (body['message'] == 'new row violates row-level security policy') {
            code = 'AccessDenied';
          }
        }
      } on FormatException {
        // Do not expose arbitrary server responses or credentials.
      }
      throw SupabasePhotoException(operation, response.statusCode, code: code);
    }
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
    const extensions = {
      'image/jpeg': 'jpg',
      'image/png': 'png',
      'image/gif': 'gif',
      'image/webp': 'webp',
    };
    final extension = extensions[contentType];
    if (extension == null ||
        bytes.isEmpty ||
        bytes.length > maxPlantPhotoBytes) {
      throw ArgumentError('Choose a JPEG, PNG, GIF or WebP image up to 5 MB.');
    }
    final nonce = List.generate(
      16,
      (_) => _random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
    final objectPath =
        '$prefix${DateTime.now().microsecondsSinceEpoch}_$nonce.$extension';
    final path = '$_marker$objectPath';
    progress(0);
    try {
      final response = await _request(
        userId,
        'POST',
        _endpoint('object', objectPath),
        bytes: bytes,
        contentType: contentType,
      );
      _requireSuccess(response, 'upload');
      final url = await resolveUrl(userId, plantId, path);
      // HTTP byte buffering is not server acknowledgement; only report the
      // endpoints 0 and 1, rather than fabricating transport progress on Web.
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
    }
  }

  @override
  Future<String> resolveUrl(String userId, String plantId, String path) async {
    final objectPath = _objectPath(userId, plantId, path);
    final endpoint = _endpoint('object/sign', objectPath);
    final response = await _request(
      userId,
      'POST',
      endpoint,
      json: {'expiresIn': signedUrlLifetime.inSeconds},
    );
    _requireSuccess(response, 'sign');
    final data = jsonDecode(response.body);
    final raw = data is Map ? data['signedURL'] : null;
    if (raw is! String || raw.isEmpty) {
      throw const FormatException('Missing signed URL.');
    }
    final parsed = Uri.parse(raw);
    final url = parsed.hasScheme
        ? parsed
        : raw.startsWith('/object/')
        ? _base.resolve('/storage/v1$raw')
        : _base.resolve(raw);
    if (url.origin != _base.origin ||
        url.path != endpoint.path ||
        url.userInfo.isNotEmpty ||
        url.hasFragment ||
        (url.queryParameters['token']?.isEmpty ?? true)) {
      throw const FormatException('Invalid Supabase signed URL.');
    }
    return url.toString();
  }

  @override
  Future<void> remove(String userId, String plantId, String path) async {
    final objectPath = _objectPath(userId, plantId, path);
    final response = await _request(
      userId,
      'DELETE',
      _endpoint('object'),
      json: {
        'prefixes': [objectPath],
      },
    );
    _requireSuccess(response, 'delete');
  }
}
