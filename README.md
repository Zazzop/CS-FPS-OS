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

---

**CS-FPS-OS** turns a normal Windows 11 install into a machine that does one job: **CS2 on Steam with FACEIT AC**.
It goes as far as the AtlasOS / Tiny11 school of debloating, but it stops where FACEIT starts checking.
Stripped builds such as AtlasOS, ReviOS and Tiny11 fail FACEIT with *"missing security updates"*, TPM or HVCI errors. CS-FPS-OS does not.

| | Stock Windows 11 | After CS-FPS-OS |
|---|---|---|
| Processes at idle | 130–160 | **~35–45** (Defender on) |
| `svchost.exe` | 70–95 | **~20** |
| Idle RAM | 3–4.5 GB | **~1.5–2 GB** |
| FACEIT AC | works | **works** |

*The numbers are typical, not guaranteed: GPU, audio and peripheral software adds its own processes. Run **Audit** before and after to see yours.*

## ⚡ Install

PowerShell, **as administrator**:

```powershell
$v='v1.1.0'; $sha='B47DC5F8C36964B81956E07855CFED1948823414D61F609C9379716D97A3A55A'; $z="$env:TEMP\CS-FPS-OS-$v.zip"; $d="$env:TEMP\CS-FPS-OS-$v"
iwr "https://github.com/Zazzop/CS-FPS-OS/releases/download/$v/CS-FPS-OS-$v.zip" -OutFile $z -UseBasicParsing
if ((Get-FileHash $z -Algorithm SHA256).Hash -ne $sha) { Remove-Item $z; throw 'SHA-256 mismatch: download not trusted' }
Expand-Archive $z $d -Force; powershell -ExecutionPolicy Bypass -File "$d\CS-FPS-OS.ps1"
```

The command installs a pinned release and refuses to run it if the SHA-256 does not match ([release notes](https://github.com/Zazzop/CS-FPS-OS/releases/latest)).

Or download the ZIP from [Releases](https://github.com/Zazzop/CS-FPS-OS/releases/latest), check its SHA-256, extract it, right-click **`CS-FPS-OS.ps1`** and choose **Run with PowerShell**. The menu asks for administrator rights once.

```
[1] Audit         process count, RAM, hardware, network, FACEIT readiness (read-only)
[H] Audit report  same, and saves it to the Desktop as HTML + JSON
[P] Preview ALL   show every change Apply ALL would make (changes nothing)
[2] Apply ALL     every step below (3-8)
[3] Services      disable ~100 unneeded services (hardware-aware)
[4] Tweaks        telemetry, svchost grouping, Widgets, Copilot, Game Bar, mouse, visuals
[5] Tasks         scheduled tasks + startup apps
[6] Network       adapter latency tuning, NetBIOS/discovery off, DSCP for CS2
[7] CS2           fullscreen optimizations off, high-performance GPU
[8] Apps          remove OneDrive + ~50 built-in apps (NOT undoable)
[G] GPU           turn on hardware-accelerated GPU scheduling if supported (optional, reboot)
[9] Restore       undo everything CS-FPS-OS changed (except removed apps)
```

Each menu entry runs one script from [`scripts/`](scripts). Every step makes its own backup, so you can run them one at a time.

**Order:** Audit → **Preview ALL** → Apply ALL (or the steps you want) → **reboot** → Audit.

Every script also takes `-Preview`. It runs the same detection and prints each change it would make, without writing anything.

### Audit reports

Audit changes nothing. It can also save its result and compare two results:

```powershell
.\scripts\Audit.ps1 -Html -Json                    # saves to the Desktop; -OutputFolder <folder> for another place
.\scripts\Audit.ps1 -Compare before.json           # before.json against the PC as it is now
.\scripts\Audit.ps1 -Compare before.json -With after.json
```

- The comparison shows background load (processes, services, RAM) and the checks that changed. It does not measure FPS.
- Audit also warns when a monitor runs below its highest refresh rate, when Game Mode is off, and when your Windows version no longer gets security updates.
- The files contain no computer name, user name or address. Process and adapter names are in them, so look before you share.
- Run it as administrator. Without that, Secure Boot, TPM and boot settings are skipped.

## 🔪 What it removes

| Area | What happens |
|---|---|
| **Services (~105–125)** | Telemetry (DiagTrack, WER, PCA, diagnostics), Xbox, Search indexer, SysMain, maps and location, sensors, phone and wallet, remote desktop and registry, WinRM, SMB server, UPnP/SSDP, P2P, smart card, mixed reality, Edge updaters, and per-user sync, contact and clipboard-history services |
| **svchost grouping** | `SvcHostSplitThresholdInKB = 0xFFFFFFFF` merges ~70 `svchost.exe` into ~20 |
| **Apps (~50)** | Copilot, Widgets, Teams, Outlook, Clipchamp, Xbox apps and Game Bar, Phone Link, Bing apps, Solitaire, Office hub, To Do, Maps, Camera, Feedback Hub, Dev Home, Quick Assist and more, for all users and new users |
| **OneDrive** | Uninstalled. Your files stay in the OneDrive folder. Use `-KeepOneDrive` to skip this. |
| **Scheduled tasks (~30)** | Compatibility Appraiser, CEIP, disk diagnostics, feedback, maps, flighting, family safety, Edge and OneDrive updaters |
| **Startup apps** | Switched off, except: Steam, FACEIT, voice apps, GPU/audio/headset/peripheral software, touchpad drivers, OEM fan and power tools, antivirus, VPNs, password managers and streaming tools |
| **UI** | No animations, transparency, search box, Task View, Widgets, Chat or Copilot; background UWP apps blocked |
| **Policies** | Telemetry 0, no ads or suggestions, no consumer app installs, Recall off, Game DVR off |

### Built for every gaming PC, not one

Service groups switch off only when the PC does not need them. **Audit** shows what was detected.

| Group | Kept when |
|---|---|
| Printing | a real printer is installed (PDF/XPS printers do not count) |
| Bluetooth | any Bluetooth device is paired (headset, controller, mouse) |
| Wi-Fi / WWAN | a wireless adapter is connected, **or** the PC is a laptop |
| Sensors | the PC is a laptop (auto-brightness, rotation) |
| Pen service | a touch screen or pen exists |
| Xbox accessory service | an Xbox controller or wireless adapter is plugged in |
| SysMain | Windows is on a hard disk (prefetch helps HDDs) |
| Netlogon, NetBIOS | the PC is joined to a work/school domain |

Detection works whatever the Windows language. Adapter settings use driver registry keywords, not translated names.
Name matching is culture-invariant: Turkish `I/ı`, for example, cannot break it.
To force a group on: `scripts\Services.ps1 -KeepWifi -KeepBluetooth -KeepPrinter`.

## 🌐 Network adapter tuning

Applied to every physical adapter, wired or wireless, from any vendor (Intel, Realtek, Killer, Marvell, ASIX and others).
A setting is changed only if the driver has it **and** accepts the value.

| Setting | Value | Why |
|---|---|---|
| Energy-Efficient Ethernet, Green Ethernet, Advanced EEE, GigaLite, Power Saving Mode, Auto Disable Gigabit, ULP, SIPS, Reduce Speed On Power Down | off | Power-saving link states add wake-up latency and cause link drops (Intel I225/I226 is notorious) |
| Selective Suspend (USB adapters) | off | A suspended USB NIC needs time to wake |
| Allow the computer to turn off this device | off | Same, at the Windows level |
| Interrupt Moderation | off | Each packet raises an interrupt at once instead of being batched: lower latency, slightly more CPU |
| Flow Control | off | Pause frames can stall the link |
| Large Send Offload v2 (IPv4/IPv6) | off | Large send batches can cause jitter on small packets |
| Receive Side Scaling | on | Spreads receive work across cores |
| Link-Layer Topology Discovery, LLDP, File and Printer Sharing bindings | off | LAN discovery chatter a game PC does not need |
| NetBIOS over TCP/IP | off | Legacy broadcasts (kept on domain PCs) |
| QoS policy: `cs2.exe` → DSCP 46 | on | Wi-Fi WMM puts it in the Voice queue; routers that honour DSCP prioritise it; others ignore it |

Not changed: TCP auto-tuning, Nagle/`TcpNoDelay` and receive buffers. CS2 traffic is UDP (Steam Datagram Relay), so the classic TCP tweaks do nothing for it.

## 🎯 What it tunes for CS2

- `cs2.exe` is found in every Steam library. It gets **fullscreen optimizations off** and the **high-performance GPU**.
- Defender stays on with no exclusions. `-DefenderExclusion` adds one for the CS2 folder: see [Security](#-security).
- **Game Mode on**, Game Bar and DVR off.
- `SystemResponsiveness = 10`. This is the real minimum: anything lower is clamped to 20.
- Mouse acceleration off on the desktop (CS2 itself uses raw input).
- Windows Update keeps downloading and installing (FACEIT blocks unpatched PCs). It only stops restarting while you are signed in, and it never pushes drivers.
- Delivery Optimization P2P is off.
- **The power plan is not touched.** Keep yours, or the one your vendor ships.

## 🖥️ GPU

GPUs are recognised by PCI vendor ID (NVIDIA, AMD, Intel), including laptops with two GPUs.
By default this step **only reports** the GPU, its driver and the state below. Apply ALL changes no GPU setting.

| Setting | What CS-FPS-OS does | Why |
|---|---|---|
| Hardware-accelerated GPU scheduling (HAGS) | Opt-in: menu **[G]** or `-Hags`. Set only if the GPU and driver report support. Needs a reboot. Restore undoes it. | Microsoft says users "should not notice any significant changes". Try it and measure on your PC. |
| Multiplane overlay (MPO) | Reported if someone turned it off, never changed | Turning it off is a workaround for flicker, not an FPS setting |

Not changed: GPU drivers, driver control panel settings, driver timeouts (TDR), and "Optimizations for windowed games". The last one is for DirectX 10/11 games in a window; you can set it in Windows Settings.

## 🛡️ What it never touches (FACEIT checks these)

FACEIT AC blocks the game if any of these are off. `tests/Static.Tests.ps1` stops the code from ever changing them.

| Kept | Why |
|---|---|
| **TPM 2.0, Secure Boot** | Mandatory for every FACEIT player since Nov 2025 |
| **VBS, Memory Integrity (HVCI), hypervisor, IOMMU** | Required at higher Elo, rolling out in waves |
| **bcdedit**: no `testsigning`, `nointegritychecks`, `debug`, `nx AlwaysOff`, `hypervisorlaunchtype off` | Each one causes *"Your Windows kernel has been modified"* or a test-signing block |
| **Windows Update stack** (wuauserv, UsoSvc, WaaSMedic, BITS, CryptSvc, TrustedInstaller) | FACEIT blocks unpatched systems: *"missing important Windows security updates"* |
| **FACEIT service + driver, Steam Client Service** | Without them: *"The service cannot be started"*, VAC errors |
| **W32Time, CryptSvc, root certificates** | A wrong clock breaks signature checks and TPM attestation |
| **Defender, Windows Security UI** | It is the switch for Memory Integrity. Ripping Defender out breaks servicing. |
| **RasMan, SstpSvc, TapiSrv, RasAuto** | PPPoE internet (DSL/fibre in many countries) needs them |
| **UnistoreSvc, UserDataSvc** | Taskbar calendar, Start and Settings |
| **Mitigations, vulnerable driver blocklist** | Kernel-integrity checks |
| **Audio, network, firewall, WMI, TextInput, camsvc, CaptureService** | Sound, internet, login screen, Discord mic and screen share |
| **Power plan** | Left as it is |

## 🚫 Myths it skips on purpose

| Tweak | Reality |
|---|---|
| `SystemResponsiveness = 0` | Values under 10 are clamped to 20. Microsoft documents this. |
| `bcdedit useplatformclock true` (HPET) | Causes stutter |
| `disabledynamictick` / `tscsyncpolicy` | No measurable gain |
| `NetworkThrottlingIndex = 0xFFFFFFFF` | Placebo on modern NICs |
| `TcpAckFrequency` / `TCPNoDelay` (Nagle) | CS2 uses UDP, so it is unaffected |
| TCP auto-tuning disabled | Slower downloads, no game benefit |
| `Win32PrioritySeparation = 0x26` | Already the client default |
| "GPU Priority = 8" in MMCSS | Documented as *not used* |
| Disabling MPO "for FPS" | A flicker workaround. No measured FPS gain that we could find |
| HAGS as a big FPS boost | Microsoft expects no noticeable change, so it is opt-in here |
| Disabling VBS/HVCI "for FPS" | FACEIT stops letting you play |

## ↩️ Undo

Menu → **[9] Restore**. It undoes every run, newest first, and puts back each:

- service start type
- registry value
- scheduled task
- startup entry
- network adapter setting, binding and QoS policy
- Defender exclusion (if you added one)

Each run writes `C:\ProgramData\CS-FPS-OS\backup-<time>.json`, and a System Restore point is created before it.
Restored backups move to `C:\ProgramData\CS-FPS-OS\restored\`.
Entries that Windows refuses to restore stay in the backup, so you can run Restore again.
Restore checks every backup before using it: see [Security](#-security).

**Removed apps are not restored.** Reinstall the ones you want from Microsoft Store.

## ⚙️ Scripts

| Script | Does |
|---|---|
| `CS-FPS-OS.ps1` | Menu (self-elevates) |
| `scripts\Audit.ps1 [-Html] [-Json] [-OutputFolder <folder>]` | Read-only report |
| `scripts\Audit.ps1 -Compare <before.json> [-With <after.json>]` | Compare two reports |
| `scripts\All.ps1 [-KeepWifi] [-KeepBluetooth] [-KeepPrinter] [-KeepOneDrive] [-DefenderExclusion] [-Hags] [-SkipApps] [-Preview]` | Every step |
| `scripts\Services.ps1 [-KeepWifi] [-KeepBluetooth] [-KeepPrinter]` | Services |
| `scripts\Tweaks.ps1` | Registry tweaks |
| `scripts\Tasks.ps1` | Scheduled tasks + startup apps |
| `scripts\Network.ps1` | Network adapters |
| `scripts\CS2.ps1 [-DefenderExclusion]` | cs2.exe tuning; optional Defender exclusion |
| `scripts\GPU.ps1 [-Hags]` | GPU report; optional GPU scheduling |
| `scripts\Apps.ps1 [-KeepOneDrive]` | App removal |
| `scripts\Restore.ps1 [-BackupFile <path>]` | Undo |

Run any of them from an elevated `powershell -ExecutionPolicy Bypass -File ...`. Every step script also accepts `-Preview`, which works without admin rights.
All the lists live in [`src/profile.psd1`](src/profile.psd1). Edit them to make it yours.
Run the safety tests with `Invoke-Pester .\tests`. CI runs them on every push, together with PSScriptAnalyzer and a full preview run.

Each run also writes a log next to its backup: `C:\ProgramData\CS-FPS-OS\log-<time>.txt`.

## 🔒 Security

CS-FPS-OS runs as administrator, so it is built to be safe to run and safe to undo. The full threat model is in [SECURITY.md](SECURITY.md).

- **Hardened backups.** `C:\ProgramData\CS-FPS-OS` is locked to Administrators and SYSTEM. Restore checks each backup's owner. It applies only entries that CS-FPS-OS itself could have written. A planted backup cannot be used to change other settings.
- **No antivirus blind spots by default.** Defender stays on with no exclusions. `-DefenderExclusion` excludes the CS2 folder. Steam libraries are user-writable, so that folder would be a place malware could hide from Defender. The gain is only faster loading.
- **Patches keep flowing.** Windows Update is not paused or set to notify-only. It just stops restarting the PC while you play.
- **Kernel integrity untouched.** There is no `bcdedit`, no VBS/HVCI/Secure Boot/TPM change and no mitigation change. Tests and CI enforce it.
- **Right account.** If the elevated account is not the signed-in gamer, you get a warning before per-user settings go to the wrong profile.

## ⚠️ Read before you run

- **This PC becomes a CS2 machine.** You lose:
  - Search indexing
  - Remote Desktop
  - file sharing (SMB server)
  - Xbox apps
  - clipboard history
  - Phone Link
  - Widgets and Copilot
- **Not supported:** Windows Insider builds (FACEIT does not support them). Windows 10 works, but FACEIT requires Windows 11 since Oct 2026.
- **Work or school PCs:** domain logon is detected and kept, but ask your IT department first.
- **Keep installing the monthly Windows update**: FACEIT checks it.
- **Forbidden drivers are still forbidden.** Old MSI Afterburner (RTCore64), WinRing0-based RGB and fan tools, and Interception trigger FACEIT's *Forbidden driver* error. CS-FPS-OS does not install or remove drivers.
- Use at your own risk. Make sure the restore point exists before you rely on it.

## Sources

- FACEIT: [security requirements](https://support.faceit.com/hc/en-us/articles/12452232454940-Enabling-Security-Requirements), [missing updates](https://support.faceit.com/hc/en-us/articles/360014237719), [kernel modified](https://support.faceit.com/hc/en-us/articles/360014174880), [forbidden drivers](https://support.faceit.com/hc/en-us/articles/360014237259), [service cannot be started](https://support.faceit.com/hc/en-us/articles/360014177880)
- Microsoft: [supported Windows versions](https://learn.microsoft.com/windows/release-health/supported-versions-windows-client), [Home/Pro lifecycle](https://learn.microsoft.com/lifecycle/products/windows-11-home-and-pro), [Enterprise lifecycle](https://learn.microsoft.com/lifecycle/products/windows-11-enterprise-and-education), [display modes](https://learn.microsoft.com/windows/win32/api/winuser/nf-winuser-enumdisplaysettingsw), [svchost grouping](https://learn.microsoft.com/windows/application-management/svchost-service-refactoring), [per-user services](https://learn.microsoft.com/windows/application-management/per-user-services-in-windows), [service guidance](https://learn.microsoft.com/windows/iot/iot-enterprise/optimize/services), [MMCSS](https://learn.microsoft.com/windows/win32/procthread/multimedia-class-scheduler-service), [GPU scheduling](https://devblogs.microsoft.com/directx/hardware-accelerated-gpu-scheduling/), [GPU scheduling support flags](https://learn.microsoft.com/windows-hardware/drivers/ddi/d3dkmdt/ns-d3dkmdt-d3dkmt_wddm_2_7_caps), [windowed game optimizations](https://support.microsoft.com/topic/3f006843-2c7e-4ed0-9a5e-f9389e535952)
- Community research: [valleyofdoom/PC-Tuning](https://github.com/valleyofdoom/PC-Tuning), [ChrisTitusTech/winutil](https://github.com/ChrisTitusTech/winutil), [ntdevlabs/tiny11builder](https://github.com/ntdevlabs/tiny11builder), [Raphire/Win11Debloat](https://github.com/Raphire/Win11Debloat)

<sub>Not affiliated with Valve or FACEIT. Counter-Strike is a trademark of Valve Corporation. The icon comes from Simple Icons.</sub>
