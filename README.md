# VC Radio

**Offline-first native macOS 26+ Liquid Glass player for GTA VI radio stations.**

[Download Latest Release](https://github.com/KAI777THEBEGINNER/vc-radio/releases/latest) · [License (MIT)](LICENSE) · [简体中文说明](#中文说明)

![VC Radio wide layout playing Flash FM with Pricedown hero title and live loadscreen backdrop](docs/screenshots/wide-pricedown.png)

## Highlights

- **Pure Local & Offline-First**: Plays directly from local `.m4a` station archives and an offline JSON/image library using `AVPlayer` and `AVAudioEngine` — zero network requests at runtime.
- **Native macOS 26+ Liquid Glass UI**: Built for macOS 26+ Tahoe with `.glassEffect`, `GlassEffectContainer`, smooth continuous top toolbar blur, soft bottom scroll-edge depth, floating bottom control capsule, and a single `< 600pt` responsive breakpoint synced with Hero title centering.
- **Shared Live-Radio Clock**: All 24 stations (22 music + 2 talk) advance on a shared broadcast clock modulo each station's playable duration with skip-range support and zero manual track scrubbing — tuning in feels like flipping through live FM broadcasts.
- **Real-Time FM Static & Analog Grain**: Synthesizes stereo pink-noise FM tuning static on play and station switches, optional subtle/rich analog vinyl-style grain (`AVAudioSourceNode`), smooth cosine fade-out on pause (no static burst when pausing), and a frozen dark monochrome backdrop while paused.
- **Bilingual UI (English / 简体中文)**: Supports `System`, `English`, and `简体中文` interface modes, including localized Chinese station names for all 24 stations and Pinyin A–Z sorting in Chinese alongside `Featured` (`主打-普通`) ordering and `All` / `Liked` filtering.
- **Typography & System Integration**: Bundles open-source **Mr Dafoe** (SIL OFL 1.1) and automatically detects user-installed **Pricedown** on macOS for authentic classic GTA hero titles, plus Control Center / Now Playing and media-key support.

![VC Radio paused state showing frozen dark monochrome backdrop and Mr Dafoe 80s script title](docs/screenshots/wide-paused-mrdafoe.png)

<table>
  <tr>
    <td width="50%" align="center" valign="top">
      <img src="docs/screenshots/compact-tracklist.png" alt="Compact layout under 600pt with open Liquid Glass tracklist popover" />
      <br />
      <sub><strong>Compact Layout (&lt; 600pt) &amp; Tracklist Popover</strong> — centered hero, live-animated waveform indicator, and <code>Title - Artist</code> track rows.</sub>
    </td>
    <td width="50%" align="center" valign="top">
      <img src="docs/screenshots/settings.png" alt="VC Radio native macOS 26+ Settings window" />
      <br />
      <sub><strong>Native macOS Settings (<code>⌘,</code>)</strong> — language, hero title typography (Mr Dafoe / Pricedown), FM tuning static, analog grain, and local library folder.</sub>
    </td>
  </tr>
</table>

---

## Download & Install

1. Download **`VC-Radio-1.0.0.dmg`** from [GitHub Releases](https://github.com/KAI777THEBEGINNER/vc-radio/releases/latest).
2. Open the disk image and drag **`VC Radio.app`** into **Applications**.
3. Because this community build uses ad-hoc code signing (`-`), clear the macOS quarantine attribute before launching if Gatekeeper warns about an unverified developer:
   ```bash
   xattr -cr "/Applications/VC Radio.app"
   ```

**Requirements**: macOS 26+ (Tahoe or later), Apple Silicon (`arm64`).

---

## Offline Radio Library Setup

> **Important:** No game audio files, station logos, or loadscreens are included in this repository or `.dmg`. You must provide your own offline library directory.

By default, VC Radio looks in `~/Music/VC Radio`, or you can select any folder from **Settings (`⌘,`) → Library → Choose Radio Library Folder…**.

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

If you have your local `.m4a` station files prepared, you can generate `metadata/manifest.json`, normalized PNG logos, and `.webp` loadscreens from a clone of the upstream metadata repo using [`scripts/sync_metadata.py`](scripts/sync_metadata.py) (requires Python 3, `Pillow`, `rsvg-convert`, and `ffprobe`):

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

# Generate GTAVIRadio.xcodeproj and build build/VC Radio.app (Release)
bash scripts/build_app.sh

# Package compressed DMG -> build/VC-Radio-1.0.0.dmg
bash scripts/package_dmg.sh 1.0.0
```

---

## Credits & Disclaimer

- **Upstream Inspiration & Metadata**: Live-clock math parity, station host mappings, tracklists, and metadata schemas are based on **[ShrikarT/gta-radio-player](https://github.com/ShrikarT/gta-radio-player)** ([gtamusic.fun](https://gtamusic.fun/)).
- **Fonts**:
  - **Mr Dafoe** (`App/macOS/Resources/Fonts/MrDafoe-Regular.ttf`) is bundled under the [SIL Open Font License 1.1](App/macOS/Resources/Fonts/MrDafoe-OFL.txt).
  - **Pricedown** is **not** bundled due to its desktop-only license; VC Radio automatically detects it if you install it locally.
- **Fan Project Disclaimer**: VC Radio is an independent, non-commercial fan project and is not affiliated with, endorsed by, or associated with Rockstar Games or Take-Two Interactive. No copyrighted audio files, logos, or game artwork are redistributed in this repository or its releases; supply audio files only from games you own. The [MIT License](LICENSE) covers the source code in this repository only.

---

<a id="中文说明"></a>

## 简体中文说明

**VC Radio** 是一款纯本地、离线优先的原生 macOS 26+ Liquid Glass《GTA VI》电台播放器：

- **核心体验**：基于 `AVPlayer` 与 `AVAudioEngine` 离线播放本地 `.m4a` 电台档案，覆盖 24 个电台（22 个音乐台 + 2 个谈话台）；与实时广播时钟同步（支持 skip 片段跳过、不支持手动拖拽进度）；切台与开始播放自带调频白噪与可选模拟噪点，暂停时仅平滑淡出并冻结为暗色黑白背景。
- **原生设计**：采用 macOS 26+ 原生 Liquid Glass 质感、连续高斯模糊顶栏与 `< 600pt` 单断点响应式布局；支持英文 / 简体中文界面、24 个电台中文译名、主打 / A–Z（含中文拼音）排序与收藏筛选；内置开源 **Mr Dafoe**（OFL 1.1）标题字体并支持自动识别本机 **Pricedown** 字体。
- **安装使用**：从 [GitHub Releases](https://github.com/KAI777THEBEGINNER/vc-radio/releases/latest) 下载 **`VC-Radio-1.0.0.dmg`**，将 **`VC Radio.app`** 拖入「应用程序」；如遇自签名拦截提示，在终端执行一次：
  ```bash
  xattr -cr "/Applications/VC Radio.app"
  ```
- **本地曲库**：仓库与 `.dmg` 均**不包含**任何游戏音频、台标或背景图。默认读取 `~/Music/VC Radio`，也可在「设置 (`⌘,`) → 曲库 → 选择电台目录…」指定任意包含 `.m4a` 与 `metadata/`（`manifest.json`、`logos/*.png`、`loadscreens/*.webp`）的目录。
- **致谢与免责声明**：直播时钟算法、歌单与站点元数据结构致谢 **[ShrikarT/gta-radio-player](https://github.com/ShrikarT/gta-radio-player)**（[gtamusic.fun](https://gtamusic.fun/)）。本项目为非商业粉丝向开源项目，与 Rockstar Games 或 Take-Two Interactive 无关；MIT 协议仅适用于本仓库源代码，请仅使用合法持有的本地媒体文件。
