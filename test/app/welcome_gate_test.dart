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

  testWidgets('Species and Weight outlines align before and after validation', (
    WidgetTester tester,
  ) async {
    usePhoneSurface(tester);
    await tester.pumpWidget(PetHealthTrackerApp(services: harness.services));
    await settleAsync(tester);
    await tester.pumpAndSettle();

    Rect outline(String field) {
      final Finder input = find.descendant(
        of: keyed(field),
        matching: find.text(
          field == 'first-run-species' ? 'Species' : 'Weight (kg)',
        ),
      );
      final RenderBox box = InputDecorator.containerOf(tester.element(input))!;
      return box.localToGlobal(Offset.zero) & box.size;
    }

    void expectAligned() {
      final Rect species = outline('first-run-species');
      final Rect weight = outline('first-run-weight');
      expect(species.top, closeTo(weight.top, 0.5));
      expect(species.bottom, closeTo(weight.bottom, 0.5));
      expect(weight.left, greaterThan(species.right));
      expect(tester.takeException(), isNull);
    }

    expectAligned();
    await tester.ensureVisible(keyed('first-run-create'));
    await tester.tap(keyed('first-run-create'));
    await tester.pumpAndSettle();
    expect(find.text('Use 0–300 kg, above zero.'), findsOneWidget);
    expectAligned();
    for (final double width in <double>[320, 680, 1440]) {
      tester.view.physicalSize = Size(width, 844);
      await tester.pumpAndSettle();
      expectAligned();
    }
  });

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
    expect(tester.getSize(welcome).width, 1024);
    expect(find.text('Let’s set up your household'), findsOneWidget);
    expect(keyed('tab-appointments'), findsNothing);
    GoRouter.of(tester.element(welcome)).go(Routes.profile);
    await settleAsync(tester);
    await tester.pumpAndSettle();
    expect(welcome, findsOneWidget);
    expect(keyed('tab-profile'), findsNothing);

    await tester.enterText(keyed('first-run-owner'), '123');
    await tester.enterText(keyed('first-run-pet'), '   ');
    await tester.enterText(keyed('first-run-weight'), 'Infinity');
    await tester.ensureVisible(keyed('first-run-create'));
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
    await tester.ensureVisible(keyed('first-run-create'));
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
