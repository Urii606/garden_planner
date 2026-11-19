import 'package:flutter/material.dart';

import 'dart:convert';

import '../repositories/garden_storage.dart';

class GardenState extends ChangeNotifier {
  GardenState({GardenStorage? storage}) : _storage = storage ?? GardenStorage();

  final GardenStorage _storage;
  String? _userId;
  Future<void> _pendingSave = Future.value();
  String? storageError;

  Future<void> loadForUser(String userId) async {
    await _pendingSave;
    final snapshot = await _storage.load(userId);
    final defaults = GardenState();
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
            final plantIndex = task.remove('plantIndex') as int?;
            final icon = task.remove('iconType') as String?;
            task['icon'] = switch (icon) {
              'water' => Icons.water_drop,
              'cut' => Icons.content_cut,
              _ => Icons.eco,
            };
            if (plantIndex != null &&
                plantIndex >= 0 &&
                plantIndex < loadedPlants.length)
              task['plant'] = loadedPlants[plantIndex];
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
    query = '';
    storageError = null;
    _userId = userId;
    notifyListeners();
  }

  void _changed() {
    notifyListeners();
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
          notifyListeners();
        }
      } catch (error) {
        storageError = 'Не вдалося зберегти дані на пристрої';
        notifyListeners();
      }
    });
  }

  void retrySave() => _changed();
  String query = '';
  void setQuery(String value) {
    query = value;
    notifyListeners();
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
  final List<Map<String, dynamic>> tasks = [
    {
      'title': 'Полити томати',
      'place': 'Томати Чері · Теплиця',
      'type': 'Полив',
      'icon': Icons.water_drop,
      'done': false,
    },
    {
      'title': 'Обрізати троянди',
      'place': 'Роза флорибунда · Клумба',
      'type': 'Обрізка',
      'icon': Icons.content_cut,
      'done': false,
    },
    {
      'title': 'Зібрати зелень',
      'place': 'Базилік · Грядка №2',
      'type': 'Збір',
      'icon': Icons.eco,
      'done': false,
    },
  ];
  void addPlot(Map<String, String> plot) {
    plots.add(plot);
    _changed();
  }

  void updatePlot(Map<String, String> plot, Map<String, String> values) {
    final oldName = plot['name'];
    plot.addAll(values);
    for (final plant in plants) {
      if (plant['plot'] == oldName) plant['plot'] = plot['name']!;
    }
    _changed();
  }

  void removePlot(Map<String, String> plot) {
    for (final plant in plants) {
      if (plant['plot'] == plot['name']) plant['plot'] = '';
    }
    plots.remove(plot);
    _changed();
  }

  void addPlant(Map<String, String> plant) {
    plants.add(plant);
    _changed();
  }

  void updatePlant(Map<String, String> plant, Map<String, String> values) {
    plant.addAll(values);
    _changed();
  }

  void removePlant(Map<String, String> plant) {
    plants.remove(plant);
    _changed();
  }

  void addTask(Map<String, dynamic> task) {
    tasks.add(task);
    _changed();
  }

  void updateTask(Map<String, dynamic> task, Map<String, dynamic> values) {
    task.addAll(values);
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
