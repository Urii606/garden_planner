import 'dart:convert';

import 'package:garden_planner/core/repositories/garden_storage.dart';

/// Overrides both plugin-backed methods; keeps the original serialized snapshot.
class MemoryGardenStorage extends GardenStorage {
  final data = <String, String>{};
  int saveCalls = 0;

  @override
  Future<Map<String, dynamic>?> load(String userId) async {
    final value = data[userId];
    return value == null ? null : jsonDecode(value) as Map<String, dynamic>;
  }

  @override
  Future<void> save(String userId, String value) async {
    saveCalls++;
    data[userId] = value;
  }
}
