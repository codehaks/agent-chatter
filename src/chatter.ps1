#Requires -Version 7.0
<#
.SYNOPSIS
    Switches the Agent Chatter profile, or lists the cast.

.EXAMPLE
    chatter.ps1                      # list profiles and show the active one
.EXAMPLE
    chatter.ps1 captain-saltbeard    # switch profile, keep the language
.EXAMPLE
    chatter.ps1 khaleh-jan fa        # switch profile and language (en, fa or mix)
.EXAMPLE
    chatter.ps1 preview              # play both states of the active profile
.EXAMPLE
    chatter.ps1 off                  # silence
#>
[CmdletBinding()]
param(
    [Parameter(Position = 0)][string]$Name,
    [Parameter(Position = 1)][string]$Lang
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$configPath = Join-Path $here 'config.json'
$soundsPath = Join-Path $here 'sounds'
$play = Join-Path $here 'play.ps1'

$config = [ordered]@{ profile = 'default'; lang = 'mix'; player = '' }
if (Test-Path -LiteralPath $configPath) {
    $saved = Get-Content -LiteralPath $configPath -Raw -Encoding utf8 | ConvertFrom-Json
    foreach ($p in $saved.PSObject.Properties) { $config[$p.Name] = $p.Value }
}

$catalog = $null
$catalogPath = Join-Path $soundsPath 'catalog.json'
if (Test-Path -LiteralPath $catalogPath) {
    $catalog = Get-Content -LiteralPath $catalogPath -Raw -Encoding utf8 | ConvertFrom-Json
}
$profiles = @(Get-ChildItem -LiteralPath $soundsPath -Directory |
        Where-Object { Get-ChildItem -LiteralPath $_.FullName -Filter '*.mp3' -File | Select-Object -First 1 } |
        ForEach-Object Name | Sort-Object)

function Get-ProfileLabel([string]$Id) {
    if ($catalog -and $catalog.profiles.PSObject.Properties[$Id]) {
        $p = $catalog.profiles.$Id
        return "$($p.name): $($p.tagline)"
    }
    return ''
}

if (-not $Name) {
    "Active: $($config.profile) ($($config.lang))"
    ''
    $width = ($profiles | Measure-Object -Property Length -Maximum).Maximum
    foreach ($p in $profiles) {
        $marker = if ($p -eq $config.profile) { '*' } else { ' ' }
        "{0} {1}  {2}" -f $marker, $p.PadRight($width), (Get-ProfileLabel $p)
    }
    ''
    'Switch: /chatter <profile> [en|fa|mix]   Hear it: /chatter preview   Silence: /chatter off'
    exit 0
}

$Name = $Name.ToLowerInvariant()

if ($Name -eq 'preview') {
    if ($config.profile -eq 'off') { 'Sounds are off. Pick a profile first.'; exit 0 }
    "Previewing $($config.profile) ($($config.lang)): done, then permission"
    & $play -State done
    Start-Sleep -Seconds 4
    & $play -State permission
    exit 0
}

if ($Name -ne 'off' -and $Name -notin $profiles) {
    "Unknown profile '$Name'. Choose one of: $($profiles -join ', '), off"
    exit 1
}
if ($Lang) {
    $Lang = $Lang.ToLowerInvariant()
    if ($Lang -notin 'en', 'fa', 'mix') { "Unknown language '$Lang'. Choose en, fa or mix."; exit 1 }
    $config.lang = $Lang
}
$config.profile = $Name
$config | ConvertTo-Json | Set-Content -LiteralPath $configPath -Encoding utf8

if ($Name -eq 'off') {
    'Agent Chatter is off.'
}
else {
    "Agent Chatter: $(Get-ProfileLabel $Name) ($($config.lang))"
    & $play -State done
}
