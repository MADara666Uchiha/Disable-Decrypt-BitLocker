param(
    [string]$MountPoint = "C:",
    [switch]$Wait
)

$ErrorActionPreference = "Stop"

function Test-IsAdmin {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($identity)
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Show-BitLockerStatus {
    param([string]$Drive)

    Write-Host ""
    Write-Host "=== BitLocker status for $Drive ==="
    manage-bde -status $Drive
}

if (-not (Test-IsAdmin)) {
    Write-Error "Run this script from an elevated PowerShell window: right-click PowerShell and choose 'Run as administrator'."
    exit 1
}

if (-not (Get-Command Disable-BitLocker -ErrorAction SilentlyContinue)) {
    Write-Error "The BitLocker PowerShell cmdlets are not available on this system."
    exit 1
}

Write-Host "This will turn BitLocker protection off and start decrypting $MountPoint."
Write-Host "The decryption runs in the background and may take a while."

Show-BitLockerStatus -Drive $MountPoint

$volume = Get-BitLockerVolume -MountPoint $MountPoint
if ($volume.VolumeStatus -eq "FullyDecrypted" -or $volume.EncryptionPercentage -eq 0) {
    Write-Host ""
    Write-Host "$MountPoint is already fully decrypted."
    exit 0
}

Write-Host ""
Write-Host "Starting BitLocker disable/decryption..."
Disable-BitLocker -MountPoint $MountPoint

Show-BitLockerStatus -Drive $MountPoint

if ($Wait) {
    Write-Host ""
    Write-Host "Watching decryption progress. Press Ctrl+C to stop watching; decryption will continue in the background."

    do {
        Start-Sleep -Seconds 30
        $volume = Get-BitLockerVolume -MountPoint $MountPoint
        Write-Host ("{0} encrypted remaining: {1}%" -f $MountPoint, $volume.EncryptionPercentage)
    } while ($volume.EncryptionPercentage -gt 0)

    Write-Host ""
    Write-Host "Decryption complete."
    Show-BitLockerStatus -Drive $MountPoint
}
else {
    Write-Host ""
    Write-Host "Decryption has been requested. To check progress later, run:"
    Write-Host "  manage-bde -status $MountPoint"
    Write-Host ""
    Write-Host "Or rerun this script with -Wait to watch progress:"
    Write-Host "  .\Disable-BitLocker-C.ps1 -Wait"
}
