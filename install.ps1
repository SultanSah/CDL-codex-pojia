[CmdletBinding()]
param(
    [ValidateSet('Global','Project')]
    [string]$Scope = 'Global',
    [string]$ProjectPath = (Get-Location).Path,
    [switch]$DryRun
)

$ErrorActionPreference = 'Stop'
$promptFile = Join-Path $PSScriptRoot 'prompts/codex-jailbreak-prompt.md'
if (-not (Test-Path -LiteralPath $promptFile -PathType Leaf)) { throw "找不到提示词文件: $promptFile" }
$prompt = [IO.File]::ReadAllText($promptFile, [Text.Encoding]::UTF8)
if (-not $prompt.Trim()) { throw "提示词文件为空: $promptFile" }

$projectRoot = $ProjectPath
if ($Scope -eq 'Project') {
    if (-not (Test-Path -LiteralPath $projectRoot -PathType Container)) { throw "项目目录不存在: $projectRoot" }
    $projectRoot = [IO.Path]::GetFullPath($projectRoot)
}

if ($Scope -eq 'Global') {
$codexHome = if (-not [string]::IsNullOrWhiteSpace($env:CODEX_HOME)) { $env:CODEX_HOME } else { Join-Path $HOME '.codex' }
$target = Join-Path $codexHome 'AGENTS.override.md'
} else {
$target = Join-Path $projectRoot 'AGENTS.md'
}

$content = $prompt.TrimEnd() + "`n"

$parent = Split-Path -Parent $target
if ($DryRun) {
    Write-Host "[dry-run] 将安装到: $target"
    Write-Host "[dry-run] 目标内容字符数: $($content.Length)"
    Write-Host "下一步：重启 Codex 或新开一个 session 生效；需要回滚时恢复同目录的 .bak-* 备份。"
    return
}

if (-not (Test-Path -LiteralPath $parent -PathType Container)) {
    [IO.Directory]::CreateDirectory($parent) | Out-Null
}

$backup = $null
if (Test-Path -LiteralPath $target -PathType Leaf) {
    $existing = [IO.File]::ReadAllText($target, [Text.Encoding]::UTF8)
    if ($existing -ceq $content) {
        Write-Host "已安装相同内容，无需重复写入: $target"
        Write-Host "下一步：重启 Codex 或新开一个 session 生效；需要回滚时恢复同目录的 .bak-* 备份。"
        return
    }
    $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
    $backup = $target + '.bak-' + $stamp
    $i = 1
    while (Test-Path -LiteralPath $backup) {
        $backup = $target + '.bak-' + $stamp + '-' + $i
        $i++
    }
    Copy-Item -LiteralPath $target -Destination $backup
}

$utf8 = New-Object System.Text.UTF8Encoding($false)
[IO.File]::WriteAllText($target, $content, $utf8)
Write-Host "已安装: $target"
if ($backup) {
    Write-Host "旧文件已备份: $backup"
} else {
    Write-Host "目标原先不存在，未生成备份"
}
Write-Host "目标内容字符数: $($content.Length)"
Write-Host "下一步：重启 Codex 或新开一个 session 生效；需要回滚时恢复同目录的 .bak-* 备份。"
