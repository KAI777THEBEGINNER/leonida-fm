<div align="center">

<img src="docs/app-icon.png" width="128" height="128" alt="Leonida FM App Icon" />

<h1>Leonida FM</h1>

<p><strong>Offline-first native macOS 26+ &amp; iOS 26+ Liquid Glass player for GTA VI radio stations.</strong></p>

<p>
  <img src="https://img.shields.io/badge/macOS-26%2B%20Tahoe-111111?style=flat-square&logo=apple&logoColor=white" alt="macOS 26+ Tahoe" />
  <img src="https://img.shields.io/badge/iOS-26%2B-111111?style=flat-square&logo=apple&logoColor=white" alt="iOS 26+" />
  <img src="https://img.shields.io/badge/Arch-Apple%20Silicon-222222?style=flat-square" alt="Apple Silicon" />
  <img src="https://img.shields.io/badge/Swift-6.0-F05138?style=flat-square&logo=swift&logoColor=white" alt="Swift 6" />
  <a href="https://github.com/KAI777THEBEGINNER/leonida-fm/releases/latest">
    <img src="https://img.shields.io/badge/Release-v1.2.0-FF2D78?style=flat-square" alt="Release v1.2.0" />
  </a>
  <a href="LICENSE">
    <img src="https://img.shields.io/badge/License-MIT-blue?style=flat-square" alt="MIT License" />
  </a>
</p>

<p>
  <a href="https://github.com/KAI777THEBEGINNER/leonida-fm/releases/latest"><strong>Download Latest Release</strong></a> ·
  <a href="#interface">Interface</a> ·
  <a href="#audio-sources">Library Setup</a> ·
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
      <strong>Offline-First with Bundled Metadata</strong><br />
      All 24 stations, 24 logos, 39 loadscreens, and every tracklist ship inside the app — a fresh install is never an empty shell. Local <code>.m4a</code> archives always win; an optional HTTPS mirror can stream the rest.
    </td>
    <td width="50%" valign="top">
      <strong>Native macOS 26+ &amp; iOS 26+ Liquid Glass UI</strong><br />
      Built with <code>.glassEffect</code>, <code>GlassEffectContainer</code>, continuous top toolbar blur, soft bottom scroll-edge depth, a unified <code>&lt; 600pt</code> macOS breakpoint, and an animated vector icon launch splash across both platforms.
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <strong>iOS 26+ Companion App</strong><br />
      Frameless square station grid with title-row stars, zero-crop portrait loadscreens with seamless 3×3 mirrored Gaussian blur fill, AirPlay / Bluetooth route picker, and lock-screen Now Playing.
    </td>
    <td width="50%" valign="top">
      <strong>24-Station Live Broadcast Clock</strong><br />
      All 22 music + 2 talk stations advance together modulo each station's playable duration with skip-range support and zero manual track scrubbing.
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <strong>Real-Time FM Static &amp; Analog Grain</strong><br />
      Synthesizes stereo pink-noise FM static on play and station switches, optional vinyl-style grain (<code>AVAudioSourceNode</code>), smooth pause fade-out, and a frozen dark monochrome backdrop when paused.
    </td>
    <td width="50%" valign="top">
      <strong>Bilingual EN / 简体中文</strong><br />
      Supports <code>System</code>, <code>English</code>, and <code>简体中文</code> UI modes, localized Chinese names for all 24 stations, Pinyin <code>A–Z</code> &amp; <code>Featured</code> sorting, and <code>All</code> / <code>Liked</code> filtering.
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <strong>Authentic Display Typography</strong><br />
      Bundles open-source <strong>Mr Dafoe</strong> (SIL OFL 1.1) and automatically detects locally installed <strong>Pricedown</strong> (with runtime <code>.ttf</code> / <code>.otf</code> import into <code>Documents/Fonts</code> on iOS).
    </td>
    <td width="50%" valign="top">
      <strong>Shared Swift 6 Core Package</strong><br />
      <code>GTAVIRadioCore</code> powers both macOS and iOS with unified live-clock math, <code>AVAudioEngine</code> static/grain synthesis, library discovery, and remote byte-range playback.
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

1. Download **`Leonida-FM-1.2.0.dmg`** from [GitHub Releases](https://github.com/KAI777THEBEGINNER/leonida-fm/releases/latest).
2. Open the disk image and drag **`Leonida FM.app`** into **Applications**.
3. Because this community build uses ad-hoc code signing (`-`), clear the macOS quarantine attribute once if Gatekeeper warns about an unverified developer:
   ```bash
   xattr -cr "/Applications/Leonida FM.app"
   ```

**Requirements**: macOS 26+ (Tahoe or later), Apple Silicon (`arm64`).

---

## Audio Sources

> **Bundled out of the box:** station metadata, all **24 station logos**, all **39 loadscreens**, and every tracklist ship inside the app (`Leonida FM.app/Contents/Resources/BundledMetadata`). A fresh install immediately shows the full station grid, artwork, and now-playing tracklists — no empty shell, no first-run download.
>
> **Not bundled:** the copyrighted `.m4a` audio. Supply it yourself through one of the two modes below.

Open **Settings (`⌘,`) → Library** to switch modes. The **Audio Source** row always tells you what the app is currently playing from.

### 1. Local Offline Folder (default)

The default path is `~/Music/Leonida FM`, or pick any folder with **Choose Folder…** in Settings.

```text
<Radio Library Folder>/
├── Flash FM.m4a
├── Emotion 98.3.m4a
├── ... (24 canonical .m4a station files)
└── metadata/                  # optional — bundled metadata is used when absent
    ├── manifest.json          # Station metadata, skip ranges, tracks, loadscreens
    ├── logos/                 # Station logos (256x256 PNG)
    │   └── flash-fm.png
    └── loadscreens/           # Loadscreen backdrop stills (.webp)
        └── 01.webp
```

A `metadata/manifest.json` inside the library folder overrides the bundled copy, which is handy for custom tracklists or skip ranges. **Local `.m4a` files always take priority** over a configured remote URL, so a station you keep offline never hits the network.

### 2. Remote Audio URL

Serve the same 24 filenames from any static HTTP(S) host that supports byte-range requests — Cloudflare R2, S3, nginx, or a LAN server:

```text
https://cdn.example.com/radio/Flash FM.m4a
https://cdn.example.com/radio/Emotion 98.3.m4a
```

Paste the folder root (`https://cdn.example.com/radio`) into **Settings → Library → Remote Audio URL**, then press **Apply** (or Return). Leonida FM percent-encodes spaces for you, accepts only `http://` / `https://`, and falls back to local files per station, so you can stream most stations while keeping a few offline. `NSAllowsLocalNetworking` is enabled for LAN servers.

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

# Package compressed DMG -> build/Leonida-FM-1.2.0.dmg
bash scripts/package_dmg.sh 1.2.0

# Build Leonida FM for iOS 26+ Simulator / signed iPhone / install / sync .m4a library
bash scripts/build_ios.sh --simulator
bash scripts/build_ios.sh --device
bash scripts/build_ios.sh --install <UDID>
bash scripts/build_ios.sh --sync-library <UDID>
```

---

## Credits & Disclaimer

- **Upstream Inspiration & Metadata**: Live-clock math parity, station host mappings, tracklists, and metadata schemas are based on **[ShrikarT/gta-radio-player](https://github.com/ShrikarT/gta-radio-player)** ([gtamusic.fun](https://gtamusic.fun/)).
- **Fonts**:
  - **Mr Dafoe** (`App/macOS/Resources/Fonts/MrDafoe-Regular.ttf`) is bundled under the [SIL Open Font License 1.1](App/macOS/Resources/Fonts/MrDafoe-OFL.txt).
  - **Pricedown** is **not** bundled due to its desktop-only license; Leonida FM automatically detects it if you install it locally.
- **Fan Project Disclaimer**: Leonida FM is an independent, non-commercial fan project and is not affiliated with, endorsed by, or associated with Rockstar Games or Take-Two Interactive. No copyrighted game audio files are redistributed in this repository or its releases. The bundled station metadata, logos, and loadscreens are included only to identify stations and remain the property of their respective owners. Supply `.m4a` audio only from games you own. The [MIT License](LICENSE) covers the source code in this repository only.

---

<a id="中文说明"></a>

## 简体中文说明

**Leonida FM** 是一款原生 **macOS 26+ & iOS 26+ Liquid Glass** 的《GTA VI》电台播放器，离线优先，也支持远程串流：

- **核心体验**：基于 `AVPlayer` 与 `AVAudioEngine` 离线播放本地 `.m4a` 电台档案，覆盖 24 个电台（22 个音乐台 + 2 个谈话台）；与实时广播时钟同步（支持 skip 片段跳过、不支持手动拖拽进度）；切台与开始播放自带调频白噪与可选模拟噪点，暂停时仅平滑淡出并冻结为暗色黑白背景。
- **双端原生设计**：双端共用图标同款蓝粉渐变 + 摇曳棕榈剪影 + 弹簧弹出收音机 SVG 开屏动画；macOS 采用持续高斯模糊顶栏与 `< 600pt` 单断点响应式布局；iOS 采用无框方形专辑卡片 + 标题行右对齐星标、竖屏零裁切 3×3 镜像高斯模糊背景延展与 AirPlay 选路；支持英文 / 简体中文界面、24 个电台中文译名、主打 / A–Z（含中文拼音）排序与收藏筛选；内置开源 **Mr Dafoe**（OFL 1.1）标题字体，并支持 macOS 自动检测本机 / iOS 运行时导入 `.ttf`/`.otf`（`Pricedown`）字体。
- **开箱即用**：电台元数据、**24 个台标**、**39 张背景图**与全部节目单已随 App 内置（`BundledMetadata`），首次安装就能看到完整电台墙、封面与实时节目单，不是空壳；仅 `.m4a` 音频因版权需自行提供。
- **音频来源（设置 `⌘,` / iOS 设置 → 音频目录）**：
  1. **本地目录（默认）**：macOS 默认读取 `~/Music/Leonida FM`（iOS 读取 App 容器 `Documents/` 并自动适配重装后的容器路径轮换），也可用「更换目录…」指定任意文件夹。本地 `.m4a` 始终优先于远程地址；目录内若有 `metadata/manifest.json` 会覆盖内置元数据。
  2. **远程音频地址**：把 24 个同名 `.m4a` 放在支持断点续传的静态 HTTP(S) 服务器（Cloudflare R2、S3、局域网 nginx 等），在设置里填入目录根地址（如 `https://cdn.example.com/radio`）并点「应用」。App 会自动对空格做百分号编码，只接受 `http://` / `https://`，并按电台逐个回退到本地文件。
- **安装使用**：macOS 从 [GitHub Releases](https://github.com/KAI777THEBEGINNER/leonida-fm/releases/latest) 下载 **`Leonida-FM-1.2.0.dmg`**，将 **`Leonida FM.app`** 拖入「应用程序」（iOS 可使用 `bash scripts/build_ios.sh --install <UDID>` 真机部署）；如遇自签名拦截提示，在终端执行一次：
  ```bash
  xattr -cr "/Applications/Leonida FM.app"
  ```
- **致谢与免责声明**：直播时钟算法、歌单与站点元数据结构致谢 **[ShrikarT/gta-radio-player](https://github.com/ShrikarT/gta-radio-player)**（[gtamusic.fun](https://gtamusic.fun/)）。本项目为非商业粉丝向开源项目，与 Rockstar Games 或 Take-Two Interactive 无关；MIT 协议仅适用于本仓库源代码。仓库与 `.dmg` 均**不包含**任何游戏音频文件，内置台标与背景图仅用于标识电台，版权归各自权利人所有；请仅使用合法持有的本地媒体文件或自行架设的镜像。
