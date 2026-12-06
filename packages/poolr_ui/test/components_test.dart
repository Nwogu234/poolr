import 'dart:ui' show Tristate;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_ui/poolr_ui.dart';

Widget _host(Widget child) => MaterialApp(
  theme: PoolrTheme.light(),
  home: Scaffold(body: Center(child: child)),
);

void main() {
  group('PoolrButton', () {
    testWidgets('shows label and subtitle and calls back', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        _host(PoolrButton(label: 'Join the pool', subtitle: 'Free until it starts', onPressed: () => taps++)),
      );
      expect(find.text('Join the pool'), findsOneWidget);
      expect(find.text('Free until it starts'), findsOneWidget);
      await tester.tap(find.text('Join the pool'));
      expect(taps, 1);
    });

    testWidgets('meets the 48px Android tap target guideline', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(_host(PoolrButton(label: 'Get started', onPressed: () {})));
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      handle.dispose();
    });
  });

  testWidgets('icon button is labelled for screen readers', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_host(PoolrIconButton(icon: Icons.arrow_back, tooltip: 'Back', onPressed: () {})));
    expect(find.bySemanticsLabel('Back'), findsOneWidget);
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    handle.dispose();
  });

  testWidgets('grade badge reads its grade aloud', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_host(const GradeBadge(StampGrade.good)));
    expect(find.bySemanticsLabel('Poolr grade: Good'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('chip reports selected state', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_host(PoolrChip(label: 'Payroll', selected: true, onTap: () {})));
    final node = tester.getSemantics(find.text('Payroll'));
    expect(node.flagsCollection.isSelected, Tristate.isTrue);
    handle.dispose();
  });

  testWidgets('text on colour meets WCAG contrast', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _host(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            PoolrButton(label: 'Join the pool', subtitle: 'Free until it starts', onPressed: () {}),
            const GradeBadge(StampGrade.outstanding),
            const GradeBadge(StampGrade.requiresImprovement),
            const GradeBadge(StampGrade.inadequate),
            const StatusPill('Live', tone: PillTone.green),
          ],
        ),
      ),
    );
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    handle.dispose();
  });
}
