import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:crypto/crypto.dart';
import 'package:intl/intl.dart';

import '../models/plot.dart';
import '../models/plant.dart';
import '../models/garden_task.dart';
import 'garden_storage.dart';

class MigrationPlan {
  MigrationPlan({
    required this.fingerprint,
    required this.plots,
    required this.plants,
    required this.tasks,
    required this.warnings,
  });
  final String fingerprint;
  final List<Plot> plots;
  final List<Plant> plants;
  final List<GardenTask> tasks;
  final List<String> warnings;
  int get count => plots.length + plants.length + tasks.length;
}

DateTime? parseLegacyDate(String value) {
  if (value.trim().isEmpty) return null;
  final trimmed = value.trim();
  final isoParts = RegExp(r'^(\d{4})-(\d{2})-(\d{2})(?:[Tt ]|$)')
      .firstMatch(trimmed);
  if (isoParts != null) {
    final year = int.parse(isoParts[1]!);
    final month = int.parse(isoParts[2]!);
    final day = int.parse(isoParts[3]!);
    final checked = DateTime.utc(year, month, day);
    if (checked.year != year || checked.month != month || checked.day != day) {
      return null;
    }
    final clock = RegExp(r'[Tt ](\d{2}):?(\d{2})(?::?(\d{2}))?')
        .firstMatch(trimmed);
    if (clock != null &&
        (int.parse(clock[1]!) > 23 ||
            int.parse(clock[2]!) > 59 ||
            int.parse(clock[3] ?? '0') > 59)) {
      return null;
    }
    return DateTime.tryParse(trimmed);
  }
  for (final pattern in [
    'dd.MM.yyyy',
    'd/M/yyyy',
    'd MMMM yyyy р.',
    'd MMMM yyyy',
  ]) {
    try {
      return DateFormat(pattern, 'uk').parseStrict(value.trim());
    } on FormatException {
      /* Try another known legacy format. */
    }
  }
  return null;
}

class GardenMigration {
  GardenMigration(this.db, this.storage);
  final FirebaseFirestore db;
  final GardenStorage storage;

  MigrationPlan convert(String userId, Map<String, dynamic> snapshot) {
    final warnings = <String>[];
    List<Map<String, dynamic>> rows(String key) => (snapshot[key] as List)
        .map((row) => Map<String, dynamic>.from(row as Map))
        .toList();
    final occurrences = <String, int>{};
    String stableId(String kind, Map<String, dynamic> row) {
      final content = jsonEncode(row);
      final key = '$kind|$content';
      final duplicate = occurrences.update(
        key,
        (v) => v + 1,
        ifAbsent: () => 0,
      );
      return 'local_${sha256.convert(utf8.encode('$userId|$key|$duplicate'))}';
    }

    final plots = rows('plots')
        .map(
          (row) => Plot(
            id: stableId('plot', row),
            name: row['name'] as String,
            description: row['desc'] as String? ?? '',
            legacyData: row,
          ),
        )
        .toList();
    final plants = rows('plants').map((row) {
      final matches = plots.where((plot) => plot.name == row['plot']).toList();
      if (matches.length > 1) {
        throw StateError(
          'Неоднозначна ділянка ${row['plot']}. Локальну копію не змінено.',
        );
      }
      final rawDate = row['date'] as String? ?? '';
      final plantedAt = parseLegacyDate(rawDate);
      if (rawDate.isNotEmpty && plantedAt == null) {
        warnings.add(
          'Дата посадки «$rawDate» збережена як оригінальний текст.',
        );
      }
      final quantity = int.tryParse('${row['qty']}');
      if (quantity == null || quantity < 0) {
        warnings.add(
          'Кількість для ${row['name']} потребує уточнення; оригінал збережено.',
        );
      }
      if (matches.isEmpty && '${row['plot'] ?? ''}'.isNotEmpty) {
        warnings.add(
          'Ділянку для ${row['name']} не знайдено; оригінальна назва збережена.',
        );
      }
      return Plant(
        id: stableId('plant', row),
        name: row['name'] as String,
        species: row['species'] as String? ?? '',
        quantity: quantity != null && quantity >= 0 ? quantity : 0,
        plotId: matches.isEmpty ? null : matches.single.id,
        plantedAt: plantedAt,
        legacyData: row,
      );
    }).toList();
    final tasks = rows('tasks').map((row) {
      final index = row['plantIndex'] as int?;
      final plantId = index != null && index >= 0 && index < plants.length
          ? plants[index].id
          : null;
      if (plantId == null) {
        warnings.add(
          'Завдання «${row['title']}» перенесено без рослини: старий зв’язок відсутній.',
        );
      }
      final rawDate = row['deadline'] as String? ?? '';
      final date = parseLegacyDate(rawDate);
      if (rawDate.isNotEmpty && date == null) {
        warnings.add(
          'Дедлайн «$rawDate» потребує уточнення; оригінал збережено.',
        );
      }
      return GardenTask(
        id: stableId('task', row),
        title: row['title'] as String,
        type: row['type'] as String? ?? 'Догляд',
        plantId: plantId,
        dueAt: date,
        done: row['done'] as bool? ?? false,
        legacyData: row,
      );
    }).toList();
    return MigrationPlan(
      fingerprint: sha256.convert(utf8.encode(jsonEncode(snapshot))).toString(),
      plots: plots,
      plants: plants,
      tasks: tasks,
      warnings: warnings,
    );
  }

  Future<MigrationPlan?> available(String userId) async {
    final snapshot = await storage.load(userId);
    if (snapshot == null) return null;
    final owner = db.collection('users').doc(userId);
    if ((await owner.get(const GetOptions(source: Source.server)))
            .data()?['migrationCompleted'] ==
        true) {
      return null;
    }
    for (final kind in ['plots', 'plants', 'tasks']) {
      if ((await owner
              .collection(kind)
              .limit(1)
              .get(const GetOptions(source: Source.server)))
          .docs
          .isNotEmpty) {
        return null;
      }
    }
    final plan = convert(userId, snapshot);
    return plan.count == 0 ? null : plan;
  }

  Future<void> migrate(String userId, MigrationPlan plan) async {
    // Atomic import: a failed/retried transaction never leaves a partial garden.
    if (plan.count > 400) {
      throw StateError(
        'Понад 400 локальних записів. Автоматичне перенесення зупинено; локальна копія збережена.',
      );
    }
    final owner = db.collection('users').doc(userId);
    final before = await owner.get(const GetOptions(source: Source.server));
    if (before.data()?['migrationCompleted'] == true) return;
    for (final kind in ['plots', 'plants', 'tasks']) {
      if ((await owner
              .collection(kind)
              .limit(1)
              .get(const GetOptions(source: Source.server)))
          .docs
          .isNotEmpty) {
        throw StateError(
          'У хмарі вже є записи. Перенесення не перезаписуватиме їх.',
        );
      }
    }
    await db.runTransaction((tx) async {
      final current = await tx.get(owner);
      if (current.data()?['migrationCompleted'] == true) return;
      if (current.data()?['revision'] != before.data()?['revision']) {
        throw StateError(
          'Хмарні дані змінилися. Повторіть перевірку перенесення.',
        );
      }
      for (final item in plan.plots) {
        tx.set(owner.collection('plots').doc(item.id), item.toFirestore());
      }
      for (final item in plan.plants) {
        tx.set(owner.collection('plants').doc(item.id), item.toFirestore());
      }
      for (final item in plan.tasks) {
        tx.set(owner.collection('tasks').doc(item.id), item.toFirestore());
      }
      tx.set(owner, {
        'migrationCompleted': true,
        'migrationFingerprint': plan.fingerprint,
        'migrationCompletedAt': FieldValue.serverTimestamp(),
        'revision': ((current.data()?['revision'] as num?)?.toInt() ?? 0) + 1,
      }, SetOptions(merge: true));
    });
  }
}
