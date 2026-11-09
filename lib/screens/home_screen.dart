import 'package:flutter/material.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_analytics/firebase_analytics.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final Set<int> _completedTasks = {};

  final List tasks = [
    {"title": "Полити томати", "type": "Полив", "icon": Icons.water_drop},
    {"title": "Обрізати троянди", "type": "Обрізка", "icon": Icons.content_cut},
    {"title": "Зібрати зелень", "type": "Збір", "icon": Icons.eco},
  ];

  @override
  void initState() {
    super.initState();
    // Логуємо відкриття екрана в Analytics[cite: 7]
    FirebaseAnalytics.instance.logScreenView(screenName: 'HomeScreen');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Garden Planner', style: TextStyle(fontWeight: FontWeight.bold)),
        actions: const [
          CircleAvatar(
            backgroundColor: Color(0xFFD6EAD2),
            child: Text('О', style: TextStyle(color: Color(0xFF235D27), fontWeight: FontWeight.bold)),
          ),
          SizedBox(width: 16),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Привітання
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFFE7F4E4), Color(0xFFF3F8EF)]),
              borderRadius: BorderRadius.circular(24),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Сьогодні: 15 жовтня', style: TextStyle(color: theme.colorScheme.primary, fontWeight: FontWeight.w500)),
                    const SizedBox(height: 4),
                    const Text('Привіт, Олено 👋', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                  ],
                ),
                const Icon(Icons.eco, size: 40, color: Colors.green),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // БЛОК ДЛЯ ТЕСТУВАННЯ FIREBASE (Після зняття скриншотів цей блок можна видалити)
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
                    style: TextStyle(fontWeight: FontWeight.bold, color: Colors.red),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
                          onPressed: () {
                            // 1. Відправляємо подію в Analytics перед падінням[cite: 7]
                            FirebaseAnalytics.instance.logEvent(name: 'test_crash_pressed');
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
                              throw Exception("Тестова нефатальна помилка для Crashlytics");
                            } catch (error, stackTrace) {
                              await FirebaseCrashlytics.instance.recordError(
                                error,
                                stackTrace,
                                reason: 'Тестова перевірка лабораторної №4',
                                fatal: false,
                              );
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('Нефатальну помилку відправлено в Crashlytics!')),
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
          const Text('Завдання на сьогодні', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          ...List.generate(tasks.length, (index) {
            final task = tasks[index];
            final isDone = _completedTasks.contains(index);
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
                  child: Icon(task['icon'] as IconData, color: theme.colorScheme.primary),
                ),
                title: Text(
                  task['title'] as String,
                  style: TextStyle(
                    decoration: isDone ? TextDecoration.lineThrough : null,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                subtitle: Text(task['type'] as String),
                trailing: Checkbox(
                  value: isDone,
                  onChanged: (val) {
                    setState(() {
                      if (val == true) {
                        _completedTasks.add(index);
                      } else {
                        _completedTasks.remove(index);
                      }
                    });
                  },
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}