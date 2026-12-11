import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/providers/garden_state.dart';
import 'auth_screen.dart';
import 'main_navigation_screen.dart';

class SessionGate extends StatefulWidget {
  const SessionGate({super.key});
  @override
  State<SessionGate> createState() => _SessionGateState();
}

class _SessionGateState extends State<SessionGate> {
  late final Stream<User?> _session = FirebaseAuth.instance.authStateChanges();
  @override
  Widget build(BuildContext context) => StreamBuilder<User?>(
    stream: _session,
    builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.waiting) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      if (snapshot.hasError) {
        return const Scaffold(
          body: Center(
            child: Text('Не вдалося відновити вхід. Перезапустіть застосунок.'),
          ),
        );
      }
      final user = snapshot.data;
      if (user == null) return const AuthScreen();
      return _GardenLoader(key: ValueKey(user.uid), uid: user.uid);
    },
  );
}

class _GardenLoader extends StatefulWidget {
  const _GardenLoader({super.key, required this.uid});
  final String uid;
  @override
  State<_GardenLoader> createState() => _GardenLoaderState();
}

class _GardenLoaderState extends State<_GardenLoader> {
  late Future<void> _load;
  @override
  void initState() {
    super.initState();
    final garden = context.read<GardenState>();
    // Не повідомляємо Provider під час побудови дерева.
    _load = Future.microtask(() => garden.loadForUser(widget.uid));
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<void>(
    future: _load,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return Scaffold(
          body: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  context.watch<GardenState>().loadError ??
                      'Не вдалося завантажити сад.',
                ),
                TextButton(
                  onPressed: () {
                    final garden = context.read<GardenState>();
                    setState(() {
                      _load = Future.microtask(
                        () => garden.loadForUser(widget.uid),
                      );
                    });
                  },
                  child: const Text('Повторити'),
                ),
                TextButton(
                  onPressed: () => FirebaseAuth.instance.signOut(),
                  child: const Text('Вийти'),
                ),
              ],
            ),
          ),
        );
      }
      if (snapshot.connectionState != ConnectionState.done) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      return const MainNavigationScreen();
    },
  );
}
