# SWAM Orchestra Bundle scaffold library
# Source of truth for paths + shared helpers. Dot-source from the task scripts.

$script:BundleRoot = "C:\vst back ups\Audio Modeling - SWAM Orchestra Bundle v3.12.1 [R2R]"
$script:R2RDir     = Join-Path $BundleRoot "R2R"

$script:Vst3Root   = "C:\Program Files\Common Files\VST3"
$script:AmRoot     = "C:\Program Files\Audio Modeling"
$script:AmPublic   = "C:\Users\Public\Documents\Audio Modeling"
$script:AmAppData  = Join-Path $env:APPDATA "Audio Modeling"
$script:KeyStore   = Join-Path $AmAppData "UserData\AM_KeyStore.swmk"
$script:HostsFile  = "C:\Windows\System32\drivers\etc\hosts"

$script:Setups = @(
    @{ Name = "Solo Brass";       Exe = "Setup SWAM Solo Brass V3 v3.12.1.exe";     Uninstall = "Audio Modeling SWAM Solo Brass V3" }
    @{ Name = "Solo Strings";     Exe = "Setup SWAM Solo Strings V3 v3.12.1.exe";   Uninstall = "Audio Modeling SWAM Solo Strings V3" }
    @{ Name = "Solo Woodwinds";   Exe = "Setup SWAM Solo Woodwinds V3 v3.12.1.exe"; Uninstall = "Audio Modeling SWAM Solo Woodwinds V3" }
    @{ Name = "String Sections";  Exe = "Setup SWAM String Sections v1.6.1.exe";    Uninstall = "Audio Modeling SWAM String Sections" }
)

$script:AbletonLogDirs = @(
    (Join-Path $env:APPDATA "Ableton\Live 12.4.16\Preferences"),
    (Join-Path $env:APPDATA "Ableton\Live 12.4.7\Preferences"),
    (Join-Path $env:APPDATA "Ableton\Live 12.4.6\Preferences")
)

function Get-SwamState {
    <# Snapshot of everything the scaffold cares about. #>
    $uninstalls = Get-ItemProperty "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*",
        "HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*" -ErrorAction SilentlyContinue |
        Where-Object { $_.DisplayName -match 'Audio Modeling' }

    [pscustomobject]@{
        BundleRoot        = $BundleRoot
        InstalledProducts = $uninstalls | ForEach-Object { "$($_.DisplayName) $($_.DisplayVersion)" }
        Vst3Solo          = @(Get-ChildItem (Join-Path $Vst3Root "SWAM") -Filter "*.vst3" -ErrorAction SilentlyContinue).Count
        Vst3Strings       = @(Get-ChildItem (Join-Path $Vst3Root "SWAM\Strings") -Filter "*.vst3" -ErrorAction SilentlyContinue).Count
        Vst3Woodwinds     = @(Get-ChildItem (Join-Path $Vst3Root "Audio Modeling") -Filter "*.vst3" -ErrorAction SilentlyContinue).Count
        StringSectionsDir = Test-Path (Join-Path $AmRoot "SWAM String Sections")
        SoftwareCenterCfg = Test-Path (Join-Path $AmPublic "Software Center\AM_Config.xml")
        KeyStoreExists    = Test-Path $KeyStore
        KeyStoreSize      = if (Test-Path $KeyStore) { (Get-Item $KeyStore).Length } else { 0 }
        HostsBlocked      = (Select-String -Path $HostsFile -Pattern "audiomodeling|audio-modeling" -ErrorAction SilentlyContinue) -ne $null
        R2RSystem         = (Get-ItemProperty "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*" -ErrorAction SilentlyContinue |
            Where-Object { $_.DisplayName -eq "R2R System" }) -ne $null
    }
}

function Install-SwamBundle {
    <# Silent-install every bundle component that isn't already registered. #>
    [CmdletBinding(SupportsShouldProcess)]
    param()

    $uninstalls = (Get-ItemProperty "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*",
        "HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*" -ErrorAction SilentlyContinue).DisplayName

    foreach ($s in $Setups) {
        $exe = Join-Path $BundleRoot $s.Exe
        if (-not (Test-Path -LiteralPath $exe)) { Write-Warning "missing installer: $exe"; continue }
        if ($uninstalls -contains $s.Uninstall) { Write-Host "[skip] $($s.Name) already installed"; continue }

        if ($PSCmdlet.ShouldProcess($s.Exe, "silent install")) {
            Write-Host "[install] $($s.Name) ..."
            $p = Start-Process -FilePath $exe -ArgumentList "/SILENT /NORESTART" -Wait -PassThru
            if ($p.ExitCode -ne 0) { Write-Warning "$($s.Name) exited $($p.ExitCode)" }
        }
    }
}

function Register-Swam {
    <# Run the R2R keygen/registration tool (AMSC_Register.exe). #>
    $reg = Join-Path $R2RDir "AMSC_Register.exe"
    if (-not (Test-Path -LiteralPath $reg)) { throw "AMSC_Register.exe not found in $R2RDir" }
    Write-Host "[register] running AMSC_Register.exe ..."
    Start-Process -FilePath $reg -Wait
    if (-not (Test-Path $KeyStore)) { Write-Warning "keystore still missing after register: $KeyStore" }
    else { Write-Host "[ok] keystore present ($((Get-Item $KeyStore).Length) bytes)" }
}

function Repair-SwamHosts {
    <# R2R: hosts entries for Audio Modeling make the plugins refuse to start. Remove them. #>
    $lines = Get-Content $HostsFile
    $bad = $lines | Where-Object { $_ -match "audiomodeling|audio-modeling" }
    if (-not $bad) { Write-Host "[ok] hosts clean"; return }
    Write-Host "[fix] removing $($bad.Count) hosts entries"
    ($lines | Where-Object { $_ -notmatch "audiomodeling|audio-modeling" }) |
        Set-Content $HostsFile -Encoding ASCII
}

function Test-SwamInAbleton {
    <# Scan the newest Ableton log for SWAM load results. #>
    $log = Get-ChildItem $AbletonLogDirs -Filter "Log.txt" -ErrorAction SilentlyContinue |
        Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if (-not $log) { Write-Warning "no Ableton Log.txt found"; return }

    Write-Host "[log] $($log.FullName)"
    $loads = Select-String -Path $log.FullName -Pattern "plugin processor successfully loaded: Audio Modeling '([^']+)'" |
        ForEach-Object { $_.Matches[0].Groups[1].Value } | Sort-Object -Unique
    Write-Host "[loaded] $($loads.Count) distinct SWAM plugins:"
    $loads | ForEach-Object { "  $_" }

    $errs = Select-String -Path $log.FullName -Pattern "SWAM|Audio Modeling" |
        Where-Object { $_.Line -match "fail|denied|licen|demo|expire|crash|terminat" }
    if ($errs) { Write-Warning "$($errs.Count) suspicious SWAM log lines:"; $errs | Select-Object -Last 10 | ForEach-Object { $_.Line } }
    else { Write-Host "[ok] no SWAM failure lines in log" }
}

Export-ModuleMember -Function Get-SwamState, Install-SwamBundle, Register-Swam, Repair-SwamHosts, Test-SwamInAbleton
