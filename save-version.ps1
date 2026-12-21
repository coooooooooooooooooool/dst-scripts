# 保存当前安装的《饥荒联机版》scripts:解压 -> 提交 -> 打版本标签(可选推送)
param(
    [string]$GamePath = "E:\steam\steamapps\common\Don't Starve Together",
    [string]$Email,      # 只对本仓库生效的提交邮箱
    [switch]$Push        # 提交后推送到 GitHub
)
$ErrorActionPreference = 'Stop'

function Invoke-Git {
    & git -C $PSScriptRoot @args
    if ($LASTEXITCODE -ne 0) { throw "git $($args -join ' ') 失败" }
}

$zip = Join-Path $GamePath 'data\databundles\scripts.zip'
$versionFile = Join-Path $GamePath 'version.txt'
if (-not (Test-Path -LiteralPath $zip)) { throw "找不到 $zip,请用 -GamePath 指定游戏目录" }
$version = (Get-Content -LiteralPath $versionFile -Raw).Trim()
if ($version -notmatch '^\d+$') { throw "无法识别版本号:$version" }
$tag = "v$version"

# Steam 清单中 StateFlags 为 4 表示已完整安装,避免更新到一半时存档
$manifest = Join-Path $GamePath '..\..\appmanifest_322330.acf'
if ((Test-Path -LiteralPath $manifest) -and
    ((Get-Content -LiteralPath $manifest -Raw) -notmatch '"StateFlags"\s+"4"')) {
    throw 'Steam 正在更新或等待更新游戏,请完成后再运行'
}

if (-not (Test-Path -LiteralPath (Join-Path $PSScriptRoot '.git'))) { Invoke-Git init -b main }
Invoke-Git config core.longpaths true
if ($Email) { Invoke-Git config user.email $Email }

if (Invoke-Git tag --list $tag) {
    Write-Host "版本 $version 已经保存过。"
} else {
    # 先解压到临时目录,成功后再替换,这样被官方删除的文件也会体现在记录里
    $new = Join-Path $PSScriptRoot '.new'
    $target = Join-Path $PSScriptRoot 'scripts'
    if (Test-Path -LiteralPath $new) { Remove-Item -LiteralPath $new -Recurse -Force }
    Write-Host "正在解压版本 $version ..."
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    [IO.Compression.ZipFile]::ExtractToDirectory($zip, $new)
    if (-not (Test-Path -LiteralPath (Join-Path $new 'scripts\main.lua'))) { throw '压缩包结构与预期不符' }
    if (Test-Path -LiteralPath $target) { Remove-Item -LiteralPath $target -Recurse -Force }
    Move-Item -LiteralPath (Join-Path $new 'scripts') -Destination $target
    Remove-Item -LiteralPath $new -Recurse -Force

    Invoke-Git add -A
    # --allow-empty:即使 scripts 没变化,也留下这个版本的记录
    Invoke-Git commit --quiet --allow-empty -m "DST $version"
    Invoke-Git tag $tag
    Write-Host "已保存版本 $version,标签 $tag。"
}

if ($Push) {
    Invoke-Git push -u origin main --tags
    Write-Host '已推送到 GitHub。'
}