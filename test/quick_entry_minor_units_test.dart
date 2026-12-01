import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:verifin/app/models.dart';
import 'package:verifin/app/veri_fin_scope.dart';
import 'package:verifin/pages/entry_detail_page.dart';
import 'package:verifin/pages/quick_text_entry_sheet.dart';
import 'package:verifin/pages/transactions_pages.dart';
import 'package:verifin/main.dart';

import 'support/test_harness.dart';

void main() {
  useTestDatabases();
  for (final (currency, input, expected, note) in [
    ('CNY', '午餐10.25', 1025, '午餐'),
    ('JPY', '午餐10', 10, '午餐'),
    ('KWD', '午餐1.234', 1234, '午餐'),
    ('KWD', '1.234', 1234, ''),
    ('KWD', '1.234+0.001', 1235, ''),
    ('JPY', '1÷3', null, '1÷3'),
    ('CNY', '1-1', null, '1-1'),
    ('CNY', '1-2', null, '1-2'),
    for (final digits in [20, 307, 309])
      ('CNY', '午餐${'9' * digits}元', null, '午餐${'9' * digits}元'),
  ]) {
    for (final defaultAccount in [true, false]) {
      testWidgets(
        '$currency input ${input.length > 25 ? '${input.length} characters' : input} uses minor units with default=$defaultAccount',
        (tester) async {
          final controller = await makeController();
          addTearDown(controller.dispose);
          controller.addAccount(
            Account(
              id: 'selected',
              bookId: controller.activeBook.id,
              name: currency,
              type: AccountType.cash,
              groupId: null,
              initialBalance: 0,
              currencyCode: currency,
              iconCode: 'cash',
              note: '',
              includeInAssets: true,
              hidden: false,
            ),
          );
          if (defaultAccount) controller.setDefaultAccountId('selected');
          QuickTextEntryResult? result;
          await tester.pumpWidget(
            VeriFinScope(
              controller: controller,
              child: zhMaterialApp(
                home: Scaffold(
                  body: Builder(
                    builder: (context) => FilledButton(
                      onPressed: () async {
                        result =
                            await showQuickTextEntrySheet(context)
                                as QuickTextEntryResult?;
                      },
                      child: const Text('open'),
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.tap(find.text('open'));
          await tester.pumpAndSettle();
          await tester.enterText(
            find.byKey(const Key('quick_text_entry_field')),
            input,
          );
          await tester.tap(find.byKey(const Key('quick_text_entry_submit')));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(result, isNotNull);
          expect(result?.amount, expected);
          expect(result?.note, note);
          expect(controller.entries, isEmpty);
        },
      );
    }
  }

  for (final shell in [true, false]) {
    for (final numberPad in [true, false]) {
      for (final missingDefault in [true, false]) {
        testWidgets(
          'shell=$shell numberPad=$numberPad missingDefault=$missingDefault keeps KWD account and amount',
          (tester) async {
            final controller = await makeController();
            // VeriFinApp owns its injected controller and disposes it on unmount.
            if (!shell) addTearDown(controller.dispose);
            for (final (id, currency, hidden) in [
              ('hidden', 'JPY', true),
              ('visible', 'KWD', false),
            ]) {
              controller.addAccount(
                Account(
                  id: id,
                  bookId: controller.activeBook.id,
                  name: id,
                  type: AccountType.cash,
                  groupId: null,
                  initialBalance: 0,
                  currencyCode: currency,
                  iconCode: 'cash',
                  note: '',
                  includeInAssets: true,
                  hidden: hidden,
                ),
              );
            }
            controller.setDefaultAccountId(
              missingDefault ? 'missing' : 'hidden',
            );
            await tester.pumpWidget(
              shell
                  ? VeriFinApp(controller: controller)
                  : VeriFinScope(
                      controller: controller,
                      child: zhMaterialApp(home: const TransactionsPage()),
                    ),
            );
            await tester.pumpAndSettle();
            await tester.tap(
              find.byKey(
                Key(shell ? 'quick_entry_fab' : 'transactions_quick_entry_fab'),
              ),
            );
            await tester.pumpAndSettle();
            if (numberPad) {
              await tester.tap(
                find.byKey(const Key('quick_text_entry_number_pad')),
              );
              await tester.pumpAndSettle();
              await tester.tap(find.byKey(const Key('number_key_5')));
              await tester.pump();
              await tester.tap(find.byKey(const Key('number_pad_ok')));
            } else {
              await tester.enterText(
                find.byKey(const Key('quick_text_entry_field')),
                '1.234',
              );
              await tester.tap(
                find.byKey(const Key('quick_text_entry_submit')),
              );
            }
            await tester.pumpAndSettle();
            final page = tester.widget<EntryDetailPage>(
              find.byType(EntryDetailPage),
            );
            expect(page.initialAccountId, 'visible');
            expect(page.initialAmount, numberPad ? 5000 : 1234);
            expect(controller.entries, isEmpty);
          },
        );
      }
    }
  }

  testWidgets(
    'transaction number pad keeps minor units without multiplying twice',
    (tester) async {
      final controller = await makeController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        VeriFinScope(
          controller: controller,
          child: zhMaterialApp(home: const TransactionsPage()),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('transactions_quick_entry_fab')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('quick_text_entry_number_pad')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('number_key_5')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('number_pad_ok')));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<EntryDetailPage>(find.byType(EntryDetailPage))
            .initialAmount,
        500,
      );
      expect(controller.entries, isEmpty);
    },
  );
}
