import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'dart:async';

import 'firebase_options.dart';
import 'screens/auth_screen.dart';
import 'screens/main_navigation_screen.dart';

import 'package:provider/provider.dart';

import 'core/providers/auth_state.dart';
import 'core/providers/garden_state.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  await initializeDateFormatting('uk');
  const emulatorHost = String.fromEnvironment('FIREBASE_EMULATOR_HOST');
  if (emulatorHost.isNotEmpty) {
    FirebaseFirestore.instance.useFirestoreEmulator(emulatorHost, 8080);
    await FirebaseAuth.instance.useAuthEmulator(emulatorHost, 9099);
    await FirebaseStorage.instance.useStorageEmulator(emulatorHost, 9199);
  }
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthState()),
        ChangeNotifierProvider(create: (_) => GardenState()),
      ],
      child: const GardenPlannerApp(),
    ),
  );
}

class GardenPlannerApp extends StatelessWidget {
  const GardenPlannerApp({super.key});

  static FirebaseAnalytics analytics = FirebaseAnalytics.instance;
  static FirebaseAnalyticsObserver observer = FirebaseAnalyticsObserver(
    analytics: analytics,
  );
  static final navigatorKey = GlobalKey<NavigatorState>();

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Garden Planner',
      navigatorKey: navigatorKey,
      debugShowCheckedModeBanner: false,
      navigatorObservers: [observer],
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF2E7D32),
          primary: const Color(0xFF2E7D32),
        ),
        useMaterial3: true,
      ),
      home: const _SessionGate(),
    );
  }
}

class _SessionGate extends StatefulWidget {
  const _SessionGate();
  @override
  State<_SessionGate> createState() => _SessionGateState();
}

class _SessionGateState extends State<_SessionGate> {
  StreamSubscription<User?>? _authSubscription;
  Future<void>? _loading;
  String? _uid;
  bool _ready = false;
  bool _openedSession = false;
  @override
  void initState() {
    super.initState();
    final garden = context.read<GardenState>();
    _authSubscription = FirebaseAuth.instance.authStateChanges().listen((user) {
      if (!mounted || (_ready && _uid == user?.uid)) {
        return;
      }
      GardenPlannerApp.navigatorKey.currentState?.popUntil(
        (route) => route.isFirst,
      );
      final loading = user == null
          ? garden.clearUser()
          : garden.loadForUser(user.uid);
      setState(() {
        _ready = true;
        _openedSession = false;
        _uid = user?.uid;
        _loading = loading;
      });
    });
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_uid == null) return const AuthScreen();
    final authBusy = context.watch<AuthState>().isLoading;
    if (!_openedSession && authBusy) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return FutureBuilder<void>(
      key: ValueKey(_uid),
      future: _loading,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Scaffold(
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Не вдалося відкрити сад: ${snapshot.error}'),
                  TextButton(
                    onPressed: () => setState(
                      () => _loading = context.read<GardenState>().loadForUser(
                        _uid!,
                      ),
                    ),
                    child: const Text('Повторити'),
                  ),
                  TextButton(
                    onPressed: () => context.read<AuthState>().signOut(),
                    child: const Text('Вийти'),
                  ),
                ],
              ),
            ),
          );
        }
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        _openedSession = true;
        return MainNavigationScreen(key: ValueKey(_uid));
      },
    );
  }
}
