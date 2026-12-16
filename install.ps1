#Requires -Version 5.1
param([switch]$Check)

$ErrorActionPreference = 'Stop'
# Release builds include the same file inline for standalone offline use.
$payload = [IO.File]::ReadAllBytes((Join-Path $PSScriptRoot 'skills/colab/SKILL.md'))
if (!$payload.Length) { throw 'Empty SKILL.md' }
$status = 0
$profileRoot = if ($env:OS -eq 'Windows_NT' -and $env:USERPROFILE) { $env:USERPROFILE } else { $HOME }

function Install-ColabSkill([string]$App, [string]$Root, [string]$Legacy) {
    $dir = Join-Path $Root 'colab'
    if ($Legacy -and !(Test-Path -LiteralPath $dir) -and
        (Test-Path -LiteralPath (Join-Path $Legacy 'colab/SKILL.md') -PathType Leaf)) {
        $dir = Join-Path $Legacy 'colab'
    }
    $dest = Join-Path $dir 'SKILL.md'
    $folder = Get-Item -LiteralPath $dir -Force -ErrorAction SilentlyContinue
    $file = Get-Item -LiteralPath $dest -Force -ErrorAction SilentlyContinue
    if ($file -and !$file.PSIsContainer -and
        [Convert]::ToBase64String([IO.File]::ReadAllBytes($dest)) -ceq [Convert]::ToBase64String($payload)) {
        Write-Host "$App  OK  $dest"
    } elseif ($file -or ($folder -and ($folder.Attributes -band [IO.FileAttributes]::ReparsePoint))) {
        Write-Warning "$App  CONFLICT  Preserved existing file or link: $dest"
        $script:status = 1
    } elseif ($Check) {
        Write-Host "$App  MISSING  $dest"
        $script:status = 1
    } else {
        [void][IO.Directory]::CreateDirectory($dir)
        $stream = [IO.File]::Open($dest, [IO.FileMode]::CreateNew, [IO.FileAccess]::Write)
        try { $stream.Write($payload, 0, $payload.Length) } finally { $stream.Dispose() }
        Write-Host "$App  INSTALLED  $dest"
    }
}

$claude = if ($env:CLAUDE_CONFIG_DIR) { $env:CLAUDE_CONFIG_DIR } else { Join-Path $profileRoot '.claude' }
$codex = if ($env:CODEX_HOME) { $env:CODEX_HOME } else { Join-Path $profileRoot '.codex' }
Install-ColabSkill 'Antigravity' (Join-Path $profileRoot '.gemini/config/skills') (Join-Path $profileRoot '.gemini/antigravity/skills')
Install-ColabSkill 'Claude Code' (Join-Path $claude 'skills')
Install-ColabSkill 'Codex' (Join-Path $profileRoot '.agents/skills') (Join-Path $codex 'skills')

if (!(Get-Command colab -ErrorAction SilentlyContinue)) {
    Write-Host 'Colab CLI not found. To run Colab jobs, install it separately: uv tool install google-colab-cli'
}
exit $status
