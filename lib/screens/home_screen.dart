import 'package:flutter/material.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:provider/provider.dart';

import '../core/providers/garden_state.dart';
import '../core/providers/auth_state.dart';
import '../core/widgets/task_actions.dart';
import 'plot_details_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  @override
  void initState() {
    super.initState();
    // Логуємо відкриття екрана в Analytics[cite: 7]
    FirebaseAnalytics.instance.logScreenView(screenName: 'HomeScreen');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final garden = context.watch<GardenState>();
    final plots = garden.plots;
    final tasks = garden.tasks;
    final user = context.watch<AuthState>().currentUser;
    final displayName = user?.displayName?.trim().isNotEmpty == true
        ? user!.displayName!.trim()
        : 'Користувач';
    final nameParts = displayName.split(RegExp(r'\s+'));
    final initials = nameParts
        .take(2)
        .map((part) => part[0])
        .join()
        .toUpperCase();
    final photoUrl = user?.photoURL;
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Garden Planner',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          CircleAvatar(
            backgroundColor: const Color(0xFFD6EAD2),
            backgroundImage: photoUrl != null && photoUrl.isNotEmpty
                ? NetworkImage(photoUrl)
                : null,
            child: photoUrl == null || photoUrl.isEmpty
                ? Text(
                    initials,
                    style: const TextStyle(
                      color: Color(0xFF235D27),
                      fontWeight: FontWeight.bold,
                    ),
                  )
                : null,
          ),
          const SizedBox(width: 16),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (garden.storageError != null)
            MaterialBanner(
              content: Text(garden.storageError!),
              actions: [
                TextButton(
                  onPressed: () => garden.retrySave(),
                  child: const Text('Повторити'),
                ),
              ],
            ),
          // Привітання
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFFE7F4E4), Color(0xFFF3F8EF)],
              ),
              borderRadius: BorderRadius.circular(24),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Сьогодні: 15 жовтня',
                        style: TextStyle(
                          color: theme.colorScheme.primary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Привіт, $displayName 👋',
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.eco, size: 40, color: Colors.green),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // БЛОК ДЛЯ ТЕСТУВАННЯ FIREBASE (Після зняття скриншотів цей блок можна видалити)
          const Text(
            'Мої ділянки',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 120,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: plots.length,
              itemBuilder: (context, index) {
                final plot = plots[index];
                return Card(
                  elevation: 0,
                  color: Colors.white,
                  margin: const EdgeInsets.only(right: 12),
                  shape: RoundedRectangleBorder(
                    side: BorderSide(color: Colors.grey.shade300),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => PlotDetailsScreen(plot: plot),
                      ),
                    ),
                    child: Container(
                      width: 180,
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            plot['name']!,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            plot['desc']!,
                            style: const TextStyle(
                              fontSize: 12,
                              color: Colors.grey,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            '${garden.plants.where((plant) => plant['plot'] == plot['name']).fold<int>(0, (sum, plant) => sum + (int.tryParse(plant['qty'] ?? '') ?? 0))} рослин',
                            style: const TextStyle(
                              fontSize: 12,
                              color: Colors.green,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 24),
          Card(
            color: Colors.red.shade50,
            shape: RoundedRectangleBorder(
              side: BorderSide(color: Colors.red.shade200),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Padding(
              padding: const EdgeInsets.all(12.0),
              child: Column(
                children: [
                  const Text(
                    'Тестування Firebase (для звіту ЛР4)',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Colors.red,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.red,
                            foregroundColor: Colors.white,
                          ),
                          onPressed: () {
                            // 1. Відправляємо подію в Analytics перед падінням[cite: 7]
                            FirebaseAnalytics.instance.logEvent(
                              name: 'test_crash_pressed',
                            );
                            // 2. Викликаємо фатальний краш додатка
                            FirebaseCrashlytics.instance.crash();
                          },
                          child: const Text('Crash App'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () async {
                            // Відправка нефатальної помилки без закриття додатка[cite: 8]
                            try {
                              throw Exception(
                                "Тестова нефатальна помилка для Crashlytics",
                              );
                            } catch (error, stackTrace) {
                              await FirebaseCrashlytics.instance.recordError(
                                error,
                                stackTrace,
                                reason: 'Тестова перевірка лабораторної №4',
                                fatal: false,
                              );
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'Нефатальну помилку відправлено в Crashlytics!',
                                    ),
                                  ),
                                );
                              }
                            }
                          },
                          child: const Text('Send Non-Fatal'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Завдання на сьогодні
          const Text(
            'Завдання на сьогодні',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          ...List.generate(tasks.length, (index) {
            final task = tasks[index];
            final isDone = task['done'] as bool;
            return Card(
              elevation: 0,
              color: isDone ? Colors.grey.shade100 : Colors.white,
              margin: const EdgeInsets.only(bottom: 8),
              shape: RoundedRectangleBorder(
                side: BorderSide(color: Colors.grey.shade200),
                borderRadius: BorderRadius.circular(16),
              ),
              child: ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    task['icon'] as IconData,
                    color: theme.colorScheme.primary,
                  ),
                ),
                title: Text(
                  task['title'] as String,
                  style: TextStyle(
                    decoration: isDone ? TextDecoration.lineThrough : null,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                subtitle: Text(task['place'] as String),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Checkbox(
                      value: isDone,
                      onChanged: (val) => garden.toggleTask(task, val == true),
                    ),
                    TaskActions(task: task),
                  ],
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}
