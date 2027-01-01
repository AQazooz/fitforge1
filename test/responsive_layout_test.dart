import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fitforge/app/fitforge_theme.dart';
import 'package:fitforge/app/responsive.dart';
import 'package:fitforge/app/studio_widgets.dart';
import 'package:fitforge/features/demo/presentation/demo_preview_page.dart';

void main() {
  testWidgets('shared page uses compact and wide horizontal padding', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 800));
    await tester.pumpWidget(
      MaterialApp(
        theme: FitForgeTheme.dark,
        home: const FitForgePage(
          child: SizedBox(width: double.infinity, key: Key('content')),
        ),
      ),
    );
    expect(tester.getTopLeft(find.byKey(const Key('content'))).dx, 16);

    await tester.binding.setSurfaceSize(const Size(1200, 800));
    await tester.pump();
    expect(tester.getTopLeft(find.byKey(const Key('content'))).dx, 50);
    addTearDown(() => tester.binding.setSurfaceSize(null));
  });

  testWidgets('demo preview switches navigation for compact and wide screens', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 800));
    await tester.pumpWidget(
      MaterialApp(
        theme: FitForgeTheme.dark,
        home: const MediaQuery(
          data: MediaQueryData(size: Size(390, 800)),
          child: DemoPreviewPage(),
        ),
      ),
    );
    expect(find.byType(FitForgeFloatingNavDock), findsOneWidget);
    expect(find.byType(NavigationRail), findsNothing);

    await tester.binding.setSurfaceSize(const Size(1200, 800));
    await tester.pumpWidget(
      MaterialApp(
        theme: FitForgeTheme.dark,
        home: const MediaQuery(
          data: MediaQueryData(size: Size(1200, 800)),
          child: DemoPreviewPage(),
        ),
      ),
    );
    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byType(FitForgeFloatingNavDock), findsNothing);
    expect(
      Directionality.of(tester.element(find.byType(AppBar))),
      TextDirection.rtl,
    );

    await tester.tap(find.byIcon(Icons.language_rounded));
    await tester.pumpAndSettle();

    expect(
      Directionality.of(tester.element(find.byType(AppBar))),
      TextDirection.ltr,
    );
    expect(find.text('FitForge demo'), findsOneWidget);

    expect(find.text('+ Quick meal'), findsOneWidget);
    await tester.tap(find.text('+250 ml').first);
    await tester.pumpAndSettle();
    expect(find.text('1750 ml'), findsOneWidget);

    await tester.tap(find.text('Training plan').first);
    await tester.pumpAndSettle();
    expect(find.text('Your training plans'), findsOneWidget);
    expect(find.text('Barbell Bench Press'), findsOneWidget);
    expect(find.text('PR'), findsOneWidget);

    await tester.tap(find.text('New plan'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Hypertrophy Block');
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    expect(find.text('Hypertrophy Block'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.calculate_outlined).first);
    await tester.pumpAndSettle();
    expect(find.text('Barbell plate calculator'), findsOneWidget);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Nutrition').first);
    await tester.pumpAndSettle();
    expect(find.text('560 kcal left'), findsOneWidget);
    await tester.tap(find.text('Copy yesterday'));
    await tester.pumpAndSettle();
    expect(find.text('140 kcal left'), findsOneWidget);

    await tester.tap(find.text('Add food'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Salmon Bowl');
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    expect(find.text('Salmon Bowl'), findsOneWidget);

    await tester.tap(find.text('Progress').first);
    await tester.pumpAndSettle();
    expect(find.text('14-day consistency'), findsOneWidget);
    expect(find.text('30-day muscle distribution'), findsOneWidget);

    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(find.text('Edit profile'), findsOneWidget);
    expect(find.text('Add weight'), findsOneWidget);

    addTearDown(() => tester.binding.setSurfaceSize(null));
  });
}
