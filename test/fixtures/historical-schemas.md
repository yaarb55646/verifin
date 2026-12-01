# 历史数据库结构

以下 JSON 冻结真实历史版本新建数据库后的 sqlite_master 建表与索引语句，不含用户数据。生成时以 sqflite_common_ffi 打开对应提交的 AppDatabase，查询非内部表/索引的 SQL，另记录 schemaVersion。

- schema_personal_v20.json：个人提交 ce13651d 的 app_database.dart（保护快照 db30376a 对此文件无修改）。关键词列已存在，交易和周期规则日期仍为 epoch 毫秒，金额为 REAL 主单位。
- schema_upstream_v20.json：上游 c62959f99af668243ffcfa09046da8f18b848795。日期已为日历日，金额仍为 REAL，没有 keywords。
- schema_upstream_v21.json：上游 85dd0ff7d38ac67649eadf1b4a25012244ddbe86。日期为日历日，金额为 INTEGER 最小单位，没有 keywords。

这些文件是冻结的历史输入，后续迁移不得按新 schema 重写它们。`fork_database_upgrade_test.dart` 从实际结构写入代表性数据，再通过生产打开/迁移和仓储读写验证兼容；通用迁移矩阵另外覆盖各个个人历史版本。
