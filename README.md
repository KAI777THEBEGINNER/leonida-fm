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
    <img src="https://img.shields.io/badge/Release-v1.2.1-FF2D78?style=flat-square" alt="Release v1.2.1" />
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

1. Download **`Leonida-FM-1.2.1.dmg`** from [GitHub Releases](https://github.com/KAI777THEBEGINNER/leonida-fm/releases/latest).
2. Open the disk image and drag **`Leonida FM.app`** into **Applications**.
3. Because this community build uses ad-hoc code signing (`-`), clear the macOS quarantine attribute once if Gatekeeper warns about an unverified developer:
   ```bash
   xattr -cr "/Applications/Leonida FM.app"
   ```

**Requirements**: macOS 26+ (Tahoe or later), Apple Silicon (`arm64`).

---

<a id="audio-sources"></a>

## Audio Sources

> **Bundled out of the box:** station metadata, all **24 station logos**, all **39 loadscreens**, and every tracklist ship inside the app (`BundledMetadata`). A fresh install immediately shows the full station grid, artwork, and now-playing tracklists — no empty shell, no first-run download.
>
> **Not bundled:** the copyrighted `.m4a` station recordings (~3.76 GB total). Supply your own recordings using any of the 3 paths below.

Open **Settings (`⌘,` on Mac / Gear button on iOS) → Library**. The **Audio Source** row tells you whether playback is using local files, your remote URL, or bundled metadata only. You can also copy all 24 expected filenames in one click directly inside Settings (**Copy 24 Filenames**).

### Path 1: Local Offline Folder (easiest on Mac or USB-synced iPhone)

- **macOS**: Click **Open Folder** in Settings (`⌘,` → Library) to automatically create and open `~/Music/Leonida FM` in Finder, or click **Choose Folder…** to pick any existing library folder.
- **iOS**: Copy the 24 `.m4a` files (or a single subfolder containing them) into **Files → On My iPhone → Leonida FM** (`Documents/`), or choose any folder in **Settings → Library → Choose Radio Library Folder…**.
- **Accepted filenames**: Both canonical display names (`Flash FM.m4a`) and upstream slug names (`flash-fm.m4a`, such as an existing `gta-vi/` folder from [`ShrikarT/gta-radio-player`](https://github.com/ShrikarT/gta-radio-player#where-to-put-the-audio-files) / [`gtamusic.fun`](https://gtamusic.fun/gta-6-radio-stations/)) are discovered automatically — including inside one level of subfolder.

```text
<Radio Library Folder>/
├── Flash FM.m4a                 # or flash-fm.m4a (also works inside 1 subfolder, e.g. gta-vi/)
├── Emotion 98.3.m4a             # or emotion-98-3.m4a
├── ... (24 station .m4a files)
└── metadata/                    # optional — bundled metadata is used when absent
    ├── manifest.json            # Custom station metadata, skip ranges, tracks, loadscreens
    ├── logos/*.png
    └── loadscreens/*.webp
```

> **Local `.m4a` files always win:** even if a Remote Audio URL is set, any station present locally plays offline without touching the network.

### Path 2: Same-LAN Sharing (Zero Cloud Account Needed)

Already have the `.m4a` folder on your home Mac or NAS and want a new Mac or iPhone on the same Wi-Fi to stream without copying 3.76 GB? Run any HTTP file server that supports **HTTP `Range` (`206 Partial Content`)** — required by `AVPlayer` for live-clock seeking:

```bash
# Option A: Node.js static server (supports HTTP byte-range requests out of the box)
npx --yes serve -l 8080 ~/Music/"Leonida FM"

# Option B: Caddy file server (macOS / Linux)
caddy file-server --listen :8080 --root ~/Music/"Leonida FM"
```

> **Note:** macOS's built-in `python3 -m http.server` does **not** support `206 Partial Content` byte-range requests and will fail or refuse seeking in `AVPlayer`. Use `serve`, `caddy`, `nginx`, or object storage instead.

Then paste your Mac's LAN address (`http://<mac-lan-ip>:8080`, `NSAllowsLocalNetworking` is already enabled) into **Settings → Library → Remote Audio URL** and click **Apply**.

### Path 3: Cloud Static Bucket (Cloudflare R2 / S3)

For streaming anywhere across multiple devices (Cloudflare R2 includes 10 GB/month free storage with zero egress fees):

1. Create a bucket (e.g. `leonida-radio`) and upload the 24 `.m4a` files to the bucket root using their canonical filenames (`Flash FM.m4a`, `Emotion 98.3.m4a`, etc.).
2. Enable Public Development URL (`https://pub-xxxx.r2.dev`) or attach a custom domain — R2 supports HTTP byte-range requests by default.
3. Open **Settings → Library → Remote Audio URL** on macOS or iOS, paste the root URL (`https://pub-xxxx.r2.dev`), and click **Apply**.
4. Leonida FM percent-encodes spaces (`Flash%20FM.m4a`) automatically and accepts `http://` or `https://`.

<details>
<summary>Full 24-Station Filename Checklist (canonical &amp; local slug alias)</summary>

| # | Station | Canonical Filename (Local &amp; Remote URL) | Accepted Local Slug Alias |
| --- | --- | --- | --- |
| 1 | Flash FM | `Flash FM.m4a` | `flash-fm.m4a` |
| 2 | Cocoteo FM | `Cocoteo FM.m4a` | `cocoteo-fm.m4a` |
| 3 | Dirty South Classics | `Dirty South Classics.m4a` | `dirty-south-classics.m4a` |
| 4 | Back Country Radio | `Back Country Radio.m4a` | `back-country-radio.m4a` |
| 5 | AfroBank FM | `AfroBank FM.m4a` | `afrobank-fm.m4a` |
| 6 | The Chamber 106.6 | `The Chamber 106.6.m4a` | `the-chamber-106-6.m4a` |
| 7 | Vice City FM | `Vice City FM.m4a` | `vice-city-fm.m4a` |
| 8 | V-Rock | `V-Rock.m4a` | `v-rock.m4a` |
| 9 | Emotion 98.3 | `Emotion 98.3.m4a` | `emotion-98-3.m4a` |
| 10 | VCRR | `VCRR.m4a` | `vcrr.m4a` |
| 11 | Honey FM | `Honey FM.m4a` | `honey-fm.m4a` |
| 12 | Stockyard FM | `Stockyard FM.m4a` | `stockyard-fm.m4a` |
| 13 | Worldwide FM | `Worldwide FM.m4a` | `worldwide-fm.m4a` |
| 14 | CircoLoco Records Radio | `CircoLoco Records Radio.m4a` | `circoloco-records-radio.m4a` |
| 15 | Kaleidoscope FM | `Kaleidoscope FM.m4a` | `kaleidoscope-fm.m4a` |
| 16 | Radio La Ola | `Radio La Ola.m4a` | `radio-la-ola.m4a` |
| 17 | Radio On-U | `Radio On-U.m4a` | `radio-on-u.m4a` |
| 18 | Gloriana Blues Radio | `Gloriana Blues Radio.m4a` | `gloriana-blues-radio.m4a` |
| 19 | Leonida Jazz Radio | `Leonida Jazz Radio.m4a` | `leonida-jazz-radio.m4a` |
| 20 | Symphony FM | `Symphony FM.m4a` | `symphony-fm.m4a` |
| 21 | The Vault Radio | `The Vault Radio.m4a` | `the-vault-radio.m4a` |
| 22 | The Sniper of La Perle | `The Sniper of La Perle.m4a` | `the-sniper-of-la-perle.m4a` |
| 23 | WKTT | `WKTT.m4a` | `wktt.m4a` |
| 24 | The Wipe | `The Wipe.m4a` | `the-wipe.m4a` |

*(5 GTA VI podcasts — `Drunk Kings`, `Final Act`, `Fuck, Marry, Murder`, `The Safe Trap`, and `Vice City True Stories` — are excluded by design.)*

</details>

If you have your local `.m4a` station files prepared and want to regenerate custom `metadata/manifest.json`, logos, and loadscreens, run [`scripts/sync_metadata.py`](scripts/sync_metadata.py) (requires Python 3, `Pillow`, `rsvg-convert`, and `ffprobe`):

```bash
python3 scripts/sync_metadata.py \
  --fetch \
  --upstream-dir /tmp/gta-radio-upstream \
  --library-dir "/path/to/your/radio-library"
```

*(Omit `--fetch` and point `--upstream-dir` at an existing local clone of [`ShrikarT/gta-radio-player`](https://github.com/ShrikarT/gta-radio-player) if running offline.)*

---

## Build from Source

Prerequisites: Xcode 26+ on macOS 26+, Swift 6, and [`xcodegen`](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`).

```bash
# Run SwiftPM core tests
swift test --package-path Packages/GTAVIRadioCore

# Generate GTAVIRadio.xcodeproj and build build/Leonida FM.app (Release)
bash scripts/build_app.sh

# Package compressed DMG -> build/Leonida-FM-1.2.1.dmg
bash scripts/package_dmg.sh 1.2.1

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
- **音频来源（设置 `⌘,` / iOS 设置 → 电台目录，支持三种方式）**：
  1. **本地目录（离线优先）**：macOS 在设置点击「打开目录」会自动创建并打开 `~/Music/Leonida FM`（或点「更换目录…」自选）；iOS 把音频放进「文件 → 我的 iPhone → Leonida FM」。本地同时兼容规范名（`Flash FM.m4a`）和上游短横线名（`flash-fm.m4a`，含单层子目录如 `gta-vi/`），且可在设置里一键查看「文件清单」或「复制 24 个文件名」。本地存在的文件始终优先于远程地址。
  2. **同局域网串流（免云账号）**：新电脑 / iPhone 与文件机在同一 Wi-Fi 时，用支持 `HTTP Range (206)` 断点续传的静态服务（如 `npx --yes serve -l 8080 ~/Music/"Leonida FM"` 或 `caddy file-server --listen :8080 --root ~/Music/"Leonida FM"`；注意 `python3 -m http.server` 不支持断点续传会无法定位），在设置填入 `http://<局域网IP>:8080` 并点「应用」。
  3. **静态对象存储（Cloudflare R2 / S3 等）**：把 24 个规范文件名 `.m4a` 上传至 R2 公开桶根目录，在设置填入 `https://pub-xxxx.r2.dev` 并点「应用」即可跨设备串流（详见上方英文 [Audio Sources](#audio-sources) 与完整 24 文件对照表）。
- **安装使用**：macOS 从 [GitHub Releases](https://github.com/KAI777THEBEGINNER/leonida-fm/releases/latest) 下载 **`Leonida-FM-1.2.1.dmg`**，将 **`Leonida FM.app`** 拖入「应用程序」（iOS 可使用 `bash scripts/build_ios.sh --install <UDID>` 真机部署）；如遇自签名拦截提示，在终端执行一次：
  ```bash
  xattr -cr "/Applications/Leonida FM.app"
  ```
- **致谢与免责声明**：直播时钟算法、歌单与站点元数据结构致谢 **[ShrikarT/gta-radio-player](https://github.com/ShrikarT/gta-radio-player)**（[gtamusic.fun](https://gtamusic.fun/)）。本项目为非商业粉丝向开源项目，与 Rockstar Games 或 Take-Two Interactive 无关；MIT 协议仅适用于本仓库源代码。仓库与 `.dmg` 均**不包含**任何游戏音频文件，内置台标与背景图仅用于标识电台，版权归各自权利人所有；请仅使用合法持有的本地媒体文件或自行架设的镜像。
