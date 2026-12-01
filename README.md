<p align="center">
  <img src="docs/icon.png" width="160" alt="Pharos icon">
</p>

<h1 align="center">Pharos</h1>

<p align="center">
  <b>A lighthouse for your local dev environment — a native macOS menu bar app.</b><br>
  See which projects are running, which ports they hold and how much memory they use; stop them, clean caches, launch favorites and manage browser instances (Chrome, Edge, Brave…) in one click.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/platform-macOS%2014%2B-blue" alt="Platform">
  <img src="https://img.shields.io/badge/Swift-6.0-orange" alt="Swift">
  <img src="https://img.shields.io/badge/dependencies-none-brightgreen" alt="Dependencies">
  <img src="https://img.shields.io/badge/network-none-lightgrey" alt="No network">
  <img src="https://img.shields.io/badge/license-AGPL--3.0-blue" alt="License">
  <img src="https://img.shields.io/badge/version-3.2.0-blue" alt="Version 3.2.0">
  <img src="https://img.shields.io/badge/updated-2026--11--07-informational" alt="Last updated 2026-11-07">
</p>

<p align="center"><sub>Last updated / 最后更新：2026-11-07 · v3.2.0 (Official Release / 正式版) · Author / 作者：zys · Model / 模型：Gemini 4 Argon</sub></p>

<p align="center"><b>English</b> · <a href="README_CN.md">简体中文</a> · <a href="CHANGELOG.md">Changelog / 更新记录</a></p>

---

> [!TIP]
> **🚀 Pharos v3.2.0 is now live!**
> Featuring the all-new **Spotlight-Style Proxy Node Picker Popover** with active concurrency latency ping testing and region categorization chips, an **In-App Background Self-Update Engine** powered by Cloudflare Worker edge gateway with GitHub fallback and SHA-256 verification, and **PharosSlimScroller** (3.5 pt ultra-slim overlay scroller) eliminating visual UI noise across all pages. 100% native Swift, zero third-party dependencies.

> [!IMPORTANT]
> **⚠️ First-Launch Gatekeeper Notice / 首次安装“无法验证开发者”提示说明（必看）**
>
> Because Pharos is a free open-source project without a paid Apple Developer notarization certificate, macOS Gatekeeper may show **"Apple could not verify Pharos.app" / “无法验证‘Pharos.app’，无法打开”** after downloading. You can allow it with either method below:  
> 由于本项目未购买付费 Apple Developer 开发者证书进行公证，首次下载安装时 macOS 会提示“无法验证”或“已损坏/无法打开”，可通过以下**任意一种方法**解决：
>
> 1. **System Settings / 系统设置（图形界面推荐）**  
>    Try opening `Pharos.app` once (click **Done** / **完成**, do *not* move to Trash) → open **System Settings → Privacy & Security** (**系统设置 → 隐私与安全性**) → make sure **App Store and identified developers** (**允许从“App Store 和被认可的开发者”安装**) is enabled → scroll down to the **Security** (**安全性**) section and click **Open Anyway** (**仍要打开**).
> 2. **Terminal Command / 终端一行命令**  
>    After dragging `Pharos.app` into `/Applications`, run the following command in Terminal to clear the macOS quarantine attribute:  
>    将 `Pharos.app` 拖入「应用程序（`/Applications`）」后，在终端执行以下命令清除系统隔离标记即可直接打开：
>    ```sh
>    xattr -dr com.apple.quarantine /Applications/Pharos.app
>    ```

<p align="center">
  <img src="img/01-dashboard-ports.png" width="880" alt="Pharos Dashboard & Ports Overview">
</p>

---

## ⚡ Quick Install

Requires **macOS 14+** (Sonoma / Sequoia · Apple Silicon & Intel).

### Option 1: Direct Download (DMG)
Download the latest [**Pharos-3.2.0.dmg**](https://github.com/Zhengyuuuui/Pharos/releases/download/v3.2.0/Pharos-3.2.0.dmg) (SHA-256: `dd678c6eb2367616057948c7ed63a14df4df5ae1b016790ca4699a6925f3c857`, or view on [GitHub Releases](https://github.com/Zhengyuuuui/Pharos/releases/latest)), open it, and drag `Pharos.app` to your `/Applications` folder.

### Option 2: Homebrew
```sh
brew tap zhengyuuuui/pharos && brew install --cask pharos
```

---

## Why "Pharos"?

The Pharos of Alexandria was the great lighthouse of the ancient world, watching over a busy harbor. A **port** is literally a harbor — and your Mac is full of them: `npm run dev`, `python -m http.server`, API gateways, databases, debug-mode Chrome… Pharos sits quietly in the menu bar and sweeps its light over all of them: what's docked where, how much it weighs, and lets you send it off when it's done.

The icon is that idea drawn literally: a radar-like beam sweeping a dot grid, lighting up the ports it finds.

---

## At a glance

| Section | Capabilities |
|---|---|
| **Ports & memory** | Every dev project listening on a TCP port, grouped by folder, with memory incl. child processes; machine-wide memory, pressure and a 1-hour trend |
| **Disk usage** | Startup disk, external drives, network shares and disk images — used / available like Finder, updated the moment a drive is plugged in |
| **Battery charge limit** | macOS 15 native-style "Not Charging" plug state: hold the battery at 80 / 85 / 90 / 95 / 100 %, adapter powers the Mac directly (0 mA cell current), never cuts the adapter; optional **Persistent Lid-Closed & Background Guard** survives lid sleep, app exit, and reboots via state-persisted root daemon; one click back to macOS |
| **Fans & temperature** | Fan speeds and CPU / GPU / memory / SSD / battery temperatures; automotive cockpit speedometer dials (60 FPS mechanical inertia engine & dynamic motion blur) & classic horizontal bars; optional fan control (fixed speed or max) with built-in safety rules |
| **Stop processes** | `SIGTERM` first, `SIGKILL` only if it refuses; never system or other users' processes |
| **Disk cleanup** | 4 specialized cleaning hubs: System & Caches (with sub-directory inspection & single-item clean), Orphaned App Leftovers scanner, npkill-style Project Purge (dormancy detection & batch release), and Dev & AI Tools (Homebrew multi-versions, Ollama/HuggingFace model weights with layer blob GC, Docker.raw & Xcode simulators) |
| **Favorite projects & portable start contract** | Cross-ecosystem project start engine (peels through wrappers like `cross-env`/`dotenv` to match `package.json`, detects `go.mod`, `Cargo.toml`, `uv`/`poetry`/Django, Gradle/Maven), offering 100% portable start commands across developer machines; open in Terminal or copy command |
| **Browsers & Proxy** | Clash / Mihomo network control hub (automatic detection of all major clients, UDS & HTTP dual-channel, hot mode switching & connection reset) and Chromium proxy isolation matrix; **Spotlight-Style Node Picker Popover** with fuzzy search, region filter chips (HK, JP, SG, US, TW, KR, EU), active concurrency latency ping testing, intelligent health ranking, and dedicated per-instance outbound listener proxy routing |
| **In-App Self-Update** | Dual-channel edge update engine (Cloudflare Worker gateway + GitHub Releases fallback), silent background check schedule, SHA-256 integrity validation, code signature verification, and atomic app swap & restart |
| **AI agent chat databases** | Inspect, clean and backup local chat / session databases from 23+ AI IDEs and editors (Cursor, Trae, Windsurf, VS Code, Antigravity, OpenCode, Claude Code, MiniMax…); nanosecond-precision incremental fingerprint cache (`DB + WAL` size/mtime) skips unchanged databases; detect orphaned workspaces; manually add and scan any custom application under `/Applications` |
| **Packages & CLI tools** | Real Homebrew Cellar formula & Caskroom package scanning, diagnostics (`brew doctor`/`services`) and cache cleanup; global CLI tools (Node, Homebrew, Rust, Python, Go) with terminal run, reveal and uninstall; two-stage progressive project dependency scanning with `mtime` + lockfile fingerprint cache across 10 developer workspace directories (`.venv`, `node_modules`, `.build`, `target`); language cache repos overview |
| **Design system & sidebar** | Strict 3-step lightness hierarchy (`background` → `surface` → `fill` with calibrated high-contrast tokens and `Font.TextStyle` dynamic typography), floating sidebar island with native traffic lights and customizable frosted-glass scroll blur (0%–100% slider + live preview in Settings), **PharosSlimScroller** (3.5pt ultra-slim overlay scroller, zero gutter, transparent track) across all pages, 100% zero-emoji design compliance, and adaptive responsive popover customizer (`ViewThatFits`) |

---

## 📸 Interface Showcase

<details open>
<summary><b>Click to expand high-resolution Retina screenshots (9 core views)</b></summary>
<br>

| View & Module | High-Resolution Retina Screenshot |
| :--- | :--- |
| **01. Ports & Dashboard**<br>Active dev ports (`:3000`, `:5173`), LAN exposure markers, and system overview | <img src="img/01-dashboard-ports.png" width="620" alt="Ports Overview"> |
| **02. System Memory & Doctor**<br>Physical memory composition, 1-hour swap curve, and Memory Bloat Doctor | <img src="img/02-system-memory.png" width="620" alt="System Memory"> |
| **03. Battery & Thermals**<br>80% charge limit bypass (0 mA cell current) & cockpit fan speedometer | <img src="img/03-battery-thermals.png" width="620" alt="Battery & Thermals"> |
| **04. Browsers & Clash Hub**<br>Chromium proxy matrix & Clash/Mihomo real-time daemon integration | <img src="img/04-clash-network.png" width="620" alt="Browsers & Clash Hub"> |
| **05. 4-Tier Disk Cleanup**<br>System caches, app leftovers, npkill-style project purge, and AI tool blobs | <img src="img/05-disk-cleanup.png" width="620" alt="Disk Cleanup"> |
| **06. AI Agent Conversations**<br>Inspect, optimize and vacuum session databases from 23+ AI IDEs | <img src="img/06-ai-agent-chats.png" width="620" alt="AI Agent Conversations"> |
| **07. Packages & Global CLI**<br>Homebrew formulae & global CLI run, reveal, and cache cleanup | <img src="img/07-packages-cli.png" width="620" alt="Packages & Dependencies"> |
| **08. Native Menu Bar Popover**<br>Frosted-glass dropdown with customizable widget cards and quick actions | <img src="img/08-menu-bar-popover.png" width="300" alt="Menu Bar Popover"> |
| **09. Onboarding Experience**<br>Minimalist welcome ceremony and capability guidance | <img src="img/09-onboarding-welcome.png" width="620" alt="Onboarding Welcome"> |

</details>

---

## Features

### Menu bar popover
- **Overview** tab: system memory, pressure, disk usage of every volume (incl. external drives), top apps
- **Projects** tab: running projects with ports, memory, and portable cross-machine start commands, plus your browser instances (start / quit / open debug list, “Manage…” jumps to the Browsers page)
- **Unified single-scroll architecture & ultra-slim scroller**: Features a unified outer scroll container that eliminates nested scrollers inside individual cards, permanently preventing multiple vertical scrollbars and wheel gesture conflicts; equipped with a custom 3.5 pt semi-transparent floating capsule scroller (`SlimPopoverScroller`), eliminating macOS native 16 pt thick scroller overlap over action buttons and text.
- Quick buttons to open the main window or jump straight to Disk Cleanup
- **Customizable like widgets** (Main window → Customize): a live snapshot of the popover next to its two tabs and a component library — drag blocks to reorder them, move them between tabs, drag them out to hide or in to add (memory, disk, fans & temperature, dev projects, top apps, running projects, browser instances, favorite projects). Adaptive side-by-side or stacked layout (`ViewThatFits`) prevents window squeezing; Empty tabs disappear; Reset to Default restores the original layout
- Below the library, **Running projects shown** sets how many projects the popover lists before scrolling: quick picks (3 / 5 / 8 / 10 / 15 / all running) or type a number — minimum 3, maximum the number of projects running right now (default 5). Extra projects scroll inside the list

### Projects
- Every process of yours that **listens on a TCP port**, grouped into projects by working directory
- Ports as clickable chips → opens `http://localhost:<port>`; 🌐 marks ports exposed to the LAN (bound to `0.0.0.0`)
- Memory per project, **including all child processes** (bundlers, workers…)
- **Show in Finder** for the project directory
- **Stop project**: confirm → `SIGTERM` → offers **Force Kill** (`SIGKILL`) only if it's still alive after 1.5 s
- Per-project detail: directory, ports (local only / all interfaces), process table with full command lines

### System memory
- Used / Available (cached files counted as reclaimable), swap, memory pressure — same formulas as Activity Monitor
- Composition bar: App / Wired / Compressed | Cached / Free
- **Memory Bloat Doctor & Daemon Governance (`Not Launch`)**: detects 8 categories of notorious macOS background memory-bloating daemons (`mediaanalysisd` / `photoanalysisd`, `mds_stores`, `diagnosticd`, `bird`, `WallpaperVideoExtension`, `suggestd` / `intelligenceplatformd`, `commerce`, `SimLaunchHostService`); supports one-click safe `SIGTERM` reclamation as well as permanent user-domain `launchctl disable` (`Not Launch`) and one-click restore (`launchctl enable`)
- Memory trend over the last hour
- Top apps by memory (helper processes rolled up into their app, e.g. all Chrome helpers → “Google Chrome”)

### Disk usage
- Every volume Finder shows: startup disk, other internal disks, **external drives**, network shares and mounted disk images, each labeled by type
- Used / available / capacity with the same numbers as Finder (“available” includes purgeable space; decimal units, so a 4 TB drive reads 4.0 TB)
- Format (APFS, ExFAT…), connection (USB, Thunderbolt…) and mount point; bars turn orange at 85 % and red at 95 %
- Plugging in or ejecting a drive updates the list immediately; click a volume to open it in Finder
- Hidden system volumes (VM, Preboot, simulator runtimes) are skipped. Read only — Pharos never writes to, unmounts or ejects drives

### Fans & temperature
- Each fan's current speed, rated range (e.g. 2317–6800 rpm) and who controls it; CPU, GPU, memory, SSD, battery, power and in-case temperatures (hottest sensor of each kind), plus macOS's thermal state
- **Automotive Cockpit Speedometer**: High-precision automotive tachometer dials with a 270° sweep arc, redline danger zone, upright polar numerals, and target speed notch marker, driven by an authentic 60 FPS mechanical inertia engine ($3t^2 - 2t^3$); smoothly toggle back to classic horizontal bars anytime
- Read straight from the System Management Controller — no permission or helper needed for monitoring
- **Fan control (optional)**: when macOS keeps the fans too slow under load, hold them at a fixed speed or at max. Requires a small helper (`pharos-fand`) that runs as root — installed once from the Fans & Temperature page with macOS's own administrator password dialog, removable the same way. No Apple Developer account needed
- Safety rules enforced by the helper itself, even if Pharos is closed: any CPU/GPU sensor ≥ 95 °C forces all fans to max (released below 88 °C); no heartbeat from Pharos for 15 s → fans go back to macOS; quitting Pharos, uninstalling or shutting down hands fans back; speeds are clamped to each fan's rated range; if the firmware refuses manual mode, fans stay with macOS
- Uses undocumented SMC keys (research by [agoodkind/macos-smc-fan](https://github.com/agoodkind/macos-smc-fan) and [ThermalForge](https://github.com/ProducerGuy/ThermalForge), both MIT) — not supported by Apple, may stop working after a macOS update. Use at your own risk

### Ports overview
- Projects / ports / exposed ports / total dev memory at a glance
- Port map chart (log scale, ◆ = exposed), memory-by-project bars, stacked dev-memory trend

### Favorite projects (workspaces)
- **Portable Cross-Machine Start Contract Engine**: Automatically resolves standard start commands with team reproducibility across different developer machines. Skips boilerplate execution wrappers (e.g. `cross-env`, `dotenv`, `concurrently`, `nodemon`, `PORT=3000`) to match declared scripts (`pnpm run dev`, `bun run dev`, `npm start`), and intelligently detects `go.mod` (`go run .`), `Cargo.toml` (`cargo run`), `uv`/`poetry`/Django (`python3 manage.py runserver`), and Gradle/Maven (`./gradlew bootRun`). Running projects in both the popover and main window display their normalized start command alongside one-click Terminal launch and clipboard copy.
- **Add Workspace…**: pick project folders; the start command is detected from the folder's own files — `package.json` scripts (npm / pnpm / yarn / bun from the lockfile or `packageManager`), `deno.json`, `manage.py`, `bin/dev`, `Makefile` targets, docker compose, `Cargo.toml`, `go.mod`, `Package.swift`, `pyproject.toml` `[project.scripts]`, and entry files for script-only projects (`run.py`, `serve.py`, `gateway.py`, `server.mjs`…)
- The best match is filled in automatically; `start.sh` / `run.sh` are listed but never auto-filled, and scripts containing `git reset --hard`, `rm -rf` or `sudo` are flagged and can't be applied with one click
- **☆ on any running project** saves it with the command it is *actually running with* (e.g. a running `next dev` maps back to `pnpm run dev`). Inline code (`node -e`, `python -c`), multi-line or huge command lines are never saved — they often contain tokens
- Favorites show running (ports, memory, stop) or stopped (last seen ports); edit the command, pick another detected one, copy `cd … && command`
- **Open in Terminal** runs the command in a new window of your terminal (Terminal by default; iTerm2, Ghostty or Warp in Settings) with your login shell (PATH, nvm, pyenv as usual); the process belongs to that window — Ctrl-C there stops it. Pharos never runs commands in the background

### Browsers & Network Proxy (Browsers & Proxy)

1. **Clash / Mihomo Real-time Network Hub**:
   - Automatically detects active local Mihomo/Clash engines: Mihomo Party / Clash Party (via `/tmp/mihomo-party-*.sock` Unix Domain Socket without credentials), Clash Verge Rev, Clash Nyanpasu, ClashX.Meta, Flclash, and generic Mihomo CLI.
   - Live display of Mixed Port, SOCKS Port, TUN virtual network adapter state, active connections, and real-time upload/download speeds.
   - Millisecond-level hot switching between **Rule**, **Direct**, and **Global** routing modes without restarting the client; one-click reset for all open connections to immediately route traffic to the new mode; one-click copy for terminal proxy configuration (`export http_proxy` / `unset`).
2. **Spotlight-Style Node Picker Popover & Real-time Ping Testing**:
   - **Floating Spotlight Popover**: Replaces cumbersome 300+ item native menus with a sleek 380×430 pt floating popover panel with instant fuzzy search (`TextField` with Enter-key instant selection).
   - **Region Categorization Chips**: One-click region filtering across `All`, `HK`, `JP`, `SG`, `US`, `TW`, `KR`, `EU`, and `Other` with live node count badges.
   - **Active Concurrency Latency Ping**: The refresh button directly commands the Mihomo core (`GET /group/GLOBAL/delay?url=...&timeout=3000`) to test all node latencies concurrently in real-time, completely refreshing stale cached values in seconds.
   - **Intelligent Status Ranking & Offline Filtering**: Three-tier ranking model (`statusRank`: 0=healthy, 1=untested, 2=timeout). Healthy, responsive nodes always sort to the top; timeout nodes (`delay == 0` or connection failed) are relegated to the bottom with red `Timeout` badges, and can be cleanly hidden with the "Hide Offline" toggle.
   - **Recent Node Memory**: Remembers recently selected nodes for instant one-click switching.
3. **Browser Proxy Isolation Matrix & Per-Instance Outbound Routing**:
   - **Local Dev Direct Browser**: Launch dedicated Chromium profiles with `--proxy-server="direct://"` and `--no-proxy-server`. Even when Clash system proxy or TUN mode is running, 100% of requests to `localhost`, `127.0.0.1`, and internal APIs bypass the proxy, eliminating SSL errors and proxy interference.
   - **Follow System Mode**: Prominently styled in Apple System Blue capsule with `arrow.triangle.2.circlepath` and clear descriptive metadata (`代理: 跟随 macOS 系统网络 / TUN 代理`).
   - **Dedicated Node Proxy Listener**: Chromium instances can be mapped to dedicated outbound proxy nodes via dynamic local listeners (`10000 + debugPort`), allowing individual browser profiles to route through separate nodes simultaneously (e.g. Work profile direct, Profile A via HK, Profile B via US).
   - **AI & Research Browser**: Launch profiles with `--proxy-server="http://127.0.0.1:7890"` to take advantage of node acceleration and smart split routing for foreign docs and LLM APIs.
4. **Chromium Browser Instance Management & Relaunch Safeguards**:
   - Supports Google Chrome, Chrome Beta, Chrome Canary, Chromium, Microsoft Edge and Brave; every instance card features a proxy strategy capsule badge (`[Direct]`, `[Clash :7890]`, or `[NodeName :Port]`) with in-drawer strategy editing.
   - Several browsers side by side (e.g. Chrome for work, Edge for testing, Brave for personal): a filter bar switches between them, and “All” groups instances per browser with running count and memory.
   - **Settings → Browsers**: every supported browser with installed / running / saved counts and its default profile folder; hide browsers you don't use and choose which one “New Instance” uses.
   - Every running browser, identified by its profile folder (`--user-data-dir`): debug port, proxy, start URL, signed-in profiles, memory incl. all helper processes, folder size on demand. Debug-profile browsers no longer clutter the project list.
   - **Relaunch Confirmation Modal**: Prevents accidental tab closure when hot-switching or relaunching a running browser with new proxy flags; destructive operations require explicit user confirmation.
   - ☆ saves a running instance as a preset with its exact flags; **New Instance** picks the next free port and a `~/chromeNNNN` folder; every field is editable.
   - Saved instances stay listed after you quit Chrome (“saved · not running”) with their port and the exact **launch command** — a ready-to-paste `open -na 'Google Chrome' --args …` with a copy button; ★ again removes it.
   - If a saved instance is relaunched elsewhere with different flags, the card says so and **Update Preset** adopts the running flags.
   - **Start** runs `open -na "Google Chrome" --args …` after checking the folder isn't already open and the port is free.
   - **Quit** sends `SIGTERM` (normal Chrome shutdown, tabs restore next time); force quit is offered only if it's still open after 3 s.
   - 🐞 opens `http://127.0.0.1:<port>` (DevTools target list) in your default browser. Pharos itself never connects to debug ports.

### In-App Background Self-Update (Dual-Channel & Atomic Swap)
- **Cloudflare Worker Edge Update Gateway**: Fast, low-latency update checks powered by `pharos-update-worker` (`https://pharos-update.zysgm123.workers.dev/api/v1/latest`), with transparent zero-config fallback to GitHub Releases REST API and rate-limit immune `releases.atom` XML feeds.
- **Automated Silent Background Checks**: Low-overhead background check with unobtrusive sidebar update badges and release notes preview.
- **Double Integrity & Security Verification**: SHA-256 binary checksum validation via `CryptoKit`, DMG mount, and macOS deep codesign verification (`codesign --verify --deep --strict`).
- **Seamless Atomic Handover**: Automatic quarantine attribute removal (`xattr -dr com.apple.quarantine`), atomic staging replacement, and instant app restart with zero manual drag-and-drop required.

### Disk cleanup
Four dedicated cleaning modules engineered in pure Apple Swift to deliver all major capabilities of CleanMyMac and Mole, tailored specifically for modern AI agents and developer workflows:
- **System & Caches**:
  - **Pinned “Temp files” group**: `/tmp`, `/var/tmp`, and `/var/folders/…/T` and `…/C` — where AI agents, CLIs and build tools constantly write scratch files. One **Clean Temp Files** button with adjustable retention (none / 1 h / 6 h / 1 day / 3 days).
  - **System & Application Logs**: `~/Library/Logs` and crash diagnostics in `/Library/Logs/DiagnosticReports`.
  - **Trash Bins**: Rapid size calculation and one-click emptying of user Trash (`~/.Trash`).
  - **Browser Deep Caches**: Reclaim gigabytes from Chrome, Edge, Brave, and Safari JavaScript Code Cache, GPUCache, and WebKit temporary runtimes.
  - **App & Toolchain Caches**: `~/Library/Caches`, Xcode DerivedData, Archives, SwiftPM, CocoaPods, and language package managers (npm, pnpm, uv, pip, Gradle, Maven, Cargo, rustup, Go).
  - **Sub-Directory Details & Single-Item Clean**: Click "Details" on any target row to reveal top 15 subfolders and files sorted by size (see exactly which app in `Caches` is taking 5GB), with single-item clean or group clean.
- **Orphaned App Leftovers Scanner**:
  - Automatically identifies installed applications across `/Applications`, `/System/Applications`, and `~/Applications`.
  - Deep-scans `~/Library/Application Support`, `~/Library/Saved Application State`, `~/Library/Containers`, `~/Library/WebKit`, and `~/Library/HTTPStorages`.
  - Whitelists Apple system services and developer CLI tools, identifying orphaned folders left behind by uninstalled apps; supports safe removal to Trash.
- **Project Build & Dependencies Purge (npkill style)**:
  - Traverses developer workspaces to find heavy `node_modules`, Cargo `target`, SwiftPM `.build`, Python `.venv`, Next.js `.next`, Nuxt `.nuxt`, and `dist` build directories.
  - Automatically checks modification times to flag dormant projects (> 14 days); provides one-click batch purging of all dormant dependencies, freeing 20–50GB+ easily.
- **Developer & AI Specialized Cleanup**:
  - **Homebrew Deep Cleanup**: Safely scans `/opt/homebrew/Cellar` and `Caskroom` for obsolete formula/cask versions, keeps active versions, and purges `~/Library/Caches/Homebrew/downloads` bottle archives.
  - **Local AI Model Weights & Blob GC**: Parses Ollama JSON manifests with exact layer byte sizes, Hugging Face Hub snapshots, LM Studio GGUFs, and PyTorch checkpoints; performs automated layer blob garbage collection when an Ollama model is deleted.
  - **Containers & Simulators**: Inspects Docker Desktop `Docker.raw` VM disk images, Colima diff disks, Xcode CoreSimulator data partitions (with device names and iOS runtimes), and `iOS DeviceSupport` physical device debug symbols.
- **Safety & Transparency**:
  - Scans and deletes with the identical rule; regular files only, no symlinks/sockets/FIFOs, skips active files, empties clean subdirectories, and never modifies system paths.

### AI agent chat databases
- Scans local SQLite and state databases across 23+ AI IDEs and assistants (Cursor, Trae, Windsurf, VS Code, Antigravity, Qoder, Cherry Studio, CodeBuddy, Kiro, OpenCode, Claude Code, Zed, MiniMax Code, Doubao, etc.)
- Database size, conversation counts, last modified date, and storage breakdown chart (by editor and database type)
- Detects orphaned databases left behind from deleted projects or uninstalled editors
- Overview with a collapsible storage chart and an editor grid or icon strip (Settings); each editor opens its own detail page with **Databases** and **Conversations** tabs; conversations show metadata only (title, mode, messages, dates, database)
- **Manual application addition**: click **+ Add App** to select any `.app` bundle from `/Applications` or custom locations; automatically extracts bundle identifiers, names, and native macOS icons via `NSWorkspace`
- **Targeted custom scanner**: probes associated `~/Library/Application Support`, `~/Library/Containers`, and `~/.<app>` directories for SQLite session tables with universal schema fallback (`chats`, `conversations`, `sessions`, `threads`, `messages`, `ItemTable`); custom applications persist in user preferences and can be rescanned or removed at any time
- Backup to a file you pick (with `-wal`); deletion only inside each editor's known storage folders with secondary confirmation (prominent red button), never global databases, never while the editor is running

### Packages & dependencies
- **Real Homebrew formula & cask management**: deeply scans `/opt/homebrew` and `/usr/local` `Cellar` (reading `INSTALL_RECEIPT.json` metadata, versions, descriptions, and pinned status) and `Caskroom`; quick terminal actions for `brew doctor`, `brew services list`, and `brew outdated`
- **Homebrew cache cleanup**: detects and frees cached downloads and bottles under `~/Library/Caches/Homebrew` from both Disk Cleaner and Package Manager
- **Multi-root project discovery**: searches across 10 standard developer workspaces (`~/Projects`, `~/Developer`, `~/Workspace`, `~/Code`, `~/src`, `~/Desktop`, `~/Documents`, `~/Downloads`, `~/dev`, and `~`) for active projects and dependencies
- **Global CLI software**: automatically identifies all global binaries installed across Node.js (`npm -g`, Bun, pnpm, yarn), Homebrew, Cargo / Rust, Python (`uv tool`, `pip`), and Go (`~/go/bin`)
- **Featured tools shelf**: prominent cards for core standalone software and AI agents (`claude`, `grok`, `rea`, `aider`, `codebuddy`, `wrangler`, `docker`, `uv`, `bun`, `pnpm`, `cargo-tauri`, `gh`, `rg`), with category badges, descriptions and version tags
- **Quick actions on every tool**: run `--help` test in Terminal, reveal in Finder, copy command or path, and **uninstall** (generates ecosystem-specific uninstall command and executes in Terminal after secondary confirmation)
- **Project dependency insight**: scans projects across **Node.js** (`node_modules`), **Python** (`.venv`/`venv`, `site-packages` metadata, `requirements.txt`, `pyproject.toml`), **SwiftPM** (`.build`, `Package.resolved`), **Rust** (`target`, `Cargo.lock`), and **Java** (`pom.xml`, `target`/`build`)
- Shows exact cache directory name and disk footprint in the project picker (e.g. `[.venv: 124 MB]`, `[node_modules: 1.8 GB]`, `[.build: 320 MB]`, `[target: 850 MB]`), with status indicators (ready, missing, workspace link, mismatched) and smart install command suggestions
- **Language cache repositories**: aggregates disk usage and file counts for npm cache, pnpm store, Python uv wheels, Cargo registry, Bun cache, Maven `.m2`, SwiftPM caches, and OpenJDK runtimes

### General
- English / 简体中文, switchable live
- Refresh every 2 / 5 / 10 / 30 s while a window is visible; low-frequency (30 s) background sampling keeps 1 hour of history
- Optional “show background apps” (Spotify, AirPlay, Docker Desktop…)
- Launch at login
- Lives in the menu bar; a Dock icon appears only while the main window is open
- **Dynamic menu bar gauge icon**: real-time CoreGraphics ring icon reflecting live fill fraction (white progress arc vs. gray track) and pressure status dot (green / yellow / red)
- **Menu bar number & capacity limits**: choose to display port count, project count, memory used % or startup disk used %; customize "Max projects" and "Max ports" capacity limits in Settings to dynamically scale the gauge ring
- Optional global shortcut to open the popover (⌥⌘P, ⌃⌥P or ⌥⌘Space; off by default, no Accessibility permission needed)
- Optional local notifications (all off by default): memory pressure becomes high, a disk reaches 95 %, a favorite project stops on its own. Each fires once and re-arms only after it clears
- **Backup**: export favorites, browser presets and the popover layout to one JSON file, import on another Mac (adds new entries, skips existing ones)

---

## Build from Source (Optional)

Requires the Swift toolchain (Command Line Tools are enough, no Xcode needed):

```sh
git clone https://github.com/Zhengyuuuui/Pharos.git
cd Pharos
make test      # run the test suite (includes a real listening-socket scan)
make install   # build release, bundle Pharos.app, copy to /Applications, launch
# or: make dmg # build standalone signed DMG into dist/Pharos.dmg
```

Upgrading from the old **UsageBar** build: your settings (language, favorites, Chrome presets, cleanup retention…) are copied over on first launch. Delete `/Applications/UsageBar.app` afterwards, and re-enable “Launch at login” in Settings.

---

## Privacy & safety

Pharos makes **no network requests**, uploads nothing, and only reads **your own** processes, via the same kernel APIs `lsof` and Activity Monitor use:

| Data | Source |
|---|---|
| Processes, cwd, executable path | `libproc` (`proc_listallpids`, `proc_pidinfo`, `proc_pidpath`) |
| Listening TCP ports | `proc_pidfdinfo(PROC_PIDFDSOCKETINFO)` |
| Command line | `sysctl(KERN_PROCARGS2)` |
| Per-process memory | `proc_pid_rusage` → `ri_phys_footprint` |
| System memory | `host_statistics64(HOST_VM_INFO64)`, `vm.swapusage`, `kern.memorystatus_vm_pressure_level` |
| Disk volumes | `FileManager.mountedVolumeURLs` + `URLResourceValues` (capacity, available incl. purgeable), DiskArbitration `DADiskCopyDescription` (connection, disk image) |
| Fans & temperatures | IOKit `AppleSMC` user client (read-only keys `FNum`, `F%dAc/Mn/Mx/Tg`, `T*` sensors); `ProcessInfo.thermalState` |

Every write action is user-initiated and confirmed:
- **Stop** (`SIGTERM`, then `SIGKILL` only if still alive) — never PID ≤ 1, other users' processes, or Pharos itself
- **Disk cleanup** — only inside the fixed list of temp/cache folders, only your own regular files past the retention window
- **Open in Terminal** — writes a small `.command` script (mode 0700) to `~/Library/Application Support/Pharos/launch/` and hands it to the terminal you chose (falls back to Terminal.app if it can't open it); paths and commands are shell-quoted
- **Start / Quit a browser** — `open -na "<browser>"` with the preset's flags passed one by one (no shell); quit = `SIGTERM` to the browser process, `SIGKILL` only on explicit force quit
- **Fan control** (only after you install the helper) — the root helper `pharos-fand` accepts five fixed commands (`status`, `ping`, `system`, `max`, `fixed <rpm>`) on a socket only your user can open, and writes only the fan keys (`Ftst`, `F%dMd`, `F%dTg`). Installed to `/Library/PrivilegedHelperTools/local.pharos.fand` + `/Library/LaunchDaemons/local.pharos.fand.plist`; Uninstall removes both

---

## Project structure

```
Sources/
├── PharosCore/          # Pure Swift logic, no UI — fully unit-tested
│   ├── ProcessScanner   #   libproc + sysctl scanning, kill
│   ├── ProjectGrouper   #   processes → projects
│   ├── AppGrouper       #   processes → apps
│   ├── SystemMemory     #   machine-wide memory stats
│   ├── DiskVolumes      #   mounted volumes: capacity, type, connection
│   ├── MemoryHistory    #   rolling 1-hour samples for charts
│   ├── DiskCleaner      #   temp/cache scan + clean (one shared per-file rule)
│   ├── Workspaces       #   favorites model, start-command detection, launch script
│   ├── ChromeInstances  #   Chromium browsers: flags parsing, presets, launch args
│   ├── ClashModels      #   routing modes, client variants, proxy strategies & snapshots
│   ├── ClashController  #   Mihomo/Clash probing, UDS & HTTP dual-channel, hot switching
│   ├── Alerts           #   when to notify (fires once, re-arms after clearing)
│   ├── Backup           #   export / import format and merge rules
│   ├── SMC / Thermals   #   read fans and temperatures from the SMC
│   ├── FanPolicy        #   fan safety rules + helper protocol
│   ├── FanGaugeMath     #   pure math scaling & polar angles for fan speedometer
│   ├── FanHelperInstall #   helper paths, launchd plist, install script
│   ├── Battery...       #   hardware battery charge limiting & SMC writes
│   ├── AgentChats       #   AI agent chat databases & custom app scanning
│   ├── AgentChatCatalog #   cached session summaries & grouping
│   ├── AgentSQLiteReader#   pure Swift SQLite header & page reader
│   ├── PackageScanner   #   Homebrew, global CLI, project deps, cache repos
│   ├── PackageModels    #   packages and language cache data models
│   └── PopoverLayout    #   which blocks each popover tab shows (customizable)
├── Pharos/              # SwiftUI app
│   ├── ProjectStore     #   polling, state, actions
│   ├── CleanupStore     #   disk cleanup state
│   ├── WorkspaceStore   #   favorites: persist, pin, open in Terminal
│   ├── ChromeStore      #   Chrome presets, start / quit
│   ├── ClashStore       #   Clash / Mihomo real-time daemon state, hot mode switching
│   ├── AgentChatStore   #   agent chat databases state, custom apps, backup, delete
│   ├── PackageStore     #   package manager & Homebrew state, diagnostics
│   ├── BatteryStore     #   battery charge limit state, hardware monitoring
│   ├── Notifier         #   local notifications
│   ├── MenuBarSettings  #   menu bar text, global shortcut
│   ├── BackupActions    #   export / import panels
│   ├── FanStore         #   fan helper install, commands, heartbeat
│   ├── LegacyDefaults   #   one-time settings migration from UsageBar
│   └── UI/              #   popover, main window, speedometer gauge, charts, cleanup, favorites, Chrome, packages, settings, L10n
├── pharos-fand/         # optional root helper for fan control (installed only on request)
├── pharos-battd/        # optional root helper for battery charge limit (installed only on request)
└── pharos-tests/        # Test suite (`make test`)
Scripts/make-icon.swift  # draws the app icon in CoreGraphics; `make icon` rebuilds Resources/Pharos.icns
```

Pure Swift + Apple SDKs only — **zero third-party dependencies**, Swift Package Manager + `Makefile`, no Xcode project. See [`AGENTS.md`](AGENTS.md) for contribution rules (memory management, i18n, safety).

---

## Development

```sh
swift build
make test                           # all assertions must pass
.build/debug/Pharos --check         # print system memory, top apps, projects/ports
.build/debug/Pharos --check --all   # include background apps
make icon                           # regenerate the app icon from Scripts/make-icon.swift
```

---

## Recent Updates

### v3.2 (2026-11-07)
- **Spotlight-Style Proxy Node Picker Popover & Concurrency Latency Ping**: replaced clumsy native menus with a 380×430 pt floating popover featuring real-time fuzzy search, country/region classification chips (HK, JP, SG, US, TW, KR, EU), active concurrency latency ping testing directly calling Mihomo core (`GET /group/GLOBAL/delay`), intelligent health ranking (`statusRank`: healthy top, timeout bottom), and "Hide Offline" toggle.
- **In-App Background Self-Update Engine**: Cloudflare Worker edge update gateway (`pharos-update-worker`) with transparent GitHub Releases REST API and `releases.atom` dual-channel fallback, automatic low-overhead background check schedule, SHA-256 binary integrity verification, deep codesign validation, and atomic DMG replacement & relaunch.
- **PharosSlimScroller UI/UX Polish**: unified 3.5 pt ultra-slim semi-transparent floating capsule scroller (`PharosSlimScroller`) with zero gutter and transparent track across all scrollable pages, eliminating macOS 15 pt thick scrollbar visual noise and button obstruction; 100% emoji-free design compliance (`DESIGN.md` §2.6) with monochrome SF Symbols; and destructive browser relaunch confirmation dialog.

### v3.1 (2026-10-31)
- **Memory Bloat Doctor & Permanent System Daemon Governance (`Not Launch`)**: diagnoses 8 categories of macOS background memory-bloating daemons (`mediaanalysisd` / `photoanalysisd`, `mds_stores`, `diagnosticd`, `bird`, `WallpaperVideoExtension`, `suggestd` / `intelligenceplatformd`, `commerce`, `SimLaunchHostService`); supports both one-click safe `SIGTERM` memory reclamation and permanent user-domain `launchctl disable` (`Not Launch`) with one-click restore.
- **Mission Control 4-Finger Swipe Fluency & Fan Speedometer GPU Optimization**: removed redundant offscreen `.drawingGroup()` and idle blur passes in `AmbientRailViews`, reducing CPU/GPU footprint on the Fans & Temperature page by over **90%** (~50.3% → ~4.3% CPU) while keeping 60 FPS mechanical needle inertia.
- **Dual-Mechanism Adaptive Light / Dark App Icon**: fixed `AppIcon.icon/icon.json` layer specializations for `Assets.car` (macOS 26 Tahoe) and added runtime `PharosDark.icns` + `NSApp.effectiveAppearance` synchronization (`NSApp.applicationIconImage`) so Dock & App icons automatically switch between Light and Dark modes on macOS 14 / 15 / 26 with zero idle memory overhead.

### v3.0 (2026-10-24)
- **Floating Sidebar Island & Controllable Traffic Lights Frosted Glass**: redesigned the main window with a rounded floating sidebar island housing the native macOS traffic lights (`NSToolbar` unified layout) and a bottom status/settings footer island; scrolling sidebar items underneath the top-left traffic lights row triggers real-time Gaussian frosted-glass blur (`NSClipView.boundsDidChangeNotification`), with a 0%–100% transparency slider and a live miniature top-left 3-buttons preview card in **Settings → Menu Bar & Appearance**.
- **Calibrated High-Contrast & Dynamic Typography Tokens**: `PharosColor` provides calibrated high-contrast lightness steps in both light and dark modes (increasing both `background`→`surface` and `surface`→`fill` separation), and `PharosFont` uses relative `Font.TextStyle` tokens with `.monospacedDigit()`.
- **Comprehensive Settings Reset**: confirming **Reset Settings** in the modern Settings page restores all persisted preferences across stores (`ProjectStore`, `L10n`, `PopoverLayoutStore`, `MenuBarSettings`, `WorkspaceStore`, `Notifier`, `ChromeStore`, `PackageStore`, `AgentChatStore`, and visual toggles) while preserving saved workspaces, browser presets, and hardware fan/battery daemons.

### v2.9 (2026-10-23)
- **Persistent Lid-Closed & Background Battery Guard**: optional toggle in Battery & Charging lets `pharos-battd` persist its target mode/limit to `/Library/PrivilegedHelperTools/local.pharos.battd.state` (mode `0600`) and maintain the hardware charge limit across lid-close sleep, DarkWake, app quits, and reboots without requiring UI heartbeats.
- **Zero-Redundancy SMC Write Deduplication & Visibility-Driven Polling**: `pharos-battd` deduplicates identical SMC hardware writes (re-asserting at most once per 60s), switches to a 3s tick loop, fast-returns in `.system` mode, and automatically rotates daemon logs (`512 KB` cap); `BatteryStore`, `FanStore`, and `ProjectStore` downclock background timers to 30s when all windows/popovers are closed.
- **Incremental AI Chat Database Fingerprint Cache**: nanosecond-precision `AgentDatabaseFingerprint` (`DB + -wal` size & `mtime`) skips SQLite parsing on unchanged multi-GB databases (e.g. 6.5 GB `opencode.db`), reducing repeat scans to near-zero latency while supporting one-click forced full rescan.
- **Two-Stage Progressive Project Dependency Scanning**: Stage 1 instantaneously renders project dependency manifests and CLI tools; Stage 2 progressively computes and caches `node_modules` / `.venv` / `.build` / `target` bundle sizes in the background keyed by directory & lockfile `mtime`.
- **Modularized Core & UI Architecture**: cleanly split `PackageScanner`, `AgentChats`/`AgentScanner`, `PackageView`, and `AgentChatView` into cohesive, focused Swift modules under ~1,000 lines each with 765 unit test assertions passing.

### v2.8 (2026-10-19)
- **Automotive Cockpit Fan Speedometer**: high-precision dual-dial cockpit gauges with 270° sweep, upright polar numerals, redline danger zone, and manual target speed marker.
- **60 FPS Mechanical Inertia Acceleration Engine**: smooth cubic S-curve ($3t^2 - 2t^3$) spool-up, rolling continuous frame-by-frame HUD RPM digits.
- **Dynamic Gaussian Motion Blur & 3D Acceleration**: velocity-driven Gaussian motion blur on needle trails, ribbons, and HUD digits, with a quick toggle for energy savings.
- **Concentric Needle Pivot Alignment**: 100% concentric needle geometry at `(0, 0)` and downward HUD offset to prevent hub cap overlap.
- **SwiftUI Gaussian Motion Blur Handbook**: comprehensive pure Swift reusable templates in `docs/SWIFTUI_GAUSSIAN_MOTION_BLUR_GUIDE.md`.

👉 **See the complete version history in [CHANGELOG.md](CHANGELOG.md)**.

---

## License

[AGPL-3.0](LICENSE) © 2026 Zhengyuuuui. Portions © 2026 Jose Escorcia (original scaffolding).
