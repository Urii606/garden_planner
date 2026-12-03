import 'package:flutter/material.dart';

import 'dart:convert';

import '../repositories/garden_storage.dart';
import '../garden_dates.dart';
import '../garden_validators.dart';

enum PlantSort {
  nameAscending,
  nameDescending,
  quantityDescending,
  newestFirst,
}

class GardenState extends ChangeNotifier {
  GardenState({GardenStorage? storage, DateTime Function()? now})
    : _storage = storage ?? GardenStorage(),
      _now = now ?? DateTime.now {
    final types = ['Полив', 'Обрізка', 'Збір врожаю'];
    for (var i = 0; i < plants.length; i++) {
      tasks.add({
        'title': '${types[i]} · ${plants[i]['name']}',
        'place': plantPlace(plants[i]),
        'type': types[i],
        'deadline': GardenDates.encode(_now()),
        'plant': plants[i],
        'icon': taskIcon(types[i]),
        'done': false,
      });
    }
  }

  final GardenStorage _storage;
  final DateTime Function() _now;
  bool isLoading = false;
  String? loadError;
  bool _disposed = false;
  PlantSort plantSort = PlantSort.nameAscending;
  String? _userId;
  Future<void> _pendingSave = Future.value();
  String? storageError;

  Future<void> loadForUser(String userId) async {
    isLoading = true;
    loadError = null;
    _notify();
    try {
      await _pendingSave;
      final snapshot = await _storage.load(userId);
      final defaults = GardenState(now: _now);
      final loadedPlots = snapshot == null
          ? defaults.plots
          : (snapshot['plots'] as List)
                .map((item) => Map<String, String>.from(item as Map))
                .toList();
      final loadedPlants = snapshot == null
          ? defaults.plants
          : (snapshot['plants'] as List)
                .map((item) => Map<String, String>.from(item as Map))
                .toList();
      final loadedTasks = snapshot == null
          ? defaults.tasks
          : (snapshot['tasks'] as List).map((item) {
              final task = Map<String, dynamic>.from(item as Map);
              final index = task.remove('plantIndex') as int?;
              final hasExplicitLink = task.remove('linkVersion') == 1;
              final icon = task.remove('iconType') as String?;
              task['icon'] = switch (icon) {
                'water' => Icons.water_drop,
                'cut' => Icons.content_cut,
                _ => Icons.eco,
              };
              if (index != null && index >= 0 && index < loadedPlants.length) {
                task['plant'] = loadedPlants[index];
              } else if (!hasExplicitLink) {
                // У старих прикладах зв'язок існував лише в тексті місця.
                final name = (task['place'] as String? ?? '')
                    .split(' · ')
                    .first;
                for (final plant in loadedPlants) {
                  if (plant['name'] == name) {
                    task['plant'] = plant;
                    break;
                  }
                }
              }
              final deadline = GardenDates.parse(task['deadline'] as String?);
              if (deadline != null) {
                task['deadline'] = GardenDates.encode(deadline);
              }
              return task;
            }).toList();
      plots
        ..clear()
        ..addAll(loadedPlots);
      plants
        ..clear()
        ..addAll(loadedPlants);
      tasks
        ..clear()
        ..addAll(loadedTasks);
      for (final plant in plants) {
        _refreshPlantTasks(plant);
      }
      defaults.dispose();
      query = '';
      plantSort = PlantSort.nameAscending;
      storageError = null;
      _userId = userId;
    } catch (_) {
      loadError = 'Не вдалося завантажити дані з пристрою';
      rethrow;
    } finally {
      isLoading = false;
      _notify();
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  Future<void> flush() => _pendingSave;

  List<Map<String, dynamic>> tasksForDay(DateTime day) => tasks.where((task) {
    final deadline = GardenDates.parse(task['deadline'] as String?);
    return deadline != null && GardenDates.sameDay(deadline, day);
  }).toList();

  List<Map<String, String>> get filteredPlants {
    final search = query.trim().toLowerCase();
    final result = plants
        .where(
          (plant) =>
              plant.values.any((value) => value.toLowerCase().contains(search)),
        )
        .toList();
    int byName(Map<String, String> a, Map<String, String> b) =>
        (a['name'] ?? '').toLowerCase().compareTo(
          (b['name'] ?? '').toLowerCase(),
        );
    result.sort((a, b) {
      final comparison = switch (plantSort) {
        PlantSort.nameAscending => byName(a, b),
        PlantSort.nameDescending => byName(b, a),
        PlantSort.quantityDescending =>
          (int.tryParse(b['qty'] ?? '') ?? 0).compareTo(
            int.tryParse(a['qty'] ?? '') ?? 0,
          ),
        PlantSort.newestFirst =>
          (GardenDates.parse(b['date']) ?? DateTime(1900)).compareTo(
            GardenDates.parse(a['date']) ?? DateTime(1900),
          ),
      };
      return comparison == 0 ? byName(a, b) : comparison;
    });
    return result;
  }

  void setPlantSort(PlantSort value) {
    plantSort = value;
    _notify();
  }

  static String plantPlace(Map<String, String> plant) => [
    plant['name'] ?? '',
    plant['plot'] ?? '',
  ].where((part) => part.isNotEmpty).join(' · ');

  static IconData taskIcon(String type) => switch (type) {
    'Полив' => Icons.water_drop,
    'Обрізка' => Icons.content_cut,
    _ => Icons.eco,
  };

  void _refreshPlantTasks(Map<String, String> plant, {String? previousName}) {
    for (final task in tasks.where((task) => identical(task['plant'], plant))) {
      task['place'] = plantPlace(plant);
      if (previousName != null &&
          task['title'] == '${task['type']} · $previousName') {
        task['title'] = '${task['type']} · ${plant['name']}';
      }
    }
  }

  Map<String, String> _plantValues(Map<String, String> values) {
    final error =
        GardenValidators.name(values['name']) ??
        GardenValidators.quantity(values['qty']) ??
        GardenValidators.date(values['date']);
    if (error != null) throw ArgumentError(error);
    final date = GardenDates.parse(values['date']);
    return {
      ...values,
      'name': values['name']!.trim(),
      'qty': int.parse(values['qty']!.trim()).toString(),
      'date': date == null ? '' : GardenDates.encode(date),
    };
  }

  Map<String, dynamic> _taskValues(Map<String, dynamic> values) {
    final error =
        GardenValidators.name(values['title'] as String?) ??
        GardenValidators.date(values['deadline'] as String?, required: true);
    if (error != null) throw ArgumentError(error);
    final plant = values['plant'];
    if (plant != null && !plants.contains(plant)) {
      throw ArgumentError('Рослину вже видалено');
    }
    return {
      ...values,
      'title': (values['title'] as String).trim(),
      'deadline': GardenDates.encode(
        GardenDates.parse(values['deadline'] as String)!,
      ),
      'icon': taskIcon(values['type'] as String? ?? ''),
      'done': values['done'] ?? false,
    };
  }

  void _changed() {
    _notify();
    final userId = _userId;
    if (userId == null) return;
    final data = jsonEncode({
      'plots': plots,
      'plants': plants,
      'tasks': tasks.map((task) {
        final copy = Map<String, dynamic>.from(task);
        final plant = copy.remove('plant');
        final icon = copy.remove('icon');
        copy['plantIndex'] = plants.indexWhere(
          (item) => identical(item, plant),
        );
        copy['linkVersion'] = 1;
        copy['iconType'] = icon == Icons.water_drop
            ? 'water'
            : icon == Icons.content_cut
            ? 'cut'
            : 'eco';
        return copy;
      }).toList(),
    });
    _pendingSave = _pendingSave.then((_) async {
      try {
        await _storage.save(userId, data);
        if (storageError != null) {
          storageError = null;
          _notify();
        }
      } catch (error) {
        storageError = 'Не вдалося зберегти дані на пристрої';
        _notify();
      }
    });
  }

  void retrySave() => _changed();
  String query = '';
  void setQuery(String value) {
    query = value;
    _notify();
  }

  final List<Map<String, String>> plots = [
    {'name': 'Теплиця', 'desc': 'Розмір: 3х6м • Помідори, огірки'},
    {
      'name': 'Клумба біля входу',
      'desc': 'Сонячна сторона • Троянди й лаванда',
    },
    {'name': 'Грядка №2', 'desc': 'Пряні трави та зелень'},
  ];
  final List<Map<String, String>> plants = [
    {
      'name': 'Томати Чері',
      'species': 'Solanum lycopersicum',
      'plot': 'Теплиця',
      'qty': '12',
      'date': '12 квітня 2026 р.',
    },
    {
      'name': 'Лаванда вузьколиста',
      'species': 'Lavandula angustifolia',
      'plot': 'Клумба біля входу',
      'qty': '6',
      'date': '',
    },
    {
      'name': 'Базилік зелений',
      'species': 'Ocimum basilicum',
      'plot': 'Грядка №2',
      'qty': '8',
      'date': '',
    },
  ];
  final List<Map<String, dynamic>> tasks = [];
  void addPlot(Map<String, String> plot) {
    plots.add(plot);
    _changed();
  }

  void updatePlot(Map<String, String> plot, Map<String, String> values) {
    final oldName = plot['name'];
    plot.addAll(values);
    for (final plant in plants) {
      if (plant['plot'] == oldName) {
        plant['plot'] = plot['name']!;
        _refreshPlantTasks(plant);
      }
    }
    _changed();
  }

  void removePlot(Map<String, String> plot) {
    for (final plant in plants) {
      if (plant['plot'] == plot['name']) {
        plant['plot'] = '';
        _refreshPlantTasks(plant);
      }
    }
    plots.remove(plot);
    _changed();
  }

  void addPlant(Map<String, String> plant) {
    plant.addAll(_plantValues(plant));
    plants.add(plant);
    _changed();
  }

  void updatePlant(Map<String, String> plant, Map<String, String> values) {
    final oldName = plant['name'];
    plant.addAll(_plantValues({...plant, ...values}));
    _refreshPlantTasks(plant, previousName: oldName);
    _changed();
  }

  void removePlant(Map<String, String> plant) {
    tasks.removeWhere((task) => identical(task['plant'], plant));
    plants.remove(plant);
    _changed();
  }

  void addTask(Map<String, dynamic> task) {
    task.addAll(_taskValues(task));
    tasks.add(task);
    final plant = task['plant'];
    if (plant is Map<String, String>) _refreshPlantTasks(plant);
    _changed();
  }

  void updateTask(Map<String, dynamic> task, Map<String, dynamic> values) {
    task.addAll(_taskValues({...task, ...values}));
    final plant = task['plant'];
    if (plant is Map<String, String>) _refreshPlantTasks(plant);
    _changed();
  }

  void removeTask(Map<String, dynamic> task) {
    tasks.remove(task);
    _changed();
  }

  void toggleTask(Map<String, dynamic> task, bool done) {
    task['done'] = done;
    _changed();
  }
}
