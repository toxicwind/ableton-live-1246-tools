$ErrorActionPreference = 'Continue'
$log = 'C:\Users\Snacky\AppData\Local\Temp\kilo\defender_perma.log'
function W($m){ Write-Output $m; Add-Content $log $m }

W "=== Permanent Defender Disable $(Get-Date -Format o) ==="

# 1. Disable all monitoring/preference layers (survives restart as persistent prefs)
try {
    Set-MpPreference -DisableRealtimeMonitoring $true -ErrorAction Stop
    W "Realtime monitor: OFF"
} catch { W "ERR realtime: $_" }
try {
    Set-MpPreference -DisableBehaviorMonitoring $true
    W "Behavior monitor: OFF"
} catch { W "ERR behavior: $_" }
try {
    Set-MpPreference -DisableBlockAtFirstSeen $true
    W "BlockAtFirstSeen: OFF"
} catch { W "ERR BAFS: $_" }
try {
    Set-MpPreference -DisableIOAVProtection $true
    W "IOAV (download scan): OFF"
} catch { W "ERR IOAV: $_" }
try {
    Set-MpPreference -DisableScriptScanning $true
    W "Script scanning: OFF"
} catch { W "ERR scriptscan: $_" }
try {
    Set-MpPreference -DisableIntrusionPreventionSystem $true
    W "IPS: OFF"
} catch { W "ERR IPS: $_" }
try {
    Set-MpPreference -DisableArchiveScanning $true
    W "Archive scanning: OFF"
} catch { W "ERR archscan: $_" }
try {
    Set-MpPreference -MAPSReporting 0
    W "MAPS: off"
} catch { W "ERR maps: $_" }

# 2. Registry Group Policy (persistent across restart, DWORDs)
$def = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender'
try {
    New-Item -Path $def -Force -EA SilentlyContinue | Out-Null
    Set-ItemProperty -Path $def -Name 'DisableAntiSpyware' -Value 1 -Type DWord -EA SilentlyContinue
    Set-ItemProperty -Path $def -Name 'DisableAntiVirus' -Value 1 -Type DWord -EA SilentlyContinue
    W "GPO DisableAntiSpyware/AntiVirus = 1"
} catch { W "ERR GPO: $_" }

$rt = "$def\Real-Time Protection"
try {
    New-Item -Path $rt -Force -EA SilentlyContinue | Out-Null
    Set-ItemProperty -Path $rt -Name 'DisableRealtimeMonitoring' -Value 1 -Type DWord -EA SilentlyContinue
    Set-ItemProperty -Path $rt -Name 'DisableBehaviorMonitoring' -Value 1 -Type DWord -EA SilentlyContinue
    Set-ItemProperty -Path $rt -Name 'DisableOnAccessProtection' -Value 1 -Type DWord -EA SilentlyContinue
    Set-ItemProperty -Path $rt -Name 'DisableScanOnRealtimeEnable' -Value 1 -Type DWord -EA SilentlyContinue
    W "GPO Real-Time Protection disabled"
} catch { W "ERR GPO RT: $_" }

$spy = "$def\SpyNet"
try {
    New-Item -Path $spy -Force -EA SilentlyContinue | Out-Null
    Set-ItemProperty -Path $spy -Name 'DisableBlockAtFirstSeen' -Value 1 -Type DWord -EA SilentlyContinue
    Set-ItemProperty -Path $spy -Name 'SpyNetReporting' -Value 0 -Type DWord -EA SilentlyContinue
    W "GPO SpyNet disabled"
} catch { W "ERR GPO SpyNet: $_" }

# 3. Disable WinDefend service (persistent, restart-friendly)
try {
    New-Item -Path 'HKLM:\SYSTEM\CurrentControlSet\Services\WinDefend' -Force -EA SilentlyContinue | Out-Null
    Set-ItemProperty -Path 'HKLM:\SYSTEM\CurrentControlSet\Services\WinDefend' -Name 'Start' -Value 4 -Type DWord -EA SilentlyContinue
    W "WinDefend Start=4 (disabled, persistent)"
} catch { W "ERR WinDefend: $_" }

# 4. Disable SecurityHealthService + WdNisSvc + MDCoreSvc
foreach ($svc in @('SecurityHealthService','WdNisSvc','MDCoreSvc','WdFilter','WdBoot','WdNisDrv')) {
    $sp = "HKLM:\SYSTEM\CurrentControlSet\Services\$svc"
    try {
        New-Item -Path $sp -Force -EA SilentlyContinue | Out-Null
        Set-ItemProperty -Path $sp -Name 'Start' -Value 4 -Type DWord -EA SilentlyContinue
        W "Service $svc Start=4"
    } catch { W "ERR svc $svc : $_" }
}

# 5. Show final state
W "--- Final MpPreference ---"
$p = Get-MpPreference
W ("Realtime: " + $p.DisableRealtimeMonitoring)
W ("Behavior: " + $p.DisableBehaviorMonitoring)
W ("BlockAtFirstSeen: " + $p.DisableBlockAtFirstSeen)
W ("IOAV: " + $p.DisableIOAVProtection)
W "--- Final service state ---"
foreach ($s in @('WinDefend','SecurityHealthService','WdNisSvc')) {
    $x = Get-Service -Name $s -EA SilentlyContinue
    if ($x) { W ("{0}: {1} (StartType {2})" -f $s, $x.Status, $x.StartType) }
}
W "=== DONE ==="