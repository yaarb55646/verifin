# MY_FORK.md — 个人分支维护手册

本文件说明个人 fork 的功能差异、数据兼容与上游同步方法。执行规范以 [AGENTS.md](AGENTS.md) 为准，当前实现以源码、测试与构建配置为准。

## 仓库与版本

| 项目 | 值 |
| --- | --- |
| 个人仓库 / origin | `https://github.com/yaarb55646/verifin` |
| 开发分支 | `mine`；`main` 仅作上游镜像 |
| 上游 / upstream | `https://github.com/LumiDesk/verifin` |
| 当前对齐的上游源码 | `85dd0ff7`（v1.22.4：视觉识账、整数金额、日历日存储与还款弹窗） |
| 应用版本 | `1.22.4+195`，随上游带入，不代表个人发版 |
| 数据库 | 个人 SQLite v22；该上游提交为 v21 |
| Android applicationId | `top.talyra42.verifin` |
| 许可证 | GPL-3.0-or-later，保留上游版权与 LICENSE |

个人开发保留独立提交，通过 merge 同步上游，不重写已上传历史。源码上传、验收构建、打标签和 Release 发布是独立授权事项。同步范围已获授权时，完成检查后提交并合回 `mine`，同一授权不重复确认。

## 个人功能

### 一句话记账与分类联动

手动「记一笔」先打开文字输入，解析阿拉伯数字金额和备注，再进入详情页确认；可切回数字键盘。解析仅生成草稿，不自动落账。输入金额在进入记账页前按实际初始账户币种（无账户时按账本本位币）转换一次为整数最小单位；文字与数字键盘使用相同的默认/首个可见账户。

| 输入 | 金额 | 备注 |
| --- | --- | --- |
| `午餐10.25元` | 10.25 | 午餐 |
| `房租1,200元` | 1200 | 房租 |
| `500+800` | 1300 | 空 |
| `买3斤苹果12` | 12 | 买3斤苹果 |
| `早餐` | 未识别 | 早餐 |

带单位的金额优先于裸数字，多候选取最后一个；纯算式仅在整段无汉字时求值。算式精度随实际初始账户币种；金额超出整数范围或舍入为零时不预填金额，整段原文留作备注。不解析中文金额、自然语言日期或账户名。

分类匹配顺序为真实分类名称/路径、自定义关键词、历史推测；多级路径如 `餐饮/午餐10.25元` 可消歧。同等候选不任意选择，自动识别开关与用户手动选择仍有效；AI/导入草稿不启用本地预选。

### 子分类常驻面板

记账详情页常驻展示当前父分类的直接子分类，一行五格，末尾提供新增。新增先确认名称再选内置图标或 emoji，取消不创建；更深层通过多级选择器选择。分类管理仍使用支持排序的列表。

### 看板分类图与排行

| Tab | 分类图 | 范围 |
| --- | --- | --- |
| 日常 | 个人 `CategorySharePanel`；另保留分类·标签排行 | 含今天的近 7 个日历日 |
| 月统计 | 上游 `_CategoryStatsPanel`，不重复展示个人占比卡 | 期间栏所选自然月 |
| 年统计 | 个人 `CategorySharePanel` 与既有排行 | 期间栏所选自然年 |

月度采用顶级实际支出，默认前 5 + 其他，可切全部、点分段查看金额和占比；不提供个人卡的收入、二级分类和显示金额开关。日常/年度个人卡保留这三项选择，仅影响当前视图，不持久化。

个人卡按当前账本净本位币金额计算：一级上卷整棵分类树，二级将更深分类归到对应二级，顶级直接金额独立保留，不重复累计。转账不计入收支，已到账退款冲减原支出，不计预算标记不影响收支统计。日常旧卡的「近7日 / 本周」切换不联动占比和排行。排行下钻分别保留近 7 日精确窗口、所选自然月或自然年；用户切换时间筛选或清空筛选后解除原窗口。

面板开关与排序沿用三组配置并随备份保存。冷启动与备份恢复均把旧月度 `category_share` 映射到 `category_stats`，保留位置和开关；两者共存时新 ID 优先。日常/年度不映射；没有旧配置时按默认目录补入。

### 自定义记账关键词

主入口：我的 → 分类管理 → 分类菜单 → 编辑 → 记账关键词。
辅助入口：一句话确认页 → 备注下方 → 将关键词关联到当前分类。

- 分类级关键词支持支出/收入及其子分类，不参与转账或余额调整。
- 弹层内增删只改草稿，保存规则与保存账目分别确认，取消不写规则。
- 同账本归一化后的同词不能绑定多个分类（含收入/支出之间），不同账本互不影响。
- 包含匹配取最长词，英文按词边界匹配，支持大小写/全半角归一；同等候选不猜测。
- SQLite v20 的 `categories.keywords` 是 JSON 数组列；旧分类默认空，改名/移动保留、合并去重、删除清除，新账本不播种关键词。
- 关键词随分类备份；旧备份缺字段按空数组读取，备份 payload 为 v6，金额采用各币种整数最小单位、日期采用日历日；旧个人 v4 备份仍可导入并保留关键词与面板配置。

详细口径见 [技术决策](docs/dev/tech-decisions.md)，验收见 [验收清单](docs/product/acceptance-checklist.md)。

## 工具链与验证

Flutter 3.47.2（与 CI 一致）、随附 Dart、Java 17+、Android SDK；NDK/CMake 要求见 [Android 开发](docs/dev/android-development.md)。通过本机检测定位安装位置，不将绝对路径、设备标识或环境变量值写入仓库。

本机具体路径和 PowerShell 命令记录在根目录 `LOCAL_ENVIRONMENT.md`（可选、Git 忽略，不随 clone 分发），工具任务开始时先读该文件与 `android/local.properties`。文件或宿主磁盘在沙箱中不可见时，应按 [AGENTS.md](AGENTS.md) 报告访问阻碍并询问可访问的运行方式；不得当作工具未安装，自行另建整套环境。新增或升级工具链的授权边界见 [Android 开发](docs/dev/android-development.md)。

```powershell
flutter --version
flutter pub get
flutter gen-l10n
dart format .
flutter analyze
flutter test
```

`pubspec.yaml` 与 `pubspec.lock` 跟随此次对齐的上游版本，依赖由固定 Flutter 3.47.2 的 `flutter pub get` 解析。依赖安装后检查 lock 差异，不手改锁文件、不顺手升级。图片、压缩、偏好、SQLite、通知和生物识别等依赖还需 release/R8 真机验证。

个人功能与升级兼容的主要回归：

- `test/fork_database_upgrade_test.dart`：真实个人 v20 / 上游 v20、v21 结构升级；金额、日期、关键词、旧附件、到账/待到账退款及标量退款冷启动幂等。
- `test/quick_entry_minor_units_test.dart`、`test/quick_entry_text_test.dart`：CNY/JPY/KWD 金额、算式精度、超长与非正结果，以及默认账户失效/隐藏时的入口一致性。
- `test/reports_ranking_drilldown_test.dart`、`test/transaction_window_test.dart`：排行期间、跨月窗口、清空筛选及窄屏布局。
- `test/monthly_panel_compatibility_test.dart`、`test/suishouji_keywords_compatibility_test.dart`：旧面板开关/排序、真实账单预览零写入与分类关键词保留。

验证结论必须对应具体源码提交；后续代码改动需要重新检查，不能沿用旧版本的通过记录。

本地诊断使用 `--flavor diagnostic` 隔离用户数据。正式交付由 CI 构建；同步源码不等于已有可验收 APK。界面截图说明见 [截图目录](docs/screenshots/README.md)。

当前仍有待修复的导入缺陷：[L18 · 不完整随手记 xlsx 可能静默漏导入](docs/dev/known-limitations.md#l18--不完整的随手记-xlsx-可能漏导入整张工作表且不报错)。原有测试通过不代表覆盖此异常输入；复现方法和修复要求以该条目为准。

## 当前个人验收包

| 项目 | 当前产物 |
| --- | --- |
| 版本 / 源码 | `1.22.4+195` / `6a152894` |
| CI 构建 | [Build APK (mine) #46590446916](https://github.com/yaarb55646/verifin/actions/runs/46590446916)，2026-12-01，`run_checks=true` |
| 文件名 | `verifin-mine-20261201-6a15289-upstream-v1.22.4.apk` |
| 文件大小 | 36,426,759 字节，约 36.4 MB |
| SHA-256 | `53c4d5be56e8f8c0dd8159285f43992c4bcd88cbeec1cd8ae658098429fdbd09` |

该源码已通过格式化、静态分析和 1,647 项本地测试；CI 的检查、release/R8 编译和上传均成功。下载后已核对产物摘要、APK 签名、包名与版本号，签名与仓库现有证书一致，包为非 debuggable。Flutter 引擎和应用代码仅支持 `arm64-v8a`；个人工作流未使用 ABI split，包内还带有少量其他 ABI 的插件库，不代表支持相应设备。

此状态仅表示可开始验收；真机覆盖升级、冷启动、图片/分享入口、提醒和生物识别仍需设备验证。从旧个人版升级前，先在「数据管理」导出备份，再覆盖安装本个人包；数据库升级后不能直接降回旧版继续使用已升级的库。

## 个人 APK 与更新边界

1. 打开 [Build APK (mine)](https://github.com/yaarb55646/verifin/actions/workflows/mine-build.yml)。
2. 获得构建授权后，手动选择目标分支，保持 `run_checks` 开启。
3. 从本次运行的 Artifacts 下载 APK，产物保留 30 天。

该工作流仅由 `workflow_dispatch` 触发，不因 `mine` push 自动运行，不创建 Release、不独立修改版本号。构建产物的 ABI、版本号、签名和文件摘要应逐项核对；不能仅凭工作流标题认定包内容。使用既有签名，不重生成、不替换；安装前备份，直接覆盖个人版，不卸载或清数据。

本地 `github` flavor 的验收 APK 位于 `build/app/outputs/flutter-apk/app-github-release.apk`。`dart run scripts/clean.dart` 会删除整个 `build/`；需要保留安装包时，先将它复制到仓库外。

**应用内检查更新仍只查询上游正式 Release，并跳转浏览器，不下载或安装 APK，也不会发现个人 Artifacts。** 个人数据库为 v22、该上游包为 v21，不应把上游 APK 当作个人版升级包。更新个人功能必须使用个人构建；不同来源的同号数据库不能假定结构相同。

## 同步方法与重点文件

| 领域 | 主要入口 |
| --- | --- |
| 文字输入与草稿 | `lib/app/quick_entry_text.dart`、`lib/pages/quick_text_entry_sheet.dart`、`shell.dart`、`transactions_pages.dart`、`entry_detail_page.dart` |
| 分类匹配与 UI | `lib/app/category_suggest.dart`、`category_tree.dart`、`entry_subcategory_panel.dart`、`lib/pages/category_management_page.dart`、`sheets.dart` |
| 数据兼容 | `lib/app/models/category.dart`、Controller、`lib/data/app_database.dart`、`ledger_repository.dart`、`lib/app/backup/legacy_book_scope.dart` |
| 看板与面板配置 | `lib/pages/reports_page.dart`、`category_share_panel.dart`、`lib/app/report_analysis.dart`、`models/preferences.dart`、Controller `_normalizePanelSettings` |
| 国际化 | 两份 ARB；生成 Dart 通过 `flutter gen-l10n` 更新 |
| 上游通用规范 | `lib/app/auto_save.dart`、`lib/app/haptics.dart`、`common_widgets_forms.dart`；个人页面同样适用 |
| 个人构建 | `.github/workflows/mine-build.yml` |

个人功能同样遵守上游在 v1.21.0 / v1.21.1 定下的两条通用规范：已有实体的编辑页默认自动保存（`AutoSave` + `AutoSavePopScope`，不再加页面级保存按钮），触感只经 `VeriHaptics` 发送（不直接调 `HapticFeedback`）。一句话确认页、关键词弹层这类需分别确认的业务动作仍保留显式确认，不属于自动保存范围。

用户授权同步后，先确认工作树干净，fetch 上游，检查提交范围和 schema 版本；用 `git merge-tree` 预演，再在临时同步分支 `git merge --no-commit --no-ff <upstream-sha>`。不使用整文件选上游来覆盖个人功能，不把无文本冲突等同于行为兼容。

解决冲突后，执行定向测试、全量分析/测试，核对锁文件、文档、备份和 Android 验收范围。在已授权同步范围内提交并把验证后的同步分支合回 `mine`；上传授权后只推送 `origin mine`，不推标签、不发版。`main` 镜像更新单独进行。

上游维护者通过 PR 合入受保护 `main`，正式发布使用 `scripts/publish.dart`，需要 GitHub CLI 与独立发布授权。个人源码同步不走该发布脚本，本机没有 `gh` 时不为同步任务安装它。

**数据库兼容路径**：已发布个人 v20 的关键词迁移保持原义；个人 v21 在分别检查交易/周期规则实际日期列后，补齐日历日迁移并转换整数金额；v22 为缺少关键词的上游 v20/v21 数据库补列。旧个人关键词、日期、各币种金额、预算和旧附件字节均须保留，重复打开不得再次换算。历史结构冻结在 `test/fixtures/schema_*.json`，由 `test/fork_database_upgrade_test.dart` 与迁移矩阵验证。以后上游继续升库时仍须核对实际结构，禁止只比较版本号。

**上游通用行为**：图片识账使用视觉模型，压缩图片会发送到用户配置的 AI 端点；不再经过端上 OCR。上游只保留发布构建工作流，PR/main push 不运行常规 CI；本 fork 的 `mine-build.yml` 继续提供手动构建与可开启的完整检查。

## 协作与清理

- 主代理可以自主安排后台子代理，任一时刻最多保留一个子代理；加上主代理的总模型并发不得超过 3。子代理不得再嵌套创建代理，其任务范围、结论采纳和最终改动由主代理审核控制。
- 同步和构建完成、用户要求清理时，先核对成果已提交且验收 APK 已保存，再删除本任务的临时工作树、已合并同步分支、过程脚本/日志、下载中间包和可重建缓存。临时恢复快照只有在确认其内容已纳入历史后才删除。
- 源码、迁移测试及历史结构 fixture、签名文件、`LOCAL_ENVIRONMENT.md`、`android/local.properties`、个人参考素材和已交付 APK 都属于保留内容，不能按“临时文件”一并清除。不要用无差别 `git clean -fdx` 清理整个仓库。
