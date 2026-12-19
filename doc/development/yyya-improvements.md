# yyya 阅读体验改进

记录日期：2026-11-10。工作分支：`feature/iphone-reader-improvements`。

## 本地完成的改动

基于 fork 的 `77c2b9e` 合并上游稳定版 v1.18.3（`e8a380e`，1.18.3+249），保留图片遮罩功能，没有扩展遮罩编辑器。修正合并后遮罩图片的有限尺寸约束，未使用遮罩的单图继续采用上游 PhotoView 加载与重试流程。

- 启动阶段记录、失败详情复制与分享、下次启动停用已安装源的恢复开关；iOS 通道注册移除强制转换根视图控制器的写法。
- 更新检查和安装包链接指向自己的 fork；关于页保留原作者更新链接。fork 尚无 Release 时正常返回无更新。
- 单图刷新按图片分别失效缓存，实际解码成功后才提示完成，退出阅读会撤销等待并释放监听。
- 按阅读方向预加载、快速跳页降载、手机缓存上限、后台与内存压力时暂停预读。
- 按漫画保存自动或手动白边裁剪，默认关闭、可随时恢复，不改原文件；有遮罩的图片保持原画面。
- 临时缓存按漫画分组、清理前预估、可保留近期使用缓存；确认后新写入或访问过的缓存不删除。下载与本地漫画占用只读扫描。
- iPhone 接入系统实况文本，提供选字、复制和系统翻译入口；不支持的设备不显示按钮。使用 [Apple VisionKit 接口](https://developer.apple.com/documentation/visionkit/enabling-live-text-interactions-with-images)。
- 增加手动工作流“yyya Windows 与 iPhone 构建”，只调用这两个平台的构建，不自动发布。

原 ZIP 目录未改动。依赖锁文件与上游 v1.18.3 一致。分支代码已上传 GitHub，没有发布 Release 或启动付费服务。

## Windows 验证

环境：Flutter 3.41.4 / Dart 3.11.1，Visual Studio Build Tools 2026，Rust 1.92.0；工具缓存安装在工作区 `.tools`。

| 检查 | 结果 | 本地日志 |
| --- | --- | --- |
| 阅读器、启动、缓存、更新等相关回归 | 1038 通过，2 跳过 | `logs/tests-pinned-final.log` |
| 最后逻辑调整后的新增功能用例 | 17 通过 | `logs/tests-feature-last.log` |
| Windows 原生启动、心跳、快捷键 | 3/3 通过 | `logs/windows-native-tests-verified.log` |
| Windows Debug 完整构建 | 成功 | `logs/windows-build-nuget.log` |
| Windows 实际启动 | 启动阶段 ready、首帧渲染、MainPage 已挂载、未进入失败页面；测试实例已关闭 | `logs/windows-app-smoke.json`、`logs/windows-app.stderr.log` |
| 全项目严格静态分析 | 通过，无错误、警告或 lint 提示 | `logs/flutter-analyze-complete.log` |
| 结构导入与架构边界 | 通过 | `.github/scripts/check_structure_imports.py`、`check_architecture_dependencies.py` |
| Apple Rustup 工作流静态守卫 | 2 通过，2 因 Windows 不支持 POSIX 跳过 | `.github/scripts/tests/test_apple_rustup_wrapper.py` |

回归统计包含重叠用例，不能相加。测试日志和构建输出不加入版本控制。Windows 启动使用独立数据目录 `build/windows-smoke-profile`，没有升级日常使用的数据。

Windows 调试程序位于 `build/windows/x64/runner/Debug/VeneraNext.exe`。之后另外完成了 Windows Release 本地构建（596.5 秒），位于 `build/windows/x64/runner/Release/VeneraNext.exe`；完整压缩包包含 66 个文件，已校验 CRC 和文件清单，不能单独复制 EXE。

## 网站验证入口补回

之前的 `reader-mask-tools` 分支含有浏览器验证入口，而首次同步使用的是 fork 的 `main`，没有包含该入口。本轮移植相关入口与发现页漫画源替换后的回调更新，不合并该分支其他无关功能。保留 v1.18.3 对漫画列表请求生命周期的上游修改。

发现页工具栏和失败页、分类页工具栏提供“网站验证”；验证完成并保存后返回原页面重试。恢复动作不解析错误文本来猜测站点，只使用漫画源声明的网页登录地址。补回的源替换/移除处理防止旧源回调在验证返回后继续被调用。

另外修正 WebView Cookie 转换时丢失路径、有效期、Secure 与 HttpOnly 的问题，并在页面加载完成后再次检查源的验证成功条件。没有改动用户实际的 Cookie 值、安装源脚本或网络设置。

73 项相关回归测试通过，覆盖入口显示、验证完成后保存并返回、旧源替换和移除、Cookie 属性、窗口代理与浏览器回调释放。日志：`logs/browser-verification-tests.log`。改动文件的严格静态分析、结构导入与架构边界检查也通过。这些测试不等于真实站点会话可复用；网站过期策略、源配置中的域名/UA、浏览器与原生请求环境仍可能导致重新验证。

## 阅读误触与历史验证入口（2026-11-11）

阅读点击增加独立的 8 逻辑像素移动限制：超过后取消本次点击和等待中的单击，即使手指移回起点也不再打开菜单。滚动开始或继续滚动时，同样取消等待中的点击；保留原有双击间距、长按和拖动手势判定。

历史记录使用的 `ReaderWithLoading` 失败页、阅读器章节失败页补上当前源的“网站验证”，返回后重试对应请求；在线阅读工具栏也保留入口。复用已有的内置浏览器、会话保存及源提供的验证地址，未声明网页登录入口的源继续隐藏按钮。

214 项相关回归通过，覆盖短滑动及回到起点、轻微点击抖动、等待中的点击取消、iOS 弹性滚动物理下的列表滚动、历史加载失败重试，以及章节失败页和阅读工具栏入口。日志：`logs/reader-touch-verification-tests.log`；严格静态分析、结构导入与架构边界检查均通过，分析日志：`logs/reader-touch-verification-analyze.log`。iPhone 尚未构建或真机验收。

## iPhone 与验收限制

按用户要求只针对 Windows 与 iPhone 验证，不再运行鸿蒙平台测试。上游已有的其他平台代码随合并保留。

当前机器是 Windows，没有 macOS/Xcode，因此尚未在本机编译 Swift、构建 IPA 或连接 iPhone 真机。iOS 文字识别、缩放、系统翻译菜单、内存告警及后台恢复仍需用 macOS 构建后，在 iPhone 上验收。分支已包含可手动运行的 Windows/iPhone 构建工作流；本机检查没有验证远端 iOS 构建结果。

不能将启动诊断与防御性修改视为原白屏闪退已修复。仍需出问题的 iPhone 系统 `.ips` 崩溃记录，以区分签名、原生库和 Dart 初始化阶段的问题；当前没有该记录。

裁剪和资源策略的具体上限、格式限制与使用入口见 [阅读工具说明](../user/yyya-reader-tools.zh.md)。没有测量真实漫画站点网络、设备帧率、耗电或温度收益。

## 升级至官方 v1.20.2 与两分支整合（2026-12-19）

在独立工作树 `Venera-Next-yyya-1.20.2` 的新分支 `sync/yyya-v1.20.2` 上完成升级，原有工作目录与分支（`feature/iphone-reader-improvements` `4488236`、`reader-mask-tools` `be99fea`）保持未动。

- **阶段 A（`54ee0b7`）**：以双父提交合并 `4488236` 与上游 `v1.20.2`（`b0419ab`，1.20.2+259），解决 18 个冲突文件。统一更新源配置 `ApplicationDistribution`（默认 `yanyi05/Venera-Next-yyya`，跳过无本 fork 可信索引的 Pages 回退，保留独立上游浏览入口）；合并按书白边裁剪（默认关闭、自动每边 ≤20%、手动四边每边 ≤40%、保留上游奇偶页互换与遮罩保护）；接入 `ReaderResourceBudget` / `ReaderPreloadPlan` / `ReaderImageText` 安全保护、启动恢复诊断与缓存 `cover_validation`。
- **阶段 B1/B2（`eae4457`）**：移植逐图横带裁切（`image_crop_bands`、`image_band_transform`、`reader_image_address`、`reader_image_crops`、`image_banner_crop`、`reader_image_banner_crops`、`reader_image_banner_crop_editor`、`reading_activity`）及 `assets/init.js` 源端 `cropBands`/`getPixel`/`removeHorizontalBands` API、`cache.db` 的 `raw` 列与 `@original` 未修改原图缓存；兼容 `readerImageBannerCrops` 旧单段/新多段格式，与逐图遮罩共存（遮罩基于原图坐标）。详述见 [源图片裁切说明](source_image_cropping.zh.md)。
- **阶段 B3（`aaead3a`）**：在详情页、缩略图菜单、分类页、排行页、发现页工具栏、收藏、历史、聚合搜索与搜索结果页补齐“网站验证”入口及返回后精准重试。
- **阶段 B4（`42aa623`）**：移植 `interfaceCustomization`（设备本机字段，不进同步）、阅读器/主页工具栏与底部导航拖动排序与隐藏、与上游 `HomePreferences` 的双向兼容同步、点击分区（中央菜单区 20%–60% 及两侧动作）与设置页入口；保留上游赞助页与署名，并在关于页保留 `GitHub (yyya)` 与上游 `Github` 链接。
- **阶段 C（`d9ec73d`）**：移植 iOS 能量状态流（`venera/reader_energy`，使用 v1.20.2 安全 `registrar.messenger()`）、分钟边界状态轮询、`ReaderImagePriority`、长条图缩放保护、`image_downloads` 并发/预读窗口取消、瀑布流 `trimAround` 窗口收缩、阅读期暂停缓存整理与 `ReadingActivity` 协调。
- **阶段 D（`1953673`）**：引入 `connectivity_plus: 6.1.5`，移植智能预下载（默认关闭、Wi-Fi/蜂窝与充电条件、阅读优先与手动优先、`.part` 原子写入、`429`/`503` `Retry-After` 重试）、延迟到期清理（仅限智能预下载且读至末页，每书至少保留最近 3 章已读智能章节）、“从最后阅读位置下载后续十章”、`cache_cleanup` 与 `local_download_cleanup_page`，统一挂入“空间管理”。
- **阶段 E（`ad7a179`）**：移植 `lib/features/bangumi/`（连接/断开、搜索、书单导入刷新、绑定解绑、评分评论标签、显式章节映射及读完后延后上传）。令牌仅本机文件保存，不写入设置、普通导出、记录同步或日志；`bangumiPendingProgress` 仅存本机字段。
- **阶段 F（`6c91bc3`）**：移植多设备记录合并协议与后台 Worker（详述见 [可靠记录同步](reliable_record_sync.zh.md) 与 [阅读期同步让行](sync_reading_priority.zh.md)），并与 v1.20.2 `V117WebDavDataSyncTransfer` 整包备份冲突暂停、`SyncConflict`、`confirmSyncDirection` 共存：记录协议资料走 `MergingDataSyncTransfer`，旧整包资料沿用方向确认与冲突保护，统一由 `DataSyncController` 调度。

### 验证边界

本机为 Windows，没有 macOS/Xcode 与 iPhone 真机，因此本轮的自动化与构建验证覆盖 Windows 与通用 Dart/Python/Rust/C++ 测试；所有 iOS/Swift 编译、IPA 打包、VisionKit 实况文本、能量/低电量告警与冷启动真机表现仍须在 macOS/Xcode 与 iPhone 上完成验收（待验）。Windows 调试启动检查继续通过 `VENERA_TEST_DATA_ROOT` 使用隔离测试目录，不接触真实用户资料。最终测试报告、退出码、日志与构建产物路径以本轮交付记录为准，本文件不预填测试通过数字。

未单独搬入的细粒度差异：`comic_image.dart` 沿用上游 v1.20.2 按帧合并进度的 `_progressFrame`（未另加 120ms `Timer`）；`_cache` 仍为上游的 `Map<int, Size>`（未替换为 `reader-mask-tools` 的 512 上限 LRU 与 `ReaderDisplayImageProvider`）；`image_dimensions.dart` 保留上游 `child`/`builder` 接口（未新增 `sizeBuilder` 与延迟一帧 `ready` 回调）。
