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
$d="$env:TEMP\CS-FPS-OS"; iwr https://github.com/Zazzop/CS-FPS-OS/archive/refs/heads/main.zip -OutFile "$d.zip"
Expand-Archive "$d.zip" $d -Force; & "$d\CS-FPS-OS-main\Run.bat"
```

Or download the ZIP, extract it and double-click **`Run.bat`**.

```
[1] Audit    - process count, RAM, FACEIT readiness (changes nothing)
[2] Apply    - strip Windows for CS2 + FACEIT
[3] Restore  - undo the last Apply
```

**Order:** Audit → Apply → **reboot** → Audit.

## 🔪 What it removes

| Area | What happens |
|---|---|
| **Services (~130)** | Telemetry (DiagTrack, WER, PCA, diagnostics), Xbox, Search indexer, SysMain, maps and location, sensors, phone and wallet, remote desktop and registry, WinRM, SMB server, UPnP/SSDP, P2P, smart card, mixed reality, Edge updaters, and per-user sync, contact and clipboard-history services |
| **svchost grouping** | `SvcHostSplitThresholdInKB = 0xFFFFFFFF` merges ~70 `svchost.exe` into ~20 |
| **Apps (~50)** | Copilot, Widgets, Teams, Outlook, Clipchamp, Xbox apps and Game Bar, Phone Link, Bing apps, Solitaire, Office hub, To Do, Maps, Camera, Feedback Hub, Dev Home, Quick Assist and more, for all users and new users |
| **OneDrive** | Uninstalled. Your files stay in the OneDrive folder. Use `-KeepOneDrive` to skip this. |
| **Scheduled tasks (~30)** | Compatibility Appraiser, CEIP, disk diagnostics, feedback, maps, flighting, family safety, Edge and OneDrive updaters |
| **Startup apps** | Everything is switched off except Steam, FACEIT, Discord, TeamSpeak and GPU, audio and mouse/keyboard software |
| **UI** | No animations, transparency, search box, Task View, Widgets, Chat or Copilot; background UWP apps blocked |
| **Policies** | Telemetry 0, no ads or suggestions, no consumer app installs, Recall off, Game DVR off |

Hardware groups detect themselves:

- **Wi-Fi, Bluetooth and printing** stay on if they are in use.
- On a wired PC with no paired Bluetooth devices and no real printer, they are disabled too.
- Force them on with `-KeepWifi`, `-KeepBluetooth` or `-KeepPrinter`.

## 🎯 What it tunes for CS2

- **Ultimate Performance** power plan, plus:
  - no USB selective suspend
  - no PCIe link power saving
  - no sleep or disk timeouts
  - hibernation and Fast Startup off
- `cs2.exe` is found in every Steam library. It gets **fullscreen optimizations off** and the **high-performance GPU**.
- A **Defender exclusion** covers the CS2 folder and `cs2.exe`. Defender stays on.
- **Game Mode on**, Game Bar and DVR off.
- `SystemResponsiveness = 10`. This is the real minimum: anything lower is clamped to 20.
- Mouse acceleration off on the desktop (CS2 itself uses raw input).
- Windows Update stays on but never restarts the PC by itself and never pushes drivers.
- Delivery Optimization P2P is off.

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
| **Mitigations, vulnerable driver blocklist** | Kernel-integrity checks |
| **Audio, network, firewall, WMI, TextInput, camsvc, CaptureService** | Sound, internet, login screen, Discord mic and screen share |

## 🚫 Myths it skips on purpose

| Tweak | Reality |
|---|---|
| `SystemResponsiveness = 0` | Values under 10 are clamped to 20. Microsoft documents this. |
| `bcdedit useplatformclock true` (HPET) | Causes stutter |
| `disabledynamictick` / `tscsyncpolicy` | No measurable gain |
| `NetworkThrottlingIndex = 0xFFFFFFFF` | Placebo on modern NICs |
| `Win32PrioritySeparation = 0x26` | Already the client default |
| "GPU Priority = 8" in MMCSS | Documented as *not used* |
| Disabling VBS/HVCI "for FPS" | FACEIT stops letting you play |

## ↩️ Undo

`Run.bat` → **[3] Restore**. This puts back every:

- service start type
- registry value
- scheduled task
- startup entry
- Defender exclusion
- power plan

The backup lives in `C:\ProgramData\CS-FPS-OS\` (`latest.json` plus a timestamped copy). A System Restore point is also created before Apply.

**Removed apps are not restored.** Reinstall the ones you want from Microsoft Store.

## ⚙️ Command line

```powershell
.\CS-FPS-OS.ps1 -Mode Audit
.\CS-FPS-OS.ps1 -Mode Apply -Yes [-KeepWifi] [-KeepBluetooth] [-KeepPrinter] [-KeepOneDrive] [-SkipAppx]
.\CS-FPS-OS.ps1 -Mode Restore [-BackupFile C:\ProgramData\CS-FPS-OS\backup-....json]
```

All changes are data in [`src/profile.psd1`](src/profile.psd1). Edit the lists to make it yours.

## ⚠️ Read before you run

- **This PC becomes a CS2 machine.** You lose:
  - Search indexing
  - Remote Desktop
  - file sharing (SMB server)
  - Xbox apps
  - clipboard history
  - Phone Link
  - Widgets and Copilot
- **Not supported:**
  - Windows Insider builds (FACEIT does not support them)
  - PCs joined to a work or school domain
  - Windows 10: FACEIT requires Windows 11 since Oct 2026
- **Keep installing the monthly Windows update**: FACEIT checks it.
- **Forbidden drivers are still forbidden.** Old MSI Afterburner (RTCore64), WinRing0-based RGB and fan tools, and Interception trigger FACEIT's *Forbidden driver* error. CS-FPS-OS does not install or remove drivers.
- Use at your own risk. Make sure the restore point exists before you rely on it.

## Sources

- FACEIT: [security requirements](https://support.faceit.com/hc/en-us/articles/12452232454940-Enabling-Security-Requirements), [missing updates](https://support.faceit.com/hc/en-us/articles/360014237719), [kernel modified](https://support.faceit.com/hc/en-us/articles/360014174880), [forbidden drivers](https://support.faceit.com/hc/en-us/articles/360014237259), [service cannot be started](https://support.faceit.com/hc/en-us/articles/360014177880)
- Microsoft: [svchost grouping](https://learn.microsoft.com/windows/application-management/svchost-service-refactoring), [per-user services](https://learn.microsoft.com/windows/application-management/per-user-services-in-windows), [service guidance](https://learn.microsoft.com/windows/iot/iot-enterprise/optimize/services), [MMCSS](https://learn.microsoft.com/windows/win32/procthread/multimedia-class-scheduler-service)
- Community research: [valleyofdoom/PC-Tuning](https://github.com/valleyofdoom/PC-Tuning), [ChrisTitusTech/winutil](https://github.com/ChrisTitusTech/winutil), [ntdevlabs/tiny11builder](https://github.com/ntdevlabs/tiny11builder), [Raphire/Win11Debloat](https://github.com/Raphire/Win11Debloat)

<sub>Not affiliated with Valve or FACEIT. Counter-Strike is a trademark of Valve Corporation. The icon comes from Simple Icons.</sub>
