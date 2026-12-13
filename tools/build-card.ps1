<#
.SYNOPSIS
    Lay out a Frameo SD card from a mounted card, your ADB public key, and a built payload APK.

.EXAMPLE
    .\build-card.ps1 -Card E:\ -PubKey $HOME\.android\adbkey.pub -Apk .\out\sd\Frameo_utilities\<payload>.apk

.EXAMPLE
    .\build-card.ps1 -Card E:\ -PubKey $HOME\.android\adbkey.pub -Apk .\payload.apk -Force
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$Card,
    [Parameter(Mandatory)][string]$PubKey,
    [Parameter(Mandatory)][string]$Apk,
    [switch]$Force
)

$ErrorActionPreference = 'Stop'

$root      = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
$nameFile  = Join-Path $root 'payload\payload-apk-name.txt'
$setup     = Join-Path $root 'payload\adb_setup'
$configSrc = Join-Path $root 'payload\frameo_utilities.config'

foreach ($p in @($Card, $PubKey, $Apk, $nameFile, $setup, $configSrc)) {
    if (-not (Test-Path -LiteralPath $p)) { throw "not found: $p" }
}

$apkName = (Get-Content -LiteralPath $nameFile -Raw).Trim()
if (-not $apkName) { throw 'payload APK name file is empty' }

$utilDir  = Join-Path $Card 'Frameo_utilities'
$setupDst = Join-Path $Card 'adb_setup'
$apkDst   = Join-Path $utilDir $apkName

# Refuse to shadow an existing payload unless told to replace it: a stale
# adb_setup at the card root wins over a new one, because the payload locates
# itself with `find -maxdepth 2`, first match.
if (-not $Force) {
    foreach ($existing in @($setupDst, $apkDst)) {
        if (Test-Path -LiteralPath $existing) {
            throw "already present: $existing`nWipe the card, or re-run with -Force to replace."
        }
    }
}

$keyLines = @(Get-Content -LiteralPath $PubKey | Where-Object { $_.Trim() -ne '' })
if ($keyLines.Count -ne 1) { throw "$PubKey must contain exactly one key line (found $($keyLines.Count))" }

New-Item -ItemType Directory -Force -Path $utilDir | Out-Null

# Write config and key as ASCII without a BOM; a UTF-8 BOM breaks the parser.
[System.IO.File]::WriteAllText((Join-Path $utilDir 'frameo_utilities.config'), "auto_run=action_update_version`n", (New-Object System.Text.ASCIIEncoding))
[System.IO.File]::WriteAllText((Join-Path $Card 'adbkey'), ($keyLines[0] + "`n"), (New-Object System.Text.ASCIIEncoding))

Copy-Item -LiteralPath $setup -Destination $setupDst -Force
Copy-Item -LiteralPath $Apk   -Destination $apkDst   -Force

# The payload must not carry CRLF, or /system/bin/sh refuses it.
$bytes = [System.IO.File]::ReadAllBytes($setupDst)
if ($bytes -contains 13) { throw 'adb_setup has CRLF line endings; convert to LF before copying' }

$hash = (Get-FileHash -LiteralPath $setupDst -Algorithm SHA256).Hash.ToLower()

Write-Host ''
Write-Host "card ready at $Card"
Write-Host ''
Write-Host ("  adb_setup                {0} bytes  sha256 {1}" -f (Get-Item -LiteralPath $setupDst).Length, $hash)
Write-Host ("  adbkey                   {0} bytes" -f (Get-Item -LiteralPath (Join-Path $Card 'adbkey')).Length)
Write-Host ("  frameo_utilities.config  {0} bytes" -f (Get-Item -LiteralPath (Join-Path $utilDir 'frameo_utilities.config')).Length)
Write-Host ("  payload APK              {0} bytes" -f (Get-Item -LiteralPath $apkDst).Length)
Write-Host ''
Write-Host "Insert the card with the frame running, wait 5-10 seconds, then look for"
Write-Host "'APK successfully installed' and read result.txt at the card root."
