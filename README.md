<div align="center">

<img src="docs/app-icon.png" width="128" height="128" alt="Leonida FM App Icon" />

<h1>Leonida FM</h1>

<p><strong>Offline-first native macOS 26+ Liquid Glass player for GTA VI radio stations.</strong></p>

<p>
  <img src="https://img.shields.io/badge/macOS-26%2B%20Tahoe-111111?style=flat-square&logo=apple&logoColor=white" alt="macOS 26+ Tahoe" />
  <img src="https://img.shields.io/badge/Arch-Apple%20Silicon-222222?style=flat-square" alt="Apple Silicon" />
  <img src="https://img.shields.io/badge/Swift-6.0-F05138?style=flat-square&logo=swift&logoColor=white" alt="Swift 6" />
  <a href="https://github.com/KAI777THEBEGINNER/leonida-fm/releases/latest">
    <img src="https://img.shields.io/badge/Release-v1.0.0-FF2D78?style=flat-square" alt="Release v1.0.0" />
  </a>
  <a href="LICENSE">
    <img src="https://img.shields.io/badge/License-MIT-blue?style=flat-square" alt="MIT License" />
  </a>
</p>

<p>
  <a href="https://github.com/KAI777THEBEGINNER/leonida-fm/releases/latest"><strong>Download Latest Release</strong></a> ·
  <a href="#interface">Interface</a> ·
  <a href="#offline-radio-library-setup">Library Setup</a> ·
  <a href="#build-from-source">Build</a> ·
  <a href="#中文说明">简体中文说明</a>
</p>

<img src="docs/screenshots/wide-pricedown.png" alt="Leonida FM wide layout playing Flash FM with Pricedown hero title and live loadscreen backdrop" />

<sub><em>Wide desktop view playing Flash FM — Pricedown hero typography, progressive blurred loadscreen backdrop, responsive station grid, and floating Liquid Glass control bar.</em></sub>

</div>

---

## Highlights

<table>
  <tr>
    <td width="50%" valign="top">
      <strong>Pure Local &amp; Offline-First</strong><br />
      Plays directly from local <code>.m4a</code> station archives and an offline JSON/image library via <code>AVPlayer</code> and <code>AVAudioEngine</code> — zero network requests at runtime.
    </td>
    <td width="50%" valign="top">
      <strong>Native macOS 26+ Liquid Glass UI</strong><br />
      Built with <code>.glassEffect</code>, <code>GlassEffectContainer</code>, smooth continuous top toolbar blur, soft bottom scroll-edge depth, and a unified <code>&lt; 600pt</code> layout breakpoint.
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <strong>24-Station Live Broadcast Clock</strong><br />
      All 22 music + 2 talk stations advance together modulo each station's playable duration with skip-range support and zero manual track scrubbing.
    </td>
    <td width="50%" valign="top">
      <strong>Real-Time FM Static &amp; Analog Grain</strong><br />
      Synthesizes stereo pink-noise FM static on play and station switches, optional vinyl-style grain (<code>AVAudioSourceNode</code>), smooth pause fade-out, and a frozen dark monochrome backdrop when paused.
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <strong>Bilingual EN / 简体中文</strong><br />
      Supports <code>System</code>, <code>English</code>, and <code>简体中文</code> UI modes, localized Chinese names for all 24 stations, Pinyin <code>A–Z</code> &amp; <code>Featured</code> sorting, and <code>All</code> / <code>Liked</code> filtering.
    </td>
    <td width="50%" valign="top">
      <strong>Authentic Display Typography</strong><br />
      Bundles open-source <strong>Mr Dafoe</strong> (SIL OFL 1.1) and automatically detects user-installed <strong>Pricedown</strong>, paired with macOS Control Center / Now Playing and media-key integration.
    </td>
  </tr>
</table>

---

## Interface

<div align="center">
  <img src="docs/screenshots/wide-paused-mrdafoe.png" alt="Leonida FM paused state showing frozen dark monochrome backdrop and Mr Dafoe 80s script title" />
  <br />
  <sub><strong>Paused State &amp; Mr Dafoe Hero Style</strong> — smooth audio fade-out (no static burst on pause) with frozen monochrome loadscreen artwork.</sub>
</div>

<br />

<table>
  <tr>
    <td width="50%" align="center" valign="top">
      <img src="docs/screenshots/compact-tracklist.png" alt="Compact layout under 600pt with open Liquid Glass tracklist popover" />
      <br />
      <sub><strong>Compact Layout (&lt; 600pt) &amp; Tracklist Popover</strong> — centered hero, live-animated waveform indicator, and <code>Title - Artist</code> track rows.</sub>
    </td>
    <td width="50%" align="center" valign="top">
      <img src="docs/screenshots/settings.png" alt="Leonida FM native macOS 26+ Settings window" />
      <br />
      <sub><strong>Native macOS Settings (<code>⌘,</code>)</strong> — language, hero title typography (Mr Dafoe / Pricedown), FM tuning static, analog grain, and local library folder.</sub>
    </td>
  </tr>
</table>

---

## Download & Install

1. Download **`Leonida-FM-1.0.0.dmg`** from [GitHub Releases](https://github.com/KAI777THEBEGINNER/leonida-fm/releases/latest).
2. Open the disk image and drag **`Leonida FM.app`** into **Applications**.
3. Because this community build uses ad-hoc code signing (`-`), clear the macOS quarantine attribute once if Gatekeeper warns about an unverified developer:
   ```bash
   xattr -cr "/Applications/Leonida FM.app"
   ```

**Requirements**: macOS 26+ (Tahoe or later), Apple Silicon (`arm64`).

---

## Offline Radio Library Setup

> **Important:** No game audio files, station logos, or loadscreens are included in this repository or `.dmg`. You must provide your own offline library directory.

By default, Leonida FM looks in `~/Music/Leonida FM`, or you can select any folder from **Settings (`⌘,`) → Library → Choose Radio Library Folder…**.

Expected directory layout:

```text
<Radio Library Folder>/
├── Flash FM.m4a
├── Emotion 98.3.m4a
├── ... (24 canonical .m4a station files)
└── metadata/
    ├── manifest.json          # Station metadata, skip ranges, tracks, loadscreens
    ├── logos/                 # Station logos (256x256 PNG)
    │   └── flash-fm.png
    └── loadscreens/           # Loadscreen backdrop stills (.webp)
        └── 01.webp
```

If you have your local `.m4a` station files prepared, you can generate `metadata/manifest.json`, normalized PNG logos, and `.webp` loadscreens using [`scripts/sync_metadata.py`](scripts/sync_metadata.py) (requires Python 3, `Pillow`, `rsvg-convert`, and `ffprobe`):

```bash
python3 scripts/sync_metadata.py \
  --fetch \
  --upstream-dir /tmp/gta-radio-upstream \
  --library-dir "/path/to/your/radio-library"
```

*(Omit `--fetch` and point `--upstream-dir` at an existing local clone of `ShrikarT/gta-radio-player` if running offline.)*

---

## Build from Source

Prerequisites: Xcode 26+ on macOS 26+, Swift 6, and [`xcodegen`](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`).

```bash
# Run SwiftPM core tests
swift test --package-path Packages/GTAVIRadioCore

# Generate GTAVIRadio.xcodeproj and build build/Leonida FM.app (Release)
bash scripts/build_app.sh

# Package compressed DMG -> build/Leonida-FM-1.0.0.dmg
bash scripts/package_dmg.sh 1.0.0
```

---

## Credits & Disclaimer

- **Upstream Inspiration & Metadata**: Live-clock math parity, station host mappings, tracklists, and metadata schemas are based on **[ShrikarT/gta-radio-player](https://github.com/ShrikarT/gta-radio-player)** ([gtamusic.fun](https://gtamusic.fun/)).
- **Fonts**:
  - **Mr Dafoe** (`App/macOS/Resources/Fonts/MrDafoe-Regular.ttf`) is bundled under the [SIL Open Font License 1.1](App/macOS/Resources/Fonts/MrDafoe-OFL.txt).
  - **Pricedown** is **not** bundled due to its desktop-only license; Leonida FM automatically detects it if you install it locally.
- **Fan Project Disclaimer**: Leonida FM is an independent, non-commercial fan project and is not affiliated with, endorsed by, or associated with Rockstar Games or Take-Two Interactive. No copyrighted audio files, logos, or game artwork are redistributed in this repository or its releases; supply audio files only from games you own. The [MIT License](LICENSE) covers the source code in this repository only.

---

<a id="中文说明"></a>

## 简体中文说明

**Leonida FM** 是一款纯本地、离线优先的原生 macOS 26+ Liquid Glass《GTA VI》电台播放器：

- **核心体验**：基于 `AVPlayer` 与 `AVAudioEngine` 离线播放本地 `.m4a` 电台档案，覆盖 24 个电台（22 个音乐台 + 2 个谈话台）；与实时广播时钟同步（支持 skip 片段跳过、不支持手动拖拽进度）；切台与开始播放自带调频白噪与可选模拟噪点，暂停时仅平滑淡出并冻结为暗色黑白背景。
- **原生设计**：采用 macOS 26+ 原生 Liquid Glass 质感、连续高斯模糊顶栏与 `< 600pt` 单断点响应式布局；支持英文 / 简体中文界面、24 个电台中文译名、主打 / A–Z（含中文拼音）排序与收藏筛选；内置开源 **Mr Dafoe**（OFL 1.1）标题字体并支持自动识别本机 **Pricedown** 字体。
- **安装使用**：从 [GitHub Releases](https://github.com/KAI777THEBEGINNER/leonida-fm/releases/latest) 下载 **`Leonida-FM-1.0.0.dmg`**，将 **`Leonida FM.app`** 拖入「应用程序」；如遇自签名拦截提示，在终端执行一次：
  ```bash
  xattr -cr "/Applications/Leonida FM.app"
  ```
- **本地曲库**：仓库与 `.dmg` 均**不包含**任何游戏音频、台标或背景图。默认读取 `~/Music/Leonida FM`，也可在「设置 (`⌘,`) → 曲库 → 选择电台目录…」指定任意包含 `.m4a` 与 `metadata/`（`manifest.json`、`logos/*.png`、`loadscreens/*.webp`）的目录。
- **致谢与免责声明**：直播时钟算法、歌单与站点元数据结构致谢 **[ShrikarT/gta-radio-player](https://github.com/ShrikarT/gta-radio-player)**（[gtamusic.fun](https://gtamusic.fun/)）。本项目为非商业粉丝向开源项目，与 Rockstar Games 或 Take-Two Interactive 无关；MIT 协议仅适用于本仓库源代码，请仅使用合法持有的本地媒体文件。
