#Requires -Version 7.0
<#
.SYNOPSIS
    Plays a random Agent Chatter clip for a Claude Code event.

.DESCRIPTION
    Called by the Claude Code hooks that install.ps1 adds. Reads the active profile and
    language from config.json next to this script, picks a random matching clip from
    sounds/, and plays it in the background. Profile 'random' picks a character each time,
    from config.pool or, when the pool is empty, from the whole cast. Returns at once. A new clip stops the one
    still playing. Any failure is swallowed: a sound must never break Claude Code.

.PARAMETER State
    done        Claude finished its turn.
    permission  Claude is waiting for approval.

.PARAMETER DryRun
    Print the clip it would play and play nothing.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)][ValidateSet('done', 'permission')][string]$State,
    [switch]$DryRun
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Get-ChatterPlayer {
    param([string]$Configured)
    if ($Configured) {
        if ($Configured -eq 'none') { return $null }
        if ($Configured -eq 'builtin' -and $IsWindows) { return 'builtin' }
        if (Test-Path -LiteralPath $Configured) { return $Configured }
        $cmd = Get-Command $Configured -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($cmd) { return $cmd.Source }
    }
    foreach ($name in 'ffplay', 'afplay', 'mpg123', 'mpv') {
        $cmd = Get-Command $name -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($cmd) { return $cmd.Source }
    }
    if ($IsWindows) { return 'builtin' }
    return $null
}

function Get-PlayerArgument {
    param([string]$Player, [string]$Clip)
    $quoted = "`"$Clip`""
    switch ([IO.Path]::GetFileNameWithoutExtension($Player).ToLowerInvariant()) {
        'ffplay' { return @('-nodisp', '-autoexit', '-loglevel', 'quiet', $quoted) }
        'mpg123' { return @('-q', $quoted) }
        'mpv' { return @('--no-video', '--really-quiet', $quoted) }
        default { return @($quoted) }
    }
}

try {
    $here = Split-Path -Parent $MyInvocation.MyCommand.Path
    $configPath = Join-Path $here 'config.json'
    $pidPath = Join-Path $here '.last-player.pid'

    $config = [pscustomobject]@{ profile = 'default'; lang = 'en'; player = '' }
    if (Test-Path -LiteralPath $configPath) {
        $config = Get-Content -LiteralPath $configPath -Raw -Encoding utf8 | ConvertFrom-Json
    }
    if ($config.profile -eq 'off') { exit 0 }

    $sounds = Join-Path $here 'sounds'
    $pattern = if ($config.lang -in 'en', 'fa') { "$State-$($config.lang)-*.mp3" } else { "$State-*.mp3" }
    $character = $config.profile
    if ($character -eq 'random') {
        # A different character each time: from the pool, or from the whole cast when the pool is empty.
        $pool = @(if ($config.PSObject.Properties['pool']) { $config.pool })
        if ($pool.Count -eq 0) { $pool = @(Get-ChildItem -LiteralPath $sounds -Directory | Select-Object -ExpandProperty Name) }
        $pool = @($pool | Where-Object { Get-ChildItem -LiteralPath (Join-Path $sounds $_) -Filter $pattern -File -ErrorAction SilentlyContinue | Select-Object -First 1 })
        if ($pool.Count -eq 0) { exit 0 }
        $character = $pool | Get-Random
    }
    $clips = @(Get-ChildItem -LiteralPath (Join-Path $sounds $character) -Filter $pattern -File -ErrorAction SilentlyContinue)
    if ($clips.Count -eq 0) { exit 0 }
    $clip = ($clips | Get-Random).FullName
    if ($DryRun) { Write-Output $clip; exit 0 }

    if (Test-Path -LiteralPath $pidPath) {
        $previous = Get-Process -Id ([int](Get-Content -LiteralPath $pidPath -Raw)) -ErrorAction SilentlyContinue
        if ($previous -and $previous.ProcessName -in 'ffplay', 'afplay', 'mpg123', 'mpv', 'pwsh') {
            Stop-Process -Id $previous.Id -Force -ErrorAction SilentlyContinue
        }
    }

    $configured = if ($config.PSObject.Properties['player']) { $config.player } else { '' }
    $player = Get-ChatterPlayer -Configured $configured
    if (-not $player) { exit 0 }

    if ($player -eq 'builtin') {
        # WPF MediaPlayer: plays MP3 on Windows with nothing installed. (The WMPlayer.OCX COM
        # object needs a message loop and stays silent in a console.) Runs in a hidden pwsh
        # that waits for the clip to end, at most 15 s, then exits.
        $script = @"
Add-Type -AssemblyName PresentationCore
`$m = [System.Windows.Media.MediaPlayer]::new()
`$m.Volume = 1.0
`$m.Open([Uri]'$($clip -replace "'", "''")')
`$m.Play()
`$t = [Diagnostics.Stopwatch]::StartNew()
while (-not `$m.NaturalDuration.HasTimeSpan -and `$t.Elapsed.TotalSeconds -lt 3) { Start-Sleep -Milliseconds 50 }
`$end = if (`$m.NaturalDuration.HasTimeSpan) { `$m.NaturalDuration.TimeSpan.TotalSeconds } else { 15 }
while (`$m.Position.TotalSeconds -lt `$end - 0.05 -and `$t.Elapsed.TotalSeconds -lt 15) { Start-Sleep -Milliseconds 100 }
`$m.Close()
"@
        $encoded = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($script))
        $process = Start-Process -FilePath (Get-Process -Id $PID).Path -WindowStyle Hidden -PassThru `
            -ArgumentList @('-NoProfile', '-NonInteractive', '-EncodedCommand', $encoded)
    }
    elseif ($IsWindows) {
        $process = Start-Process -FilePath $player -ArgumentList (Get-PlayerArgument $player $clip) -WindowStyle Hidden -PassThru
    }
    else {
        $process = Start-Process -FilePath $player -ArgumentList (Get-PlayerArgument $player $clip) -PassThru
    }
    Set-Content -LiteralPath $pidPath -Value $process.Id -NoNewline
}
catch {
    exit 0
}
