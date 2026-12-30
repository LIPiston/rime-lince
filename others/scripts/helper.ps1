# encoding: utf-8
# Windows PowerShell 5.1 / PowerShell 7；在 Rime 用户目录运行，或通过 irm | iex 运行。
# 2026-12-15 猞猁拼音修改自 iDvel/rime-ice，适配安装路径和随附许可。
param(
    [ValidateSet("menu", "install", "update", "grammar", "version", "help")]
    [string]$Action = "menu",
    [string]$Schema = "",
    [string]$RimeDir = ""
)

$ErrorActionPreference = "Stop"
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
$Repository = if ($env:RIME_REPO) { $env:RIME_REPO } else { "LIPiston/rime-lince" }
$Branch = if ($env:RIME_BRANCH) { $env:RIME_BRANCH } else { "main" }
if ([string]::IsNullOrWhiteSpace($RimeDir)) {
    $RimeDir = if ($env:RIME_DIR) { $env:RIME_DIR } else { (Get-Location).Path }
}
$RimeDir = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($RimeDir)
$StateName = ".rime-lince-installed-revision"
$LegacyStateName = ".rime-ice-installed-revision"
$StateFile = Join-Path $RimeDir $StateName
$LegacyStateFile = Join-Path $RimeDir $LegacyStateName
$ApiUrl = if ($env:RIME_API_URL) { $env:RIME_API_URL } else { "https://api.github.com/repos/$Repository/commits/$Branch" }
$AtomUrl = if ($env:RIME_ATOM_URL) { $env:RIME_ATOM_URL } else { "https://github.com/$Repository/commits/$Branch.atom" }
$ArchiveBaseUrl = if ($env:RIME_ARCHIVE_BASE_URL) { $env:RIME_ARCHIVE_BASE_URL } else { "https://github.com/$Repository/archive" }
$Utf8NoBom = New-Object System.Text.UTF8Encoding($false)

function Get-RemoteRevision {
    try {
        $response = Invoke-WebRequest -UseBasicParsing -TimeoutSec 30 -Uri $ApiUrl -Headers @{
            "Accept" = "application/vnd.github.sha"
            "User-Agent" = "rime-lince-helper"
        }
        $revision = $response.Content
        if ($revision -is [byte[]]) { $revision = [Text.Encoding]::UTF8.GetString($revision) }
        $revision = ([string]$revision).Trim()
        if ($revision -cmatch '^[0-9a-f]{40}$') { return $revision }
    }
    catch { }

    # GitHub API 有匿名请求限额；提交 Atom 源不需要 API 配额。
    $atom = Invoke-WebRequest -UseBasicParsing -TimeoutSec 30 -Uri $AtomUrl -Headers @{ "User-Agent" = "rime-lince-helper" }
    $match = [regex]::Match([string]$atom.Content, 'Grit::Commit/([0-9a-f]{40})')
    if (-not $match.Success) { throw "远端返回了无效的提交号。" }
    return $match.Groups[1].Value
}

function Get-LocalRevision {
    $statePath = $StateFile
    if (-not (Test-Path -LiteralPath $statePath -PathType Leaf) -and (Test-Path -LiteralPath $LegacyStateFile -PathType Leaf)) {
        $statePath = $LegacyStateFile
    }
    if (Test-Path -LiteralPath $statePath -PathType Leaf) {
        $revision = [string](Get-Content -LiteralPath $statePath -TotalCount 1)
        if ($revision -cmatch '^[0-9a-f]{40}$') { return $revision }
        return "未知（安装记录不完整）"
    }
    if ((Test-Path -LiteralPath (Join-Path $RimeDir ".git")) -and (Get-Command git -ErrorAction SilentlyContinue)) {
        $revision = & git -C $RimeDir rev-parse HEAD 2>$null
        if ($LASTEXITCODE -eq 0) { return [string]$revision }
    }
    return "未知（尚无安装记录）"
}

function Show-Version {
    $path = Join-Path $RimeDir "others/version"
    $version = if (Test-Path -LiteralPath $path -PathType Leaf) { Get-Content -LiteralPath $path -TotalCount 1 } else { "未知" }
    $localRevision = Get-LocalRevision
    Write-Host "项目版本：$version"
    Write-Host "本地提交：$localRevision"
    if ((Test-Path -LiteralPath (Join-Path $RimeDir ".git")) -and (Get-Command git -ErrorAction SilentlyContinue)) {
        if (& git -C $RimeDir status --porcelain --untracked-files=no 2>$null) {
            Write-Host "工作区：有本地修改，提交号不能代表全部文件"
        }
    }
    try { $remoteRevision = Get-RemoteRevision }
    catch { Write-Host "远端提交：无法查询；以上为本地记录"; return }
    Write-Host "远端提交：$remoteRevision"
    if ($localRevision -eq $remoteRevision) {
        Write-Host "状态：本地记录与远端一致（未校验本地文件）"
    }
    elseif ($localRevision -cmatch '^[0-9a-f]{40}$') {
        Write-Host "状态：本地与远端提交不同"
    }
    else { Write-Host "状态：无法比较；可通过安装/更新建立记录" }
}

function New-WorkDirectory {
    $path = Join-Path $RimeDir (".rime-lince-helper." + [guid]::NewGuid().ToString("N"))
    [IO.Directory]::CreateDirectory($path) | Out-Null
    return $path
}

function Assert-Target {
    param([string]$Relative)
    $path = Join-Path $RimeDir $Relative
    $isFile = $true
    while ($path -ne $RimeDir) {
        $item = Get-Item -LiteralPath $path -Force -ErrorAction SilentlyContinue
        if ($item) {
            if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "目标不能是符号链接或目录联接：$path" }
            if ($isFile -and $item.PSIsContainer) { throw "目标被目录占用：$path" }
            if (-not $isFile -and -not $item.PSIsContainer) { throw "目标目录被文件占用：$path" }
        }
        $isFile = $false
        $path = Split-Path -Parent $path
        if (-not $path) { throw "目标不在用户目录内：$Relative" }
    }
}

function New-BackupDirectory {
    $root = Join-Path $RimeDir ".rime-lince-backups"
    $item = Get-Item -LiteralPath $root -Force -ErrorAction SilentlyContinue
    if ($item -and ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) { throw "备份目录不能是符号链接或目录联接。" }
    $path = Join-Path $root ((Get-Date -Format 'yyyyMMdd-HHmmss') + "." + [guid]::NewGuid().ToString("N"))
    [IO.Directory]::CreateDirectory($path) | Out-Null
    Write-Host "备份目录：$path"
    return $path
}

function Test-Installable {
    param([string]$Relative)
    if ($Relative -match '\.custom\.yaml$|\.gram$|\.userdb/') { return $false }
    if ($Relative -match '^(cn_dicts|en_dicts|opencc|lua)/') { return $true }
    if ($Relative -match '^(LICENSE|others/docs/Credits\.md|others/docs/English-Dictionary\.md|others/docs/licenses/[^/]+\.txt|others/docs/licenses/Language-Models-NOTICE\.md)$') { return $true }
    if ($Relative -match '^(custom_phrase\.txt|others/version|others/scripts/helper\.(sh|ps1))$') { return $true }
    if ($Relative -match '/|^(recipe|installation|user)\.yaml$') { return $false }
    return $Relative -match '\.yaml$'
}

function Set-Revision {
    param([string]$Revision, [string]$Work)
    $temporary = Join-Path $Work "revision"
    [IO.File]::WriteAllText($temporary, "$Revision`n", $Utf8NoBom)
    Move-Item -LiteralPath $temporary -Destination $StateFile -Force
}

function Install-Or-Update {
    if (Test-Path -LiteralPath (Join-Path $RimeDir ".git")) {
        throw "此目录由 Git 管理，请用 git pull 更新；helper 安装用于无 .git 的用户目录。"
    }
    try { $revision = Get-RemoteRevision }
    catch { $revision = "" }
    $localRevision = Get-LocalRevision
    if ($revision -and $localRevision -eq $revision) {
        Write-Host "当前已经是最新提交：$revision"
        return
    }
    Write-Host "用户目录：$RimeDir"
    if ($revision) {
        Write-Host "目标提交：$revision"
        $archiveRef = $revision
    }
    else {
        Write-Warning "无法确认远端提交，将下载 $Branch 分支；本次会把本地提交标记为未知。"
        $archiveRef = $Branch
    }
    $work = New-WorkDirectory
    try {
        $archive = Join-Path $work "source.zip"
        $extract = Join-Path $work "extract"
        # 通过 SHA 下载，避免下载期间分支更新而记错提交。
        Invoke-WebRequest -UseBasicParsing -Uri "$ArchiveBaseUrl/$archiveRef.zip" -OutFile $archive
        Expand-Archive -LiteralPath $archive -DestinationPath $extract
        $roots = @(Get-ChildItem -LiteralPath $extract -Force)
        if ($roots.Count -ne 1 -or -not $roots[0].PSIsContainer) { throw "更新包目录结构无效。" }
        $source = $roots[0].FullName
        foreach ($required in @("lince.schema.yaml", "lince.dict.yaml", "others/version")) {
            if (-not (Test-Path -LiteralPath (Join-Path $source $required) -PathType Leaf)) { throw "更新包缺少 $required。" }
        }
        if (-not (Test-Path -LiteralPath (Join-Path $source "cn_dicts") -PathType Container)) { throw "更新包缺少词库目录。" }
        $items = @(Get-ChildItem -LiteralPath $source -Recurse -Force)
        if ($items | Where-Object { $_.Attributes -band [IO.FileAttributes]::ReparsePoint }) { throw "更新包含符号链接，停止安装。" }
        $plan = @(
            foreach ($file in $items) {
                if ($file.PSIsContainer) { continue }
                $relative = $file.FullName.Substring($source.Length + 1).Replace('\', '/')
                if (-not (Test-Installable $relative)) { continue }
                $destination = Join-Path $RimeDir $relative
                if ($relative -eq "custom_phrase.txt" -and (Test-Path -LiteralPath $destination)) { continue }
                Assert-Target $relative
                if (Test-Path -LiteralPath $destination -PathType Leaf) {
                    if ((Get-FileHash -LiteralPath $destination).Hash -eq (Get-FileHash -LiteralPath $file.FullName).Hash) { continue }
                }
                [pscustomobject]@{ Relative = $relative; Source = $file.FullName; Destination = $destination }
            }
        )
        Assert-Target $StateName
        $backup = New-BackupDirectory
        if (Test-Path -LiteralPath $StateFile -PathType Leaf) { Copy-Item -LiteralPath $StateFile -Destination (Join-Path $backup $StateName) }
        if (Test-Path -LiteralPath $LegacyStateFile -PathType Leaf) { Copy-Item -LiteralPath $LegacyStateFile -Destination (Join-Path $backup $LegacyStateName) }
        foreach ($entry in $plan) {
            if (Test-Path -LiteralPath $entry.Destination -PathType Leaf) {
                $backupPath = Join-Path $backup $entry.Relative
                [IO.Directory]::CreateDirectory((Split-Path -Parent $backupPath)) | Out-Null
                Copy-Item -LiteralPath $entry.Destination -Destination $backupPath
            }
        }
        [IO.File]::WriteAllLines((Join-Path $backup 'installed-files.txt'), [string[]]@($plan | ForEach-Object { $_.Relative }), $Utf8NoBom)
        Set-Revision "incomplete" $work
        foreach ($entry in $plan) {
            [IO.Directory]::CreateDirectory((Split-Path -Parent $entry.Destination)) | Out-Null
            $next = Join-Path $work "next"
            Copy-Item -LiteralPath $entry.Source -Destination $next -Force
            Move-Item -LiteralPath $next -Destination $entry.Destination -Force
        }
        $revisionRecord = if ($revision) { $revision } else { "unknown" }
        Set-Revision $revisionRecord $work
        if ($revision) {
            Write-Host "已更新 $($plan.Count) 个文件，提交：$revision"
        }
        else {
            Write-Host "已更新 $($plan.Count) 个文件，但无法确认提交 SHA。请在网络恢复后查看版本。"
        }
        Write-Host "请重新部署 Rime。"
    }
    finally {
        Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue
    }
}

function Get-ModelDownload {
    Write-Host "请选择长句模型："
    Write-Host "1. Qwen 蒸馏版（默认，20.45 MiB）"
    Write-Host "2. 华宇标准版（196.84 MiB）"
    Write-Host "3. 华宇 compact 版（39.03 MiB）"
    $modelChoice = Read-Host "请输入数字 (1-3，默认 1)"
    if ([string]::IsNullOrWhiteSpace($modelChoice)) { $modelChoice = "1" }
    $gplUrl = ""
    switch ($modelChoice) {
        "1" {
            $name = "Qwen 蒸馏版"
            $filename = "qwen-zh-hans.gram"
            $origin = "https://github.com/LufsX/rime/tree/01f2125a13f0d8feb22c2582d2e2582c133ba320"
            $url = "https://raw.githubusercontent.com/LufsX/rime/01f2125a13f0d8feb22c2582d2e2582c133ba320/$filename"
            $sha256 = "a8f3b5ca80dd1754b103bb760b24472a022bf45bc6d2f5f3f9bd60c1726ab173"
            $license = "GPL 第 3 版（上游仓库声明）；教师模型与语料保留各自条款"
            $licenseUrl = "https://raw.githubusercontent.com/LufsX/rime/01f2125a13f0d8feb22c2582d2e2582c133ba320/LICENSE"
            $licenseSha256 = "3972dc9744f6499f0f9b2dbf76696f2ae7ad8af9b23dde66d6af86c9dfb36986"
            $nonCollocationPenalty = -7
        }
        { $_ -in @("2", "3") } {
            if ($modelChoice -eq "2") {
                $name = "华宇标准版"
                $filename = "zh-hans-t-essay-bgw.gram"
                $sha256 = "b91e4be2d9fee62bfda0aa0d87df94ef95c8d7ffd7302365b90a3e888dc60773"
            }
            else {
                $name = "华宇 compact 版"
                $filename = "zh-hans-t-essay-bgw-compact.gram"
                $sha256 = "d3cb2438c1fdcd6a855dd6ca8f5c1060a29273c6b64c2c2c69af67cd71b6aa7e"
            }
            $origin = "https://github.com/lotem/rime-octagram-data/releases/tag/20260712"
            $url = "https://github.com/lotem/rime-octagram-data/releases/download/20260712/$filename"
            $license = "LGPL 第 3 版（另附其引用的 GPL 第 3 版全文）"
            $licenseUrl = "https://raw.githubusercontent.com/lotem/rime-octagram-data/8ceef1b42eb77e86501382a52e85c309c0f2f04c/LICENSE"
            $licenseSha256 = "da7eabb7bafdf7d3ae5e9f223aa5bdc1eece45ac569dc21b3b037520b4464768"
            $gplUrl = "https://www.gnu.org/licenses/gpl-3.0.txt"
            $nonCollocationPenalty = -10
        }
        default { throw "无效的模型选项。" }
    }
    $originalUrl = $url
    Write-Host "请选择下载源："
    Write-Host "1. GitHub 官方源（默认）"
    Write-Host "2. 镜像加速源"
    $choice = Read-Host "请输入数字 (1-2，默认 1)"
    if ([string]::IsNullOrWhiteSpace($choice)) { $choice = "1" }
    switch ($choice) {
        "1" { }
        "2" {
            $url = "https://gh-proxy.org/$url"
            $licenseUrl = "https://gh-proxy.org/$licenseUrl"
        }
        default { throw "无效的下载源选项。" }
    }
    return [pscustomobject]@{
        Name = $name; Url = $url; Filename = $filename; Sha256 = $sha256
        Origin = $origin; OriginalUrl = $originalUrl; License = $license
        LicenseUrl = $licenseUrl; LicenseSha256 = $licenseSha256; GplUrl = $gplUrl
        NonCollocationPenalty = $nonCollocationPenalty
    }
}

function Assert-Sha256 {
    param([string]$Path, [string]$Expected)
    if ((Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash -ne $Expected) {
        throw "下载文件的 SHA-256 不匹配，未修改配置。"
    }
}

function Download-Model {
    param([string]$RequestedSchema = "")
    $targetSchema = if ($RequestedSchema) { $RequestedSchema } else { Read-Host "方案名（默认 lince）" }
    if ([string]::IsNullOrWhiteSpace($targetSchema)) { $targetSchema = "lince" }
    if ($targetSchema -notmatch '^[a-zA-Z0-9_-]+$') { throw "方案名只能包含字母、数字、下划线和短横线。" }
    $model = Get-ModelDownload
    $correction = Read-Host "是否启用拼音纠错（ign → ing，Fcitx5-Android 建议开启）？[y/N]"
    if ([string]::IsNullOrWhiteSpace($correction)) { $correction = "N" }
    if ($correction -notmatch '^(y|yes|n|no)$') { throw "无效的纠错选项。" }
    $contextual = Read-Host "是否启用上下文搭配建议（contextual_suggestions，依赖前端在切框/密码框时销毁会话以防历史串台）？[Y/n]"
    if ([string]::IsNullOrWhiteSpace($contextual)) { $contextual = "Y" }
    if ($contextual -notmatch '^(y|yes|n|no)$') { throw "无效的上下文建议选项。" }
    $contextualValue = if ($contextual -match '^(y|yes)$') { "true" } else { "false" }
    Write-Host "将下载$($model.Name)，并备份、重新生成 $targetSchema.custom.yaml。"
    $work = New-WorkDirectory
    try {
        Assert-Target $model.Filename
        Assert-Target "$($model.Filename).LICENSE.txt"
        Assert-Target "$targetSchema.custom.yaml"
        $download = Join-Path $work "model.gram"
        Invoke-WebRequest -Uri $model.Url -OutFile $download -UseBasicParsing
        if ((Get-Item -LiteralPath $download).Length -eq 0) { throw "模型下载为空，未修改配置。" }
        Assert-Sha256 $download $model.Sha256
        $upstreamLicense = Join-Path $work "upstream-license.txt"
        Invoke-WebRequest -Uri $model.LicenseUrl -OutFile $upstreamLicense -UseBasicParsing
        Assert-Sha256 $upstreamLicense $model.LicenseSha256
        $licenseText = "$($model.Name)`n来源：$($model.Origin)`n原始下载：$($model.OriginalUrl)`nSHA-256：$($model.Sha256)`n许可：$($model.License)`n"
        $licenseText += "模型未修改；再分发须保留来源、许可及适用的对应源码。`n完整来源与许可边界：`nhttps://github.com/LIPiston/rime-lince/blob/main/others/docs/licenses/Language-Models-NOTICE.md`n`n"
        $licenseText += [IO.File]::ReadAllText($upstreamLicense)
        if ($model.GplUrl) {
            $gpl = Join-Path $work "gpl.txt"
            Invoke-WebRequest -Uri $model.GplUrl -OutFile $gpl -UseBasicParsing
            Assert-Sha256 $gpl "3972dc9744f6499f0f9b2dbf76696f2ae7ad8af9b23dde66d6af86c9dfb36986"
            $licenseText += "`n`n" + [IO.File]::ReadAllText($gpl)
        }
        $licensePath = Join-Path $RimeDir "$($model.Filename).LICENSE.txt"
        $newLicense = Join-Path $work "model.LICENSE.txt"
        [IO.File]::WriteAllText($newLicense, $licenseText, $Utf8NoBom)
        $language = [IO.Path]::GetFileNameWithoutExtension($model.Filename)
        $lines = @(
            "# encoding: utf-8",
            "# 由 others/scripts/helper.ps1 生成；原配置保存在 .rime-lince-backups/。",
            "# 回退：将 translator/contextual_suggestions 改为 false 并重新部署，或从备份恢复。",
            "patch:"
        )
        if ($correction -match '^(y|yes)$') { $lines += '  "translator/enable_correction": true' }
        $lines += @(
            "  grammar:", "    language: $language", "    collocation_max_length: 6", "    collocation_min_length: 3",
            "    collocation_penalty: -14", "    non_collocation_penalty: $($model.NonCollocationPenalty)", "    weak_collocation_penalty: -100",
            "    rear_penalty: -20", "  translator/contextual_suggestions: $contextualValue", "  translator/max_homophones: 8", "  translator/max_homographs: 8"
        )
        $custom = Join-Path $RimeDir "$targetSchema.custom.yaml"
        $modelPath = Join-Path $RimeDir $model.Filename
        $newCustom = Join-Path $work "model.custom.yaml"
        [IO.File]::WriteAllLines($newCustom, $lines, $Utf8NoBom)
        $backup = New-BackupDirectory
        if (Test-Path -LiteralPath $custom -PathType Leaf) { Copy-Item -LiteralPath $custom -Destination (Join-Path $backup "$targetSchema.custom.yaml") }
        if (Test-Path -LiteralPath $modelPath -PathType Leaf) { Copy-Item -LiteralPath $modelPath -Destination (Join-Path $backup $model.Filename) }
        if (Test-Path -LiteralPath $licensePath -PathType Leaf) { Copy-Item -LiteralPath $licensePath -Destination (Join-Path $backup "$($model.Filename).LICENSE.txt") }
        Move-Item -LiteralPath $newLicense -Destination $licensePath -Force
        Move-Item -LiteralPath $download -Destination $modelPath -Force
        Move-Item -LiteralPath $newCustom -Destination $custom -Force
        Write-Host "模型与配置已写入 $RimeDir，请重新部署 Rime。"
        if ($contextualValue -eq "true") {
            Write-Host "提示：已启用 contextual_suggestions；clear_composition()/Escape 不会清空 commit_history，跨输入框/密码框隔离依赖前端销毁或重置会话。回退可将其改为 false 后重新部署，或从 $backup 恢复原配置。"
        }
    }
    finally { Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue }
}

switch ($Action) {
    { $_ -in @("install", "update") } { Install-Or-Update }
    "grammar" { Download-Model $Schema }
    "version" { Show-Version }
    "help" {
        Write-Host "在 Rime 用户目录运行 others/scripts/helper.ps1；参数 -Action install / grammar / version，-Schema 方案名，-RimeDir 用户目录。"
        Write-Host "在线运行：irm https://raw.githubusercontent.com/LIPiston/rime-lince/main/others/scripts/helper.ps1 | iex"
    }
    default {
        while ($true) {
            Write-Host "`nRime 配置助手`n1. 安装/更新`n2. 下载语言模型`n3. 当前版本`n0. 退出"
            $choice = Read-Host "请选择操作"
            switch ($choice) {
                "1" { Install-Or-Update }
                "2" { Download-Model }
                "3" { Show-Version }
                "0" { return }
                default { Write-Host "请输入 0、1、2 或 3。" }
            }
        }
    }
}
