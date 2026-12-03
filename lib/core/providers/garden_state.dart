import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../garden_dates.dart';
import '../garden_validators.dart';
import '../models/plot.dart';
import '../models/plant.dart';
import '../models/garden_task.dart';
import '../repositories/garden_repository.dart';
import '../photo_config.dart';

enum PlantSort {
  nameAscending,
  nameDescending,
  quantityDescending,
  newestFirst,
}

class GardenState extends ChangeNotifier {
  GardenState({GardenRepository? repository})
    : _repository = repository ?? GardenRepository();
  final GardenRepository _repository;
  final List<StreamSubscription> _subscriptions = [];
  final List<Map<String, String>> plots = [];
  final List<Map<String, String>> plants = [];
  final List<Map<String, dynamic>> tasks = [];
  List<Plot> _plots = [];
  List<Plant> _plants = [];
  List<GardenTask> _tasks = [];
  final Map<String, bool> _pending = {};
  final Map<String, bool> _cached = {};
  String? _userId;
  int _session = 0;
  bool _disposed = false;
  bool isLoading = false;
  bool isSaving = false;
  String? loadError;
  String? operationError;
  String query = '';
  PlantSort plantSort = PlantSort.nameAscending;
  String? get userId => _userId;
  bool get hasPendingWrites => _pending.values.any((value) => value);
  bool get isFromCache => _cached.values.any((value) => value);
  String? get storageError => operationError ?? loadError;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> loadForUser(String uid) async {
    clear();
    _userId = uid;
    final session = _session;
    isLoading = true;
    _notify();
    final firstLoad = Completer<void>();
    void fail(Object error) {
      if (session != _session || _disposed) return;
      isLoading = false;
      loadError = _message(error);
      _notify();
      if (!firstLoad.isCompleted) firstLoad.completeError(error);
    }

    void receive(
      String collection,
      QuerySnapshot<Map<String, dynamic>> snapshot,
    ) {
      if (_disposed || session != _session) return;
      try {
        if (collection == 'plots') {
          _plots = snapshot.docs
              .map((doc) => Plot.fromFirestore(doc.id, doc.data()))
              .toList();
        } else if (collection == 'plants') {
          _plants = snapshot.docs
              .map((doc) => Plant.fromFirestore(doc.id, doc.data()))
              .toList();
        } else {
          _tasks = snapshot.docs
              .map((doc) => GardenTask.fromFirestore(doc.id, doc.data()))
              .toList();
        }
        _pending[collection] = snapshot.metadata.hasPendingWrites;
        _cached[collection] = snapshot.metadata.isFromCache;
        _rebuild();
        if (_cached.length == 3) {
          isLoading = false;
          loadError = null;
          if (!firstLoad.isCompleted) firstLoad.complete();
        }
        _notify();
      } catch (error) {
        fail(error);
      }
    }

    void subscribe(
      String name,
      Stream<QuerySnapshot<Map<String, dynamic>>> stream,
    ) {
      _subscriptions.add(
        stream.listen((snapshot) => receive(name, snapshot), onError: fail),
      );
    }

    // Окремі підписки лишають код простим; Firestore сам кешує та синхронізує записи.
    subscribe('plots', _repository.watchPlots(uid));
    subscribe('plants', _repository.watchPlants(uid));
    subscribe('tasks', _repository.watchTasks(uid));
    try {
      await firstLoad.future.timeout(const Duration(seconds: 20));
    } catch (_) {
      if (session == _session) {
        isLoading = false;
        loadError ??= 'Завантаження триває занадто довго. Перевірте інтернет.';
        _notify();
      }
      rethrow;
    }
  }

  void clear() {
    _session++;
    for (final subscription in _subscriptions) {
      subscription.cancel();
    }
    _subscriptions.clear();
    _plots = [];
    _plants = [];
    _tasks = [];
    plots.clear();
    plants.clear();
    tasks.clear();
    _pending.clear();
    _cached.clear();
    _userId = null;
    loadError = null;
    operationError = null;
    query = '';
    plantSort = PlantSort.nameAscending;
    isLoading = false;
    isSaving = false;
    _notify();
  }

  void _rebuild() {
    final oldPlots = {for (final item in plots) item['id']!: item};
    plots.clear();
    for (final plot in _plots) {
      final item = oldPlots[plot.id] ?? <String, String>{};
      item
        ..clear()
        ..addAll({'id': plot.id, 'name': plot.name, 'desc': plot.description});
      plots.add(item);
    }
    final plotNames = {for (final plot in _plots) plot.id: plot.name};
    final oldPlants = {for (final item in plants) item['id']!: item};
    plants.clear();
    for (final plant in _plants) {
      final item = oldPlants[plant.id] ?? <String, String>{};
      item
        ..clear()
        ..addAll({
          'id': plant.id,
          'name': plant.name,
          'species': plant.species,
          'qty': plant.quantity.toString(),
          'plotId': plant.plotId ?? '',
          'plot': plotNames[plant.plotId] ?? '',
          'date': plant.plantedAt == null
              ? ''
              : GardenDates.encode(plant.plantedAt!),
          'photoUrl':
              PhotoConfig.resolve(plant.photoUrl, plant.photoPath) ?? '',
          'photoPath': plant.photoPath ?? '',
        });
      plants.add(item);
    }
    final plantMaps = {for (final plant in plants) plant['id']!: plant};
    final oldTasks = {for (final item in tasks) item['id'] as String: item};
    tasks.clear();
    for (final task in _tasks) {
      final item = oldTasks[task.id] ?? <String, dynamic>{};
      final plant = plantMaps[task.plantId];
      item
        ..clear()
        ..addAll({
          'id': task.id,
          'title': task.title,
          'type': task.type,
          'deadline': task.dueAt == null ? '' : GardenDates.encode(task.dueAt!),
          'done': task.done,
          'plant': plant,
          'plantId': task.plantId,
          'place': plant == null ? task.place : plantPlace(plant),
          'icon': taskIcon(task.type),
        });
      tasks.add(item);
    }
  }

  Future<bool> _run(Future<void> Function(String uid) action) async {
    if (isSaving || isLoading || _userId == null) return false;
    final session = _session;
    final uid = _userId!;
    isSaving = true;
    operationError = null;
    _notify();
    try {
      await action(uid);
      return session == _session;
    } catch (error) {
      if (session == _session) operationError = _message(error);
      return false;
    } finally {
      if (session == _session) {
        isSaving = false;
        _notify();
      }
    }
  }

  String _message(Object error) {
    if (error is ArgumentError) return error.message.toString();
    if (error is FirebaseException) {
      if (error.code == 'permission-denied') {
        return 'Немає доступу до даних. Перевірте Firestore Rules.';
      }
      if (error.code == 'unavailable') {
        return 'Сервер недоступний. Перевірте інтернет.';
      }
    }
    return 'Не вдалося виконати дію. Спробуйте ще раз.';
  }

  Future<void> retrySave() async {
    if (_userId != null) await loadForUser(_userId!);
  }

  Plot _plot(Map<String, String> values, String id) {
    final error = GardenValidators.name(values['name']);
    if (error != null) throw ArgumentError(error);
    if (plots.any(
      (plot) =>
          plot['id'] != id &&
          plot['name']!.toLowerCase() == values['name']!.trim().toLowerCase(),
    )) {
      throw ArgumentError('Ділянка з такою назвою вже існує');
    }
    return Plot(
      id: id,
      name: values['name']!.trim(),
      description: values['desc']?.trim() ?? '',
    );
  }

  Plant _plant(Map<String, String> values, String id) {
    final error =
        GardenValidators.name(values['name']) ??
        GardenValidators.quantity(values['qty']) ??
        GardenValidators.date(values['date']);
    if (error != null) throw ArgumentError(error);
    final matching = plots.where((plot) => plot['name'] == values['plot']);
    return Plant(
      id: id,
      name: values['name']!.trim(),
      species: values['species']?.trim() ?? '',
      quantity: int.parse(values['qty']!.trim()),
      plotId: matching.isEmpty ? null : matching.first['id'],
      plantedAt: GardenDates.parse(values['date']),
      photoUrl: values['photoUrl']?.isEmpty == true ? null : values['photoUrl'],
      photoPath: values['photoPath']?.isEmpty == true
          ? null
          : values['photoPath'],
    );
  }

  GardenTask _task(Map<String, dynamic> values, String id) {
    final error =
        GardenValidators.name(values['title'] as String?) ??
        GardenValidators.date(values['deadline'] as String?, required: true);
    if (error != null) throw ArgumentError(error);
    final plant = values['plant'] as Map<String, String>?;
    return GardenTask(
      id: id,
      title: (values['title'] as String).trim(),
      type: values['type'] as String,
      plantId: plant?['id'],
      dueAt: GardenDates.parse(values['deadline'] as String),
      done: values['done'] == true,
      place: plant == null
          ? values['place'] as String? ?? ''
          : plantPlace(plant),
    );
  }

  Future<bool> addPlot(Map<String, String> values) => _run(
    (uid) => _repository.savePlot(
      uid,
      _plot(values, _repository.newId(uid, 'plots')),
    ),
  );
  Future<bool> updatePlot(
    Map<String, String> plot,
    Map<String, String> values,
  ) => _run(
    (uid) =>
        _repository.savePlot(uid, _plot({...plot, ...values}, plot['id']!)),
  );
  Future<bool> removePlot(Map<String, String> plot) => _run(
    (uid) => _repository.deletePlot(
      uid,
      plot['id']!,
      plants
          .where((plant) => plant['plotId'] == plot['id'])
          .map((plant) => plant['id']!),
    ),
  );
  Future<bool> addPlant(Map<String, String> values) => _run(
    (uid) => _repository.savePlant(
      uid,
      _plant(values, _repository.newId(uid, 'plants')),
    ),
  );
  Future<bool> updatePlant(
    Map<String, String> plant,
    Map<String, String> values,
  ) => _run((uid) async {
    final next = _plant({...plant, ...values}, plant['id']!);
    final renamed = _tasks
        .where(
          (task) =>
              task.plantId == next.id &&
              task.title == '${task.type} · ${plant['name']}',
        )
        .map(
          (task) => GardenTask(
            id: task.id,
            title: '${task.type} · ${next.name}',
            type: task.type,
            plantId: task.plantId,
            dueAt: task.dueAt,
            done: task.done,
            place: task.place,
          ),
        )
        .toList();
    await _repository.savePlant(uid, next, renamedTasks: renamed);
  });
  Future<bool> updatePlantPhoto(
    Map<String, String> plant,
    String url,
    String? path,
  ) => updatePlant(plant, {'photoUrl': url, 'photoPath': path ?? ''});
  Future<bool> removePlant(Map<String, String> plant) => _run(
    (uid) => _repository.deletePlant(
      uid,
      plant['id']!,
      _tasks
          .where((task) => task.plantId == plant['id'])
          .map((task) => task.id),
    ),
  );
  Future<bool> addTask(Map<String, dynamic> values) => _run(
    (uid) => _repository.saveTask(
      uid,
      _task(values, _repository.newId(uid, 'tasks')),
    ),
  );
  Future<bool> updateTask(
    Map<String, dynamic> task,
    Map<String, dynamic> values,
  ) => _run(
    (uid) => _repository.saveTask(
      uid,
      _task({...task, ...values}, task['id'] as String),
    ),
  );
  Future<bool> removeTask(Map<String, dynamic> task) =>
      _run((uid) => _repository.deleteTask(uid, task['id'] as String));
  Future<bool> toggleTask(Map<String, dynamic> task, bool done) => _run((uid) {
    final current = _tasks.firstWhere((item) => item.id == task['id']);
    return _repository.saveTask(
      uid,
      GardenTask(
        id: current.id,
        title: current.title,
        type: current.type,
        plantId: current.plantId,
        dueAt: current.dueAt,
        done: done,
        place: current.place,
      ),
    );
  });

  void setQuery(String value) {
    query = value;
    _notify();
  }

  void setPlantSort(PlantSort value) {
    plantSort = value;
    _notify();
  }

  List<Map<String, dynamic>> tasksForDay(DateTime day) => tasks.where((task) {
    final date = GardenDates.parse(task['deadline'] as String?);
    return date != null &&
        GardenDates.sameDay(date, day) &&
        task['done'] != true;
  }).toList();

  List<Map<String, String>> get filteredPlants {
    final result = plants
        .where(
          (plant) => plant.values.any(
            (value) => value.toLowerCase().contains(query.trim().toLowerCase()),
          ),
        )
        .toList();
    int name(Map<String, String> a, Map<String, String> b) =>
        a['name']!.toLowerCase().compareTo(b['name']!.toLowerCase());
    result.sort((a, b) {
      final comparison = switch (plantSort) {
        PlantSort.nameAscending => name(a, b),
        PlantSort.nameDescending => name(b, a),
        PlantSort.quantityDescending => int.parse(
          b['qty']!,
        ).compareTo(int.parse(a['qty']!)),
        PlantSort.newestFirst =>
          (GardenDates.parse(b['date']) ?? DateTime(1900)).compareTo(
            GardenDates.parse(a['date']) ?? DateTime(1900),
          ),
      };
      return comparison == 0 ? name(a, b) : comparison;
    });
    return result;
  }

  static String plantPlace(Map<String, String> plant) => [
    plant['name'] ?? '',
    plant['plot'] ?? '',
  ].where((value) => value.isNotEmpty).join(' · ');
  static IconData taskIcon(String type) => switch (type) {
    'Полив' => Icons.water_drop,
    'Обрізка' => Icons.content_cut,
    _ => Icons.eco,
  };

  @override
  void dispose() {
    _disposed = true;
    for (final subscription in _subscriptions) {
      subscription.cancel();
    }
    super.dispose();
  }
}
