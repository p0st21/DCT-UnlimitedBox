<#
.SYNOPSIS
  Copies the UnlimitedBox mod into the game's DCTMods folder. Restart the game afterwards: Lua mods load at game start.
.EXAMPLE
  .\deploy.ps1
  .\deploy.ps1 -GamePath "D:\SteamLibrary\steamapps\common\DataCenter Tycoon"
#>
param([string]$GamePath = 'C:\Program Files (x86)\Steam\steamapps\common\DataCenter Tycoon')
$ErrorActionPreference = 'Stop'

if (-not (Test-Path (Join-Path $GamePath 'AITycoon\Binaries\Win64\AITycoon-Win64-Shipping.exe'))) {
  throw "DataCenter Tycoon not found at '$GamePath'."
}
$src = Join-Path $PSScriptRoot 'UnlimitedBox'
$dst = Join-Path $GamePath 'DCTMods\UnlimitedBox'
New-Item -ItemType Directory -Force $dst | Out-Null
# config.json in the game folder holds the player's settings: never overwrite it.
Get-ChildItem -File -Recurse $src | Where-Object { $_.FullName -ne (Join-Path $src 'config.json') } | ForEach-Object {
  $target = Join-Path $dst $_.FullName.Substring($src.Length + 1)
  New-Item -ItemType Directory -Force (Split-Path $target) | Out-Null
  Copy-Item $_.FullName $target -Force
}
Write-Host "UnlimitedBox copied to $dst. Restart the game to load it."
