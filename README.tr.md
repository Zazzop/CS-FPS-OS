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
  <img src="https://img.shields.io/badge/lisans-MIT-39FF88?style=for-the-badge" alt="MIT">
</p>

<p align="center"><a href="README.md">English</a> · <b>Türkçe</b></p>

---

**CS-FPS-OS**, normal bir Windows 11 kurulumunu tek iş yapan bir makineye çevirir: **Steam'de CS2 ve FACEIT AC**.
AtlasOS ve Tiny11 kadar agresif temizler, ama FACEIT'in kontrol ettiği her şeyi yerinde bırakır.
Bu yüzden *"missing security updates"*, TPM ya da HVCI hatası vermez.

| | Normal Windows 11 | CS-FPS-OS sonrası |
|---|---|---|
| Boştaki işlem sayısı | 130–160 | **~35–45** (Defender açık) |
| `svchost.exe` | 70–95 | **~20** |
| Boştaki RAM | 3–4,5 GB | **~1,5–2 GB** |
| FACEIT AC | çalışır | **çalışır** |

*Rakamlar tipik değerlerdir, garanti değildir. Ekran kartı, ses ve fare/klavye yazılımları kendi işlemlerini ekler. Kendi sonucunu görmek için önce ve sonra **Audit** çalıştır.*

## ⚡ Kurulum

PowerShell'i **yönetici olarak** aç:

```powershell
$d="$env:TEMP\CS-FPS-OS"; iwr https://github.com/Zazzop/CS-FPS-OS/archive/refs/heads/main.zip -OutFile "$d.zip"
Expand-Archive "$d.zip" $d -Force; & "$d\CS-FPS-OS-main\Run.bat"
```

Ya da ZIP'i indir, klasöre çıkar ve **`Run.bat`** dosyasına çift tıkla.

```
[1] Audit    - işlem sayısı, RAM, FACEIT uygunluğu (hiçbir şeyi değiştirmez)
[2] Apply    - Windows'u CS2 + FACEIT için sadeleştir
[3] Restore  - son Apply'ı geri al
```

**Sıra:** Audit → Apply → **yeniden başlat** → Audit.

## 🔪 Neleri kaldırır

| Alan | Ne yapılır |
|---|---|
| **Servisler (~130)** | Telemetri (DiagTrack, WER, PCA, tanılama), Xbox, arama dizinleyici, SysMain, harita ve konum, sensörler, telefon ve cüzdan, uzak masaüstü ve uzak kayıt defteri, WinRM, SMB sunucusu, UPnP/SSDP, P2P, akıllı kart, karma gerçeklik, Edge güncelleyicileri; ayrıca kullanıcı başına çalışan eşitleme, kişiler ve pano geçmişi servisleri |
| **svchost birleştirme** | `SvcHostSplitThresholdInKB = 0xFFFFFFFF` ile ~70 `svchost.exe` ~20'ye iner |
| **Uygulamalar (~50)** | Copilot, Widgets, Teams, Outlook, Clipchamp, Xbox uygulamaları ve Game Bar, Phone Link, Bing uygulamaları, Solitaire, Office, To Do, Haritalar, Kamera, Geri Bildirim Merkezi, Dev Home, Hızlı Yardım ve diğerleri. Mevcut ve yeni açılacak tüm kullanıcılardan kaldırılır. |
| **OneDrive** | Kaldırılır, dosyaların OneDrive klasöründe kalır. Kaldırılmasın istersen `-KeepOneDrive` kullan. |
| **Zamanlanmış görevler (~30)** | Uyumluluk değerlendirici, CEIP, disk tanılama, geri bildirim, haritalar, Edge ve OneDrive güncelleyicileri |
| **Başlangıç uygulamaları** | Hepsi kapatılır. Açık kalanlar: Steam, FACEIT, Discord, TeamSpeak ile ekran kartı, ses ve fare/klavye yazılımları. |
| **Arayüz** | Animasyon, saydamlık, arama kutusu, Görev Görünümü, Widgets, Sohbet ve Copilot kapanır. Arka planda UWP uygulamaları engellenir. |
| **İlkeler** | Telemetri 0. Reklam ve öneri yok, otomatik uygulama kurulumu yok. Recall ve Game DVR kapalı. |

**Donanım grupları kendini algılar:** Wi-Fi, Bluetooth ve yazıcı kullanılıyorsa açık kalır. Kablolu bağlantıda, eşleşmiş Bluetooth cihazı ve gerçek yazıcı yoksa bunlar da kapatılır. Açık kalmalarını zorlamak için `-KeepWifi`, `-KeepBluetooth` ya da `-KeepPrinter` kullan.

## 🎯 CS2 için ayarlar

- **Ultimate Performance** güç planı açılır. Ayrıca:
  - USB askıya alma kapanır.
  - PCIe güç tasarrufu kapanır.
  - Uyku ve disk zaman aşımı kalkar.
  - Hazırda bekletme ve Hızlı Başlatma kapanır.
- `cs2.exe` tüm Steam kütüphanelerinde aranır. Bulunan exe için:
  - **tam ekran iyileştirmeleri kapanır**
  - **yüksek performanslı GPU** seçilir
- **Defender istisnası:** CS2 klasörü ve `cs2.exe` taranmaz. Defender açık kalır.
- **Oyun Modu açılır.** Game Bar ve DVR kapanır.
- `SystemResponsiveness = 10` yapılır. Gerçek alt sınır budur, daha düşük değer zaten 20'ye yuvarlanır.
- Masaüstünde fare ivmesi kapanır. CS2 zaten raw input kullanır.
- Windows Update açık kalır, ama kendiliğinden yeniden başlatmaz ve sürücü yüklemez.
- Delivery Optimization P2P kapanır.

## 🛡️ Asla dokunmadıkları (FACEIT bunları kontrol eder)

| Korunan | Neden |
|---|---|
| **TPM 2.0, Secure Boot** | Kasım 2025'ten beri tüm FACEIT oyuncuları için zorunlu |
| **VBS, Bellek Bütünlüğü (HVCI), hypervisor, IOMMU** | Yüksek Elo'da zorunlu, dalgalar halinde yayılıyor |
| **bcdedit**: `testsigning`, `nointegritychecks`, `debug`, `nx AlwaysOff` ve `hypervisorlaunchtype off` hiç kullanılmaz | Hepsi *"Your Windows kernel has been modified"* hatası verir |
| **Windows Update** (wuauserv, UsoSvc, WaaSMedic, BITS, CryptSvc, TrustedInstaller) | Güncellemesi eksik sistemde *"missing important Windows security updates"* hatası çıkar |
| **FACEIT servisi ve sürücüsü, Steam Client Service** | Yoksa *"The service cannot be started"* ya da VAC hatası çıkar |
| **W32Time, CryptSvc, kök sertifikalar** | Saat yanlışsa imza doğrulama ve TPM doğrulaması başarısız olur |
| **Defender, Windows Güvenliği arayüzü** | Bellek Bütünlüğü anahtarı buradadır. Defender sökülürse güncelleme altyapısı bozulur. |
| **Exploit korumaları, zararlı sürücü engel listesi** | Kernel bütünlük kontrolü bunlara bakar |
| **Ses, ağ, güvenlik duvarı, WMI, TextInput, camsvc, CaptureService** | Ses, internet ve giriş ekranı çalışsın; Discord mikrofonu ve ekran paylaşımı bozulmasın |

`tests/Static.Tests.ps1`, kodun bu listedeki hiçbir şeyi değiştirmemesini sağlar.

## 🚫 Bilerek uygulanmayan efsaneler

| Ayar | Gerçek |
|---|---|
| `SystemResponsiveness = 0` | 10'un altı 20'ye yuvarlanır (Microsoft belgesi) |
| `bcdedit useplatformclock true` (HPET) | Takılma yapar |
| `disabledynamictick` / `tscsyncpolicy` | Ölçülebilir kazanç yok |
| `NetworkThrottlingIndex = 0xFFFFFFFF` | Modern ağ kartlarında plasebo |
| `Win32PrioritySeparation = 0x26` | Zaten varsayılan değer |
| MMCSS "GPU Priority = 8" | Belgelere göre kullanılmıyor |
| "FPS için" VBS/HVCI kapatmak | FACEIT oynatmaz |

## ↩️ Geri alma

`Run.bat` → **[3] Restore**. Şunlar eski haline döner:

- servis başlangıç türleri
- kayıt defteri değerleri
- zamanlanmış görevler
- başlangıç uygulamaları
- Defender istisnaları
- güç planı

Yedek `C:\ProgramData\CS-FPS-OS\` klasöründedir. Ayrıca Apply'dan önce bir Sistem Geri Yükleme noktası oluşturulur.

**Kaldırılan uygulamalar geri gelmez.** İstediklerini Microsoft Store'dan yeniden kurabilirsin.

## ⚙️ Komut satırı

```powershell
.\CS-FPS-OS.ps1 -Mode Audit
.\CS-FPS-OS.ps1 -Mode Apply -Yes [-KeepWifi] [-KeepBluetooth] [-KeepPrinter] [-KeepOneDrive] [-SkipAppx]
.\CS-FPS-OS.ps1 -Mode Restore
```

Yapılan tüm değişiklikler [`src/profile.psd1`](src/profile.psd1) dosyasında liste olarak durur. Listeleri düzenleyerek kendine göre ayarlayabilirsin.

## ⚠️ Çalıştırmadan önce oku

- **Bu PC bir CS2 makinesine dönüşür.** Şunlar gider:
  - Windows arama dizini
  - Uzak Masaüstü
  - dosya paylaşımı
  - Xbox uygulamaları
  - pano geçmişi
  - Phone Link
  - Widgets ve Copilot
- **Desteklenmeyenler:**
  - Insider sürümleri (FACEIT desteklemez)
  - Şirket veya okul etki alanına bağlı bilgisayarlar
  - Windows 10 (FACEIT, Ekim 2026'dan beri Windows 11 istiyor)
- **Aylık Windows güncellemesini kurmaya devam et.** FACEIT bunu kontrol eder.
- **Yasaklı sürücüler yine yasaktır.** Şu yazılımlar FACEIT'te *Forbidden driver* hatası verir: eski MSI Afterburner (RTCore64), WinRing0 kullanan RGB ve fan araçları, Interception. CS-FPS-OS sürücü kurmaz ve kaldırmaz.
- Sorumluluk kullanıcıya aittir. Apply'dan sonra geri yükleme noktasının oluştuğunu kontrol et.

<sub>Valve veya FACEIT ile bağlantısı yoktur. Counter-Strike, Valve Corporation'ın ticari markasıdır. İkon Simple Icons'tan alınmıştır.</sub>
