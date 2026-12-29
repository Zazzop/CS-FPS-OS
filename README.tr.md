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

**Ne kazandırır:** daha az arka plan işlemi, daha az RAM kullanımı, oyunun üstüne açılmayan pencereler, daha fazla gizlilik ve daha küçük bir saldırı yüzeyi.
**Neyi vaat etmez:** FPS. Bu servislerden, görevlerden ya da uygulamalardan herhangi birini kapatmanın CS2'de FPS veya gecikme kazancı sağladığını ölçen bir kaynak bulamadık ([başkalarının ölçtükleri](#başkaları-ne-ölçtü)). Kendi bilgisayarını **Snapshot** (aşağıda) ve bir CS2 benchmark'ı ile ölç.

| | Normal Windows 11 | Varsayılan | `-Extended` ile |
|---|---|---|---|
| `svchost.exe`, Windows 11 yüklü bir test laptopu | 87 | yaklaşık 76 (hesap) | yeniden başlatınca yaklaşık 41 (hesap) |
| Boştaki tüm işlemler, temiz Windows 11 26H2 sanal makinesi | 118-123 | ölçülmedi | **[1] Apply** ile **81-87** (ölçüldü) |
| `svchost.exe`, aynı makine | 66 | ölçülmedi | **33** (ölçüldü) |
| FACEIT AC | çalışır | **çalışır** | **çalışır** |

*v1.4.0 ile bir kez, yeniden başlattıktan yaklaşık 9 dakika sonra, beşer örnekle ölçüldü; bu işlemlerin 6 kadarı sanal makine yazılımına ve ölçümün kendisine ait. **[2] Revert** sonrası sayı yeniden 115-118 oldu. Ulaşılması gereken sabit bir sayı yok. Düşüşün çoğu svchost birleştirmeden gelir; o da **[1] Apply** (`-Extended`) içindedir. Ekran kartı, ses, Steam, FACEIT ve fare/klavye yazılımları kendi işlemlerini ekler, CS-FPS-OS bunları kaldırmaz. Bu sayfanın eski hâli toplam 35-45 işlem diyordu: bu hiç ölçülmemişti ve [Microsoft'un Windows 10 1703 sayılarına](https://learn.microsoft.com/windows/application-management/svchost-service-refactoring) dayanıyordu. Senin sayının nelerden oluştuğunu **Audit** gösterir. Daha küçük bir sayı daha derli toplu bir sistem demektir, daha hızlı bir oyun demek değildir.*

## ⚡ Kurulum

PowerShell'i **yönetici olarak** aç:

```powershell
$v='v1.4.0'; $sha='D0769C3112518468E05E2CDC4B7B72D228247834762C8D32B0F7586DF526C789'; $z="$env:TEMP\CS-FPS-OS-$v.zip"; $d="$env:TEMP\CS-FPS-OS-$v"
iwr "https://github.com/Zazzop/CS-FPS-OS/releases/download/$v/CS-FPS-OS-$v.zip" -OutFile $z -UseBasicParsing
if ((Get-FileHash $z -Algorithm SHA256).Hash -ne $sha) { Remove-Item $z; throw 'SHA-256 mismatch: download not trusted' }
Expand-Archive $z $d -Force; powershell -ExecutionPolicy Bypass -File "$d\CS-FPS-OS.ps1"
```

Yenilikler için [değişiklik günlüğüne](CHANGELOG.md) bak. **v1.3.0'dan mı geliyorsun?** **[1] Apply**'ı yeniden çalıştırman yeter: yalnızca yeni olanları ekler. **v1.2.0 ya da daha eski bir sürümden mi?** Önce [Artık değiştirilmeyenler](#artık-değiştirilmeyenler) bölümünü oku.

Komut sabit bir sürümü indirir. Dosyanın SHA-256 değeri eşleşmezse çalıştırmayı reddeder ([sürüm notları](https://github.com/Zazzop/CS-FPS-OS/releases/latest)).

Ya da ZIP'i [Releases](https://github.com/Zazzop/CS-FPS-OS/releases/latest) sayfasından indir, SHA-256 değerini kontrol et ve klasöre çıkar. **`CS-FPS-OS.ps1`** dosyasına sağ tıkla ve **PowerShell ile çalıştır**'ı seç. Menü bir kez yönetici izni ister.

```
[1] Apply    tüm ayarları uygular, en az Windows işlemi için
[2] Revert   CS-FPS-OS'un yaptığı her şeyi geri alır (kaldırılan uygulamalar hariç)
[Q] Quit     çıkış
```
(Menü İngilizcedir.)

**[1] Apply** tüm adımları **Extended** seti ve `-Max` ile çalıştırır: servisler, kayıt defteri, svchost birleştirme, görevler, başlangıç uygulamaları, ağ, CS2 ve uygulama kaldırma. Önce ne yapacağını ve bedelini gösterir. Uygulamak için `YES`, hiçbir şeyi değiştirmeden tüm değişiklikleri listelemek için `P` yaz.

> [!WARNING]
> Apply **uygulama kaldırır ve Revert bunları geri getirmez**: OneDrive, Outlook, Posta, Yapışkan Notlar, OneNote, To Do, Kamera, Ses Kaydedici ve diğerleri. Yalnızca bu uygulamalarda duran notlar, posta hesapları ve kayıtlar kaybolabilir. Önce onları yedekle. [Diğer bedelleri](#-varsayılan-ve-extended).
>
> Ayrıca **Windows aramasını kapatır: Başlat'ta yazmak ve `Win+S` hiçbir şey yapmaz**, uygulamaları Başlat menüsündeki listeden açarsın. **Yazıcın olsa bile yazdırmayı** ve Hyper-V, WSL, VMware, VirtualBox ve Docker servislerini de kapatır. Revert bunların hepsini geri getirir.

**Sıra:** listeyi okumak için `P` → `YES` → **Yeniden başlat**.

Kapatıp açma, **Yeniden başlat**'ı seç: Hızlı Başlangıç açıkken kapatmak Windows servislerini baştan başlatmaz ve svchost birleştirme etkinleşmez.

**Hepsini istemiyor musun?** Menü yalnızca kısa yoldur. [`scripts/`](scripts) klasöründeki betikler her parçayı hâlâ tek başına yapar. CS-FPS-OS klasöründe, yönetici PowerShell'de:

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\All.ps1                                    # Varsayılan set: daha hafif, yazıcın çalışır
powershell -ExecutionPolicy Bypass -File .\scripts\All.ps1 -Extended -Max -SkipApps          # Apply'ın yaptığı, ama uygulama kaldırmaz
powershell -ExecutionPolicy Bypass -File .\scripts\All.ps1 -Extended -Max -KeepPrinter -KeepOneDrive -KeepStartup Spotify
powershell -ExecutionPolicy Bypass -File .\scripts\Audit.ps1                                  # salt okunur rapor: işlemler, donanım, FACEIT uygunluğu
```

Her adım betiği `-Preview` seçeneğini de kabul eder. Aynı algılamayı çalıştırır ve yapacağı her değişikliği listeler, ama hiçbir şey yazmaz. Tüm betikler: [aşağıdaki tablo](#%EF%B8%8F-betikler).

### Audit raporu

Audit hiçbir şeyi değiştirmez. Sonucu dosyaya kaydedebilir ve iki sonucu karşılaştırabilir:

```powershell
.\scripts\Audit.ps1 -Html -Json                    # masaüstüne kaydeder; başka yer için -OutputFolder <klasör>
.\scripts\Audit.ps1 -Compare before.json           # before.json ile bilgisayarın şu anki hâli
.\scripts\Audit.ps1 -Compare before.json -With after.json
```

- Karşılaştırma, arka plan yükünü (işlem, servis, RAM) ve değişen kontrolleri gösterir. FPS ölçmez.
- **FPS'i gerçekten düşürenler:** Audit şunlara da bakar: XMP/EXPO'su kapalı bellek, tek bellek modülü, msconfig'de unutulmuş işlemci sınırı, sabit diskteki Windows ya da CS2, dolmak üzere olan disk, bir yıldan eski ekran kartı sürücüsü ve sürücüsüz cihazlar. Hiçbir ayar bunların yerini tutmaz, önce bunları düzelt.
- `Audit.ps1 -Connection` modemine, 1.1.1.1'e ve en yakın üç CS2 sunucusuna 20 saniye ping atar ve gecikmenin nerede başladığını söyler. Sunucu listesini Valve'den (`api.steampowered.com`) indirir; bilgisayardan başka bir şey çıkmaz.
- Monitör en yüksek yenileme hızında çalışmıyorsa, Oyun Modu kapalıysa ya da Windows sürümün artık güvenlik güncellemesi almıyorsa Audit uyarır ([Microsoft'un destek tarihleri](https://learn.microsoft.com/windows/release-health/supported-versions-windows-client)).
- Dosyalarda bilgisayar adı, kullanıcı adı veya adres yer almaz. İşlem, başlangıç uygulaması ve ağ bağdaştırıcısı adları vardır; paylaşmadan önce göz at.
- Yönetici olarak çalıştır. Yoksa Secure Boot, TPM ve önyükleme ayarları atlanır.

## 🧩 Varsayılan ve Extended

**Varsayılan**, kaybettireceği en az olan settir. **Extended** (`-Extended`; menüdeki **[1] Apply** her zaman bunu kullanır), geri alınabilen ama faydası kanıtlanmamış, ya da bir özelliğe veya servisler arası yalıtıma mal olan her şeydir. Bunun da CS2'de ölçülmüş bir FPS kazancı yoktur, bu yüzden varsayılan değildir.

| Alan | Varsayılan | Extended'ın eklediği | Extended'ın bedeli |
|---|---|---|---|
| **Servisler** | En fazla 76 servis. Çoğu yalnızca gerektiğinde başlar ve zaten çalışmıyordur: telemetri (DiagTrack), Xbox ağ servisleri, Uzak Masaüstü ve uzak kayıt defteri, WinRM, dosya paylaşım sunucusu, UPnP/SSDP, IP Helper, mobil etkin nokta, P2P, haritalar, konum, telefon, cüzdan ve aşağıdaki donanım grupları | Windows'tan en fazla 13: arama dizinleyici, SysMain, hata raporları (WER), tanılama (DPS), bağlı cihazlar, pano geçmişi, medya paneli, WSL dosya erişimi. Üreticilerden en fazla 10, yalnızca telemetri: Intel, HP, Dell, eski NVIDIA sürücüleri | Başlat, Dosya Gezgini ve Outlook'ta arama yavaşlar ya da eksik sonuç verir. CS2 veya bir sürücü çökünce rapor oluşmaz. Sorun gidericiler çalışmaz. Gece ışığı, Phone Link ve `Win+V` geçmişi gider |
| **Kayıt defteri** | Telemetri "yalnızca gerekli" düzeyinde; reklam, öneri, arama kutusu, Recall verisi ve Game DVR yok; Oyun Modu açık; fare ivmesi kapalı; Yapışkan Tuşlar penceresi yok; etkin saatler; animasyon ve saydamlık yok | svchost birleştirme (`SvcHostSplitThresholdInKB`), Store uygulamaları arka planda çalışamaz, `SystemResponsiveness = 10`, OneDrive eşitlemesi kapalı, telefona bağlanma ve telefondan devam etme (Resume) yok | **Servisler arasında daha az yalıtım** (biri çökünce birkaçı birden gider): Microsoft bunları [güvenilirlik ve güvenlik için](https://learn.microsoft.com/windows/application-management/svchost-service-refactoring) ayırdı. Store uygulamalarından bildirim gelmez |
| **Zamanlanmış görevler** | 12 görev: CEIP, geri bildirim, disk tanılama, haritalar, başlangıç istatistikleri | Hata raporu kuyruğu, OneDrive görevleri | Yukarıya bak |
| **Başlangıç uygulamaları** | Run anahtarları ve Başlangıç klasörleri, Görev Yöneticisi'nin yaptığı şekilde kapatılır. Açık kalanlar: Steam, FACEIT, sesli sohbet, ekran kartı/ses/kulaklık/çevre birimi yazılımları, touchpad sürücüleri, OEM fan ve güç araçları, antivirüs, VPN, şifre yöneticileri, yayın araçları ve OneDrive. `-KeepStartup 'Spotify,Notion'` ile daha fazlası açık kalır | OneDrive ve Store'dan gelen başlangıç uygulamaları (Spotify, WhatsApp...) da kapanır; istisnalar aynıdır | Yalnızca sen açınca başlarlar |
| **Ağ adaptörü** | Güç tasarrufu kapalı, RSS açık, keşif, dosya paylaşımı ve NetBIOS kapalı | Interrupt Moderation kapalı, `cs2.exe` için DSCP 46 | İndirme sırasında daha fazla CPU kullanımı. Bazı ağ cihazları [işaretli paketlerle sorun çıkarır](https://learn.microsoft.com/en-us/gaming/gdk/_content/gc/networking/overviews/qos-packet-tagging) |
| **CS2** | Yüksek performanslı GPU | Tam ekran iyileştirmeleri kapalı | Alt-Tab yavaşlar, oyunun üstünde katman (overlay) görünmez |
| **Uygulamalar (GERİ ALINAMAZ)** | Sana ait veri tutmayan yaklaşık 40 uygulama: Copilot, Widgets, Teams, Bing uygulamaları, Solitaire, Office merkezi, Xbox uygulaması, Haritalar, Dev Home, Geri Bildirim Merkezi, Hızlı Yardım... | OneDrive, Xbox Game Bar, Outlook, Posta, Yapışkan Notlar, OneNote, To Do, Clipchamp, Power Automate, Kamera, Saat, Ses Kaydedici, Medya Oynatıcı, Phone Link, Yardım Al, Journal, Whiteboard, PC Manager ve birçok bilgisayarla gelen uygulamalar: Netflix, Prime Video, Disney+, Amazon, TikTok, Instagram, Facebook, LinkedIn, Candy Crush | **Yalnızca bu uygulamalarda duran notlar, posta hesapları, kayıtlar ve projeler kaybolabilir**. Xbox Game Bar yokken Windows "ms-gamingoverlay" bağlantısı için uygulama sorabilir: Store'dan yeniden kur (9NZKPSTSNW4P) |

**`-Max`** ayrı bir seçenektir ve **[1] Apply** bunu da kullanır. Yazıcı kurulu olsa bile yazdırma servislerini (`-KeepPrinter` açık tutar) ve sanal makine, WSL ve konteynerlerin en fazla 19 servisini kapatır. Hypervisor, `HvHost` ve VBS kalır: FACEIT bunları ister. Ayrıca şunları kapatır:

- **Arama penceresi**, Windows'un "Fully disable Search UI" ilkesiyle (`DisableSearch`). Başlat'ta yazarak arama, `Win+S` ve Ara düğmesi çalışmaz. Dosya Gezgini'nin kendi arama kutusu kalır. Bu ilke yokken arama, test makinemizde `SearchHost.exe` ile 6 WebView2 işlemini açık tutuyordu. İlkeyle hepsinin kapanıp kapanmadığı henüz ölçülmedi.
- **Veri kullanımı sayfası** (`DusmSvc`) ve onunla birlikte tarifeli ağlardaki veri sınırı. Kendine ait bir `svchost.exe` içinde çalışır.

`-Extended` ile birlikte `-KeepOneDrive` verirsen OneDrive kalır. Masaüstü, Belgeler ya da Resimler klasörün OneDrive'a yedekleniyorsa zaten kaldırılmaz.
Otomatik uygulama kurulumunu engelleyen ilkeler (`CloudContent`) yalnızca Enterprise ve Education sürümlerinde işler; Home ve Pro'da işi kullanıcıya özel değerler yapar.

### Artık değiştirilmeyenler

Eski sürümler (v1.1.0 dahil, son iki satırda v1.2.0 dahil) aşağıdakileri de değiştiriyordu. Bu sürüm onlara dokunmaz, Restore ise hâlâ geri alabilir. **Eski bir sürüm kullandıysan** `scripts\Restore.ps1 -Retired` çalıştır: yalnızca bunları geri alır. Eski sürümlerin sormadan uyguladığı diğer şeyler (Extended'ın çoğu) kalır. Bugünkü varsayılan sete geçmek için: tam Restore, yeniden başlatma, sonra yeniden uygulama.

| Ayar | Neden çıkarıldı |
|---|---|
| Edge ve WebView2 güncelleyicilerini kapatmak | WebView2 birçok uygulamanın içinde bulunur ve güvenlik düzeltmelerini bu yolla alır. Microsoft: [kapatmayın](https://learn.microsoft.com/en-us/windows/iot/iot-enterprise/optimize/services) |
| Compatibility Appraiser görevleri ve InventorySvc | Windows, sana bir sonraki sürümü sunup sunamayacağına bunlarla karar verir. FACEIT de desteklenen bir sürüm ister |
| Dosya Geçmişi, Windows Yedekleme ve ebeveyn denetimlerini kapatmak | Yedeklerini ve aile ayarlarını durdurmak bize düşmez |
| Defender simgesini gizlemek | Korumanın kapandığını görmenin en hızlı yolu odur |
| "Oturum açıkken yeniden başlatma" ilkesi | [Windows 11 için geçerli değil](https://learn.microsoft.com/windows/deployment/update/waas-restart). Yerine etkin saatler geldi |
| Large Send Offload ve Flow Control'ü kapatmak | Microsoft'un düşük gecikme önerisi [send offload'ı açık bırakmaktır](https://learn.microsoft.com/en-us/windows-server/networking/technologies/network-subsystem/net-sub-performance-tuning-nics). Akış denetimi olmadan dolan kuyruk paket düşürür |
| `StartupDelayInMSec`, `VisualFXSetting`, Cortana, Sohbet ve Copilot ilkeleri, karma gerçeklik servisleri, tetikleyicisi olmayan görevler | Güncel Windows'ta etkisi yok ya da artık bulunmuyor |
| v1.2.0 dahil: kablolu 802.1X, yalnızca IPv6 ağlarda çeviri, izin pencereleri, ekran yansıtma, tarayıcı, Xbox aksesuarı ve akıllı kart servislerini kapatmak | Gerektiğinde başladıkları için kapatmak bir şey kazandırmıyordu; yurtta interneti kesebilir, tarayıcıyı, oyun kolunu ya da e-imza çubuğunu durdurabilirdi |
| v1.2.0 dahil: Widgets ilkesi (`AllowNewsAndInterests`), cihaz sayımı görevleri | Windows bu yazmayı PowerShell'den kabul etmiyor; Widgets'ı zaten Apps adımı kaldırır. Windows Update yeni sürüm sunarken cihaz sayımını kullanır |

### Tek bir PC için değil, tüm oyuncu bilgisayarları için

Servis grupları yalnızca bilgisayarın onlara ihtiyacı yoksa kapanır. Neyin algılandığını **Audit** gösterir.

| Grup | Ne zaman açık kalır |
|---|---|
| Yazıcı | Gerçek bir yazıcı kuruluysa (PDF/XPS sayılmaz). `-Max`, yani **[1] Apply**, yine de kapatır |
| Bluetooth | Bilgisayarda Bluetooth varsa; böylece sonradan aldığın kulaklık da çalışır |
| Wi-Fi / WWAN | Devre dışı bırakılmamış bir kablosuz adaptör varsa **veya** bilgisayar laptopsa |
| Sensörler | Laptopsa (otomatik parlaklık, ekran döndürme) |
| Kalem servisi | Dokunmatik ekran ya da kalem varsa |
| Game Bar, kayıt servisi ve ilkeleri | İşlemci çift CCD'li bir X3D ise (aşağıda) |
| SysMain (Extended) | Windows sabit diskteyse ya da disk türü bilinmiyorsa (önbellek HDD'de işe yarar) |
| Netlogon, NetBIOS | Bilgisayar şirket/okul etki alanına bağlıysa |

Bir denetim çalışmazsa o grup açık kalır.

**Çift CCD'li Ryzen 9 X3D** (7900X3D, 7950X3D, 9900X3D, 9950X3D ve HX3D laptop işlemcileri): V-Cache yalnızca bir CCD'dedir ve Windows'un oyunu oraya yerleştirmesi gerekir. AMD'nin 7000 serisi kılavuzu yonga seti sürücüsünü, Oyun Modu'nu ve güncel [Xbox Game Bar uygulamasını](https://www.tomshardware.com/news/amd-ryzen-7000x3d-install-guide) ister; [XDA](https://www.xda-developers.com/your-high-performance-power-plan-might-be-hurting-your-cpus-gaming-performance/) buna Dengeli güç planını ekler. Yeni modellere de aynı şekilde davranılır. CS-FPS-OS bu işlemcilerde `-Extended` ile bile Game Bar'ı kaldırmayı reddeder, **Audit** de dördünü birden denetler.

Algılama Windows'un dilinden bağımsız çalışır. Adaptör ayarları çevrilmiş adları değil, sürücünün kayıt anahtar kelimelerini kullanır.
Ad eşleştirme kültürden bağımsızdır; örneğin Türkçe `I/ı` sorunu yaşanmaz.
Bir grubu zorla açık tutmak için: `scripts\Services.ps1 -KeepWifi -KeepBluetooth -KeepPrinter`.

## 🌐 Ağ adaptörü ayarları

Ayarlar, üreticiden bağımsız olarak kablolu ya da kablosuz her fiziksel adaptöre uygulanır (Intel, Realtek, Killer, Marvell, ASIX ve diğerleri).
Bir ayar yalnızca sürücüde varsa **ve** sürücü o değeri kabul ediyorsa değiştirilir.

| Ayar | Değer | Set | Neden |
|---|---|---|---|
| Energy-Efficient Ethernet, Green Ethernet, Advanced EEE, GigaLite, Power Saving Mode, Auto Disable Gigabit, ULP, SIPS, Reduce Speed On Power Down | kapalı | Varsayılan | Güvenilirlik: Intel, [I225-V'deki hız düşüşlerine karşı](https://www.intel.com/content/www/us/en/support/articles/000093989/ethernet-products.html) EEE'yi kapatmayı önerir. Oyun içinde ölçülmüş bir gecikme kazancı yok |
| Selective Suspend (USB adaptörler) | kapalı | Varsayılan | Askıya alınan USB ağ kartı geç uyanır |
| "Bilgisayar bu aygıtı kapatabilir" | kapalı | Varsayılan | Aynı sorunun Windows tarafı |
| Receive Side Scaling | açık | Varsayılan | Windows varsayılanı; bir şey kapattıysa yeniden açılır |
| Bağlantı katmanı keşfi, LLDP, Dosya ve Yazıcı Paylaşımı bağlamaları | kapalı | Varsayılan | Daha sessiz ve güvenli bir yerel ağ. Diğer bilgisayarlar bu PC'nin paylaştığı dosya ve yazıcılara erişemez, PC ağ haritasında görünmez |
| NetBIOS over TCP/IP | kapalı | Varsayılan | Eski yayın trafiği (etki alanındaki bilgisayarlarda açık kalır) |
| Interrupt Moderation | kapalı | Extended | Her paket hemen kesme üretir. Kazanç mikrosaniyelerle ölçülür; bedeli, indirme sırasında [daha fazla CPU kullanımıdır](https://learn.microsoft.com/en-us/windows-server/networking/technologies/network-subsystem/net-sub-performance-tuning-nics) |
| QoS ilkesi: `cs2.exe` → DSCP 46 | açık | Extended | Yalnızca **kendi** modemin bu işarete öncelik veriyorsa işe yarar; internet sağlayıcın yok sayabilir ya da silebilir. Wi-Fi'da varsayılan eşleme [Voice değil Video kuyruğudur](https://www.rfc-editor.org/rfc/rfc8325.html). Ayrıca bilgisayardaki diğer QoS ilkelerini de her ağda geçerli kılar. Etki alanına bağlı olmayan bir Windows 11'in paketleri gerçekten işaretleyip işaretlemediği doğrulanmadı |

Değiştirilmeyenler: TCP auto-tuning, Nagle/`TcpNoDelay`, send offload, akış denetimi ve alım tamponları. CS2 UDP kullanır (Steam Datagram Relay), klasik TCP ayarlarının ona etkisi yoktur.

**Evde biri indirme ya da yayın yaparken oluşan gecikmeyi bunların hiçbiri çözmez.** O kuyruk modemdedir: herhangi bir "bufferbloat" testiyle ölç, modemde SQM (fq_codel ya da CAKE) açarak veya Wi-Fi yerine kablo kullanarak çöz.

## 🎯 CS2 için ayarlar

- `cs2.exe` tüm Steam kütüphanelerinde aranır ve **yüksek performanslı GPU**'ya atanır. Bu yalnızca iki GPU'lu bilgisayarlarda önemlidir. Oyun için yaptığın diğer grafik ayarları korunur.
- Extended ayrıca **tam ekran iyileştirmelerini kapatır**. CS2'de kazanç gösteren bir ölçüm yok. Diğer uyumluluk ayarların korunur.
- Defender açık kalır ve istisna eklenmez. `-DefenderExclusion` ile CS2 klasörü için istisna eklenebilir; ayrıntı için [Güvenlik](#-güvenlik) bölümüne bak.
- **Oyun Modu açılır**, Game Bar kaydı kapanır. Game Bar uygulaması varsayılan olarak kalır.
- Masaüstünde fare ivmesi kapanır. CS2 zaten raw input kullanır.
- Shift'e beş kez basınca oyunun üstüne Yapışkan Tuşlar penceresi açılmaz. Yapışkan, Filtre ya da Geçiş Tuşları'nı kullanıyorsan veya ayarını değiştirdiysen ona dokunulmaz.
- Windows Update indirmeye ve kurmaya devam eder (FACEIT güncellenmemiş bilgisayarı engeller), ama sürücü yüklemez: ekran kartı, yonga seti ve Wi-Fi sürücülerini kendin güncelle. Etkin saatler 08:00-02:00 olarak ayarlanır, Windows bu sürede kendiliğinden yeniden başlamaz. Etkin saatleri kendin seçtiysen seçimin kalır. Ayarlar'da "kuruluşunuz tarafından yönetiliyor" yazısı görünebilir.
- Delivery Optimization P2P kapanır.
- **Güç planına dokunulmaz.** Kendi planını ya da üreticinin planını kullanmaya devam edersin.

## 🖥️ Ekran kartı

Ekran kartı PCI üretici kimliğinden tanınır (NVIDIA, AMD, Intel). İki ekran kartlı laptoplar da desteklenir.
Bu adım varsayılan olarak **yalnızca rapor verir**: ekran kartı, sürücüsü ve aşağıdaki ayarların durumu. Apply hiçbir ekran kartı ayarını değiştirmez.

| Ayar | CS-FPS-OS ne yapar | Neden |
|---|---|---|
| Donanım hızlandırmalı GPU zamanlaması (HAGS) | İsteğe bağlı: `scripts\GPU.ps1 -Hags`. Yalnızca ekran kartı ve sürücü desteklediğini bildirirse açılır. Yeniden başlatma ister, Restore geri alır. | [Microsoft](https://devblogs.microsoft.com/directx/hardware-accelerated-gpu-scheduling/) belirgin bir fark beklenmemesi gerektiğini söylüyor. Kendi bilgisayarında dene ve ölç. |
| Multiplane overlay (MPO) | Daha önce kapatılmışsa bildirir, asla değiştirmez | Kapatmak ekran titremesine karşı bir geçici çözümdür, FPS ayarı değildir |

Değiştirilmeyenler: ekran kartı sürücüsü, sürücü paneli ayarları, sürücü zaman aşımı (TDR) ve "Pencereli oyunlar için iyileştirmeler". Sonuncusu pencerede çalışan DirectX 10/11 oyunları içindir; Windows Ayarları'ndan açabilirsin.

## 🛡️ Asla dokunmadıkları

FACEIT AC bunların çoğunu denetler, kalanı da Windows'a gerekir.

| Korunan | Neden |
|---|---|
| **TPM 2.0, Secure Boot** | Kasım 2025'ten beri tüm FACEIT oyuncuları için zorunlu |
| **VBS, hypervisor, IOMMU** | FACEIT, VBS ve IOMMU'yu yüksek Elo'dan başlayarak [dalgalar halinde](https://support.faceit.com/hc/en-us/articles/23117181142556) zorunlu kılıyor |
| **Bellek Bütünlüğü (HVCI)** | FACEIT isteyebilir; ayrıca açık içeren sürücüleri çekirdekten uzak tutar. Açık bırak |
| **bcdedit**: `testsigning`, `nointegritychecks`, `debug`, `nx AlwaysOff` ve `hypervisorlaunchtype off` hiç kullanılmaz | Hepsi *"Your Windows kernel has been modified"* hatası verir |
| **Edge ve WebView2 güncellemeleri** | Birçok uygulamanın içindeki tarayıcı motorunun güvenlik düzeltmeleri |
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
| `SystemResponsiveness = 0` | 10'un altı 20'ye yuvarlanır ([Microsoft belgesi](https://learn.microsoft.com/windows/win32/procthread/multimedia-class-scheduler-service)). 10'un bile CS2'de ölçülmüş bir etkisi yok, bu yüzden Extended'da |
| `bcdedit useplatformclock true` (HPET) | Her zaman sorgusunu yavaşlatır. FACEIT'in [bunu geri alma yazısı](https://support.faceit.com/hc/en-us/articles/14605964372124) var. Açıksa **Audit** uyarır |
| `disabledynamictick` / `tscsyncpolicy` | Hata ayıklama seçenekleri, ölçülmüş kazanç yok |
| Timer resolution araçları ("0,5 ms") | Windows 10 2004'ten beri bir programın isteği [yalnızca kendisi için geçerli](https://learn.microsoft.com/en-us/windows/win32/api/timeapi/nf-timeapi-timebeginperiod) ve CS2'nin kendi dosyalarında bu çağrı var |
| `NetworkThrottlingIndex = 0xFFFFFFFF` | Sınır saniyede yaklaşık 10.000 pakettir ve yalnızca medya oynarken geçerlidir. CS2 bunun çok altında kalır |
| `TcpAckFrequency` / `TCPNoDelay` (Nagle) | CS2 UDP kullanır, etkisi yok |
| TCP auto-tuning kapatmak | İndirmeler yavaşlar, oyuna faydası yok |
| `Win32PrioritySeparation = 0x26` | İstemci varsayılanıyla (2) aynı davranış |
| MMCSS "GPU Priority = 8" | Belgelere göre kullanılmıyor |
| HAGS ile büyük FPS artışı | Microsoft belirgin bir fark beklemiyor, bu yüzden burada isteğe bağlı |
| `MouseDataQueueSize` / `KeyboardDataQueueSize` | Gecikme değil, tampon uzunluğu. Küçültmek yalnızca girdi kaybettirebilir |
| MPO kapatmak (`OverlayTestMode`) | Titreme hataları için belgelenmemiş bir anahtar. Kenarlıksız modu yavaşlatabilir |
| MSI modu araçları, zorla Resizable BAR | CS2'de ölçülmüş kazanç yok |
| Bellek sıkıştırmayı ya da sayfa dosyasını kapatmak | Diske daha çok yazılır, bellek dolunca programlar çöker |
| Process Lasso, CPU affinity | CS2 iş parçacıklarını kendisi yerleştirir. Bir CS2 geliştiricisi [bu programı kullanmamalarını istedi](https://cybersport.metaratings.ru/news/razrabotchik-cs2-prosit-igrokov-ne-ispolzovat-programmu-process-lasso-386276/) |
| "FPS için" VBS/HVCI kapatmak | Bulduğumuz iki 2026 CS2 testinde ortalama FPS'te yaklaşık %2-3; karşılığında daha az güvenlik, ayrıca FACEIT oynatmayabilir |

### Başkaları ne ölçtü

Arka plan programları ve CS2 hakkında bulduklarımız. Hepsi tek kişilerin küçük testleri, hiçbirini biz tekrarlamadık.

| Program | Sonuç | Ne yapmalı |
|---|---|---|
| **Discord** | Kapalıyken [%1 low %3-6 daha yüksek, ortalama FPS aynı](https://gamer.origo.hu/2026/02/16/ennyi-fps-t-buksz-ha-cs2-kozben-fut-a-discord/). Ayar aracı satan biri, ayarlanmamış Discord ile [ortalama FPS'in %16 düştüğünü](https://x.com/SynezOS/status/2118830592200491413) söylüyor, buna temkinli yaklaş | Ölçümle desteklenen en iyi aday. Dereceli maçta kapat ya da katmanını (overlay) ve donanım hızlandırmasını kapat. CS-FPS-OS ona dokunmaz: birçok oyuncuya lazım |
| **Tamamen temizlenmiş Windows** | [Normal Windows 147 işlem, %1 low 274,9 FPS; AtlasOS 96 ve 320,9; FSOS-X 90 ve 304,5](https://x.com/ThourCS2/status/2081016131889070318). Ortalama FPS'i en düşük olan ise AtlasOS | Az işlem %1 low değerine yarayabilir, ama bu sürümler işlemlerden çok daha fazlasını değiştirir. En az işlemi olan kazanmadı |
| **Rastgele servis kapatmak** | [Windows'u temizledi, CS2'deki takılmayı düzeltmedi](https://github.com/Danil1ch/Windows-11-CS2-Optimization-Research) | FPS için değil, sade bir bilgisayar için yap |
| **İkinci monitörde tarayıcı, Discord gibi Chromium pencereleri** | Yenileme hızı farklı iki monitörde [sert donmalar](https://github.com/Danil1ch/Windows-11-CS2-Optimization-Research) | Oynarken kapat ya da simge durumuna küçült |
| **NVIDIA Instant Replay** | [Yükünü azaltmak işe yaradı](https://github.com/Danil1ch/Windows-11-CS2-Optimization-Research): daha kısa kayıt, daha düşük bit hızı | Kullanmıyorsan kapat |
| **RGB yazılımı** | SignalRGB: [bir oyunda %0,2 low düştü, başka birinde fark yok](https://tech.yahoo.com/gaming/articles/microstutter-games-rgb-software-might-160017246.html). CS2'de denenmedi | Mümkünse ışık ayarını cihaza kaydet, sonra programı kapat |

## 🧹 Temizlik

`scripts\Clean.ps1` bir günden eski geçici dosyaları siler ve DNS önbelleğini boşaltır. Apply'ın parçası değildir; `-Preview` ne kadar yer açılacağını gösterir.

`scripts\Clean.ps1 -Shaders` ayrıca NVIDIA, AMD, Intel, Windows ve CS2 shader önbelleklerini boşaltır.

| | Ne zaman işe yarar | Ne yapmaz |
|---|---|---|
| Geçici dosyalar | Windows diski dolmak üzereyse | Boş yeri olan diskte FPS kazandırmaz |
| DNS önbelleği | Adresi değişen bir site ya da sunucu bulunamıyorsa | Ping'i düşürmez: maç sırasında DNS kullanılmaz |
| Shader önbellekleri | Yeni ekran kartı sürücüsünden sonra sürekli takılma, bozuk doku ya da çökme varsa | **Düzenli yapılacak bir temizlik değildir.** Takılmayı bu önbellek önler. Silinince CS2 ve diğer oyunlar shader'lar yeniden derlenene kadar daha çok takılır; dereceli maçtan önce birkaç harita oyna |

Kullanılan dosyalar kalır, bağlantılar asla izlenmez. Önbellek sık doluyorsa NVIDIA Denetim Masası'nda *Gölgelendirici Önbellek Boyutu*nu 10 GB ya da üstüne ayarla.

## ↩️ Geri alma

Menü → **[2] Revert** (ya da `scripts\Restore.ps1`). Tüm çalıştırmalar en yeniden başlayarak geri alınır. Şunlar eski haline döner:

- servis başlangıç türleri
- kayıt defteri değerleri
- zamanlanmış görevler
- başlangıç uygulamaları
- ağ adaptörü ayarları, bağlamalar ve QoS ilkesi
- Defender istisnaları (eklediysen)
- Recall özelliği (açıktıysa)
- eski sürümlerin değiştirdiği her şey, bu sürüm artık değiştirmese bile. Tek istisna: ilk sürüm hazırda bekletmeyi kapatıyordu, Restore yalnızca bunu söyler. Açmak için: `powercfg -h on`

Her çalıştırma, **hiçbir şeyi değiştirmeden önce** `C:\ProgramData\CS-FPS-OS\backup-<zaman>.json` dosyasına yedek yazar ve bir Sistem Geri Yükleme noktası oluşturur (saatte bir tane yeter; aynı saatteki ikinci adım yenisini oluşturmaz). Yalnızca o an için Windows'un günde bir nokta sınırı kaldırılır ve hemen geri konur.
Tamamlanan yedekler `C:\ProgramData\CS-FPS-OS\restored\` klasörüne taşınır. Bir şey geri alınamazsa (örneğin USB ağ adaptörü takılı değilse) o girdi yedekte kalır ve Restore bunu söyler. Daha sonra yeniden çalıştır.
Restore her yedeği kullanmadan önce denetler; ayrıntı için [Güvenlik](#-güvenlik) bölümüne bak.

**Kaldırılan uygulamalar geri gelmez.** İstediklerini Microsoft Store'dan yeniden kurabilirsin (Xbox Game Bar: `9NZKPSTSNW4P`).

## 📏 Öncesi ve sonrası

`Audit` şu anki durumu gösterir. **Snapshot** ise arka plan yükünü bir dakika ölçer, böylece karşılaştırabilirsin:

```powershell
.\scripts\Audit.ps1 -Save before      # önce yeniden başlat, 5 dakika bekle, her şeyi kapat
# uygula, yeniden başlat, 5 dakika bekle
.\scripts\Audit.ps1 -Save after
.\scripts\Audit.ps1 -Compare before,after
```

İşlem sayısını, çalışan servisleri, RAM'i, CPU yükünü, bağlam geçişlerini, kesmeleri, DPC süresini ve açılış süresini yalnızca Windows'un kendi araçlarıyla gösterir. **Bu arka plan yüküdür, FPS değildir.** Her tarafta tek açılış varsa sonuç yalnızca o iki açılışı gösterir, bir şey kanıtlamaz; her tarafta üç açılıştan itibaren %95 aralığı da yazılır. Dosyalar: `%LOCALAPPDATA%\CS-FPS-OS\snapshots`.

## ⚙️ Betikler

| Betik | Ne yapar |
|---|---|
| `CS-FPS-OS.ps1` | Menü: Apply ve Revert (yönetici iznini kendisi ister) |
| `scripts\Audit.ps1 [-Html] [-Json] [-OutputFolder <klasör>]` | Salt okunur rapor |
| `scripts\Audit.ps1 -Compare <before.json> [-With <after.json>]` | İki raporu karşılaştırır |
| `scripts\Audit.ps1 -Save <ad>`, `-Compare <a>,<b>` | Arka plan yükünü ölçer, iki ölçümü karşılaştırır |
| `scripts\Audit.ps1 -Connection` | Gecikme nereden geliyor? |
| `scripts\All.ps1 [-Extended] [-Max] [-KeepWifi] [-KeepBluetooth] [-KeepPrinter] [-KeepOneDrive] [-KeepStartup <adlar>] [-DefenderExclusion] [-Hags] [-SkipApps] [-Preview]` | Tüm adımlar |
| `scripts\Services.ps1 [-Extended] [-Max] [-KeepWifi] [-KeepBluetooth] [-KeepPrinter]` | Servisler |
| `scripts\Tweaks.ps1 [-Extended] [-Max] [-KeepOneDrive]` | Kayıt defteri ayarları |
| `scripts\Tasks.ps1 [-Extended] [-KeepOneDrive] [-KeepStartup <adlar>]` | Zamanlanmış görevler + başlangıç uygulamaları |
| `scripts\Network.ps1 [-Extended]` | Ağ adaptörleri |
| `scripts\CS2.ps1 [-Extended] [-DefenderExclusion]` | cs2.exe; isteğe bağlı Defender istisnası |
| `scripts\Svchost.ps1` | Yalnızca svchost birleştirme (`-Extended` içinde de var) |
| `scripts\GPU.ps1 [-Hags]` | Ekran kartı raporu; isteğe bağlı GPU zamanlaması |
| `scripts\Apps.ps1 [-Extended] [-KeepOneDrive]` | Uygulama kaldırma |
| `scripts\Clean.ps1 [-Shaders]` | Geçici dosyalar ve DNS önbelleği; isteğe bağlı shader önbellekleri |
| `scripts\Restore.ps1 [-Retired] [-BackupFile <yol>]` | Geri alma |

Betiklerin her biri yönetici olarak açılmış `powershell -ExecutionPolicy Bypass -File ...` ile tek başına çalıştırılabilir. Her adım betiği `-Preview` da kabul eder; önizleme yönetici izni gerektirmez. Çıkış kodu 1, bir değişikliğin başarısız olduğunu gösterir; hangisi olduğunu `[!]` satırları söyler.
Tüm listeler [`src/profile.psd1`](src/profile.psd1) dosyasındadır; düzenleyerek kendine göre ayarlayabilirsin. Ama girdileri silme, `Retired` listesine taşı: Restore yalnızca listelerde olanı geri alır.
Güvenlik testleri için: `Invoke-Pester .\tests`. CI bu testleri her push'ta PSScriptAnalyzer ve tam bir önizleme çalıştırmasıyla birlikte koşturur. Ayrıca varsayılan ve Extended setlerini tek kullanımlık bir Windows makinesinde gerçekten uygular (uygulama kaldırma ve adaptör ayarları hariç), geri alır, v1.1.0'ın yazdığı biçimdeki bir yedeği de geri alır ve fark kalırsa hata verir.

Her çalıştırma, yedeğinin yanına bir kayıt dosyası da yazar: `C:\ProgramData\CS-FPS-OS\log-<zaman>.txt`.

## 🔒 Güvenlik

CS-FPS-OS yönetici olarak çalışır. Bu yüzden hem çalıştırması hem geri alması güvenli olacak şekilde tasarlandı. Tehdit modelinin tamamı [SECURITY.md](SECURITY.md) dosyasında.

- **Korumalı yedekler.** `C:\ProgramData\CS-FPS-OS` klasörüne yalnızca Administrators ve SYSTEM erişebilir. Restore her yedeğin sahibini denetler ve yalnızca CS-FPS-OS'un kendisinin yazabileceği girdileri uygular. Klasöre bırakılmış sahte bir yedekle başka ayarlar değiştirilemez.
- **Varsayılan olarak antivirüs kör noktası yok.** Defender açık kalır ve istisna eklenmez. `-DefenderExclusion` CS2 klasörünü taramadan çıkarır. Ancak Steam kütüphanelerine kullanıcı yazabildiği için zararlı yazılım o klasörde Defender'dan saklanabilir. Kazancı yalnızca biraz daha hızlı yüklemedir.
- **Güvenlik yamaları gelmeye devam eder.** Windows Update, Edge ve WebView2 güncellenmeyi sürdürür. Windows Update duraklatılmaz, yalnızca etkin saatlerde yeniden başlatmaz.
- **Extended'ın bir bedeli var.** svchost birleştirme servisleri yeniden ortak işlemlere koyar ve aralarındaki yalıtımı zayıflatır. Hata raporları ve tanılama kapanır.
- **Kernel bütünlüğüne dokunulmaz.** `bcdedit` kullanılmaz; VBS/HVCI/Secure Boot/TPM ve exploit korumaları değiştirilmez. Testler ve CI bunu zorunlu kılar.
- **Doğru hesap.** Yönetici izni veren hesap oturum açmış oyuncu değilse uyarı alırsın. Aksi halde kullanıcıya özel ayarlar yanlış profile yazılırdı.

## ⚠️ Çalıştırmadan önce oku

- **Bu PC bir CS2 makinesine dönüşür.** Varsayılan setle şunlar gider:
  - bu bilgisayara Uzak Masaüstü ve uzaktan yönetim
  - bu bilgisayardan dosya ve yazıcı paylaşımı
  - mobil etkin nokta, UPnP ile yayınlama/keşif ve büyük olasılıkla WSL2, Windows Sandbox ve Hyper-V içinde internet
  - gerçek yazıcı yoksa PDF'ye yazdırma (`-KeepPrinter` açık tutar)
  - Win+R komut geçmişi ve Dosya Gezgini arama geçmişi
  - konum ve "cihazımı bul"
  - Xbox ağ oturumu (Game Pass, Minecraft ve başka oyunlar buna ihtiyaç duyar)
  - Widgets, Copilot, Teams ve kaldırılan diğer uygulamalar
  - açık kalacaklar listesinde olmayan uygulamaların otomatik başlaması
- `-Extended` ile [yukarıdaki tabloda](#-varsayılan-ve-extended) yazanlar da gider.
- **Windows Home:** Microsoft, "Windows Update'ten sürücü gelmesin" ve etkin saatler ilkelerini yalnızca Pro ve üstü için belgeliyor. Etkin saatlerini Ayarlar'dan da seç.
- **Desteklenmeyen:** Windows Insider sürümleri (FACEIT desteklemez).
- **Windows sürümü:** FACEIT Windows 10'u hâlâ kabul ediyor, ama [yalnızca Extended Security Updates açık 22H2'yi ve yalnızca Ekim 2027'ye kadar](https://support.faceit.com/hc/en-us/articles/23117181142556). Windows 11 **24H2 Home ve Pro** [artık güncelleme almıyor](https://learn.microsoft.com/windows/release-health/windows11-release-information): 25H2 ya da 26H2 kur. **Audit** bunu denetler.
- **Şirket veya okul bilgisayarları:** Etki alanı girişi algılanır ve korunur, ama önce BT birimine sor.
- **Aylık Windows güncellemesini kurmaya devam et.** FACEIT bunu kontrol eder.
- **Yasaklı sürücüler yine yasaktır.** Şu yazılımlar FACEIT'te *Forbidden driver* hatası verir: eski MSI Afterburner (RTCore64), WinRing0 kullanan RGB ve fan araçları, Interception. FACEIT, [güncel MSI Afterburner'ın sorunsuz olduğunu](https://support.faceit.com/hc/en-us/articles/360014237259) söylüyor. CS-FPS-OS sürücü kurmaz ve kaldırmaz.
- Sorumluluk kullanıcıya aittir. Apply'dan sonra geri yükleme noktasının oluştuğunu kontrol et.

Donanım denetimleri ve bağlantı testi fikri [licaNy/licanyfps-optimizer](https://github.com/licaNy/licanyfps-optimizer) projesinden geldi; ondan kod ya da ayar alınmadı.

<sub>Valve veya FACEIT ile bağlantısı yoktur. Counter-Strike, Valve Corporation'ın ticari markasıdır. İkon Simple Icons'tan alınmıştır.</sub>
