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

## Requirements

- Windows 10/11, PowerShell, Python 3.11+
- `pip install -r requirements.txt` (installs `cryptography`)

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