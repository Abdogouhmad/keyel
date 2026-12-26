import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:keyel/ui/keyel.dart';

Widget _frame(Widget child, TargetPlatform platform, {double width = 1200}) {
  return MediaQuery(
    data: MediaQueryData(size: Size(width, 800)),
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: KeyelTheme.light().copyWith(platform: platform),
      home: Scaffold(body: Center(child: child)),
    ),
  );
}

void main() {
  testWidgets('desktop command bar is 72dp with a solid 48dp leading hull', (
    tester,
  ) async {
    await tester.pumpWidget(
      _frame(
        const KeyelTopBar(title: 'Vault', icon: Icons.shield_rounded),
        TargetPlatform.linux,
      ),
    );

    final bar = find.byType(KeyelTopBar);
    expect(tester.getSize(bar).height, 72);

    final hull = find.byType(KeyelIconHull);
    expect(tester.getSize(hull), const Size(48, 48));
    expect(
      tester.widget<KeyelIconHull>(hull).background,
      isNot(Colors.transparent),
    );
  });

  testWidgets('phone command bar stays at 64dp', (tester) async {
    await tester.pumpWidget(
      _frame(
        const KeyelTopBar(title: 'Vault', icon: Icons.shield_rounded),
        TargetPlatform.android,
        width: 400,
      ),
    );

    expect(tester.getSize(find.byType(KeyelTopBar)).height, 64);
    expect(tester.getSize(find.byType(KeyelIconHull)), const Size(48, 48));
  });

  testWidgets('lock seal is a labeled 52dp pill on desktop', (tester) async {
    await tester.pumpWidget(
      _frame(KeyelLockVaultButton(onPressed: () {}), TargetPlatform.windows),
    );

    expect(find.text('Lock vault'), findsOneWidget);
    expect(tester.getSize(find.byType(KeyelLockVaultButton)).height, 52);
    expect(find.byType(KeyelPillButton), findsOneWidget);
  });

  testWidgets('lock seal is a solid 48dp hull on phone', (tester) async {
    await tester.pumpWidget(
      _frame(
        KeyelLockVaultButton(onPressed: () {}),
        TargetPlatform.android,
        width: 400,
      ),
    );

    expect(find.text('Lock vault'), findsNothing);
    final hull = find.byType(KeyelIconHull);
    expect(tester.getSize(hull), const Size(48, 48));
    expect(
      tester.widget<KeyelIconHull>(hull).background,
      isNot(Colors.transparent),
    );
  });

  testWidgets('default icon hull has a solid tonal surface', (tester) async {
    await tester.pumpWidget(
      _frame(
        const KeyelIconHull(icon: Icons.bolt_rounded, tooltip: 'Actions'),
        TargetPlatform.android,
        width: 400,
      ),
    );

    final hull = tester.widget<KeyelIconHull>(find.byType(KeyelIconHull));
    expect(hull.background, isNull);
    final material = tester.widget<Material>(
      find
          .ancestor(
            of: find.byIcon(Icons.bolt_rounded),
            matching: find.byType(Material),
          )
          .first,
    );
    expect(material.color, isNot(Colors.transparent));
  });
}
