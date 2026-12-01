import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:pet_health_tracker/app/app.dart';
import 'package:pet_health_tracker/app/router.dart';
import 'package:pet_health_tracker/domain/models/owner.dart';

import '../data/test_support.dart';
import '../features/pets/test_harness.dart';

Finder keyed(String key) => find.byKey(ValueKey<String>(key));

void main() {
  late SqliteHarness harness;

  setUp(() async => harness = await openHarness(inMemory: true));
  tearDown(() async => harness.dispose());

  testWidgets('Welcome blocks direct tab access and rejects invalid setup', (
    WidgetTester tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1280, 820);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      PetHealthTrackerApp(
        services: harness.services,
        initialLocation: Routes.appointments,
      ),
    );
    await settleAsync(tester);
    await tester.pumpAndSettle();

    final Finder welcome = keyed('first-run-card');
    expect(welcome, findsOneWidget);
    expect(tester.getSize(welcome).width, 680);
    expect(keyed('tab-appointments'), findsNothing);
    GoRouter.of(tester.element(welcome)).go(Routes.profile);
    await settleAsync(tester);
    await tester.pumpAndSettle();
    expect(welcome, findsOneWidget);
    expect(keyed('tab-profile'), findsNothing);

    await tester.enterText(keyed('first-run-owner'), '123');
    await tester.enterText(keyed('first-run-pet'), '   ');
    await tester.enterText(keyed('first-run-weight'), 'Infinity');
    await tester.tap(keyed('first-run-create'));
    await tester.pumpAndSettle();
    expect(
      find.text('Enter a name with letters, like Ana María.'),
      findsOneWidget,
    );
    expect(find.text('Enter your pet’s name.'), findsOneWidget);
    expect(find.text('Use 0–300 kg, above zero.'), findsOneWidget);
    expect(find.text('Choose a date of birth.'), findsOneWidget);
    expect(await databaseResult(tester, harness.services.pets.list), isEmpty);
    final Owner owner = await databaseResult(
      tester,
      harness.services.owners.load,
    );
    expect(owner.name, kDefaultOwnerName);

    await tester.enterText(keyed('first-run-owner'), 'Ana María');
    await tester.enterText(keyed('first-run-pet'), 'K-9');
    await tester.enterText(keyed('first-run-weight'), '5,5');
    await tester.tap(keyed('first-run-birthday'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.tap(keyed('first-run-create'));
    await settleAsync(tester);
    await tester.pumpAndSettle();
    expect(welcome, findsNothing);
    expect(keyed('tab-appointments'), findsOneWidget);
    final pets = await databaseResult(tester, harness.services.pets.list);
    expect(pets.single.weightKg, 5.5);
    expect(pets.single.name, 'K-9');
    expect(tester.takeException(), isNull);
  }, variant: TargetPlatformVariant(<TargetPlatform>{TargetPlatform.windows}));

  testWidgets(
    'Phone uses the same Welcome form and can start with sample data',
    (WidgetTester tester) async {
      usePhoneSurface(tester);
      await tester.pumpWidget(PetHealthTrackerApp(services: harness.services));
      await settleAsync(tester);
      await tester.pumpAndSettle();
      expect(keyed('first-run-card'), findsOneWidget);
      expect(keyed('tab-home'), findsNothing);
      await tester.ensureVisible(keyed('first-run-sample'));
      await tester.tap(keyed('first-run-sample'));
      await settleAsync(tester);
      await tester.pumpAndSettle();
      expect(keyed('first-run-card'), findsNothing);
      expect(keyed('tab-home'), findsOneWidget);
    },
  );
}
