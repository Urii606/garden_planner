import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';

import '../core/providers/garden_state.dart';
import '../core/providers/auth_state.dart';
import '../core/widgets/garden_status.dart';
import '../core/widgets/record_forms.dart';
import '../core/widgets/task_actions.dart';
import 'plot_details_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final Timer _clock;
  DateTime _selectedDay = DateUtils.dateOnly(DateTime.now());
  DateTime _today = DateUtils.dateOnly(DateTime.now());
  @override
  void initState() {
    super.initState();
    FirebaseAnalytics.instance.logScreenView(screenName: 'HomeScreen');
    _clock = Timer.periodic(const Duration(minutes: 1), (_) {
      final now = DateUtils.dateOnly(DateTime.now());
      if (now != _today) {
        setState(() {
          if (_selectedDay == _today) _selectedDay = now;
          _today = now;
        });
      }
    });
  }

  @override
  void dispose() {
    _clock.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final garden = context.watch<GardenState>();
    final user = context.watch<AuthState>().currentUser;
    final name = user?.displayName?.trim().isNotEmpty == true
        ? user!.displayName!
        : 'Користувач';
    final initials = name
        .split(RegExp(r'\s+'))
        .take(2)
        .map((s) => s[0])
        .join()
        .toUpperCase();
    final undated = garden.tasks.where((task) => task.dueAt == null).toList();
    final plan = garden.migrationPlan;
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Garden Planner',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          CircleAvatar(
            backgroundImage: user?.photoURL == null
                ? null
                : NetworkImage(user!.photoURL!),
            child: user?.photoURL == null ? Text(initials) : null,
          ),
          const SizedBox(width: 16),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const GardenStatus(),
          if (plan != null)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Знайдено локальну копію: ${plan.count} записів',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const Text(
                      'Перенести її в порожній хмарний сад? Оригінал на пристрої залишиться.',
                    ),
                    if (plan.warnings.isNotEmpty)
                      ExpansionTile(
                        title: Text(
                          'Уточнення міграції (${plan.warnings.length})',
                        ),
                        children: plan.warnings
                            .map(
                              (warning) => Padding(
                                padding: const EdgeInsets.all(8),
                                child: Text(warning),
                              ),
                            )
                            .toList(),
                      ),
                    Wrap(
                      spacing: 8,
                      children: [
                        FilledButton(
                          onPressed: garden.isBusy
                              ? null
                              : () => performGardenAction(
                                  context,
                                  garden.migrateLocalData,
                                  success: 'Локальні дані перенесено. Оригінал збережено.',
                                ),
                          child: const Text('Перенести'),
                        ),
                        TextButton(
                          onPressed: garden.isBusy
                              ? null
                              : garden.dismissMigration,
                          child: const Text('Не зараз'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFFE7F4E4), Color(0xFFF3F8EF)],
              ),
              borderRadius: BorderRadius.circular(24),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Сьогодні: ${DateFormat('d MMMM yyyy', 'uk').format(_today)}',
                ),
                Text(
                  'Привіт, $name 👋',
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Text('Мої ділянки', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 12),
          if (garden.plots.isEmpty && !garden.isLoading)
            const Text('Ділянок ще немає. Додайте їх у розділі «Ділянки».'),
          if (garden.plots.isNotEmpty)
            SizedBox(
              height: 135,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: garden.plots
                    .map(
                      (plot) => SizedBox(
                        width: 190,
                        child: Card(
                          child: InkWell(
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) =>
                                    PlotDetailsScreen(plotId: plot.id),
                              ),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    plot.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  Text(
                                    plot.description,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const Spacer(),
                                  Text(
                                    '${garden.plants.where((p) => p.plotId == plot.id).fold<int>(0, (sum, p) => sum + p.quantity)} рослин',
                                    style: const TextStyle(color: Colors.green),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ),
          const SizedBox(height: 24),
          Text(
            'Завдання на сьогодні',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          if (garden.tasksOn(_today).isEmpty && !garden.isLoading)
            const Text('На сьогодні завдань немає.'),
          ...garden.tasksOn(_today).map((task) => GardenTaskTile(task: task)),
          const SizedBox(height: 24),
          Text('Календар робіт', style: Theme.of(context).textTheme.titleLarge),
          CalendarDatePicker(
            initialDate: _selectedDay,
            firstDate: DateTime(1900),
            lastDate: DateTime(2200),
            onDateChanged: (date) => setState(() => _selectedDay = date),
          ),
          Text('Роботи на ${formatGardenDate(_selectedDay)}'),
          if (garden.tasksOn(_selectedDay).isEmpty)
            const Text('На обрану дату завдань немає.'),
          ...garden
              .tasksOn(_selectedDay)
              .map((task) => GardenTaskTile(task: task)),
          if (undated.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(
              'Завдання без дати — уточніть дедлайн',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            ...undated.map((task) => GardenTaskTile(task: task)),
          ],
          if (kDebugMode &&
              !kIsWeb &&
              (defaultTargetPlatform == TargetPlatform.android ||
                  defaultTargetPlatform == TargetPlatform.iOS)) ...[
            const SizedBox(height: 24),
            ExpansionTile(
              title: const Text('Тестування Firebase (ЛР4)'),
              children: [
                TextButton(
                  onPressed: () {
                    FirebaseAnalytics.instance.logEvent(
                      name: 'test_crash_pressed',
                    );
                    FirebaseCrashlytics.instance.crash();
                  },
                  child: const Text('Crash App'),
                ),
                TextButton(
                  onPressed: () => performGardenAction(
                    context,
                    () => FirebaseCrashlytics.instance.recordError(
                      Exception('Тестова нефатальна помилка'),
                      StackTrace.current,
                      fatal: false,
                    ),
                    success: 'Нефатальну помилку надіслано',
                  ),
                  child: const Text('Send Non-Fatal'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
