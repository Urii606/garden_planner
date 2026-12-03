import 'dart:convert';

import 'package:garden_planner/core/repositories/garden_storage.dart';

class MemoryGardenStorage extends GardenStorage {
  final data = <String, String>{};
  @override
  Future<Map<String, dynamic>?> load(String userId) async =>
      data[userId] == null
      ? null
      : jsonDecode(data[userId]!) as Map<String, dynamic>;
  @override
  Future<void> save(String userId, String value) async {
    data[userId] = value;
  }
}
