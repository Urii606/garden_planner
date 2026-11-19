import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as path;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

class GardenStorage {
  Database? _database;
  bool get _usePreferences =>
      kIsWeb ||
      defaultTargetPlatform == TargetPlatform.windows ||
      defaultTargetPlatform == TargetPlatform.linux;
  String _key(String userId) => 'garden_data_$userId';

  Future<Database> get database async => _database ??= await openDatabase(
    path.join(await getDatabasesPath(), 'garden_planner.db'),
    version: 1,
    onCreate: (db, version) => db.execute(
      'CREATE TABLE gardens (user_id TEXT PRIMARY KEY, data TEXT NOT NULL)',
    ),
  );

  Future<Map<String, dynamic>?> load(String userId) async {
    if (_usePreferences) {
      final prefs = await SharedPreferences.getInstance();
      final data = prefs.getString(_key(userId));
      return data == null ? null : jsonDecode(data) as Map<String, dynamic>;
    }
    final db = await database;
    final rows = await db.query(
      'gardens',
      where: 'user_id = ?',
      whereArgs: [userId],
    );
    if (rows.isEmpty) return null;
    return jsonDecode(rows.single['data'] as String) as Map<String, dynamic>;
  }

  Future<void> save(String userId, String data) async {
    if (_usePreferences) {
      final prefs = await SharedPreferences.getInstance();
      if (!await prefs.setString(_key(userId), data)) {
        throw StateError('Не вдалося зберегти дані саду');
      }
      return;
    }
    final db = await database;
    await db.insert('gardens', {
      'user_id': userId,
      'data': data,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }
}
