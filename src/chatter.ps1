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
    chatter.ps1 random               # a different character each time, from the whole cast
.EXAMPLE
    chatter.ps1 random khaleh-jan goal-machine fa   # ...only from these, in Farsi
.EXAMPLE
    chatter.ps1 preview              # play both states of the active profile
.EXAMPLE
    chatter.ps1 off                  # silence
#>
[CmdletBinding()]
param(
    [Parameter(Position = 0)][string]$Name,
    [Parameter(Position = 1, ValueFromRemainingArguments)][string[]]$Rest
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$configPath = Join-Path $here 'config.json'
$soundsPath = Join-Path $here 'sounds'
$play = Join-Path $here 'play.ps1'

$config = [ordered]@{ profile = 'default'; lang = 'en'; player = '' }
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

$pool = @(if ($config.Contains('pool')) { $config.pool })
function Get-ActiveLabel {
    if ($config.profile -ne 'random') { return "$($config.profile) ($($config.lang))" }
    $who = if ($pool.Count) { $pool -join ', ' } else { 'the whole cast' }
    return "random from $who ($($config.lang))"
}

if (-not $Name) {
    "Active: $(Get-ActiveLabel)"
    ''
    $width = ($profiles | Measure-Object -Property Length -Maximum).Maximum
    foreach ($p in $profiles) {
        $active = $p -eq $config.profile -or ($config.profile -eq 'random' -and ($pool.Count -eq 0 -or $p -in $pool))
        $marker = if ($active) { '*' } else { ' ' }
        "{0} {1}  {2}" -f $marker, $p.PadRight($width), (Get-ProfileLabel $p)
    }
    ''
    'Switch: /chatter <profile> [en|fa|mix]   Shuffle: /chatter random [profiles...]   Hear it: /chatter preview   Silence: /chatter off'
    exit 0
}

$Name = $Name.ToLowerInvariant()
$words = @($Rest | Where-Object { $_ } | ForEach-Object { $_.ToLowerInvariant() })

if ($Name -eq 'preview') {
    if ($config.profile -eq 'off') { 'Sounds are off. Pick a profile first.'; exit 0 }
    "Previewing $(Get-ActiveLabel): done, then permission"
    & $play -State done
    Start-Sleep -Seconds 4
    & $play -State permission
    exit 0
}

if ($Name -ne 'off' -and $Name -ne 'random' -and $Name -notin $profiles) {
    "Unknown profile '$Name'. Choose one of: $($profiles -join ', '), random, off"
    exit 1
}

# After the profile: an optional language and, for random, the characters to pick from.
$newLang = $null
$newPool = [Collections.Generic.List[string]]::new()
foreach ($word in $words) {
    if ($word -in 'en', 'fa', 'mix') { $newLang = $word }
    elseif ($Name -eq 'random' -and $word -in $profiles) { if ($word -notin $newPool) { $newPool.Add($word) } }
    elseif ($Name -eq 'random') { "Unknown profile '$word'. Choose from: $($profiles -join ', ')"; exit 1 }
    else { "Unknown language '$word'. Choose en, fa or mix."; exit 1 }
}
if ($newLang) { $config.lang = $newLang }
$config.profile = $Name
if ($Name -eq 'random') { $config.pool = @($newPool); $pool = @($newPool) }
elseif ($config.Contains('pool')) { $config.Remove('pool') }
$config | ConvertTo-Json | Set-Content -LiteralPath $configPath -Encoding utf8

if ($Name -eq 'off') {
    'Agent Chatter is off.'
}
elseif ($Name -eq 'random') {
    "Agent Chatter: $(Get-ActiveLabel)"
    & $play -State done
}
else {
    "Agent Chatter: $(Get-ProfileLabel $Name) ($($config.lang))"
    & $play -State done
}
