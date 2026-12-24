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
$v='v1.1.0'; $sha='B47DC5F8C36964B81956E07855CFED1948823414D61F609C9379716D97A3A55A'; $z="$env:TEMP\CS-FPS-OS-$v.zip"; $d="$env:TEMP\CS-FPS-OS-$v"
iwr "https://github.com/Zazzop/CS-FPS-OS/releases/download/$v/CS-FPS-OS-$v.zip" -OutFile $z -UseBasicParsing
if ((Get-FileHash $z -Algorithm SHA256).Hash -ne $sha) { Remove-Item $z; throw 'SHA-256 mismatch: download not trusted' }
Expand-Archive $z $d -Force; powershell -ExecutionPolicy Bypass -File "$d\CS-FPS-OS.ps1"
```

Komut sabit bir sürümü indirir. Dosyanın SHA-256 değeri eşleşmezse çalıştırmayı reddeder ([sürüm notları](https://github.com/Zazzop/CS-FPS-OS/releases/latest)).

Ya da ZIP'i [Releases](https://github.com/Zazzop/CS-FPS-OS/releases/latest) sayfasından indir, SHA-256 değerini kontrol et ve klasöre çıkar. **`CS-FPS-OS.ps1`** dosyasına sağ tıkla ve **PowerShell ile çalıştır**'ı seç. Menü bir kez yönetici izni ister.

```
[1] Audit         işlem sayısı, RAM, donanım, ağ, FACEIT uygunluğu (salt okunur)
[H] Audit report  aynısı; ayrıca masaüstüne HTML + JSON olarak kaydeder
[P] Preview ALL   Apply ALL'ın yapacağı her değişikliği göster (hiçbir şeyi değiştirmez)
[2] Apply ALL     aşağıdaki tüm adımlar (3-8)
[3] Services      gereksiz ~100 servisi kapat (donanıma göre)
[4] Tweaks        telemetri, svchost birleştirme, Widgets, Copilot, Game Bar, fare, görsel efektler
[5] Tasks         zamanlanmış görevler + başlangıç uygulamaları
[6] Network       adaptör gecikme ayarları, NetBIOS/keşif kapalı, CS2 için DSCP
[7] CS2           tam ekran iyileştirmeleri kapalı, yüksek performanslı GPU
[8] Apps          OneDrive + ~50 hazır uygulamayı kaldır (GERİ ALINAMAZ)
[G] GPU           destekleniyorsa donanım hızlandırmalı GPU zamanlamasını aç (isteğe bağlı, yeniden başlatma ister)
[9] Restore       CS-FPS-OS'un yaptığı her şeyi geri al (kaldırılan uygulamalar hariç)
```

Her menü seçeneği [`scripts/`](scripts) klasöründeki bir betiği çalıştırır. Her adım kendi yedeğini alır, bu yüzden adımları tek tek de çalıştırabilirsin.

**Sıra:** Audit → **Preview ALL** → Apply ALL (ya da istediğin adımlar) → **yeniden başlat** → Audit.

Her betik `-Preview` seçeneğini de kabul eder. Aynı algılamayı çalıştırır ve yapacağı her değişikliği listeler, ama hiçbir şey yazmaz.

### Audit raporu

Audit hiçbir şeyi değiştirmez. Sonucu dosyaya kaydedebilir ve iki sonucu karşılaştırabilir:

```powershell
.\scripts\Audit.ps1 -Html -Json                    # masaüstüne kaydeder; başka yer için -OutputFolder <klasör>
.\scripts\Audit.ps1 -Compare before.json           # before.json ile bilgisayarın şu anki hâli
.\scripts\Audit.ps1 -Compare before.json -With after.json
```

- Karşılaştırma, arka plan yükünü (işlem, servis, RAM) ve değişen kontrolleri gösterir. FPS ölçmez.
- Monitör en yüksek yenileme hızında çalışmıyorsa, Oyun Modu kapalıysa ya da Windows sürümün artık güvenlik güncellemesi almıyorsa Audit uyarır ([Microsoft'un destek tarihleri](https://learn.microsoft.com/windows/release-health/supported-versions-windows-client)).
- Dosyalarda bilgisayar adı, kullanıcı adı veya adres yer almaz. İşlem ve ağ bağdaştırıcısı adları vardır; paylaşmadan önce göz at.
- Yönetici olarak çalıştır. Yoksa Secure Boot, TPM ve önyükleme ayarları atlanır.

## 🔪 Neleri kaldırır

| Alan | Ne yapılır |
|---|---|
| **Servisler (~105–125)** | Telemetri (DiagTrack, WER, PCA, tanılama), Xbox, arama dizinleyici, SysMain, harita ve konum, sensörler, telefon ve cüzdan, uzak masaüstü ve uzak kayıt defteri, WinRM, SMB sunucusu, UPnP/SSDP, P2P, akıllı kart, karma gerçeklik, Edge güncelleyicileri; ayrıca kullanıcı başına çalışan eşitleme, kişiler ve pano geçmişi servisleri |
| **svchost birleştirme** | `SvcHostSplitThresholdInKB = 0xFFFFFFFF` ile ~70 `svchost.exe` ~20'ye iner |
| **Uygulamalar (~50)** | Copilot, Widgets, Teams, Outlook, Clipchamp, Xbox uygulamaları ve Game Bar, Phone Link, Bing uygulamaları, Solitaire, Office, To Do, Haritalar, Kamera, Geri Bildirim Merkezi, Dev Home, Hızlı Yardım ve diğerleri. Mevcut ve yeni açılacak tüm kullanıcılardan kaldırılır. |
| **OneDrive** | Kaldırılır, dosyaların OneDrive klasöründe kalır. Kaldırılmasın istersen `-KeepOneDrive` kullan. |
| **Zamanlanmış görevler (~30)** | Uyumluluk değerlendirici, CEIP, disk tanılama, geri bildirim, haritalar, Edge ve OneDrive güncelleyicileri |
| **Başlangıç uygulamaları** | Hepsi kapatılır. Açık kalanlar: Steam, FACEIT, sesli sohbet uygulamaları, ekran kartı/ses/kulaklık/çevre birimi yazılımları, touchpad sürücüleri, OEM fan ve güç araçları, antivirüs, VPN, şifre yöneticileri ve yayın araçları. |
| **Arayüz** | Animasyon, saydamlık, arama kutusu, Görev Görünümü, Widgets, Sohbet ve Copilot kapanır. Arka planda UWP uygulamaları engellenir. |
| **İlkeler** | Telemetri 0. Reklam ve öneri yok, otomatik uygulama kurulumu yok. Recall ve Game DVR kapalı. |

### Tek bir PC için değil, tüm oyuncu bilgisayarları için

Servis grupları yalnızca bilgisayarın onlara ihtiyacı yoksa kapanır. Neyin algılandığını **Audit** gösterir.

| Grup | Ne zaman açık kalır |
|---|---|
| Yazıcı | Gerçek bir yazıcı kuruluysa (PDF/XPS sayılmaz) |
| Bluetooth | Eşleşmiş bir Bluetooth cihazı varsa (kulaklık, kol, fare) |
| Wi-Fi / WWAN | Kablosuz adaptör bağlıysa **veya** bilgisayar laptopsa |
| Sensörler | Laptopsa (otomatik parlaklık, ekran döndürme) |
| Kalem servisi | Dokunmatik ekran ya da kalem varsa |
| Xbox aksesuar servisi | Xbox kolu ya da kablosuz adaptörü takılıysa |
| SysMain | Windows sabit diskteyse (önbellek HDD'de işe yarar) |
| Netlogon, NetBIOS | Bilgisayar şirket/okul etki alanına bağlıysa |

Algılama Windows'un dilinden bağımsız çalışır. Adaptör ayarları çevrilmiş adları değil, sürücünün kayıt anahtar kelimelerini kullanır.
Ad eşleştirme kültürden bağımsızdır; örneğin Türkçe `I/ı` sorunu yaşanmaz.
Bir grubu zorla açık tutmak için: `scripts\Services.ps1 -KeepWifi -KeepBluetooth -KeepPrinter`.

## 🌐 Ağ adaptörü ayarları

Ayarlar, üreticiden bağımsız olarak kablolu ya da kablosuz her fiziksel adaptöre uygulanır (Intel, Realtek, Killer, Marvell, ASIX ve diğerleri).
Bir ayar yalnızca sürücüde varsa **ve** sürücü o değeri kabul ediyorsa değiştirilir.

| Ayar | Değer | Neden |
|---|---|---|
| Energy-Efficient Ethernet, Green Ethernet, Advanced EEE, GigaLite, Power Saving Mode, Auto Disable Gigabit, ULP, SIPS, Reduce Speed On Power Down | kapalı | Güç tasarrufu modları uyanma gecikmesi ve bağlantı kopması yapar (Intel I225/I226'da sık görülür) |
| Selective Suspend (USB adaptörler) | kapalı | Askıya alınan USB ağ kartı geç uyanır |
| "Bilgisayar bu aygıtı kapatabilir" | kapalı | Aynı sorunun Windows tarafı |
| Interrupt Moderation | kapalı | Her paket hemen kesme üretir: daha düşük gecikme, biraz daha fazla CPU |
| Flow Control | kapalı | Duraklatma çerçeveleri bağlantıyı bekletebilir |
| Large Send Offload v2 (IPv4/IPv6) | kapalı | Küçük paketlerde dalgalanma (jitter) yapabilir |
| Receive Side Scaling | açık | Gelen trafiği çekirdeklere dağıtır |
| Bağlantı katmanı keşfi, LLDP, Dosya ve Yazıcı Paylaşımı bağlamaları | kapalı | Oyun bilgisayarının ihtiyaç duymadığı LAN keşif trafiği |
| NetBIOS over TCP/IP | kapalı | Eski yayın trafiği (etki alanındaki bilgisayarlarda açık kalır) |
| QoS ilkesi: `cs2.exe` → DSCP 46 | açık | Wi-Fi WMM bu trafiği Voice kuyruğuna alır, DSCP destekleyen modemler önceliklendirir, diğerleri yok sayar |

Değiştirilmeyenler: TCP auto-tuning, Nagle/`TcpNoDelay` ve alım tamponları. CS2 UDP kullanır (Steam Datagram Relay), klasik TCP ayarlarının ona etkisi yoktur.

## 🎯 CS2 için ayarlar

- `cs2.exe` tüm Steam kütüphanelerinde aranır. Bulunan exe için:
  - **tam ekran iyileştirmeleri kapanır**
  - **yüksek performanslı GPU** seçilir
- Defender açık kalır ve istisna eklenmez. `-DefenderExclusion` ile CS2 klasörü için istisna eklenebilir; ayrıntı için [Güvenlik](#-güvenlik) bölümüne bak.
- **Oyun Modu açılır.** Game Bar ve DVR kapanır.
- `SystemResponsiveness = 10` yapılır. Gerçek alt sınır budur, daha düşük değer zaten 20'ye yuvarlanır.
- Masaüstünde fare ivmesi kapanır. CS2 zaten raw input kullanır.
- Windows Update indirmeye ve kurmaya devam eder (FACEIT güncellenmemiş bilgisayarı engeller). Yalnızca oturum açıkken yeniden başlatmaz ve sürücü yüklemez.
- Delivery Optimization P2P kapanır.
- **Güç planına dokunulmaz.** Kendi planını ya da üreticinin planını kullanmaya devam edersin.

## 🖥️ Ekran kartı

Ekran kartı PCI üretici kimliğinden tanınır (NVIDIA, AMD, Intel). İki ekran kartlı laptoplar da desteklenir.
Bu adım varsayılan olarak **yalnızca rapor verir**: ekran kartı, sürücüsü ve aşağıdaki ayarların durumu. Apply ALL hiçbir ekran kartı ayarını değiştirmez.

| Ayar | CS-FPS-OS ne yapar | Neden |
|---|---|---|
| Donanım hızlandırmalı GPU zamanlaması (HAGS) | İsteğe bağlı: menüde **[G]** ya da `-Hags`. Yalnızca ekran kartı ve sürücü desteklediğini bildirirse açılır. Yeniden başlatma ister, Restore geri alır. | [Microsoft](https://devblogs.microsoft.com/directx/hardware-accelerated-gpu-scheduling/) belirgin bir fark beklenmemesi gerektiğini söylüyor. Kendi bilgisayarında dene ve ölç. |
| Multiplane overlay (MPO) | Daha önce kapatılmışsa bildirir, asla değiştirmez | Kapatmak ekran titremesine karşı bir geçici çözümdür, FPS ayarı değildir |

Değiştirilmeyenler: ekran kartı sürücüsü, sürücü paneli ayarları, sürücü zaman aşımı (TDR) ve "Pencereli oyunlar için iyileştirmeler". Sonuncusu pencerede çalışan DirectX 10/11 oyunları içindir; Windows Ayarları'ndan açabilirsin.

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
| **RasMan, SstpSvc, TapiSrv, RasAuto** | PPPoE ile internete bağlanan (birçok ülkede DSL/fiber) bilgisayarlar bunlara ihtiyaç duyar |
| **UnistoreSvc, UserDataSvc** | Görev çubuğu takvimi, Başlat ve Ayarlar |
| **Exploit korumaları, zararlı sürücü engel listesi** | Kernel bütünlük kontrolü bunlara bakar |
| **Ses, ağ, güvenlik duvarı, WMI, TextInput, camsvc, CaptureService** | Ses, internet ve giriş ekranı çalışsın; Discord mikrofonu ve ekran paylaşımı bozulmasın |
| **Güç planı** | Olduğu gibi kalır |

`tests/Static.Tests.ps1`, kodun bu listedeki hiçbir şeyi değiştirmemesini sağlar.

## 🚫 Bilerek uygulanmayan efsaneler

| Ayar | Gerçek |
|---|---|
| `SystemResponsiveness = 0` | 10'un altı 20'ye yuvarlanır (Microsoft belgesi) |
| `bcdedit useplatformclock true` (HPET) | Takılma yapar |
| `disabledynamictick` / `tscsyncpolicy` | Ölçülebilir kazanç yok |
| `NetworkThrottlingIndex = 0xFFFFFFFF` | Modern ağ kartlarında plasebo |
| `TcpAckFrequency` / `TCPNoDelay` (Nagle) | CS2 UDP kullanır, etkisi yok |
| TCP auto-tuning kapatmak | İndirmeler yavaşlar, oyuna faydası yok |
| `Win32PrioritySeparation = 0x26` | Zaten varsayılan değer |
| MMCSS "GPU Priority = 8" | Belgelere göre kullanılmıyor |
| "FPS için" MPO kapatmak | Titremeye karşı geçici çözümdür. Ölçülmüş bir FPS kazancı bulamadık |
| HAGS ile büyük FPS artışı | Microsoft belirgin bir fark beklemiyor, bu yüzden burada isteğe bağlı |
| "FPS için" VBS/HVCI kapatmak | FACEIT oynatmaz |

## ↩️ Geri alma

Menü → **[9] Restore**. Tüm çalıştırmalar en yeniden başlayarak geri alınır. Şunlar eski haline döner:

- servis başlangıç türleri
- kayıt defteri değerleri
- zamanlanmış görevler
- başlangıç uygulamaları
- ağ adaptörü ayarları, bağlamalar ve QoS ilkesi
- Defender istisnaları (eklediysen)

Her çalıştırma `C:\ProgramData\CS-FPS-OS\backup-<zaman>.json` dosyasına yedek yazar. Ayrıca öncesinde bir Sistem Geri Yükleme noktası oluşturulur.
Geri yüklenen yedekler `C:\ProgramData\CS-FPS-OS\restored\` klasörüne taşınır.
Windows'un geri almayı reddettiği kayıtlar yedekte kalır; Restore'u yeniden çalıştırabilirsin.
Restore her yedeği kullanmadan önce denetler; ayrıntı için [Güvenlik](#-güvenlik) bölümüne bak.

**Kaldırılan uygulamalar geri gelmez.** İstediklerini Microsoft Store'dan yeniden kurabilirsin.

## ⚙️ Betikler

| Betik | Ne yapar |
|---|---|
| `CS-FPS-OS.ps1` | Menü (yönetici iznini kendisi ister) |
| `scripts\Audit.ps1 [-Html] [-Json] [-OutputFolder <klasör>]` | Salt okunur rapor |
| `scripts\Audit.ps1 -Compare <before.json> [-With <after.json>]` | İki raporu karşılaştırır |
| `scripts\All.ps1 [-KeepWifi] [-KeepBluetooth] [-KeepPrinter] [-KeepOneDrive] [-DefenderExclusion] [-Hags] [-SkipApps] [-Preview]` | Tüm adımlar |
| `scripts\Services.ps1 [-KeepWifi] [-KeepBluetooth] [-KeepPrinter]` | Servisler |
| `scripts\Tweaks.ps1` | Kayıt defteri ayarları |
| `scripts\Tasks.ps1` | Zamanlanmış görevler + başlangıç uygulamaları |
| `scripts\Network.ps1` | Ağ adaptörleri |
| `scripts\CS2.ps1 [-DefenderExclusion]` | cs2.exe ayarları; isteğe bağlı Defender istisnası |
| `scripts\GPU.ps1 [-Hags]` | Ekran kartı raporu; isteğe bağlı GPU zamanlaması |
| `scripts\Apps.ps1 [-KeepOneDrive]` | Uygulama kaldırma |
| `scripts\Restore.ps1 [-BackupFile <yol>]` | Geri alma |

Betiklerin her biri yönetici olarak açılmış `powershell -ExecutionPolicy Bypass -File ...` ile tek başına çalıştırılabilir. Her adım betiği `-Preview` da kabul eder; önizleme yönetici izni gerektirmez.
Tüm listeler [`src/profile.psd1`](src/profile.psd1) dosyasındadır; düzenleyerek kendine göre ayarlayabilirsin.
Güvenlik testleri için: `Invoke-Pester .\tests`. CI bu testleri her push'ta PSScriptAnalyzer ve tam bir önizleme çalıştırmasıyla birlikte koşturur.

Her çalıştırma, yedeğinin yanına bir kayıt dosyası da yazar: `C:\ProgramData\CS-FPS-OS\log-<zaman>.txt`.

## 🔒 Güvenlik

CS-FPS-OS yönetici olarak çalışır. Bu yüzden hem çalıştırması hem geri alması güvenli olacak şekilde tasarlandı. Tehdit modelinin tamamı [SECURITY.md](SECURITY.md) dosyasında.

- **Korumalı yedekler.** `C:\ProgramData\CS-FPS-OS` klasörüne yalnızca Administrators ve SYSTEM erişebilir. Restore her yedeğin sahibini denetler ve yalnızca CS-FPS-OS'un kendisinin yazabileceği girdileri uygular. Klasöre bırakılmış sahte bir yedekle başka ayarlar değiştirilemez.
- **Varsayılan olarak antivirüs kör noktası yok.** Defender açık kalır ve istisna eklenmez. `-DefenderExclusion` CS2 klasörünü taramadan çıkarır. Ancak Steam kütüphanelerine kullanıcı yazabildiği için zararlı yazılım o klasörde Defender'dan saklanabilir. Kazancı yalnızca biraz daha hızlı yüklemedir.
- **Güvenlik yamaları gelmeye devam eder.** Windows Update duraklatılmaz ve "yalnızca bildir" moduna alınmaz. Sadece sen oynarken bilgisayarı yeniden başlatmaz.
- **Kernel bütünlüğüne dokunulmaz.** `bcdedit` kullanılmaz; VBS/HVCI/Secure Boot/TPM ve exploit korumaları değiştirilmez. Testler ve CI bunu zorunlu kılar.
- **Doğru hesap.** Yönetici izni veren hesap oturum açmış oyuncu değilse uyarı alırsın. Aksi halde kullanıcıya özel ayarlar yanlış profile yazılırdı.

## ⚠️ Çalıştırmadan önce oku

- **Bu PC bir CS2 makinesine dönüşür.** Şunlar gider:
  - Windows arama dizini
  - Uzak Masaüstü
  - dosya paylaşımı
  - Xbox uygulamaları
  - pano geçmişi
  - Phone Link
  - Widgets ve Copilot
- **Desteklenmeyen:** Insider sürümleri (FACEIT desteklemez). Windows 10'da çalışır, ama FACEIT Ekim 2026'dan beri Windows 11 istiyor.
- **Şirket veya okul bilgisayarları:** Etki alanı girişi algılanır ve korunur, ama önce BT birimine sor.
- **Aylık Windows güncellemesini kurmaya devam et.** FACEIT bunu kontrol eder.
- **Yasaklı sürücüler yine yasaktır.** Şu yazılımlar FACEIT'te *Forbidden driver* hatası verir: eski MSI Afterburner (RTCore64), WinRing0 kullanan RGB ve fan araçları, Interception. CS-FPS-OS sürücü kurmaz ve kaldırmaz.
- Sorumluluk kullanıcıya aittir. Apply'dan sonra geri yükleme noktasının oluştuğunu kontrol et.

<sub>Valve veya FACEIT ile bağlantısı yoktur. Counter-Strike, Valve Corporation'ın ticari markasıdır. İkon Simple Icons'tan alınmıştır.</sub>
