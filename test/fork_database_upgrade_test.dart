import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:verifin/data/app_database.dart';
import 'package:verifin/app/models.dart';
import 'package:verifin/local_storage/local_storage.dart';
import 'package:verifin/data/ledger_repository.dart';

import 'support/historical_database.dart';
import 'support/test_harness.dart';

void main() {
  setUpAll(sqfliteFfiInit);
  useTestDatabases();
  late Directory temp;
  final opened = <Database>[];
  setUp(
    () => temp = Directory.systemTemp.createTempSync('verifin_fork_upgrade_'),
  );
  tearDown(() async {
    for (final db in opened.reversed) {
      if (db.isOpen) await db.close();
    }
    opened.clear();
    await temp.delete(recursive: true);
  });

  for (final variant in ['personal_v20', 'upstream_v20', 'upstream_v21']) {
    test(
      '$variant preserves dates, currency units, keywords and attachments',
      () async {
        final path = '${temp.path}/ledger.db';
        final raw = await databaseFactoryFfi.openDatabase(path);
        opened.add(raw);
        await createHistoricalDatabase(raw, variant);
        await _seed(raw, variant);
        await raw.close();

        var app = await AppDatabase.open(
          factory: databaseFactoryFfi,
          path: path,
        );
        opened.add(app.db);
        final fresh = await AppDatabase.open(
          factory: databaseFactoryFfi,
          path: inMemoryDatabasePath,
        );
        opened.add(fresh.db);
        expect(
          await describeHistoricalSchema(app.db),
          await describeHistoricalSchema(fresh.db),
        );
        await fresh.close();
        for (var pass = 0; pass < 2; pass++) {
          final repo = SqliteLedgerRepository(app);
          final entries = await repo.loadEntries();
          final entry = entries.singleWhere((e) => e.id == 'expense');
          expect(entry.amount, 10); // JPY, zero decimals.
          expect(entry.accountAmount, 1234); // CNY.
          expect(entry.toAccountAmount, 432); // JPY.
          expect(entry.baseAmount, 1234); // KWD, three decimals.
          expect(entry.fee, 56); // Source account CNY.
          expect(entry.refundedBaseAmount, 234); // KWD, never JPY.
          expect(entry.occurredAt, DateTime(2026, 11, 30, 23, 45, 12));
          final refund = entries.singleWhere((e) => e.id == 'refund');
          expect(refund.type, EntryType.refund);
          expect(refund.refundOf, 'expense');
          expect(refund.isSettledRefund, isTrue);
          expect(
            entries.singleWhere((e) => e.id == 'pending').isPendingRefund,
            isTrue,
          );
          expect(refund.settledAt, DateTime(2026, 12, 1));
          expect(
            entries.singleWhere((e) => e.id == 'pending').settledAt,
            isNull,
          );
          final rules = await repo.loadRecurringRules();
          expect(rules.single.amount, 10);
          expect(rules.single.accountAmount, 1234);
          expect(rules.single.baseAmount, 1234);
          expect(rules.single.startDate, DateTime(2026, 11, 30));
          expect(rules.single.nextRunDate, DateTime(2026, 12, 30));
          final accounts = await repo.loadAccounts();
          expect(
            accounts.firstWhere((a) => a.id == 'cash').initialBalance,
            12345,
          );
          expect(accounts.firstWhere((a) => a.id == 'cash').creditLimit, 67890);
          final categories = await repo.loadCategories();
          expect(
            categories.single.keywords,
            variant == 'personal_v20' ? ['工作餐', 'lunch'] : isEmpty,
          );
          expect((await repo.loadMonthlyBudgets())['book:2026-11'], 12345);
          expect((await repo.loadCategoryBudgets())['book:2026-11:food'], 2345);
          expect((await repo.loadDailyBudgets())['book:2026-11-30'], 345);
          expect(
            await repo.loadAttachmentDataUrl('photo'),
            'data:image/png;base64,legacy',
          );
          // Full replacement must retain legacy bytes as well as category rules.
          await repo.replaceAllLedgerData(
            LedgerDataSnapshot(
              books: await repo.loadBooks(),
              entries: entries,
              accounts: accounts,
              accountGroups: await repo.loadAccountGroups(),
              categories: categories,
              tags: await repo.loadTags(),
              attachments: await repo.loadAttachments(),
              recurringRules: rules,
              exchangeRates: await repo.loadExchangeRates(),
              monthlyBudgets: await repo.loadMonthlyBudgets(),
              categoryBudgets: await repo.loadCategoryBudgets(),
              dailyBudgets: await repo.loadDailyBudgets(),
            ),
          );
          expect(
            await repo.loadAttachmentDataUrl('photo'),
            'data:image/png;base64,legacy',
          );
          await app.close();
          if (pass == 0) {
            app = await AppDatabase.open(
              factory: databaseFactoryFfi,
              path: path,
            );
            opened.add(app.db);
          }
        }
      },
    );
    for (final linked in [true, false]) {
      test(
        '$variant controller keeps ${linked ? 'linked' : 'scalar'} refunds after cold restart',
        () async {
          final path = '${temp.path}/controller.db';
          final raw = await databaseFactoryFfi.openDatabase(path);
          opened.add(raw);
          await createHistoricalDatabase(raw, variant);
          await _seed(raw, variant);
          if (!linked) {
            await raw.delete(
              'entries',
              where: 'id != ?',
              whereArgs: ['expense'],
            );
          }
          await raw.close();
          String? refundId;
          final store = LocalKeyValueStore();
          store.write('verifin.active_book.v1', 'book');
          for (var pass = 0; pass < 2; pass++) {
            final app = await AppDatabase.open(
              factory: databaseFactoryFfi,
              path: path,
            );
            opened.add(app.db);
            final repo = SqliteLedgerRepository(app);
            final controller = await createTestController(
              store,
              repository: repo,
            );
            try {
              await controller.flushPendingWrites();
              final expense = controller.entries.singleWhere(
                (e) => e.id == 'expense',
              );
              final refunds = controller.refundsForEntry('expense');
              expect(refunds, hasLength(linked ? 2 : 1));
              final refund = refunds.singleWhere((e) => e.isSettledRefund);
              expect(refund.amount, 2); // JPY: round(10 * .234 / 1.234).
              expect(refund.accountAmount, 234); // CNY: 12.34 * .234 / 1.234.
              expect(refund.baseAmount, 234); // KWD: the original scalar .234.
              expect(refund.currencyCode, 'JPY');
              expect(refund.accountId, 'cash');
              if (pass == 0) refundId = refund.id;
              expect(
                refund.id,
                refundId,
              ); // Never synthesize a second refund on restart.
              if (linked) {
                expect(
                  refunds.singleWhere((e) => e.isPendingRefund).baseAmount,
                  123,
                );
              }
              expect(expense.refundedBaseAmount, 234);
              expect(expense.netBaseAmount, 1000);
              final account = controller.accounts.singleWhere(
                (a) => a.id == 'cash',
              );
              expect(
                controller.accountBalance(account),
                11345,
              ); // CNY 123.45 - 12.34 + 2.34.
              expect((await repo.loadEntries()).length, linked ? 3 : 2);
            } finally {
              await controller.flushPendingWrites();
              controller.dispose();
              await app.close();
            }
          }
        },
      );
    }
  }
}

Future<void> _seed(Database db, String variant) async {
  final personal = variant == 'personal_v20';
  final minor = variant == 'upstream_v21';
  await db.insert('ledger_books', {
    'id': 'book',
    'name': 'Fixture',
    'created_at': 0,
    'is_default': 1,
    'base_currency_code': 'KWD',
    'currency_setup_status': 'confirmed',
    'sort_order': 0,
  });
  for (final (id, currency) in [('cash', 'CNY'), ('yen', 'JPY')]) {
    await db.insert('accounts', {
      'id': id,
      'book_id': 'book',
      'name': id,
      'type': 'cash',
      'initial_balance': id == 'cash' ? (minor ? 12345 : 123.45) : 432,
      'credit_limit': id == 'cash' ? (minor ? 67890 : 678.90) : null,
      'currency_code': currency,
      'icon_code': 'cash',
      'note': '',
      'include_in_assets': 1,
      'hidden': 0,
      'card_last4': '',
      'sort_order': 0,
    });
  }
  await db.insert('categories', {
    'id': 'food',
    'book_id': 'book',
    'label': 'Food',
    'type': 'expense',
    'icon_code': 'dining',
    'sort_order': 0,
    if (personal) 'keywords': '["工作餐","lunch"]',
  });
  for (final id in ['expense', 'refund', 'pending']) {
    final amount = id == 'expense' ? 10 : (id == 'refund' ? 2 : 1);
    final accountMinor = id == 'expense' ? 1234 : (id == 'refund' ? 234 : 123);
    final baseMinor = id == 'expense' ? 1234 : (id == 'refund' ? 234 : 123);
    await db.insert('entries', {
      'id': id,
      'book_id': 'book',
      'type': id == 'expense' ? 'expense' : 'refund',
      'amount': amount,
      'currency_code': 'JPY',
      'account_amount': minor ? accountMinor : accountMinor / 100,
      'to_account_amount': 432,
      'base_amount': minor ? baseMinor : baseMinor / 1000,
      'conversion_source': 'manual',
      'category_id': 'food',
      'account_id': 'cash',
      'to_account_id': 'yen',
      'note': id,
      'fee': minor ? 56 : .56,
      'refunded_amount': id == 'expense' ? (minor ? 234 : .234) : 0,
      if (id != 'expense') 'refund_of': 'expense',
      if (personal) ...{
        'occurred_at': DateTime(
          2026,
          11,
          30,
          23,
          45,
          12,
        ).millisecondsSinceEpoch,
        'settled_at': id == 'refund'
            ? DateTime(2026, 12, 1).millisecondsSinceEpoch
            : null,
      } else ...{
        'occurred_date': '2026-11-30',
        'occurred_time': 85512,
        'settled_date': id == 'refund' ? '2026-12-01' : null,
      },
    });
  }
  await db.insert('recurring_rules', {
    'id': 'rule',
    'book_id': 'book',
    'type': 'expense',
    'amount': 10,
    'currency_code': 'JPY',
    'account_amount': minor ? 1234 : 12.34,
    'base_amount': minor ? 1234 : 1.234,
    'category_id': 'food',
    'account_id': 'cash',
    'note': 'monthly',
    'frequency': 'monthly',
    'active': 1,
    'sort_order': 0,
    'start_date': personal
        ? DateTime(2026, 11, 30).millisecondsSinceEpoch
        : '2026-11-30',
    'next_run_date': personal
        ? DateTime(2026, 12, 30).millisecondsSinceEpoch
        : '2026-12-30',
  });
  for (final (table, key, old, current) in [
    ('monthly_budgets', 'book:2026-11', 12.345, 12345),
    ('category_budgets', 'book:2026-11:food', 2.345, 2345),
    ('daily_budgets', 'book:2026-11-30', .345, 345),
  ]) {
    await db.insert(table, {'scope_key': key, 'amount': minor ? current : old});
  }
  await db.insert('attachments', {
    'id': 'photo',
    'entry_id': 'expense',
    'sort_order': 0,
    'mime_type': 'image/png',
    'byte_size': 6,
    'data_url': 'data:image/png;base64,legacy',
  });
}
