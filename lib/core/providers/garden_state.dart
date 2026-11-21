import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../models/plot.dart';
import '../models/plant.dart';
import '../models/garden_task.dart';
import '../repositories/plot_repository.dart';
import '../repositories/plant_repository.dart';
import '../repositories/garden_task_repository.dart';
import '../repositories/garden_migration.dart';
import '../repositories/garden_storage.dart';
import 'record_operation_state.dart';

class GardenState extends ChangeNotifier {
  // The public injection name intentionally differs from the backing field.
  GardenState({FirebaseFirestore? firestore, GardenStorage? storage})
    // ignore: prefer_initializing_formals
    : _firestore = firestore,
      _storage = storage ?? GardenStorage();
  final FirebaseFirestore? _firestore;
  FirebaseFirestore get db => _firestore ?? FirebaseFirestore.instance;
  final GardenStorage _storage;
  final List<StreamSubscription<dynamic>> _subscriptions = [];
  final Set<String> _waiting = {};
  final Map<String, String> _errors = {};
  List<Plot> _plots = [];
  List<Plant> _plants = [];
  List<GardenTask> _tasks = [];
  List<Plot> get plots => List.unmodifiable(_plots);
  List<Plant> get plants => List.unmodifiable(_plants);
  List<GardenTask> get tasks => List.unmodifiable(_tasks);
  String? userId;
  String query = '';
  bool get isLoading => _waiting.isNotEmpty;
  bool isBusy = false;
  String? get error => _errors.isEmpty ? null : _errors.values.join('\n');
  MigrationPlan? migrationPlan;
  String? migrationError;
  int _generation = 0;
  bool _disposed = false;
  late PlotRepository plotRepository;
  late PlantRepository plantRepository;
  late GardenTaskRepository taskRepository;
  GardenMigration get _migration => GardenMigration(db, _storage);

  Future<void> clearUser() async {
    _generation++;
    final old = List.of(_subscriptions);
    _subscriptions.clear();
    userId = null;
    _plots = [];
    _plants = [];
    _tasks = [];
    query = '';
    migrationPlan = null;
    migrationError = null;
    _waiting.clear();
    _errors.clear();
    isBusy = false;
    if (!_disposed) notifyListeners();
    await Future.wait(old.map((subscription) => subscription.cancel()));
  }

  Future<void> loadForUser(String uid) async {
    final clearing = clearUser();
    final generation = _generation;
    await clearing;
    if (_disposed || generation != _generation) return;
    userId = uid;
    plotRepository = PlotRepository(db, uid);
    plantRepository = PlantRepository(db, uid);
    taskRepository = GardenTaskRepository(db, uid);
    _waiting.addAll(['plots', 'plants', 'tasks']);
    notifyListeners();
    void listen<T>(
      String key,
      Stream<List<T>> stream,
      void Function(List<T>) assign,
    ) {
      _subscriptions.add(
        stream.listen(
          (items) {
            if (_disposed || generation != _generation) return;
            assign(items);
            _waiting.remove(key);
            _errors.remove(key);
            notifyListeners();
          },
          onError: (Object e) {
            if (_disposed || generation != _generation) return;
            _waiting.remove(key);
            _errors[key] = readableError(e);
            notifyListeners();
          },
        ),
      );
    }

    listen('plots', plotRepository.watchAll(), (items) => _plots = items);
    listen('plants', plantRepository.watchAll(), (items) => _plants = items);
    listen('tasks', taskRepository.watchAll(), (items) => _tasks = items);
    unawaited(_checkMigration(uid, generation));
  }

  Future<void> _checkMigration(String uid, int generation) async {
    try {
      final plan = await _migration.available(uid);
      if (_disposed || generation != _generation) return;
      migrationPlan = plan;
    } catch (e) {
      if (_disposed || generation != _generation) return;
      migrationError = 'Перевірка локальної копії: ${readableError(e)}';
    }
    notifyListeners();
  }

  Future<void> retry() async {
    final uid = userId;
    if (uid != null) await loadForUser(uid);
  }

  void dismissMigration() {
    migrationPlan = null;
    notifyListeners();
  }

  Future<void> migrateLocalData() async {
    final uid = _requireUser();
    final plan = migrationPlan;
    if (plan == null) return;
    await _mutate(() => _migration.migrate(uid, plan));
    if (userId == uid) {
      migrationPlan = null;
      migrationError = null;
      notifyListeners();
    }
  }

  String _requireUser() {
    if (_disposed || userId == null) {
      throw StateError('Спочатку увійдіть в акаунт');
    }
    return userId!;
  }

  Future<void> _mutate(Future<void> Function() action) async {
    _requireUser();
    if (isBusy) throw StateError('Дочекайтеся попередньої операції');
    final generation = _generation;
    isBusy = true;
    notifyListeners();
    try {
      await action();
    } finally {
      if (!_disposed && generation == _generation) {
        isBusy = false;
        notifyListeners();
      }
    }
  }

  Plot? plotById(String? id) => _plots.where((p) => p.id == id).firstOrNull;
  Plant? plantById(String? id) => _plants.where((p) => p.id == id).firstOrNull;
  GardenTask? taskById(String id) =>
      _tasks.where((t) => t.id == id).firstOrNull;
  String plotName(String? id) => plotById(id)?.name ?? 'Без ділянки';
  String taskPlace(GardenTask task) {
    final plant = plantById(task.plantId);
    if (plant == null) {
      return (task.legacyData?['place'] as String?) ?? 'Без рослини';
    }
    return '${plant.name} · ${plotName(plant.plotId)}';
  }

  List<GardenTask> tasksOn(DateTime day) => tasks.where((task) {
    final date = task.dueAt;
    return date != null &&
        date.year == day.year &&
        date.month == day.month &&
        date.day == day.day;
  }).toList()..sort((a, b) => a.dueAt!.compareTo(b.dueAt!));
  List<Plant> get filteredPlants => plants
      .where(
        (plant) => '${plant.name} ${plant.species} ${plotName(plant.plotId)}'
            .toLowerCase()
            .contains(query.toLowerCase()),
      )
      .toList();
  void setQuery(String value) {
    query = value;
    notifyListeners();
  }

  Future<void> addPlot(Plot plot) => _mutate(() {
    if (plots.any((p) => p.name.toLowerCase() == plot.name.toLowerCase())) {
      throw StateError('Ділянка з такою назвою вже існує');
    }
    return plotRepository.create(plot);
  });
  Future<void> updatePlot(Plot plot) => _mutate(() {
    if (plots.any(
      (p) => p.id != plot.id && p.name.toLowerCase() == plot.name.toLowerCase(),
    )) {
      throw StateError('Ділянка з такою назвою вже існує');
    }
    return plotRepository.update(plot);
  });
  Future<void> removePlot(String id) =>
      _mutate(() => plotRepository.delete(id));
  Future<void> addPlant(Plant plant) =>
      _mutate(() => plantRepository.create(plant));
  Future<void> updatePlant(Plant plant) =>
      _mutate(() => plantRepository.updateDetails(plant));
  Future<void> removePlant(String id) =>
      _mutate(() => plantRepository.delete(id));
  Future<void> addTask(GardenTask task) =>
      _mutate(() => taskRepository.create(task));
  Future<void> updateTask(GardenTask task) =>
      _mutate(() => taskRepository.updateDetails(task));
  Future<void> removeTask(String id) =>
      _mutate(() => taskRepository.delete(id));
  Future<void> toggleTask(GardenTask task, bool done) =>
      _mutate(() => taskRepository.patch(task.id, {'done': done}));
  Future<void> updatePlantPhoto(String plantId, String url, String path) =>
      _mutate(
        () => plantRepository.patch(plantId, {
          'photoUrl': url,
          'photoPath': path,
        }),
      );
  @override
  void dispose() {
    _disposed = true;
    unawaited(clearUser());
    super.dispose();
  }
}
