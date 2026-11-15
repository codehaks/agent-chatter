#Requires -Version 7.0
<#
.SYNOPSIS
    Installs Agent Chatter into Claude Code.

.DESCRIPTION
    1. Copies the scripts and clips to <ClaudeHome>/agent-chatter.
    2. Adds the /chatter slash command to <ClaudeHome>/commands.
    3. Merges two hooks into <ClaudeHome>/settings.json (a timestamped backup is written first):
         Stop                            -> play.ps1 -State done
         Notification, permission_prompt -> play.ps1 -State permission
       Every other setting and hook is left as it was.

    Safe to run again: an existing install is updated in place, its hooks are not duplicated,
    and your profile choice is kept unless you pass -Character or -Lang.

.PARAMETER ClaudeHome
    Claude Code's config folder. Default: ~/.claude

.PARAMETER Character
    Profile to start with, 'random' for a different character each time, or 'off'.
    Default: default (or the one already chosen).

.PARAMETER Lang
    en, fa or mix. Default: en (or the one already chosen).

.PARAMETER Player
    Audio player to use instead of auto-detection: a path, a command name, 'builtin'
    (Windows) or 'none'.

.EXAMPLE
    ./install.ps1 -WhatIf
.EXAMPLE
    ./install.ps1 -Character captain-saltbeard -Lang en
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [string]$ClaudeHome = (Join-Path $HOME '.claude'),
    [string]$Character,
    [ValidateSet('en', 'fa', 'mix')][string]$Lang,
    [string]$Player
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$repo = Split-Path -Parent $MyInvocation.MyCommand.Path
$target = Join-Path $ClaudeHome 'agent-chatter'
$commands = Join-Path $ClaudeHome 'commands'
$settingsPath = Join-Path $ClaudeHome 'settings.json'
$marker = 'agent-chatter'

$available = @(Get-ChildItem -LiteralPath (Join-Path $repo 'sounds') -Directory | Select-Object -ExpandProperty Name)
if ($Character -and $Character -notin ($available + @('random', 'off'))) {
    throw "Unknown profile '$Character'. Available: $($available -join ', '), random, off"
}
if (-not (Test-Path -LiteralPath $ClaudeHome)) {
    throw "Claude Code folder not found: $ClaudeHome (pass -ClaudeHome)"
}

# 1. Scripts and clips
if ($PSCmdlet.ShouldProcess($target, 'Copy scripts and sounds')) {
    New-Item -ItemType Directory -Force -Path $target | Out-Null
    Copy-Item -LiteralPath (Join-Path $repo 'src/play.ps1'), (Join-Path $repo 'src/chatter.ps1') -Destination $target -Force
    $soundsTarget = Join-Path $target 'sounds'
    if (Test-Path -LiteralPath $soundsTarget) { Remove-Item -LiteralPath $soundsTarget -Recurse -Force }
    Copy-Item -LiteralPath (Join-Path $repo 'sounds') -Destination $soundsTarget -Recurse -Force
}

# 2. Config: keep the user's choice, change only what was asked
$configPath = Join-Path $target 'config.json'
$config = [ordered]@{ profile = 'default'; lang = 'en'; player = '' }
if (Test-Path -LiteralPath $configPath) {
    $saved = Get-Content -LiteralPath $configPath -Raw -Encoding utf8 | ConvertFrom-Json
    foreach ($p in $saved.PSObject.Properties) { $config[$p.Name] = $p.Value }
}
if ($Character) {
    $config.profile = $Character
    if ($config.Contains('pool')) { $config.Remove('pool') }  # random from the whole cast; narrow it with /chatter random <profiles>
}
if ($Lang) { $config.lang = $Lang }
if ($PSBoundParameters.ContainsKey('Player')) { $config.player = $Player }
if ($PSCmdlet.ShouldProcess($configPath, "Write config (profile=$($config.profile), lang=$($config.lang))")) {
    $config | ConvertTo-Json | Set-Content -LiteralPath $configPath -Encoding utf8
}

# 3. Slash command
$commandPath = Join-Path $commands 'chatter.md'
if ($PSCmdlet.ShouldProcess($commandPath, 'Install /chatter command')) {
    New-Item -ItemType Directory -Force -Path $commands | Out-Null
    $home4cmd = $target -replace '\\', '/'
    (Get-Content -LiteralPath (Join-Path $repo 'src/chatter.md') -Raw -Encoding utf8).Replace('{{CHATTER_HOME}}', $home4cmd) |
        Set-Content -LiteralPath $commandPath -Encoding utf8 -NoNewline
}

# 4. Hooks
$settings = if (Test-Path -LiteralPath $settingsPath) {
    Get-Content -LiteralPath $settingsPath -Raw -Encoding utf8 | ConvertFrom-Json
}
else { [pscustomobject]@{} }
if (-not $settings.PSObject.Properties['hooks']) { $settings | Add-Member -NotePropertyName hooks -NotePropertyValue ([pscustomobject]@{}) }

$playPath = Join-Path $target 'play.ps1'
$wanted = @(
    @{ Event = 'Stop'; Matcher = $null; State = 'done' },
    @{ Event = 'Notification'; Matcher = 'permission_prompt'; State = 'permission' }
)
foreach ($w in $wanted) {
    $groups = @()
    if ($settings.hooks.PSObject.Properties[$w.Event]) {
        # Drop any earlier Agent Chatter hook so a re-install does not duplicate it.
        foreach ($g in @($settings.hooks.($w.Event))) {
            $kept = @($g.hooks | Where-Object { -not ($_.PSObject.Properties['command'] -and $_.command -like "*$marker*play.ps1*") })
            if ($kept.Count -gt 0) { $g.hooks = $kept; $groups += $g }
        }
    }
    $hook = [ordered]@{
        type    = 'command'
        command = "pwsh -NoProfile -File `"$playPath`" -State $($w.State)"
        shell   = 'powershell'
        timeout = 10
        async   = $true
    }
    $group = [ordered]@{}
    if ($w.Matcher) { $group.matcher = $w.Matcher }
    $group.hooks = @($hook)
    $groups += [pscustomobject]$group
    if ($settings.hooks.PSObject.Properties[$w.Event]) { $settings.hooks.($w.Event) = $groups }  # keep key order
    else { $settings.hooks | Add-Member -NotePropertyName $w.Event -NotePropertyValue $groups }
}

if ($PSCmdlet.ShouldProcess($settingsPath, 'Merge Stop and Notification hooks')) {
    if (Test-Path -LiteralPath $settingsPath) {
        $backup = "$settingsPath.bak-agent-chatter-$(Get-Date -Format 'yyyyMMdd-HHmmss')"
        Copy-Item -LiteralPath $settingsPath -Destination $backup
        Write-Output "Backup: $backup"
    }
    $settings | ConvertTo-Json -Depth 100 | Set-Content -LiteralPath $settingsPath -Encoding utf8
}

if (-not $WhatIfPreference) {
    Write-Output ''
    Write-Output "Agent Chatter installed. Profile: $($config.profile) ($($config.lang))"
    Write-Output 'In Claude Code: /chatter to list the cast, /chatter preview to hear it.'
    Write-Output 'If no sound plays, open /hooks once (reloads settings) or restart Claude Code.'
}
