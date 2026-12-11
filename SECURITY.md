# Security

CS-FPS-OS runs as administrator and changes system settings. This page describes what it trusts, what it protects, and how to report a problem.

## Reporting a vulnerability

Open a [private security advisory](https://github.com/Zazzop/CS-FPS-OS/security/advisories/new). Do not file a public issue for a vulnerability.

## Security model

| Threat | Protection |
|---|---|
| A tampered download | Install from a tagged release and check the file's SHA-256 against the release notes before you run it. |
| Scripts edited after download, before elevation | Run CS-FPS-OS from a folder only you can write to. The menu asks for elevation once. It runs nothing from outside its own folder. |
| A planted backup that turns Restore into an arbitrary registry writer | The backup folder `C:\ProgramData\CS-FPS-OS` is locked to Administrators and SYSTEM, with inheritance off. Restore skips any backup not owned by Administrators or SYSTEM. It also rejects every entry that CS-FPS-OS could not have written: registry paths outside the profile, unknown services or tasks, adapter keywords outside the list. |
| Weakening anti-cheat or kernel integrity | The code never runs `bcdedit` and never changes VBS, HVCI, Secure Boot, TPM, mitigations or the vulnerable-driver blocklist. `tests/Static.Tests.ps1` enforces this, and CI runs it on every push. |
| Falling behind on patches | Windows Update keeps downloading and installing. Only automatic restarts while you are signed in are blocked. FACEIT also refuses unpatched systems. |
| Antivirus blind spots | Defender stays on, and no exclusion is added by default. `-DefenderExclusion` excludes the CS2 folder. Steam libraries are user-writable, so malware could hide there. Use it only if you accept that. |
| Settings applied to the wrong account | If the signed-in user differs from the elevated account (for example, a parent typed an admin password), CS-FPS-OS warns you. Per-user settings would go to the admin profile. |

## What it does not protect against

- **Malware already running as administrator.** It can change anything, including these scripts.
- **App removal.** Removing apps cannot be undone by Restore. Use **Preview ALL** first.
