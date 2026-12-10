<div align="center">

<img src="docs/app-icon.png" width="112" height="112" alt="Leonida FM App Icon" />

<h1>Leonida FM</h1>

<p><strong>Native macOS 26+ &amp; iOS 26+ Liquid Glass radio player for GTA VI stations.</strong></p>

<p>
  <img src="https://img.shields.io/badge/macOS-26%2B-111111?style=flat-square&logo=apple&logoColor=white" alt="macOS 26+" />
  <img src="https://img.shields.io/badge/iOS-26%2B-111111?style=flat-square&logo=apple&logoColor=white" alt="iOS 26+" />
  <img src="https://img.shields.io/badge/Swift-6.0-F05138?style=flat-square&logo=swift&logoColor=white" alt="Swift 6" />
  <a href="https://github.com/KAI777THEBEGINNER/leonida-fm/releases/latest">
    <img src="https://img.shields.io/badge/Release-v1.2.2-FF2D78?style=flat-square" alt="Release v1.2.2" />
  </a>
  <a href="LICENSE">
    <img src="https://img.shields.io/badge/License-MIT-blue?style=flat-square" alt="MIT License" />
  </a>
</p>

<p>
  <a href="https://github.com/KAI777THEBEGINNER/leonida-fm/releases/latest"><strong>Download</strong></a> ·
  <a href="#screenshots">Screenshots</a> ·
  <a href="#build">Build</a> ·
  <a href="#简体中文">中文</a>
</p>

<img src="docs/screenshots/wide-pricedown.png" alt="Leonida FM on macOS playing Flash FM" />

</div>

---

## Screenshots

<table>
  <tr>
    <td width="33%" align="center" valign="top">
      <img src="docs/screenshots/wide-paused-mrdafoe.png" alt="macOS Paused" />
      <br />
      <sub>Paused · Mr Dafoe</sub>
    </td>
    <td width="33%" align="center" valign="top">
      <img src="docs/screenshots/compact-tracklist.png" alt="macOS Compact & Tracklist" />
      <br />
      <sub>Compact &amp; Tracklist</sub>
    </td>
    <td width="33%" align="center" valign="top">
      <img src="docs/screenshots/settings.png" alt="macOS Settings" />
      <br />
      <sub>macOS Settings</sub>
    </td>
  </tr>
</table>

<table>
  <tr>
    <td width="25%" align="center" valign="top">
      <img src="docs/screenshots/ios-home.jpg" alt="iOS Home & Pricedown Hero" />
      <br />
      <sub>iOS Home</sub>
    </td>
    <td width="25%" align="center" valign="top">
      <img src="docs/screenshots/ios-tracklist.jpg" alt="iOS Tracklist Sheet" />
      <br />
      <sub>iOS Tracklist</sub>
    </td>
    <td width="25%" align="center" valign="top">
      <img src="docs/screenshots/ios-settings.jpg" alt="iOS Settings & Offline Library" />
      <br />
      <sub>iOS Settings</sub>
    </td>
    <td width="25%" align="center" valign="top">
      <img src="docs/screenshots/ios-empty.jpg" alt="iOS Empty-State Onboarding" />
      <br />
      <sub>iOS Empty State</sub>
    </td>
  </tr>
</table>

## Features

- **24 Stations & Live Broadcast Clock**: 22 music + 2 talk stations advancing together with skip-range support and real-time tracklists.
- **Native Liquid Glass UI**: Built for macOS 26+ and iOS 26+ with adaptive blur, launch splash, AirPlay picker, and lock-screen controls.
- **FM Static & Vinyl Grain**: Real-time stereo static on tune/play, smooth pause fade-out, and frozen monochrome loadscreen backdrop.
- **Bilingual & Authentic Fonts**: English / 简体中文 UI with Chinese station names, bundled **Mr Dafoe** (SIL OFL 1.1), and automatic **Pricedown** font setup.
- **Offline-First**: Logos, loadscreens, and tracklists ship in the app; supply `.m4a` files locally or download/stream inside Settings.

## Install

- **macOS (`Leonida-FM-1.2.2.dmg`)**: Download from [Releases](https://github.com/KAI777THEBEGINNER/leonida-fm/releases/latest), drag **Leonida FM.app** to **Applications**, and run `xattr -cr "/Applications/Leonida FM.app"` once if Gatekeeper warns.
- **iOS (`Leonida-FM-1.2.2-iOS-unsigned.ipa`)**: Unsigned IPA — sideload via **AltStore**, **SideStore**, **TrollStore**, or **Sideloadly**.
- **Audio**: Copyrighted `.m4a` files are not bundled. Open **Settings → Library** to download stations selectively to device, import local `.m4a` files, or set a custom HTTP Range URL.

## Build

```bash
swift test --package-path Packages/GTAVIRadioCore
bash scripts/build_app.sh
bash scripts/package_dmg.sh 1.2.2
bash scripts/package_ipa.sh 1.2.2
```

## Credits & License

- Clock math and station metadata based on [ShrikarT/gta-radio-player](https://github.com/ShrikarT/gta-radio-player) ([gtamusic.fun](https://gtamusic.fun/)); bundles [Mr Dafoe](App/macOS/Resources/Fonts/MrDafoe-OFL.txt) (SIL OFL 1.1).
- Non-commercial fan project with zero game audio bundled; source code is [MIT](LICENSE) licensed.

## 简体中文

- **双端安装**：在 [Releases](https://github.com/KAI777THEBEGINNER/leonida-fm/releases/latest) 下载 `Leonida-FM-1.2.2.dmg`（macOS 26+，若提示拦截执行一次 `xattr -cr "/Applications/Leonida FM.app"`）或 `Leonida-FM-1.2.2-iOS-unsigned.ipa`（iOS 26+，使用 AltStore / SideStore / TrollStore / Sideloadly 自签安装）。
- **音频获取**：仓库与安装包不含版权 `.m4a` 音频；打开 **设置 → 电台目录** 即可勾选下载电台到本机、从「文件」导入本地 `.m4a`，或填写自建 HTTP Range 镜像地址。
- **体验特性**：24 个电台实时广播时钟、macOS / iOS 原生 Liquid Glass 界面、调频白噪与模拟噪点、暂停渐暗黑白背景、中英双语及首启自动配置 **Pricedown** 字体。
- **声明**：基于 [ShrikarT/gta-radio-player](https://github.com/ShrikarT/gta-radio-player) 元数据构建的非商业粉丝项目，源代码采用 MIT 协议。
