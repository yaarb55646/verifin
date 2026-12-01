import 'dart:convert';
import 'dart:io';

import 'package:sqflite_common/sqlite_api.dart';

/// Frozen sqlite_master statements from real historical onCreate implementations.
/// Sources and generation method are documented beside the fixtures.
Future<void> createHistoricalDatabase(Database db, String variant) async {
  final json =
      jsonDecode(
            await File('test/fixtures/schema_$variant.json').readAsString(),
          )
          as Map<String, Object?>;
  for (final sql in (json['statements'] as List).cast<String>()) {
    await db.execute(sql);
  }
  await db.setVersion(json['schemaVersion'] as int);
}

Future<Map<String, Object?>> describeHistoricalSchema(Database db) async {
  final tables = await db.rawQuery(
    "SELECT name FROM sqlite_master WHERE type='table' "
    "AND name NOT LIKE 'sqlite_%' AND name NOT LIKE 'android_%' ORDER BY name",
  );
  final result = <String, Object?>{};
  for (final table in tables.map((row) => row['name'] as String)) {
    final columns = await db.rawQuery('PRAGMA table_info($table)');
    result[table] = <String, String>{
      for (final column in columns)
        column['name'] as String:
            '${column['type']}|${column['notnull']}|${column['pk']}',
    };
  }
  result['indexes'] = (await db.rawQuery(
    "SELECT name FROM sqlite_master WHERE type='index' "
    "AND name NOT LIKE 'sqlite_%' ORDER BY name",
  )).map((row) => row['name']).toList();
  return result;
}
