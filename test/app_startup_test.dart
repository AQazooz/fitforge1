import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fitforge/app/app.dart';
import 'package:fitforge/features/auth/presentation/login_page.dart';

void main() {
  testWidgets(
    'FitForge starts inside ProviderScope in Arabic RTL and toggles to English LTR',
    (tester) async {
      await tester.pumpWidget(const ProviderScope(child: FitForgeApp()));
      await tester.pumpAndSettle();

      expect(find.text('مرحبًا بعودتك'), findsOneWidget);
      expect(find.byType(MaterialApp), findsOneWidget);
      expect(
        Directionality.of(tester.element(find.byType(LoginPage))),
        TextDirection.rtl,
      );

      await tester.tap(find.text('EN'));
      await tester.pumpAndSettle();

      expect(find.text('Welcome back'), findsOneWidget);
      expect(
        Directionality.of(tester.element(find.byType(LoginPage))),
        TextDirection.ltr,
      );
    },
  );
}
