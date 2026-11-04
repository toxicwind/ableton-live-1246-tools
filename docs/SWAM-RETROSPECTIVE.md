# SWAM Orchestra Bundle v3.12.1 [R2R] — Install Retrospective

**Date:** 2026-11-04
**Machine:** Windows 11 (beebe), Ableton Live 12.4.16 Suite
**Bundle:** `C:\vst back ups\Audio Modeling - SWAM Orchestra Bundle v3.12.1 [R2R]`
**Scaffold:** `scripts/swam-lib.psm1` + `scripts/Invoke-SwamSetup.ps1` (this repo)

---

## TL;DR

The plugins were never broken. The hosts file had a leftover
`0.0.0.0 backend.audiomodeling.com` block entry from an older release, and
R2R v3.12.1 **scans the hosts file and refuses to start when it finds one**.
Removing that single line fixed everything. One bundle component
(String Sections v1.6.1) was also missing and was silently installed.

---

## Timeline of the failure

1. Older SWAM releases required blocking `backend.audiomodeling.com` via the
   hosts file. A line was added at some point.
2. R2R's 2026 releases changed strategy: the license is now a unified
   `AM_KeyStore.swmk` file and the plugins **detect hosts-file blocks and
   abort** (anti-tamper, documented in `R2R.txt` under `[Access Block]`).
3. Result: every SWAM plugin "no longer worked" in Ableton with no obvious
   error — the log only showed normal load lines, and the failure was
   inside the plugin UI (silent refusal).

## What the diagnosis actually looked like

- `Get-ItemProperty HKLM:\...\Uninstall\*` → 3 of 4 products registered
  (Brass, Strings, Woodwinds 3.12.1). String Sections missing.
- `%APPDATA%\Audio Modeling\UserData\AM_KeyStore.swmk` present (4079 bytes) →
  registration had already run.
- `C:\Users\Public\Documents\Audio Modeling\Software Center\AM_Config.xml` present.
- Ableton `Log.txt` showed `plugin processor successfully loaded` for SWAM
  plugins — **loading was fine; the block was at plugin startup**, which
  pointed away from Ableton/VST3 issues entirely.
- `Select-String hosts` → the smoking gun.

## Fixes applied

| # | Fix | How |
|---|-----|-----|
| 1 | Removed `0.0.0.0 backend.audiomodeling.com` from hosts | `Repair-SwamHosts` (elevated; hosts is admin-writable only) |
| 2 | Silent-installed missing String Sections v1.6.1 | `Setup SWAM String Sections v1.6.1.exe /SILENT /NORESTART` → exit 0 |

## Non-obvious facts worth remembering

- **String Sections is content-only.** It ships Section presets/IRs/`.mon`
  files loaded *inside* the solo string plugins — no separate `.vst3`.
  Don't expect new plugin files after installing it; check
  `C:\Users\Public\Documents\Audio Modeling\AMData\Sections\String Sections\`.
- **Two VST3 layouts coexist:**
  - `VST3\Audio Modeling\*.vst3` — new v3.12.1 bundle-format plugins (33).
  - `VST3\SWAM\*.vst3` — a **junction** to the old 2021 SymLink bundle in
    `C:\vst back ups\SWAM Engine...\SWAM\C\...` (15 legacy v2 flat files +
    old `Strings\` subfolder). Ableton scans both. If legacy v2 duplicates
    become annoying, remove the junction — the new bundle doesn't need it.
- **Keystore is unified since 2026:** one `AM_KeyStore.swmk` for all Audio
  Modeling products. Can't mix legit/cracked; legit updates call home.
- **AAX needs a firewall block** (public only); VST2/VST3/standalone are
  covered by the R2R System Network Block Runtime (installed, v1.5.0).
- Plugins talk to each other over **winsock2 multicast** (`224.0.0.173:9001`
  per `AM_CommonSettings.xml`) for Ambiente room sync — don't block private
  network or you lose cross-instance features.

## The scaffold (what exists now)

```
scripts/swam-lib.psm1        # module — source of truth for paths + helpers
scripts/Invoke-SwamSetup.ps1 # one-shot: repair hosts → install missing → register → verify
```

Functions:

- `Get-SwamState` — full snapshot: installed products, VST3 counts per
  folder, keystore, hosts, R2R System, String Sections dir.
- `Install-SwamBundle` — idempotent silent installs (skips registered
  products; `-WhatIf` supported).
- `Register-Swam` — runs `R2R\AMSC_Register.exe`, verifies keystore.
- `Repair-SwamHosts` — strips Audio Modeling block lines from hosts.
- `Test-SwamInAbleton` — parses newest `Live 12.4.x\Preferences\Log.txt`
  for distinct loaded SWAM plugins + suspicious failure lines.

Usage:

```powershell
pwsh -File scripts\Invoke-SwamSetup.ps1 -VerifyOnly   # check only
pwsh -File scripts\Invoke-SwamSetup.ps1               # full repair (elevated)
```

## Verification results (2026-11-04)

- `Get-SwamState`: 4/4 products registered, hosts clean, keystore 4079 B,
  R2R System ✓, 33 v3.12.1 VST3s + 15 legacy v2 VST3s.
- `Test-SwamInAbleton`: 3 distinct SWAM plugins loaded in the last session
  (Bass Clarinet 3, Bassoon 3, Cello 3), **zero failure lines**.
- Remaining manual step: Ableton → Preferences → Plug-Ins → VST3 rescan to
  surface the full 33-plugin list in the browser.

## If it breaks again

1. `pwsh -File scripts\Invoke-SwamSetup.ps1 -VerifyOnly` — read the state.
2. `HostsBlocked: True` → run the script without `-VerifyOnly` (elevated).
3. `KeyStoreExists: False` → run `Register-Swam` (AMSC_Register.exe).
4. Plugins load but show demo/limitation → keystore stale; re-register.
5. New Ableton version → add its `Live 12.x.x` log dir to
   `$script:AbletonLogDirs` in `swam-lib.psm1`.
