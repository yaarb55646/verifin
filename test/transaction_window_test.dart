import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:verifin/app/common_widgets.dart';
import 'package:verifin/app/ledger_math.dart';
import 'package:verifin/app/models.dart';
import 'package:verifin/app/veri_fin_scope.dart';
import 'package:verifin/pages/transactions_pages.dart';
import 'support/test_harness.dart';

void main() {
  useTestDatabases();
  testWidgets('精确跨月窗口可以步进、切换到全部时间，窄屏不溢出', (tester) async {
    tester.view.physicalSize = const Size(360, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final controller = await makeController();
    addTearDown(controller.dispose);
    for (final (note, date) in [
      ('previous', DateTime(2026, 11, 25)),
      ('start', DateTime(2026, 11, 26)),
      ('end', DateTime(2026, 12, 2, 23, 59)),
      ('next', DateTime(2026, 12, 3)),
    ]) {
      controller.addEntry(
        LedgerEntry(
          id: note,
          bookId: controller.activeBook.id,
          type: EntryType.expense,
          amount: 100,
          categoryId: 'dining',
          accountId: '',
          note: note,
          occurredAt: date,
        ),
      );
    }
    await tester.pumpWidget(
      VeriFinScope(
        controller: controller,
        child: zhMaterialApp(
          home: TransactionsPage(
            initialWindow: DateWindow(
              start: DateTime(2026, 11, 26),
              end: DateTime(2026, 12, 2),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('start'), findsOneWidget);
    expect(find.text('end'), findsOneWidget);
    expect(find.text('previous'), findsNothing);
    expect(find.text('next'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.tap(find.byTooltip('上一段'));
    await tester.pumpAndSettle();
    expect(find.text('previous'), findsOneWidget);
    expect(find.text('start'), findsNothing);
    await tester.tap(find.byTooltip('下一段'));
    await tester.pumpAndSettle();
    expect(find.text('start'), findsOneWidget);
    await tester.tap(find.byType(FilterPill).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('全部时间'));
    await tester.pumpAndSettle();
    expect(find.text('next'), findsOneWidget);
    expect(find.text('previous'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
