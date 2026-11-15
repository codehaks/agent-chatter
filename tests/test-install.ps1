#Requires -Version 7.0
<#
.SYNOPSIS
    End-to-end test of install.ps1, chatter.ps1, play.ps1 and uninstall.ps1 in a throwaway
    Claude Code folder. Never touches your real ~/.claude.

.PARAMETER SettingsFixture
    A settings.json to start from (default: a small fixture with unrelated hooks).
    Pass your own to prove the installer leaves it intact.

.PARAMETER SkipAudio
    Do not start a player (CI runners have no sound device).
#>
[CmdletBinding()]
param(
    [string]$SettingsFixture,
    [switch]$SkipAudio
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$repo = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
$home2 = Join-Path ([IO.Path]::GetTempPath()) "agent-chatter-test-$([guid]::NewGuid().ToString('N').Substring(0, 8))"
$failures = [Collections.Generic.List[string]]::new()
$checks = 0

function Assert-True([bool]$Condition, [string]$Message) {
    $script:checks++
    if ($Condition) { Write-Output "  ok    $Message" } else { Write-Output "  FAIL  $Message"; $script:failures.Add($Message) }
}
function Get-ChatterHook($Settings, [string]$EventName) {
    if (-not $Settings.hooks.PSObject.Properties[$EventName]) { return @() }
    return @($Settings.hooks.$EventName | ForEach-Object { $_.hooks } | Where-Object { $_.command -like '*agent-chatter*play.ps1*' })
}
function ConvertTo-Canonical($Object) { $Object | ConvertTo-Json -Depth 100 -Compress }

try {
    New-Item -ItemType Directory -Path $home2 | Out-Null
    $settingsPath = Join-Path $home2 'settings.json'
    if ($SettingsFixture) {
        Copy-Item -LiteralPath $SettingsFixture -Destination $settingsPath
    }
    else {
        @{
            model = 'opus'
            hooks = @{
                Stop       = @(@{ hooks = @(@{ type = 'command'; command = 'echo other-stop-hook' }) })
                PreToolUse = @(@{ matcher = 'Bash'; hooks = @(@{ type = 'command'; command = 'echo guard' }) })
            }
        } | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath $settingsPath -Encoding utf8
    }
    $original = Get-Content -LiteralPath $settingsPath -Raw | ConvertFrom-Json
    $originalStop = @($original.hooks.Stop).Count

    Write-Output 'install -WhatIf'
    & (Join-Path $repo 'install.ps1') -ClaudeHome $home2 -WhatIf | Out-Null
    Assert-True (-not (Test-Path (Join-Path $home2 'agent-chatter'))) 'WhatIf copies nothing'
    Assert-True ((ConvertTo-Canonical (Get-Content $settingsPath -Raw | ConvertFrom-Json)) -eq (ConvertTo-Canonical $original)) 'WhatIf leaves settings.json unchanged'

    Write-Output 'install with no options (defaults)'
    $fresh = Join-Path $home2 'fresh-home'
    New-Item -ItemType Directory -Path $fresh | Out-Null
    & (Join-Path $repo 'install.ps1') -ClaudeHome $fresh | Out-Null
    $freshConfig = Get-Content (Join-Path $fresh 'agent-chatter/config.json') -Raw | ConvertFrom-Json
    Assert-True ($freshConfig.profile -eq 'default' -and $freshConfig.lang -eq 'en') 'fresh install defaults to Default, English'

    Write-Output 'install'
    & (Join-Path $repo 'install.ps1') -ClaudeHome $home2 -Character master-oom -Lang en -Player ($SkipAudio ? 'none' : '') | Out-Null
    $after = Get-Content -LiteralPath $settingsPath -Raw | ConvertFrom-Json
    Assert-True (@(Get-ChatterHook $after 'Stop').Count -eq 1) 'one Stop hook added'
    Assert-True (@(Get-ChatterHook $after 'Notification').Count -eq 1) 'one Notification hook added'
    $chatterGroup = @($after.hooks.Notification | Where-Object { $_.hooks | Where-Object { $_.command -like '*agent-chatter*play.ps1*' } })
    Assert-True ($chatterGroup.Count -eq 1 -and $chatterGroup[0].matcher -eq 'permission_prompt') 'Notification hook matches permission_prompt'
    Assert-True (@($after.hooks.Stop).Count -eq $originalStop + 1) 'existing Stop hooks kept'
    foreach ($p in $original.PSObject.Properties) {
        if ($p.Name -ne 'hooks') { Assert-True ((ConvertTo-Canonical $after.($p.Name)) -eq (ConvertTo-Canonical $p.Value)) "setting '$($p.Name)' untouched" }
    }
    foreach ($e in $original.hooks.PSObject.Properties.Name) {
        $mine = @($after.hooks.$e | Where-Object { -not ($_.hooks | Where-Object { $_.command -like '*agent-chatter*' }) })
        Assert-True ((ConvertTo-Canonical $mine) -eq (ConvertTo-Canonical @($original.hooks.$e))) "existing '$e' hooks unchanged"
    }
    Assert-True (@(Get-ChildItem (Join-Path $home2 'settings.json.bak-agent-chatter-*')).Count -ge 1) 'settings.json backed up'
    $cmd = Get-Content (Join-Path $home2 'commands/chatter.md') -Raw
    Assert-True ($cmd -notmatch '\{\{CHATTER_HOME\}\}' -and $cmd -match 'agent-chatter/chatter.ps1') '/chatter command points at the install'
    $clipCount = @(Get-ChildItem (Join-Path $home2 'agent-chatter/sounds') -Recurse -Filter *.mp3).Count
    $repoCount = @(Get-ChildItem (Join-Path $repo 'sounds') -Recurse -Filter *.mp3).Count
    Assert-True ($clipCount -eq $repoCount -and $clipCount -gt 0) "all $repoCount clips copied"

    Write-Output 'install again (idempotent, keeps choice)'
    & (Join-Path $repo 'install.ps1') -ClaudeHome $home2 | Out-Null
    $again = Get-Content -LiteralPath $settingsPath -Raw | ConvertFrom-Json
    Assert-True (@(Get-ChatterHook $again 'Stop').Count -eq 1 -and @(Get-ChatterHook $again 'Notification').Count -eq 1) 'no duplicate hooks'
    $config = Get-Content (Join-Path $home2 'agent-chatter/config.json') -Raw | ConvertFrom-Json
    Assert-True ($config.profile -eq 'master-oom' -and $config.lang -eq 'en') 'profile and language kept'

    Write-Output 'chatter.ps1'
    $chatter = Join-Path $home2 'agent-chatter/chatter.ps1'
    $list = (& $chatter) -join "`n"
    Assert-True ($list -match '\* master-oom' -and $list -match 'captain-saltbeard') 'lists the cast and marks the active profile'
    & $chatter nobody | Out-Null
    Assert-True ($LASTEXITCODE -eq 1) 'rejects an unknown profile'
    & $chatter goal-machine fa | Out-Null
    $config = Get-Content (Join-Path $home2 'agent-chatter/config.json') -Raw | ConvertFrom-Json
    Assert-True ($config.profile -eq 'goal-machine' -and $config.lang -eq 'fa') 'switches profile and language'

    Write-Output 'random'
    $playScript = Join-Path $home2 'agent-chatter/play.ps1'
    function Get-PickedCharacter([string]$State) { Split-Path -Leaf (Split-Path -Parent (& $playScript -State $State -DryRun)) }
    & $chatter random en | Out-Null
    $config = Get-Content (Join-Path $home2 'agent-chatter/config.json') -Raw | ConvertFrom-Json
    Assert-True ($config.profile -eq 'random' -and @($config.pool).Count -eq 0 -and $config.lang -eq 'en') 'random from the whole cast'
    $picked = @(1..40 | ForEach-Object { Get-PickedCharacter done } | Sort-Object -Unique)
    Assert-True ($picked.Count -ge 3) "picks different characters ($($picked.Count) of 9 in 40 tries)"
    $clipNames = @(1..20 | ForEach-Object { Split-Path -Leaf (& $playScript -State permission -DryRun) })
    Assert-True (@($clipNames | Where-Object { $_ -notlike 'permission-en-*' }).Count -eq 0) 'keeps the moment and the language'
    & $chatter random khaleh-jan goal-machine fa | Out-Null
    $config = Get-Content (Join-Path $home2 'agent-chatter/config.json') -Raw | ConvertFrom-Json
    Assert-True (($config.pool -join ',') -eq 'khaleh-jan,goal-machine' -and $config.lang -eq 'fa') 'random from a chosen pool, with language'
    $picked = @(1..40 | ForEach-Object { Get-PickedCharacter done } | Sort-Object -Unique)
    Assert-True (($picked -join ',') -eq 'goal-machine,khaleh-jan') "picks only from the pool ($($picked -join ', '))"
    $list = (& $chatter) -join "`n"
    Assert-True ($list -match 'random from khaleh-jan, goal-machine' -and $list -match '\* khaleh-jan' -and $list -notmatch '\* master-oom') 'list shows the pool'
    & $chatter random nobody | Out-Null
    Assert-True ($LASTEXITCODE -eq 1) 'rejects an unknown profile in the pool'
    & $chatter goal-machine | Out-Null
    $config = Get-Content (Join-Path $home2 'agent-chatter/config.json') -Raw | ConvertFrom-Json
    Assert-True ($config.profile -eq 'goal-machine' -and -not $config.PSObject.Properties['pool']) 'switching back clears the pool'

    Write-Output 'play.ps1'
    $timer = [Diagnostics.Stopwatch]::StartNew()
    & (Join-Path $home2 'agent-chatter/play.ps1') -State permission
    Assert-True ($timer.ElapsedMilliseconds -lt 3000) "returns quickly ($($timer.ElapsedMilliseconds) ms)"
    & $chatter off | Out-Null
    $timer.Restart()
    & (Join-Path $home2 'agent-chatter/play.ps1') -State done
    Assert-True ($LASTEXITCODE -eq 0) 'stays silent and succeeds when off'

    Write-Output 'uninstall'
    & (Join-Path $repo 'uninstall.ps1') -ClaudeHome $home2 | Out-Null
    $final = Get-Content -LiteralPath $settingsPath -Raw | ConvertFrom-Json
    Assert-True (@(Get-ChatterHook $final 'Stop').Count -eq 0 -and @(Get-ChatterHook $final 'Notification').Count -eq 0) 'hooks removed'
    Assert-True ((ConvertTo-Canonical $final) -eq (ConvertTo-Canonical $original)) 'settings.json is back to its original content'
    Assert-True (-not (Test-Path (Join-Path $home2 'agent-chatter')) -and -not (Test-Path (Join-Path $home2 'commands/chatter.md'))) 'files removed'
}
finally {
    Get-Process ffplay, afplay, mpg123, mpv -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
    Remove-Item -LiteralPath $home2 -Recurse -Force -ErrorAction SilentlyContinue
}

Write-Output ''
Write-Output "$checks checks, $($failures.Count) failed"
if ($failures.Count -gt 0) { exit 1 }
