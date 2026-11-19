import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:garden_planner/core/providers/garden_state.dart';
import 'package:garden_planner/core/repositories/garden_storage.dart';

class MemoryGardenStorage extends GardenStorage {
  final data = <String, String>{};
  @override
  Future<Map<String, dynamic>?> load(String userId) async => data[userId] == null ? null : jsonDecode(data[userId]!) as Map<String, dynamic>;
  @override
  Future<void> save(String userId, String value) async { data[userId] = value; }
}

void main() {
  test('restores garden data, task links and separate accounts', () async {
    final storage = MemoryGardenStorage();
    final garden = GardenState(storage: storage);
    await garden.loadForUser('first');
    final plant = garden.plants.first;
    garden.addTask({'title': 'Полив', 'place': 'Теплиця', 'type': 'Полив', 'deadline': 'завтра', 'icon': Icons.water_drop, 'done': false, 'plant': plant});
    garden.addPlot({'name': 'Нова', 'desc': ''});
    await garden.loadForUser('second');
    expect(garden.plots.any((p) => p['name'] == 'Нова'), isFalse);
    await garden.loadForUser('first');
    expect(garden.plots.any((p) => p['name'] == 'Нова'), isTrue);
    final task = garden.tasks.last;
    expect(identical(task['plant'], garden.plants.first), isTrue);
    expect(task['icon'], Icons.water_drop);
    garden.removeTask(task);
    await garden.loadForUser('first');
    expect(garden.tasks.any((t) => t['deadline'] == 'завтра'), isFalse);
  });
}
