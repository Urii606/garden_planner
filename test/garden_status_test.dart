import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:garden_planner/core/providers/garden_state.dart';
import 'package:garden_planner/core/widgets/garden_status.dart';
import 'package:provider/provider.dart';

import 'support/memory_garden_storage.dart';
import 'support/test_firestore.dart';

class StatusGardenState extends GardenState {
  StatusGardenState()
    : super(firestore: TestFirestore(), storage: MemoryGardenStorage());
  bool loading = false;
  String? watchError;
  int retryCalls = 0;

  @override
  bool get isLoading => loading;
  @override
  String? get error => watchError;
  @override
  Future<void> retry() async {
    retryCalls++;
  }
}

void main() {
  late StatusGardenState garden;

  setUp(() {
    garden = StatusGardenState();
    addTearDown(garden.dispose);
  });

  Future<void> pumpStatus(WidgetTester tester) => tester.pumpWidget(
    ChangeNotifierProvider<GardenState>.value(
      value: garden,
      child: const MaterialApp(home: Scaffold(body: GardenStatus())),
    ),
  );

  testWidgets(
    'status reacts to loading and save activity, then returns to idle',
    (tester) async {
      await pumpStatus(tester);
      expect(find.byType(LinearProgressIndicator), findsNothing);
      expect(find.byType(MaterialBanner), findsNothing);
      const saving = 'Збереження… Очікуємо сервер; перевірте інтернет.';
      expect(find.text(saving), findsNothing);
      garden.loading = true;
      garden.isBusy = true;
      garden.notifyListeners();
      await tester.pump();
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      expect(find.text(saving), findsOneWidget);
      garden.loading = false;
      garden.isBusy = false;
      garden.notifyListeners();
      await tester.pump();
      expect(find.byType(LinearProgressIndicator), findsNothing);
      expect(find.text(saving), findsNothing);
    },
  );

  testWidgets('stream error banner retries through the provider', (
    tester,
  ) async {
    garden.watchError = 'Cloud unavailable';
    await pumpStatus(tester);
    expect(find.byType(MaterialBanner), findsOneWidget);
    expect(find.text('Cloud unavailable'), findsOneWidget);
    await tester.tap(find.text('Повторити'));
    expect(garden.retryCalls, 1);
  });

  testWidgets('migration error banner retries independently of stream errors', (
    tester,
  ) async {
    garden.migrationError = 'Local snapshot unavailable';
    await pumpStatus(tester);
    expect(find.byType(MaterialBanner), findsOneWidget);
    expect(find.text('Local snapshot unavailable'), findsOneWidget);
    await tester.tap(find.text('Повторити'));
    expect(garden.retryCalls, 1);
  });

  testWidgets(
    'simultaneous cloud and migration errors each retain their retry action',
    (tester) async {
      garden.watchError = 'Cloud unavailable';
      garden.migrationError = 'Local snapshot unavailable';
      await pumpStatus(tester);
      expect(find.byType(MaterialBanner), findsNWidgets(2));
      expect(find.text('Cloud unavailable'), findsOneWidget);
      expect(find.text('Local snapshot unavailable'), findsOneWidget);
      final retryButtons = find.text('Повторити');
      expect(retryButtons, findsNWidgets(2));
      await tester.tap(retryButtons.first);
      await tester.tap(retryButtons.last);
      expect(garden.retryCalls, 2);
      expect(tester.takeException(), isNull);
    },
  );
}
