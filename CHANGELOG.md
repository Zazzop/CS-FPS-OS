# Changelog

## 1.6.0 (2026-12-31)

### Added
- `scripts\Background.ps1`: lists the software of other companies that starts with Windows, with its memory and processor use, and switches off only what you pick. Anti-cheat, drivers, antivirus, VPN and security updates are refused. Restore undoes it. It is not part of [1] Apply.
- `-Max`: AutoPlay service (`ShellHWDetection`) off. One small service fewer, no FPS.
- `-Max`, used by [1] Apply: **the UAC prompt is off** ("Never notify"). Programs get administrator rights without asking, malware included. No FPS. `EnableLUA` stays on. Restore undoes it.

## 1.5.0 (2026-12-29)

### Fixed
- "Allow the computer to turn off this device" was never switched off: the command was called with a parameter it does not have, so the Network step reported a failure on every PC with that setting.
- Removing apps printed an error for almost every app ("copy for new users"), although all of them were removed.

### Added: `-Max`, used by [1] Apply
- **The Search window is off**, with the Windows policy "Fully disable Search UI": typing in Start and Win+S do nothing. Open apps from the Start menu list. Not yet measured how many processes this saves.
- The data usage service (`DusmSvc`) is off: no data usage page and no data limits.

### Added
- Extended: Resume (continuing from a phone) off.
- Apps step, not undoable. Default: Widgets runtime, AI Hub, 3D Builder, Sway, Network Speed Test and four old Bing apps. Extended: Microsoft 365 companions, Windows 365, Journal, Whiteboard, PC Manager, and preinstalled apps such as Netflix, Prime Video, Disney+, Amazon, TikTok, Instagram, Facebook, LinkedIn and Candy Crush.
- Shorter README with an animated before/after chart. Everything else moved to `docs/DETAILS.md`, with what other people measured about background programs and CS2.
- Process counts measured on a clean Windows 11 26H2 virtual machine.
- A test that every Windows command is called only with parameters it has.

## 1.4.0 (2026-12-29)

### Changed
- **The menu has two choices: [1] Apply and [2] Revert.** It had 17 plus a switch. Everything that left the menu is still a script in `scripts\`.
- **[1] Apply now always includes the Extended set and `-Max`**, for the fewest Windows processes. It lists what it does, what it costs and which apps it removes, and needs `YES`. `P` shows every change without making it. For the milder set run `scripts\All.ps1` without switches.

### Added: `-Max`, used by [1] Apply
- Printing services off even when a printer is installed (`-KeepPrinter` keeps them).
- Services of Hyper-V, WSL, VMware, VirtualBox and Docker off. The hypervisor, `HvHost` and VBS are not touched: FACEIT asks for them.

### Added (Extended set)
- Startup apps from the Store are switched off too, such as Spotify or WhatsApp. The same exceptions as for other startup apps apply, `-KeepStartup` included. Restore undoes it.
- Telemetry services of PC makers: Intel Computing Improvement Program and telemetry agent, HP Touchpoint Analytics, Dell Data Vault and NVIDIA telemetry of old drivers.
- Dolby and DTS sound apps stay on at sign-in.

## 1.3.0 (2026-12-28)

### If you used version 1.2.0 or older
Run `scripts\Restore.ps1 -Retired` (or **[R]** in the menu). It undoes only what this version no longer changes.

### Added
- **[M]** in the menu, or `scripts\Svchost.ps1`: svchost grouping without the rest of the Extended set. Restore undoes it.
- Audit shows what the process count is made of (svchost, other Windows, drivers and apps), whether svchost grouping is on, and when it is set but still waits for a restart.
- Audit looks for what really costs FPS: memory without XMP/EXPO, one memory module, a processor or memory limit in msconfig, hard disks, full drives, old graphics drivers, devices without a driver. Report only.
- **[N]** or `Audit.ps1 -Connection`: pings router, internet and the three nearest CS2 relays and says where lag starts.
- **[C]** or `scripts\Clean.ps1`: deletes temp files older than a day and empties the DNS cache. **[F]** or `-Shaders` also empties the shader caches, for use after a new driver or with constant stutter.
- Audit: IOMMU (DMA protection), which FACEIT asks more and more players for.

### No longer changed (Restore still undoes them)
- `dot3svc`, `IpxlatCfgSvc`, `ConsentUxUserSvc`, `DevicePickerUserSvc`, `DevicesFlowUserSvc`, `stisvc`, `WiaRpc`, `XboxGipSvc` and the smart card services: on-demand, so nothing was saved, and each could break something.
- The Widgets policy: Windows refuses the write from PowerShell, so the step reported a failure. The Apps step removes Widgets.
- Device census tasks. Blocking phone linking (`EnableMmx`) moved to Extended.

### Fixed
- **Audit as administrator stopped with an error at the end when Defender had no exclusions, so [H] saved no report.**
- Logitech G HUB was switched off at sign-in. More antivirus, VPN, cooling and headset software is kept too.
- A Windows account called Asus, MSI, Lenovo... kept every startup app.
- `fdPHost` stays on when there is a printer: network printers are found through it.
- When another account elevates, or the kind of disk is unknown, the printer services and SysMain stay on.
- An app that could only be removed for one account is reported as such.
- README: "35-45 processes" and "17-21 svchost" with `-Extended` were not measured on Windows 11. The numbers now come from a calculation on one Windows 11 laptop and say so.
- After applying, the program asks for Restart instead of "reboot": Shut down does not restart the services when Fast Startup is on.

## 1.2.0 (2026-12-24)

### If you used version 1.1.0 or older
Run `scripts\Restore.ps1 -Retired` (or **[R]** in the menu). It undoes only what this version no longer changes, above all the disabled Edge and WebView2 updaters. A full Restore still undoes everything.

### Added
- **Default and Extended sets.** Changes that are unproven, or that cost a feature or isolation, now need `-Extended` or **[E]** in the menu: svchost grouping, Search indexer, SysMain, crash reports, diagnostics, connected devices, clipboard history, smart card, background Store apps, `SystemResponsiveness`, interrupt moderation, DSCP 46, fullscreen optimizations, OneDrive, Xbox Game Bar and apps that can hold your data.
- Sticky, Filter and Toggle Keys hotkeys off, unless you use or customised them.
- Active hours 08:00-02:00, unless you chose your own.
- Startup apps in the Startup folders are handled too, not only the Run keys. `-KeepStartup` keeps the ones you name.
- `Audit.ps1 -Save` and `-Compare`: background load before and after.
- Audit: unsupported Windows versions, display refresh rate below the maximum, forced platform clock, Secure Boot certificate status, Defender idle scans, startup apps including Store apps (read-only), and the four things a dual-CCD X3D CPU needs.
- GPU step: reports the GPU, its driver, GPU scheduling (HAGS) and multiplane overlay. It changes nothing unless you ask: `-Hags` or **[G]** turns GPU scheduling on when the GPU and driver support it, and Restore undoes it.
- Audit reports: `Audit.ps1 -Html -Json` or **[H]** saves the result, `-Compare before.json [-With after.json]` shows what changed. The files hold no computer name, user name or address.
- Audit: end of security updates per Windows version and edition, GPU and driver, Game Mode, number of backups.
- Exit code 1 when a change or a restore failed. Duration of each step.

### Changed
- The old values are on the disk before the first change of a step, and the file is replaced in one go. A crash no longer loses them.
- A backup remembers whose per-user settings it holds. Restore from another account leaves those in the backup instead of writing them to the wrong profile.
- OneDrive stays when another account is signed in. Nothing is started from a folder that a normal program can write to.
- A failed or stopped step is counted and reported, and the next step still runs.
- Restore keeps what it could not put back in the backup instead of filing the backup away. A damaged backup no longer stops the others. A network adapter that is not connected is waited for.
- `cs2.exe`: your other compatibility flags and graphics settings are kept. `HIGHDPIAWARE` is no longer added.
- Xbox Game Bar is never removed on dual-CCD X3D CPUs, and stays by default on all others.
- OneDrive stays by default, and always when Desktop, Documents or Pictures are backed up to it.
- Bluetooth and Wi-Fi services stay when the PC has the radio, even if nothing is paired or connected.
- Telemetry policy is 1 ("required only"), the lowest level Home and Pro honour.
- One restore point per hour instead of one per step.
- FACEIT text: Windows 10 22H2 with ESU is accepted until October 2027. DSCP 46 lands in the Wi-Fi Video queue, not Voice.

### No longer changed (Restore still undoes them)
- Edge and WebView2 updaters, Compatibility Appraiser and InventorySvc, File History and Windows Backup, parental controls, Defender tray icon.
- Large Send Offload and Flow Control.
- `NoAutoRebootWithLoggedOnUsers`, `StartupDelayInMSec`, `VisualFXSetting`, and Cortana, Chat, Copilot and Teams policies that do nothing on current Windows.
- Services and tasks that are gone from Windows, disabled by default or without a trigger.

### Fixed
- Restore stopped with an error when there was exactly one backup.
- The menu printed an error under its last line.
- The error preference of a normal PC hid refused writes: they were counted as done.
- Printer detection no longer depends on the Spooler, the service it decides about.
- The Phone Link component had a wrong package name.

## 1.1.0 (2026-12-11)
See the [release notes](https://github.com/Zazzop/CS-FPS-OS/releases/tag/v1.1.0).
