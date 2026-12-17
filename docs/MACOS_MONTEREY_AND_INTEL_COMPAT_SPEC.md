# Pharos macOS 12 Monterey 与 Intel (`x86_64`) 兼容规范与迭代审查制度

> **文档状态**：工程规范与兼容性基线（v3.5.0 迭代起生效，已完成 Universal + macOS 12 改造）  
> **适用范围**：`Sources/PharosCore/`、`Sources/Pharos/`、`Sources/Pharos/Compat/`、`Sources/pharos-fand/`、`Sources/pharos-battd/`、`Makefile`、`Package.swift`、`Resources/Info.plist`、`Casks/pharos.rb`  
> **当前编译基线**：`Package.swift` 已正式降至 `.macOS(.v12)`，`Resources/Info.plist`（`12.0`）与 `Casks/pharos.rb`（`:monterey`）已同步，默认支持 Apple Silicon (`arm64`) + Intel (`x86_64`) 双架构 Universal Binary 与 macOS 12–26 全系运行。

---

## 一、核心工程制度（Iterative Compatibility Rules）

从 **v3.5.0** 迭代起，所有新增与修改代码必须遵守以下双架构与跨系统兼容制度：

### 1.1 Intel (`x86_64`) 通用架构硬性制度
1. **禁止单架构构建发布**：
   - 发版与验证构建需面向 **Universal Binary (`arm64` + `x86_64`)**，`Makefile` 正式打包应使用 `swift build -c release --arch arm64 --arch x86_64`，并在 `make dmg` / CI 中使用 `lipo -info` 校验主程序与 privileged helpers（`pharos-fand`、`pharos-battd`）均包含双架构。
2. **禁止假设 Apple Silicon 独家路径或系统字段**：
   - **CLI PATH 路径**：Intel Homebrew 位于 `/usr/local/bin`，Apple Silicon 位于 `/opt/homebrew/bin`。`CLIInstallPolicy` 必须同时覆盖两个候选目录，且无写权限时通过授权机制安全建链至 `/usr/local/bin/pharos`。
   - **CPU / 架构采集**：禁止假设 `hw.perflevel0.physicalcpu` / `hw.perflevel1.physicalcpu` 必然存在；缺失时必须回退至 `hw.physicalcpu` / `hw.logicalcpu`，并通过 `#if arch(arm64) / #elseif arch(x86_64)` 如实标识。
   - **SMC 与传感器前缀**：`SensorGroup` 必须同时兼容 Intel 键前缀（如 `TC`/`TG`/`TA`/`TS0P`）与 Apple Silicon 键前缀（`Tp`/`Tg`）；整机功耗（`PSTR`）与充电键（`CHTE`/`CH0C`）缺失或固件不支持时必须优雅退回“不支持/只读展示”，不得崩溃或误报硬件故障。
   - **磁盘与 SMART**：`NVMe` SMART 探测不得只匹配 Apple Silicon 的 `IOEmbeddedNVMeBlockDevice`，需同步兼容 Intel PCIe/T2 的 `IONVMeBlockStorageDevice` 及 `system_profiler` / `diskutil` 的 SATA/NVMe 回退信息。
3. **跨架构编译验证门禁**：
   - 任何涉及 Darwin C API、IOKit、`mach_timebase_info` 或 `unsafeBitCast`/指针偏移的改动，提交前必须执行 `swift build --arch x86_64` 与 `make test`。

### 1.2 低系统版本（macOS 12 Monterey / macOS 13 Ventura）编码红线
仓库已将 `Package.swift` 正式降至 `.macOS(.v12)`，编译器会自动拦截未做 `#available` 守卫的 macOS 13/14+ 语法。所有新增或修改代码必须使用 [`Sources/Pharos/Compat/`](file:///Users/zhengyusheng/Documents/WidgetAIUsage/Sources/Pharos/Compat/SwiftUICompat.swift) 中的兼容包装器，不得引入高版本 API 裸调用：

| 类别 | 高版本 API（禁区） | 最低系统要求 | 本仓兼容实现 / 替代规范 |
| :--- | :--- | :--- | :--- |
| 异步休眠 | `Task.sleep(for: .seconds(...))`（`Duration`） | macOS 13+ | 统一使用 `Task.sleepSeconds(_:)` 或 `Task.sleep(nanoseconds:)` |
| 状态监听 | `.onChange(of:) { _, new in }`（双参数闭包） | macOS 14+ | 统一使用 `View.onValueChange(of:perform:)`（内部桥接 macOS 14+ 与 12–13） |
| 数字/符号动效 | `.contentTransition(.numericText())` / `.symbolEffect(...)` | macOS 13 / 14+ | 使用 `.pharosNumericTextTransition()` / `.pharosSymbolReplaceTransition()` |
| 空状态视图 | `ContentUnavailableView` | macOS 14+ | 使用 `PharosUnavailableView(_:systemImage:description:)` |
| 滚动与焦点修饰器 | `.scrollDisabled` / `.scrollIndicators` / `.defaultFocus` / `.onContinuousHover` | macOS 13+ | 使用 `pharosScrollDisabled` / `pharosHideScrollIndicators` / `pharosDefaultFocus` / `pharosContinuousHover` |
| 网格 / 自适应布局 | `SwiftUI.Grid` / `GridRow` / `ViewThatFits` / `Layout` | macOS 13+ | 改用 `VStack` + `HStack` 或通过 `if #available(macOS 13.0, *)` 提供降级分支 |
| 图表组件 | `Charts` (`Chart` / `AreaMark` / `BarMark`) | macOS 13+ | 用 `@available(macOS 13.0, *)` 隔离，macOS 12 走 `LegacyLineTrendCanvas` / `LegacyHorizontalBarRow` |
| 开机自启 | `SMAppService.mainApp` | macOS 13+ | 统一调用 `LoginItemCompat`（macOS 12 自动读写 `~/Library/LaunchAgents/local.pharos.login.plist`） |
| 菜单栏载体 | `MenuBarExtra` | macOS 13+ | macOS 12 通过 `LegacyAppRunner` + `LegacyStatusBarController`（`NSStatusBar` + `NSPopover`）承载 |

---

## 二、本次迭代文件逐项兼容性审查（v3.5.0 Iteration Audit）

以下针对本轮迭代涉及的核心及新增文件，逐一给出 **Intel (`x86_64`)** 与 **macOS 12 Monterey** 的实测兼容判定：

| 文件 | 本轮迭代职责 | Intel (`x86_64`) 状态 | macOS 12 Monterey 阻断项与整改要求 |
| :--- | :--- | :--- | :--- |
| `Sources/PharosCore/CLIInstallPolicy.swift` | CLI 路径探测、软链规划与版本解析 | ✅ **完全兼容**：已覆盖 `/opt/homebrew/bin` 与 `/usr/local/bin`，纯 `Foundation`/`Darwin` | ✅ **已兼容**：无 macOS 13/14 专属 API，可直接在 macOS 12 编译运行 |
| `Sources/Pharos/CLIInstaller.swift` | 设置页 CLI 软链安装/卸载与授权调用 | ✅ **完全兼容**：管理员提权自动适配 `/usr/local/bin/pharos` | ✅ **已兼容**：仅依赖 `AppKit` 与 `NSAppleScript` |
| `Sources/Pharos/PharosCLI.swift` | 零 GUI CLI 入口（`--mac status` / `--version`） | ✅ **完全兼容**：通过 `CLIInstallPolicy.resolveBundleVersion` 解析版本 | ✅ **已兼容**：纯 CLI 分发无 SwiftUI 高版本依赖 |
| `Sources/PharosCore/MacStatus.swift` | 硬件/安全锁/Apple ID/电池/NVMe SMART 采集 | ✅ **已兼容**：包含 `#if arch(x86_64)` 与 `hw.physicalcpu` 回退（待 Intel 真机复测不同机型 SMART 键） | ✅ **已兼容**：`kIOMainPortDefault` 起始支持 macOS 12.0，缺失键自动安全回退 |
| `Sources/PharosCore/MacStatusFormatter.swift` | 终端表格与宽窄屏自适应排版 | ✅ **完全兼容** | ✅ **完全兼容** |
| `Sources/PharosCore/ChromeInstances.swift` | 本地 Profile 发现、`ChromeProfileDeletePolicy` | ✅ **完全兼容** | ✅ **完全兼容** |
| `Sources/Pharos/ChromeStore.swift` | Profile 导入、Finder 打开、废纸篓删除 | ✅ **完全兼容** | ✅ **已改造**：已全部迁移至 `Task.sleepSeconds(_:)` |
| `Sources/Pharos/UI/ChromeView.swift` | 本地 Profile 发现卡片、删除确认、Finder 选择 | ✅ **完全兼容** | ✅ **已改造**：已迁移 `.onValueChange`、`VStack`/`HStack` 与 `Task.sleepSeconds(_:)` |
| `Sources/Pharos/UI/SettingsView.swift` | 新增「终端命令行 (`pharos`)」设置行 | ✅ **完全兼容** | ✅ **已改造**：已迁移至 `LoginItemCompat` 与 `.onValueChange` |
| `Sources/Pharos/Compat/`（`SwiftUICompat` / `LoginItemCompat` / `LegacyStatusBarController`） | macOS 12–13 菜单栏宿主、LaunchAgent 自启与 SwiftUI 修饰器桥接 | ✅ **完全兼容** | ✅ **新增落地**：为 macOS 12 Monterey 提供 `NSStatusBar`+`NSPopover`、LaunchAgent 自启与全套视图兼容修饰器 |
| `Makefile` (`ARCH_FLAGS` / `verify-arch`) | Universal Binary (`arm64 + x86_64`) 编译、由内而外重签与 `lipo` 验证 | ✅ **已落地**：`arm64` + `x86_64` 双架构产物、`actool --minimum-deployment-target 12.0` | ✅ **已落地**：`Info.plist` (`12.0`) + `Casks/pharos.rb` (`:monterey`) |
| `Sources/Pharos/UI/L10n.swift` | 本轮新增全部中英双语文案 | ✅ **完全兼容** | ✅ **完全兼容** |
| `Sources/pharos-tests/CLIInstallTests.swift` & `ChromeTests.swift` | 软链策略与 Profile 删除策略单测 | ✅ **完全兼容** | ✅ **完全兼容** |

---

## 三、双架构与向下兼容落地总结（Intel + macOS 12–26）

### 1. Intel (`x86_64`) + Apple Silicon (`arm64`) Universal Binary（已完成）
- `Makefile` 已切换为 `swift build -c release --arch arm64 --arch x86_64`，从 `.build/apple/Products/Release` 打包 `Pharos`、`pharos-fand`、`pharos-battd`。
- 打包流程采用**由内而外重新签名（inside-out codesign）**：`strip -u -r` 剥离调试符号后先对 `pharos-fand` 与 `pharos-battd` 签名，再对 `dist/Pharos.app` 整体签名。
- 新增 `make verify-arch` 校验门禁，逐个确认三份二进制均包含 `arm64` 与 `x86_64`（`lipo -verify_arch arm64 x86_64`），并通过 `codesign --verify --deep --strict dist/Pharos.app`。

### 2. macOS 12 Monterey / 13 Ventura 向下兼容（已完成）
1. **构建基线同步下调**：`Package.swift`（`.macOS(.v12)`）、`Resources/Info.plist`（`LSMinimumSystemVersion = 12.0`）、`Makefile`（`actool --minimum-deployment-target 12.0`）与 `Casks/pharos.rb`（`depends_on macos: :monterey`）全面对齐。
2. **核心运行载体分级**：
   - macOS 13+ 继续运行原生 `PharosApp`（`MenuBarExtra`）与 `SMAppService.mainApp`；
   - macOS 12 自动切换至 `LegacyAppRunner` + `LegacyStatusBarController`（`NSStatusBar.system.statusItem` + `NSPopover`）及 `LaunchAgents` 自启（`LoginItemCompat`）。
3. **全量 SwiftUI / Swift Concurrency 适配**：为 `Charts`、`ContentUnavailableView`、`Grid`、`ViewThatFits`、`Layout`、`onContinuousHover`、`contentTransition`、双参数 `.onChange` 及 `Task.sleep(for:)` 全部补充 `#available` 隔离或降级分支，全仓 `swift build`、`swift build --arch x86_64` 与 `make test` 均可零报错通过。
