# Ableton Live 12.4.6 Toolkit

Headless tooling for managing a Windows Ableton Live 12.4.6 install:
headless patching, deterministic license generation, dependency analysis,
and Windows Defender disable scripts.

> These tools modify your own software on your own machine. Understand what
> each script does before running it. Back up your data first.

---

## Layout

```
AbletonLive-12.4.6-Tools/
├── README.md                      ← this file
├── requirements.txt               ← Python deps
└── scripts/
    ├── disable_defender_permanent.ps1   ← Persistently disable Windows Defender
    ├── patch_headless.py                ← Patch the Live exe (R2R key swap)
    ├── gen_license.py                   ← Generate an Authorize.auz license
    └── dep_walk.py                      ← Parse PE imports & check DLL deps
```

## Deobfuscation / RE tools (git submodules)

The Ableton 12.4.6 executable is packed at the section-header level. These
submodules help unpack / analyze it. Clone with submodules:

```
git clone --recurse-submodules <repo-url>
# or after clone:
git submodule update --init --recursive
```

| Tool             | Path                 | Purpose |
|------------------|----------------------|---------|
| UPX              | `tools/upx`          | Detect/unpack UPX-style packing |
| Detect-It-Easy   | `tools/detect-it-easy` | Identify packer/compiler/protector |
| flare-floss      | `tools/flare-floss`  | Deobfuscate embedded/obfuscated strings |
| capa             | `tools/capa`         | Detect capabilities & obfuscation patterns |
| ableton-git      | `tools/ableton-git`  | git wrapper managing Ableton project settings (git-lfs samples, .als XML diff) |
| LT theme (PSW5)  | `tools/lt-theme-psw` | Real Ableton `.ask` theme ports |

## Requirements

- Windows 10/11, PowerShell, Python 3.11+
- `pip install -r requirements.txt` (installs `cryptography`)

## ✅ Working recipe (verified)

Ableton Live 12 Suite 12.4.6 runs + authorizes as **Suite** on Windows 11 build 26200
after a clean install:

1. **Remove all prior installs + registry uninstall keys**, then run the installer fresh:
   `Ableton Live 12 Suite Installer.exe /SILENT /NORESTART` (6.5 GB, wait for completion).
   → the fresh exe verifies clean (`SHA1 989d9dfd...`) and **launches fine**.
2. **Patch the exe** with the Audiowarez `ABLETON PATCHER.exe` (a genuine drag-drop/R2R tool,
   not my `patch_headless.py` — the fresh 12.4.6 key region differs from the hardcoded one):
   `"$PATCHER" "C:\ProgramData\Ableton\Live 12 Suite\Program\Ableton Live 12 Suite.exe"`
   → exe SHA becomes `6e5f1a9885d06086...`.
3. **Write a BOM-free `Unlock.json`** for the machine HWID `2104-CB6B-24A6-4E73-B8A5-BA5A`
   (found in any existing `Unlock\Unlock.json` as `challenge_code`), response lines from the
   keygen `.auz` (449 lines). **Must be UTF-8 WITHOUT BOM** (a BOM makes Live log
   `Failed to decode license data: Unexpected UTF-8 BOM`).
4. Launch → log shows `Licensing: Processed license line (accepted): …` + `Installed variant: Suite`.

Gotchas that caused endless "crashes" earlier:
- A UTF-8 BOM in `Unlock.json` is rejected.
- `patch_headless.py` only works if the installed exe still contains the hardcoded
  `DefaultOriginalPublicKey` (the fresh 12.4.6 build does not → 0 matches). Use the Audiowarez patcher.
- `"Core Library is incomplete" / "not in database yet"` on first run is a one-time
  content index build; let Live finish scanning.

## Post-setup: performance, theme & stem separation

Verified working setup after authorization.

### Max-settings (apply)
`scripts/apply_max_settings.cmd` (run as Admin) sets the scriptable OS-level max-audio
settings and prints the in-app settings to set:
- Power scheme → **High Performance** (prevents CPU throttling → crackles)
- Disable Windows audio enhancements (latency)
- Confirm ASIO4ALL + consolidated VST2/VST3 folders
- Prints the exact Ableton Preferences to set (monospace above: ASIO driver, 128 buffer,
  VST3 + custom VST2 folders, theme, Multi-Core Audio).

### Low-latency audio (ASIO)
Ableton defaults to `MME/DirectX` → ~90–280 ms latency (unusable). Install the universal
ASIO driver and select it in Live:

```
winget install --id MichaelTippach.ASIO4ALL
```

Then in Live: **Preferences → Audio → Driver Type: ASIO** (ASIO4ALL). Re-open the
ASIO control panel to pick the Windows output (headphones/speakers) → latency drops to
~5–10 ms. Routing follows the Windows default output, so swapping headphones/speakers
in Windows Just Works.

### Evangelion Unit-01 theme
A custom `.ask` (plain XML) was generated from the 12.4.6 schema (dark charcoal base,
EVA purple `#7A3BD5` / Unit-01 green `#9ACD32` / lime `#B5FF63` / arm-panel orange
`#E2943B`) and installed to:
`C:\ProgramData\Ableton\Live 12 Suite\Resources\Themes\Evangelion Unit-01.ask`
Select it under **Preferences → Look/Feel → Theme** (requires a Live restart to appear).
Note: third-party Ableton `.ask` themes go in that same folder.

### Stem separation
Live 12's built-in stem separation is powered by the exe (`SeparateStems`,
`SeparateStemsToNewAudioTracks`) + `DirectML.dll`. It is **not a browser device**:
right-click an audio clip → **Separate → Drums / Harmony / Melody**.

## Usage

### 1. Patch the executable (headless)

Replaces the embedded Ableton public key with the R2R key inside
`Ableton Live 12 Suite.exe`. Creates a `.bak` backup automatically.

```
python scripts/patch_headless.py
```

The target path is hard-coded to:
`C:\ProgramData\Ableton\Live 12 Suite\Program\Ableton Live 12 Suite.exe`
Edit the `exe` variable at the top of the script if your install is elsewhere.

### 2. Generate a license (.auz)

You first need the machine **Hardware ID** (24 hex chars, e.g. `1111-1111-1111-1111-1111-1111`),
which Ableton shows in Preferences → Licenses & Updates → **Authorize Offline**.

```
python scripts/gen_license.py 1111-1111-1111-1111-1111-1111 --version 12 --edition Suite --out Authorize.auz
```

Drag the generated `Authorize.auz` onto the Live window to authorize.

### 3. Analyze dependencies

Parses the PE import table and reports which DLLs resolve on the system —
useful when the app crashes during CRT/startup init.

```
python scripts/dep_walk.py
```

### 4. Disable Windows Defender (permanent, restart-friendly)

Run as Administrator. Disables real-time/behavior/block-at-first-seen/IOAV/script/
archive scanning, sets Group Policy disable keys, and adds folder exclusions.

```
powershell -ExecutionPolicy Bypass -File scripts/disable_defender_permanent.ps1
```

---

## Notes

- The Ableton install used to live under `C:\Program Files\Ableton\Live` and
  `J:\Ableton\Live 12 Suite`; the good install is in
  `C:\ProgramData\Ableton\Live 12 Suite` (that is what the Start Menu shortcut points to).
- On this machine, Ableton fast-fails (`ucrtbase.dll`, `0xc0000409`) right after
  `Options: initialization done` when launched with a config migrated from an older
  Live version; a fresh `AppData\Roaming\Ableton\Live 12.4.6` config is required.
- License generation replicates `rufoa/ableton` `kg.py` and was cross-verified.
---

## SWAM Orchestra Bundle (R2R) — install/verify scaffold

PowerShell scaffolding for the Audio Modeling SWAM Orchestra Bundle v3.12.1 [R2R]
(bundle lives in `C:\vst back ups\Audio Modeling - SWAM Orchestra Bundle v3.12.1 [R2R]`).

### Files
- `scripts/swam-lib.psm1`      — module: state snapshot, silent installer, register, hosts repair, Ableton log check
- `scripts/Invoke-SwamSetup.ps1` — one-shot: repair hosts -> install missing -> register -> verify

### Usage
``powershell
# check only (no changes)
pwsh -File scripts\Invoke-SwamSetup.ps1 -VerifyOnly

# full install/repair (elevated recommended — hosts file needs admin)
pwsh -File scripts\Invoke-SwamSetup.ps1
``

### Gotchas encoded in the scaffold
- **hosts file block entries** (`0.0.0.0 backend.audiomodeling.com`) make all SWAM plugins refuse to start — R2R versions scan for them. `Repair-SwamHosts` removes them.
- **String Sections v1.6.1 is content-only** (Section presets/IRs inside the solo string plugins) — no separate .vst3 is expected.
- License keystore: `%APPDATA%\Audio Modeling\UserData\AM_KeyStore.swmk` (must exist, ~4 KB).
- `C:\Program Files\Common Files\VST3\SWAM` may be a **junction** to the old 2021 SymLink bundle — legacy v2 flat .vst3 files there are expected to coexist with the v3.12.1 bundles in `VST3\Audio Modeling`.
- Verify with `Test-SwamInAbleton`: scans the newest `%APPDATA%\Ableton\Live 12.4.x\Preferences\Log.txt` for `plugin processor successfully loaded: Audio Modeling` lines.
