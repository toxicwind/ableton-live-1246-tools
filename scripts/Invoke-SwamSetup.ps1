# One-shot: install missing SWAM components, register, verify.
# Run from an elevated PowerShell:
#   pwsh -File .\Invoke-SwamSetup.ps1 [-VerifyOnly]

param([switch]$VerifyOnly)

$ErrorActionPreference = "Stop"
Import-Module (Join-Path $PSScriptRoot "swam-lib.psm1") -Force

$state = Get-SwamState
$state | Format-List

if ($VerifyOnly) { Test-SwamInAbleton; return }

if (-not $state.R2RSystem) {
    Write-Warning "R2R System runtime not installed — install TEAM.R2R.Network.Block.Runtime first (VST2/VST3 rely on it)."
}

Repair-SwamHosts
Install-SwamBundle
Register-Swam

Write-Host "`n=== post-install state ==="
Get-SwamState | Format-List

Write-Host "`nNext: launch Ableton, rescan VST3 (Preferences -> Plug-Ins), then run:"
Write-Host "  pwsh -File .\Invoke-SwamSetup.ps1 -VerifyOnly"
