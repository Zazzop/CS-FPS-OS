<p align="center">
  <img src="https://cdn.simpleicons.org/counterstrike/FFB400" width="88" alt="Counter-Strike icon">
</p>

<p align="center">
  <img src="assets/banner.svg" alt="CS-FPS-OS">
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Counter--Strike%202-only-FFB400?logo=counterstrike&logoColor=white&style=for-the-badge" alt="CS2">
  <img src="https://img.shields.io/badge/FACEIT%20AC-safe-FF5500?logo=faceit&logoColor=white&style=for-the-badge" alt="FACEIT AC safe">
  <img src="https://img.shields.io/badge/Windows-11-0078D4?style=for-the-badge" alt="Windows 11">
  <a href="https://github.com/Zazzop/CS-FPS-OS/actions/workflows/ci.yml"><img src="https://img.shields.io/github/actions/workflow/status/Zazzop/CS-FPS-OS/ci.yml?branch=main&label=safety%20tests&style=for-the-badge" alt="CI"></a>
  <img src="https://img.shields.io/badge/license-MIT-39FF88?style=for-the-badge" alt="MIT">
</p>

<p align="center"><b>English</b> · <a href="README.tr.md">Türkçe</a></p>


<p align="center">Turns Windows 11 into a machine that does one job: <b>CS2 + Steam + FACEIT</b>.</p>

<p align="center"><img src="assets/results.svg" alt="Clean Windows 11 against CS-FPS-OS: processes 118-123 to 81-87, svchost 66 to 33, RAM 2.2 to 1.8 GB"></p>

## ✨ What gets better

| | |
|:---:|---|
| 📉 | **About 35 fewer processes** at idle |
| 🧠 | **Less RAM in use** |
| 🧹 | **Bloatware gone**: Copilot, Widgets, Teams, OneDrive, Candy Crush and more |
| 🔕 | **No pop-ups over the game**: ads, tips, Game Bar, Sticky Keys |
| 🕵️ | **Less telemetry** from Windows and PC makers |
| 🛡️ | **FACEIT stays happy**: Secure Boot, TPM, VBS, Defender and Windows Update are not touched |

> It does not promise more FPS: we found no test that proves it for these settings.

## ⚡ Install

PowerShell, **as administrator**:

```powershell
$v='v1.5.0'; $sha='BC868BBF3F8882E4AE053F064F5651DE710C5495AB4DAE66DDB484A20A0FDFEF'; $z="$env:TEMP\CS-FPS-OS-$v.zip"; $d="$env:TEMP\CS-FPS-OS-$v"
iwr "https://github.com/Zazzop/CS-FPS-OS/releases/download/$v/CS-FPS-OS-$v.zip" -OutFile $z -UseBasicParsing
if ((Get-FileHash $z -Algorithm SHA256).Hash -ne $sha) { Remove-Item $z; throw 'SHA-256 mismatch: download not trusted' }
Expand-Archive $z $d -Force; powershell -ExecutionPolicy Bypass -File "$d\CS-FPS-OS.ps1"
```

## 🎮 Use

| | |
|:---:|---|
| **1** | Choose `[1] Apply`. Type `P` to see the list first, `YES` to apply |
| **2** | **Restart** the PC |
| **3** | Changed your mind? `[2] Revert` puts the settings back |

> [!WARNING]
> **Removed apps do not come back with Revert**, and notes, mail accounts or recordings kept only in them can be lost. Save them first.
>
> **These stop working until you Revert:** 🔍 Windows Search (typing in Start) · 🖨️ printing · 💻 virtual machines, WSL, Docker · 🌙 Night light · 📋 `Win+V` history · 📱 Phone Link · 🖥️ Remote Desktop and file sharing
>
> **Versions after v1.5.0 also switch the UAC prompt off:** programs get administrator rights without asking you, malware included. Revert brings it back.

## 📚 More

[Every setting and script](docs/DETAILS.md) · [Changelog](CHANGELOG.md) · [Security](SECURITY.md)

<sub>Not affiliated with Valve or FACEIT. Use at your own risk.</sub>
