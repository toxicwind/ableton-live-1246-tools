# Ableton Preferences - backup + swap (Windows)
# Swaps Ableton's Preferences.cfg from saved presets (the victorino62 pattern, Windows-native).
$CFG = Join-Path $env:APPDATA 'Ableton\Live 12.4.6\Preferences\Preferences.cfg'
$PRESETS = "$PSScriptRoot\presets"
New-Item -ItemType Directory -Path $PRESETS -Force | Out-Null

if ($args.Count -eq 0) {
    Write-Output "Usage:"
    Write-Output "  prefs-swap.ps1 backup        - save current (known-good) Preferences.cfg"
    Write-Output "  prefs-swap.ps1 apply <name>  - apply a saved preset cfg"
    Write-Output "  prefs-swap.ps1 list          - list saved presets"
    exit
}
switch ($args[0]) {
    'backup' {
        $tag = Get-Date -Format 'MMdd-HHmm'
        # avoid clobbering the active cfg with a stale one: quit Live first
        $dest = Join-Path $PRESETS "Preferences.Max.$tag.cfg"
        Copy-Item $CFG $dest -Force
        Write-Output "Saved current cfg -> $dest"
    }
    'apply' {
        $n = $args[1]
        $src = Get-ChildItem $PRESETS -Filter "*$n*" -ErrorAction SilentlyContinue | Select-Object -First 1
        if (-not $src) { Write-Output "preset not found for '$n'"; break }
        # quit Ableton before swapping (Safe to leave if not running)
        Get-Process 'Ableton Live 12 Suite' -ErrorAction SilentlyContinue | Stop-Process -Force
        Start-Sleep -Seconds 1
        Copy-Item $src.FullName $CFG -Force
        Write-Output "Applied preset -> $CFG"
    }
    'list' {
        Get-ChildItem $PRESETS -Filter '*.cfg' | Select-Object Name, Length, LastWriteTime
    }
}