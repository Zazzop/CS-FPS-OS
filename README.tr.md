<p align="center">
  <img src="https://cdn.simpleicons.org/counterstrike/FFB400" width="88" alt="Counter-Strike ikonu">
</p>

<p align="center">
  <img src="assets/banner.svg" alt="CS-FPS-OS">
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Counter--Strike%202-only-FFB400?logo=counterstrike&logoColor=white&style=for-the-badge" alt="CS2">
  <img src="https://img.shields.io/badge/FACEIT%20AC-uyumlu-FF5500?logo=faceit&logoColor=white&style=for-the-badge" alt="FACEIT AC uyumlu">
  <img src="https://img.shields.io/badge/Windows-11-0078D4?style=for-the-badge" alt="Windows 11">
  <a href="https://github.com/Zazzop/CS-FPS-OS/actions/workflows/ci.yml"><img src="https://img.shields.io/github/actions/workflow/status/Zazzop/CS-FPS-OS/ci.yml?branch=main&label=safety%20tests&style=for-the-badge" alt="CI"></a>
  <img src="https://img.shields.io/badge/lisans-MIT-39FF88?style=for-the-badge" alt="MIT">
</p>

<p align="center"><a href="README.md">English</a> · <b>Türkçe</b></p>


<p align="center">Windows 11'i tek iş yapan bir makineye çevirir: <b>CS2 + Steam + FACEIT</b>.</p>

<p align="center"><img src="assets/results.tr.svg" alt="Temiz Windows 11 ve CS-FPS-OS: işlem 118-123 yerine 81-87, svchost 66 yerine 33, RAM 2,2 yerine 1,8 GB"></p>

## ✨ Ne iyileşiyor

| | |
|:---:|---|
| 📉 | Boşta **yaklaşık 35 işlem daha az** |
| 🧠 | **Daha az RAM** kullanımı |
| 🧹 | **Gereksiz uygulamalar gider**: Copilot, Widgets, Teams, OneDrive, Candy Crush ve diğerleri |
| 🔕 | **Oyunun üstüne pencere açılmaz**: reklam, ipucu, Game Bar, Yapışkan Tuşlar |
| 🕵️ | Windows'tan ve bilgisayar üreticisinden **daha az telemetri** |
| 🛡️ | **FACEIT sorun çıkarmaz**: Secure Boot, TPM, VBS, Defender ve Windows Update'e dokunulmaz |

> Daha fazla FPS vaat etmez: bu ayarlar için bunu kanıtlayan bir test bulamadık.

## ⚡ Kurulum

PowerShell'i **yönetici olarak** aç:

```powershell
$v='v1.5.0'; $sha='BC868BBF3F8882E4AE053F064F5651DE710C5495AB4DAE66DDB484A20A0FDFEF'; $z="$env:TEMP\CS-FPS-OS-$v.zip"; $d="$env:TEMP\CS-FPS-OS-$v"
iwr "https://github.com/Zazzop/CS-FPS-OS/releases/download/$v/CS-FPS-OS-$v.zip" -OutFile $z -UseBasicParsing
if ((Get-FileHash $z -Algorithm SHA256).Hash -ne $sha) { Remove-Item $z; throw 'SHA-256 mismatch: download not trusted' }
Expand-Archive $z $d -Force; powershell -ExecutionPolicy Bypass -File "$d\CS-FPS-OS.ps1"
```

## 🎮 Kullanım

| | |
|:---:|---|
| **1** | `[1] Apply` seç. Önce listeyi görmek için `P`, uygulamak için `YES` yaz |
| **2** | Bilgisayarı **yeniden başlat** |
| **3** | Vazgeçtin mi? `[2] Revert` ayarları geri getirir |

> [!WARNING]
> **Kaldırılan uygulamalar Revert ile geri gelmez.** Yalnızca onlarda duran notlar, posta hesapları ve kayıtlar kaybolabilir. Önce yedekle.
>
> **Revert yapana kadar çalışmayanlar:** 🔍 Windows araması (Başlat'ta yazmak) · 🖨️ yazdırma · 💻 sanal makineler, WSL, Docker · 🌙 Gece ışığı · 📋 `Win+V` geçmişi · 📱 Phone Link · 🖥️ Uzak Masaüstü ve dosya paylaşımı
>
> **v1.5.0 sonrası sürümlerde UAC penceresi de kapanır:** programlar, zararlı yazılım da dahil, sana sormadan yönetici izni alır. Revert geri açar.

## 📚 Daha fazlası

[Tüm ayarlar ve betikler](docs/DETAILS.tr.md) · [Değişiklikler](CHANGELOG.md) · [Güvenlik](SECURITY.md)

<sub>Valve veya FACEIT ile bağlantısı yoktur. Kullanım sorumluluğu sana aittir.</sub>
