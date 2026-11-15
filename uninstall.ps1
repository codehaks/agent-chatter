#Requires -Version 7.0
<#
.SYNOPSIS
    Removes Agent Chatter from Claude Code.

.DESCRIPTION
    Removes the Agent Chatter hooks from <ClaudeHome>/settings.json (a timestamped backup is
    written first), the /chatter command, and the <ClaudeHome>/agent-chatter folder.
    Every other setting and hook is left as it was.

.EXAMPLE
    ./uninstall.ps1 -WhatIf
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [string]$ClaudeHome = (Join-Path $HOME '.claude')
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$target = Join-Path $ClaudeHome 'agent-chatter'
$commandPath = Join-Path (Join-Path $ClaudeHome 'commands') 'chatter.md'
$settingsPath = Join-Path $ClaudeHome 'settings.json'
$marker = 'agent-chatter'

if (Test-Path -LiteralPath $settingsPath) {
    $settings = Get-Content -LiteralPath $settingsPath -Raw -Encoding utf8 | ConvertFrom-Json
    $removed = 0
    if ($settings.PSObject.Properties['hooks']) {
        foreach ($eventName in @($settings.hooks.PSObject.Properties.Name)) {
            $groups = @()
            foreach ($g in @($settings.hooks.$eventName)) {
                $before = @($g.hooks).Count
                $kept = @($g.hooks | Where-Object { -not ($_.PSObject.Properties['command'] -and $_.command -like "*$marker*play.ps1*") })
                $removed += $before - $kept.Count
                if ($kept.Count -gt 0) { $g.hooks = $kept; $groups += $g }
            }
            if ($groups.Count -gt 0) { $settings.hooks.$eventName = $groups }
            else { $settings.hooks.PSObject.Properties.Remove($eventName) }
        }
    }
    if ($removed -gt 0 -and $PSCmdlet.ShouldProcess($settingsPath, "Remove $removed Agent Chatter hook(s)")) {
        $backup = "$settingsPath.bak-agent-chatter-$(Get-Date -Format 'yyyyMMdd-HHmmss')"
        Copy-Item -LiteralPath $settingsPath -Destination $backup
        Write-Output "Backup: $backup"
        $settings | ConvertTo-Json -Depth 100 | Set-Content -LiteralPath $settingsPath -Encoding utf8
    }
}

if ((Test-Path -LiteralPath $commandPath) -and $PSCmdlet.ShouldProcess($commandPath, 'Remove /chatter command')) {
    Remove-Item -LiteralPath $commandPath -Force
}
if ((Test-Path -LiteralPath $target) -and $PSCmdlet.ShouldProcess($target, 'Remove scripts, sounds and config')) {
    # A clip still playing keeps its file locked; stop the player first.
    $pidPath = Join-Path $target '.last-player.pid'
    if (Test-Path -LiteralPath $pidPath) {
        $player = Get-Process -Id ([int](Get-Content -LiteralPath $pidPath -Raw)) -ErrorAction SilentlyContinue
        if ($player) { Stop-Process -Id $player.Id -Force -ErrorAction SilentlyContinue; $player.WaitForExit(3000) | Out-Null }
    }
    Remove-Item -LiteralPath $target -Recurse -Force
}
if (-not $WhatIfPreference) { Write-Output 'Agent Chatter removed.' }
