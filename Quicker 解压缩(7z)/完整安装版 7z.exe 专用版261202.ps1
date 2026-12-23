# =========V20261223-异步检查更新_全界面美化版-LISTFILE-UTF8-CLEAN-FIX3=========
# 1. 移除 sys:writeFile 依赖，兼容更广的 Quicker 版本
# 2. 合并压缩时使用 $env:TEMP 下的临时 UTF-8 列表文件 + 7-Zip @listfile.txt -scsUTF-8，支持海量散落文件
# 3. 退出或异常时自动清理临时列表文件，修正 Label 插值语法与结果汇总分列错位

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

$script:uiFont = New-Object System.Drawing.Font("Microsoft YaHei UI", 9.5)
$script:uiBoldFont = New-Object System.Drawing.Font("Microsoft YaHei UI", 9.5, [System.Drawing.FontStyle]::Bold)

function Apply-ModernButtonStyle {
    param(
        [Parameter(Mandatory=$true)][System.Windows.Forms.Button]$Button,
        [ValidateSet('Primary','Secondary','Danger')][string]$Variant = 'Secondary'
    )
    $Button.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat
    $Button.UseVisualStyleBackColor = $false
    $Button.Cursor = [System.Windows.Forms.Cursors]::Hand
    if ($Variant -eq 'Primary') {
        $Button.BackColor = [System.Drawing.Color]::FromArgb(0, 103, 192)
        $Button.ForeColor = [System.Drawing.Color]::White
        $Button.FlatAppearance.BorderSize = 0
        $Button.FlatAppearance.MouseOverBackColor = [System.Drawing.Color]::FromArgb(0, 90, 168)
        $Button.FlatAppearance.MouseDownBackColor = [System.Drawing.Color]::FromArgb(0, 78, 145)
        if ($null -ne $script:uiBoldFont) { $Button.Font = $script:uiBoldFont }
    } elseif ($Variant -eq 'Danger') {
        $Button.BackColor = [System.Drawing.Color]::White
        $Button.ForeColor = [System.Drawing.Color]::FromArgb(185, 28, 28)
        $Button.FlatAppearance.BorderSize = 1
        $Button.FlatAppearance.BorderColor = [System.Drawing.Color]::FromArgb(248, 180, 180)
        $Button.FlatAppearance.MouseOverBackColor = [System.Drawing.Color]::FromArgb(254, 242, 242)
        $Button.FlatAppearance.MouseDownBackColor = [System.Drawing.Color]::FromArgb(254, 226, 226)
    } else {
        $Button.BackColor = [System.Drawing.Color]::White
        $Button.ForeColor = [System.Drawing.Color]::FromArgb(31, 41, 55)
        $Button.FlatAppearance.BorderSize = 1
        $Button.FlatAppearance.BorderColor = [System.Drawing.Color]::FromArgb(209, 213, 219)
        $Button.FlatAppearance.MouseOverBackColor = [System.Drawing.Color]::FromArgb(241, 245, 249)
        $Button.FlatAppearance.MouseDownBackColor = [System.Drawing.Color]::FromArgb(226, 232, 240)
    }
}

function Apply-ModernTheme {
    param(
        [Parameter(Mandatory=$true)][System.Windows.Forms.Form]$Form,
        [System.Windows.Forms.Button[]]$PrimaryButtons = @(),
        [System.Windows.Forms.Button[]]$DangerButtons = @()
    )
    $bgColor = [System.Drawing.Color]::FromArgb(248, 249, 251)
    $textColor = [System.Drawing.Color]::FromArgb(31, 41, 55)
    $Form.BackColor = $bgColor
    $Form.ForeColor = $textColor

    $walkControls = {
        param([System.Windows.Forms.Control]$Container)
        foreach ($ctrl in $Container.Controls) {
            if ($ctrl -is [System.Windows.Forms.Button]) {
                $isPrimary = ($null -ne $PrimaryButtons -and ($PrimaryButtons -contains $ctrl)) -or ($null -ne $Form.AcceptButton -and [object]::ReferenceEquals($Form.AcceptButton, $ctrl) -and ($null -eq $DangerButtons -or -not ($DangerButtons -contains $ctrl)))
                $isDanger = ($null -ne $DangerButtons -and ($DangerButtons -contains $ctrl))
                if ($isPrimary) {
                    Apply-ModernButtonStyle -Button $ctrl -Variant 'Primary'
                } elseif ($isDanger) {
                    Apply-ModernButtonStyle -Button $ctrl -Variant 'Danger'
                } else {
                    Apply-ModernButtonStyle -Button $ctrl -Variant 'Secondary'
                }
            } elseif ($ctrl -is [System.Windows.Forms.GroupBox]) {
                $ctrl.BackColor = $bgColor
                $ctrl.ForeColor = [System.Drawing.Color]::FromArgb(55, 65, 81)
                & $walkControls -Container $ctrl
            } elseif ($ctrl -is [System.Windows.Forms.Panel] -or $ctrl -is [System.Windows.Forms.FlowLayoutPanel] -or $ctrl -is [System.Windows.Forms.TableLayoutPanel]) {
                if ($ctrl.Height -gt 2) {
                    $ctrl.BackColor = $bgColor
                }
                & $walkControls -Container $ctrl
            } elseif ($ctrl -is [System.Windows.Forms.Label]) {
                if ($ctrl.BackColor -eq [System.Drawing.SystemColors]::Control) {
                    $ctrl.BackColor = [System.Drawing.Color]::Transparent
                }
            } elseif ($ctrl -is [System.Windows.Forms.CheckBox] -or $ctrl -is [System.Windows.Forms.RadioButton]) {
                $ctrl.BackColor = [System.Drawing.Color]::Transparent
                $ctrl.ForeColor = $textColor
            } elseif ($ctrl -is [System.Windows.Forms.TextBox]) {
                $ctrl.BackColor = [System.Drawing.Color]::White
                $ctrl.ForeColor = $textColor
                if ($ctrl.BorderStyle -eq [System.Windows.Forms.BorderStyle]::Fixed3D) {
                    $ctrl.BorderStyle = [System.Windows.Forms.BorderStyle]::FixedSingle
                }
            } elseif ($ctrl -is [System.Windows.Forms.ComboBox]) {
                $ctrl.BackColor = [System.Drawing.Color]::White
                $ctrl.ForeColor = $textColor
            } elseif ($ctrl -is [System.Windows.Forms.ListView]) {
                $ctrl.BackColor = [System.Drawing.Color]::White
                $ctrl.BorderStyle = [System.Windows.Forms.BorderStyle]::FixedSingle
            }
        }
    }
    & $walkControls -Container $Form
}

$script:activeMergeListFile = $null
$script:resultSep = ":::"

$rawExeHint  = if ($args.Count -ge 1 -and $null -ne $args[0]) { ([string]$args[0]).Trim() } else { "" }
$rawZfmHint  = if ($args.Count -ge 2 -and $null -ne $args[1]) { ([string]$args[1]).Trim() } else { "" }
$rawSelCount = if ($args.Count -ge 3 -and $null -ne $args[2]) { ([string]$args[2]).Trim() } else { "0" }
$rawSelList  = if ($args.Count -ge 4 -and $null -ne $args[3]) { [string]$args[3] } else { "" }

function Add-ResultRecord {
    param(
        [System.Collections.Generic.List[string]]$TargetList,
        [string]$IndexText,
        [string]$FileName,
        [string]$StatusText
    )
    $cleanName = if ([string]::IsNullOrEmpty($FileName)) { "未知项目" } else { ($FileName -replace '[\r\n]+', ' ') }
    $cleanStatus = if ($null -eq $StatusText) { "" } else { ($StatusText -replace '[\r\n]+', ' ') }
    $TargetList.Add("$IndexText$($script:resultSep)$cleanName$($script:resultSep)$cleanStatus")
}

function Get-ResultStatusColor {
    param(
        [string]$StatusText,
        [System.Drawing.Color]$DefaultColor
    )
    if ([string]::IsNullOrEmpty($StatusText)) { return $DefaultColor }
    if ($StatusText.Contains($okMark)) {
        return [System.Drawing.Color]::FromArgb(21, 128, 61)
    } elseif ($StatusText.Contains($cancelMark) -or $StatusText -match '已取消解压|已终止|取消当前压缩包') {
        return [System.Drawing.Color]::FromArgb(100, 116, 139)
    } elseif ($StatusText.Contains($skipMark) -or $StatusText -match '跳过') {
        return [System.Drawing.Color]::FromArgb(180, 83, 9)
    } elseif ($StatusText.Contains($errMark)) {
        return [System.Drawing.Color]::FromArgb(185, 28, 28)
    }
    return $DefaultColor
}

function Remove-TempMergeListFile {
    param([string]$ListPath)
    $target = if ([string]::IsNullOrWhiteSpace($ListPath)) { $script:activeMergeListFile } else { $ListPath }
    if (-not [string]::IsNullOrWhiteSpace($target)) {
        try {
            if (Test-Path -LiteralPath $target -PathType Leaf) {
                Remove-Item -LiteralPath $target -Force -ErrorAction SilentlyContinue
            }
        } catch {}
        if ([string]::IsNullOrWhiteSpace($ListPath)) {
            $script:activeMergeListFile = $null
        }
    }
}


function Normalize-SafePath {
    param([string]$Path)
    if ([string]::IsNullOrEmpty($Path)) { return "" }
    try {
        $full = [System.IO.Path]::GetFullPath($Path)
    } catch {
        return $Path
    }
    $root = [System.IO.Path]::GetPathRoot($full)
    if (-not [string]::IsNullOrEmpty($root) -and [string]::Equals($full, $root, [StringComparison]::OrdinalIgnoreCase)) {
        return $root
    }
    return $full.TrimEnd('\', '/')
}

function New-Temp7zListFile {
    param([string[]]$Paths)
    $tempDir = [System.IO.Path]::GetTempPath()
    $listPath = Join-Path $tempDir ("quicker_7z_merge_" + [guid]::NewGuid().ToString("N") + ".txt")
    $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
    $sw = New-Object System.IO.StreamWriter($listPath, $false, $utf8NoBom)
    try {
        foreach ($p in $Paths) {
            if (-not [string]::IsNullOrEmpty($p)) {
                if ($p.Contains("`r") -or $p.Contains("`n")) {
                    throw "检测到包含换行符的异常路径，已拒绝写入合并列表文件。"
                }
                $sw.WriteLine($p)
            }
        }
    } finally {
        $sw.Dispose()
    }
    $script:activeMergeListFile = $listPath
    return $listPath
}

function Exit-Clean {
    param([int]$Code = 0)
    Stop-7zUpdateCheckAsync
    Remove-TempMergeListFile
    try { if ($null -ne $script:uiBoldFont) { $script:uiBoldFont.Dispose(); $script:uiBoldFont = $null } } catch {}
    try { if ($null -ne $script:uiFont) { $script:uiFont.Dispose(); $script:uiFont = $null } } catch {}
    exit $Code
}

# ========= 异步检查 7-Zip 更新模块 =========
$script:updateCacheIntervalHours = 24
$script:updateCheckTimer = $null
$script:updateRunspace = $null
$script:updatePowerShell = $null
$script:updateAsyncResult = $null
$script:pendingUpdateInfo = $null

function Get-7zUpdateCachePath {
    $dir = Join-Path $env:LOCALAPPDATA 'Quicker'
    if (-not (Test-Path -LiteralPath $dir -PathType Container)) {
        try { New-Item -ItemType Directory -Path $dir -Force -ErrorAction SilentlyContinue | Out-Null } catch {}
    }
    return (Join-Path $dir '7zip-update-check.json')
}

function Read-7zUpdateCache {
    $cachePath = Get-7zUpdateCachePath
    if (-not (Test-Path -LiteralPath $cachePath -PathType Leaf)) { return $null }
    try {
        $raw = Get-Content -LiteralPath $cachePath -Raw -Encoding UTF8 -ErrorAction Stop
        if ([string]::IsNullOrWhiteSpace($raw)) { return $null }
        return ($raw | ConvertFrom-Json -ErrorAction Stop)
    } catch {
        return $null
    }
}

function Save-7zUpdateCache {
    param(
        [string]$LastCheckUtc,
        [string]$LatestVersion,
        [string]$DownloadUrl,
        [string]$FileName,
        [string]$IgnoredVersion
    )
    try {
        $cachePath = Get-7zUpdateCachePath
        $obj = [ordered]@{
            lastCheckUtc   = $LastCheckUtc
            latestVersion  = $LatestVersion
            downloadUrl    = $DownloadUrl
            fileName       = $FileName
            ignoredVersion = $IgnoredVersion
        }
        $json = $obj | ConvertTo-Json -Depth 3
        [System.IO.File]::WriteAllText($cachePath, $json, (New-Object System.Text.UTF8Encoding($false)))
    } catch {}
}

function ConvertTo-7zVersionObject {
    param([string]$VersionText)
    if ([string]::IsNullOrWhiteSpace($VersionText)) { return $null }
    if ($VersionText -match '(\d+)\.(\d+)(?:\.(\d+))?') {
        $maj = [int]$matches[1]
        $min = [int]$matches[2]
        $bld = if ($matches[3]) { [int]$matches[3] } else { 0 }
        return (New-Object System.Version($maj, $min, $bld))
    }
    if ($VersionText -match '^(\d{2})(\d{2})$') {
        return (New-Object System.Version([int]$matches[1], [int]$matches[2], 0))
    }
    return $null
}

function Get-Local7zVersionInfo {
    param([string]$ExePath)
    $result = @{
        VersionObj = $null
        Display    = ""
        Major      = 0
    }
    if ([string]::IsNullOrWhiteSpace($ExePath) -or -not (Test-Path -LiteralPath $ExePath -PathType Leaf)) {
        return $result
    }
    try {
        $vi = (Get-Item -LiteralPath $ExePath -ErrorAction Stop).VersionInfo
        if ($null -ne $vi) {
            $maj = [int]$vi.FileMajorPart
            $min = [int]$vi.FileMinorPart
            $result.Major = $maj
            if ($maj -gt 0) {
                $result.VersionObj = New-Object System.Version($maj, $min, 0)
                $result.Display = ('{0}.{1:00}' -f $maj, $min)
                return $result
            }
            $fv = if (-not [string]::IsNullOrWhiteSpace($vi.FileVersion)) { [string]$vi.FileVersion } else { [string]$vi.ProductVersion }
            $vo = ConvertTo-7zVersionObject -VersionText $fv
            if ($null -ne $vo) {
                $result.VersionObj = $vo
                $result.Major = $vo.Major
                $result.Display = ('{0}.{1:00}' -f $vo.Major, $vo.Minor)
            }
        }
    } catch {}
    return $result
}

function Stop-7zUpdateCheckAsync {
    try {
        if ($null -ne $script:updateCheckTimer) {
            $script:updateCheckTimer.Stop()
            $script:updateCheckTimer.Dispose()
            $script:updateCheckTimer = $null
        }
    } catch {}
    try {
        if ($null -ne $script:updatePowerShell) {
            $localPs = $script:updatePowerShell
            $localAr = $script:updateAsyncResult
            if ($null -ne $localAr -and -not $localAr.IsCompleted) {
                try {
                    $stopAr = $localPs.BeginStop($null, $null)
                    if ($stopAr -and $stopAr.AsyncWaitHandle) {
                        [void]$stopAr.AsyncWaitHandle.WaitOne(800)
                        try { $localPs.EndStop($stopAr) } catch {}
                    }
                } catch {}
            }
            try { $localPs.Dispose() } catch {}
            $script:updatePowerShell = $null
        }
    } catch {}
    try {
        if ($null -ne $script:updateRunspace) {
            $localRs = $script:updateRunspace
            try { $localRs.Close() } catch {}
            try { $localRs.Dispose() } catch {}
            $script:updateRunspace = $null
        }
    } catch {}
    $script:updateAsyncResult = $null
}

function Start-7zUpdateCheckAsync {
    param([bool]$Is64Bit = $true)
    Stop-7zUpdateCheckAsync
    try {
        $rs = [System.Management.Automation.Runspaces.RunspaceFactory]::CreateRunspace()
        $rs.ApartmentState = [System.Threading.ApartmentState]::MTA
        $rs.ThreadOptions = [System.Management.Automation.Runspaces.PSThreadOptions]::ReuseThread
        $rs.Open()

        $ps = [System.Management.Automation.PowerShell]::Create()
        $ps.Runspace = $rs

        $worker = {
            param([bool]$Is64)
            $ErrorActionPreference = 'SilentlyContinue'
            try {
                [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
                [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor 12288
            } catch {}

            $headers = @{ 'User-Agent' = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64)' }
            $ghPattern   = if ($Is64) { 'https://github\.com/ip7z/7zip/releases/download/v?(\d{2})\.(\d{2})/7z\d{4}-x64\.exe' } else { 'https://github\.com/ip7z/7zip/releases/download/v?(\d{2})\.(\d{2})/7z\d{4}\.exe' }
            $orgPattern  = if ($Is64) { 'a/7z(\d{2})(\d{2})-x64\.exe' } else { 'a/7z(\d{2})(\d{2})\.exe' }
            $bestCandidate = $null
            $bestVer = New-Object System.Version(0, 0, 0)

            # 1) 优先从 GitHub 官方发布页获取最新 tag（无 API 速率限制）
            try {
                $ghResp = Invoke-WebRequest -Uri 'https://github.com/ip7z/7zip/releases/latest' -Headers $headers -MaximumRedirection 5 -UseBasicParsing -TimeoutSec 7
                $finalUri = if ($ghResp.BaseResponse -and $ghResp.BaseResponse.ResponseUri) { [string]$ghResp.BaseResponse.ResponseUri.AbsoluteUri } else { "" }
                if ($finalUri -match '/releases/tag/v?(\d{2})\.(\d{2})(?:\b|/|$)') {
                    $maj = [int]$matches[1]; $min = [int]$matches[2]
                    $vObj = New-Object System.Version($maj, $min, 0)
                    if ($vObj -gt $bestVer) {
                        $bestVer = $vObj
                        $verTag = ('{0:00}.{1:00}' -f $maj, $min)
                        $verCode = ('{0:00}{1:00}' -f $maj, $min)
                        $fName = if ($Is64) { "7z${verCode}-x64.exe" } else { "7z${verCode}.exe" }
                        $bestCandidate = @{
                            Ok          = $true
                            Version     = $verTag
                            DownloadUrl = "https://github.com/ip7z/7zip/releases/download/$verTag/$fName"
                            FileName    = $fName
                            Source      = 'github'
                        }
                    }
                }
            } catch {}

            # 2) 从 7-Zip 官网下载页提取全部 GitHub 与 a/ 链接，取版本号最高者
            try {
                $resp = Invoke-WebRequest -Uri 'https://www.7-zip.org/download.html' -Headers $headers -UseBasicParsing -TimeoutSec 7
                if ($resp.StatusCode -ge 200 -and $resp.StatusCode -lt 300) {
                    foreach ($m in [regex]::Matches($resp.Content, $ghPattern, [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)) {
                        $maj = [int]$m.Groups[1].Value; $min = [int]$m.Groups[2].Value
                        $vObj = New-Object System.Version($maj, $min, 0)
                        if ($vObj -gt $bestVer) {
                            $bestVer = $vObj
                            $dlUrl = $m.Value
                            $bestCandidate = @{
                                Ok          = $true
                                Version     = ('{0:00}.{1:00}' -f $maj, $min)
                                DownloadUrl = $dlUrl
                                FileName    = [System.IO.Path]::GetFileName(([Uri]$dlUrl).AbsolutePath)
                                Source      = '7-zip.org'
                            }
                        }
                    }
                    foreach ($m in [regex]::Matches($resp.Content, $orgPattern, [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)) {
                        $maj = [int]$m.Groups[1].Value; $min = [int]$m.Groups[2].Value
                        $vObj = New-Object System.Version($maj, $min, 0)
                        if ($vObj -gt $bestVer) {
                            $bestVer = $vObj
                            $relPath = $m.Value
                            $bestCandidate = @{
                                Ok          = $true
                                Version     = ('{0:00}.{1:00}' -f $maj, $min)
                                DownloadUrl = 'https://www.7-zip.org/' + $relPath
                                FileName    = [System.IO.Path]::GetFileName($relPath)
                                Source      = '7-zip.org'
                            }
                        }
                    }
                }
            } catch {}

            if ($null -ne $bestCandidate) {
                return $bestCandidate
            }

            return @{ Ok = $false }
        }

        [void]$ps.AddScript($worker).AddArgument($Is64Bit)
        $script:updateRunspace = $rs
        $script:updatePowerShell = $ps
        $script:updateAsyncResult = $ps.BeginInvoke()
        return $true
    } catch {
        Stop-7zUpdateCheckAsync
        return $false
    }
}

function Get-Official7zSha256ForUpdate {
    param(
        [Parameter(Mandatory=$true)][string]$FileName,
        [hashtable]$Headers
    )
    $verTag = $null
    if ($FileName -match '^7z(\d{2})(\d{2})(?:-|\.)') {
        $verTag = "$($matches[1]).$($matches[2])"
    }
    $lastReason = '未能找到该版本的官方 SHA-256 摘要'

    # 1) 优先从 GitHub 网页版 expanded_assets 读取（不占 API 速率配额）
    if (-not [string]::IsNullOrWhiteSpace($verTag)) {
        try {
            $htmlUrl = "https://github.com/ip7z/7zip/releases/expanded_assets/$verTag"
            $resp = Invoke-WebRequest -Uri $htmlUrl -Headers $Headers -UseBasicParsing -TimeoutSec 12
            $foundInCard = $false
            foreach ($card in [regex]::Matches($resp.Content, '(?is)<li\b[^>]*>([\s\S]*?)</li>')) {
                $cardHtml = $card.Groups[1].Value
                if ($cardHtml -match ('(?i)\b' + [regex]::Escape($FileName) + '(?:\b|"|<|\s)')) {
                    $foundInCard = $true
                    if ($cardHtml -match '(?i)sha256:([0-9a-f]{64})') {
                        return @{ Hash = $matches[1].ToUpperInvariant(); Reason = 'ok' }
                    }
                    break
                }
            }
            if (-not $foundInCard) {
                $lastReason = "GitHub 发布页（$verTag）可访问，但未包含 $FileName 的 sha256 摘要（旧版本通常无摘要字段）"
            }
        } catch {
            $statusCode = $null
            try { if ($_.Exception.Response) { $statusCode = [int]$_.Exception.Response.StatusCode } } catch {}
            if ($statusCode -eq 403 -or $statusCode -eq 429) {
                $lastReason = "GitHub 请求受限（HTTP $statusCode）"
            } else {
                $lastReason = "GitHub 发布页访问失败：$($_.Exception.Message)"
            }
        }
    }

    # 2) 回退：GitHub Releases REST API
    $apiUrls = New-Object 'System.Collections.Generic.List[string]'
    if (-not [string]::IsNullOrWhiteSpace($verTag)) {
        $apiUrls.Add("https://api.github.com/repos/ip7z/7zip/releases/tags/$verTag")
    }
    $apiUrls.Add("https://api.github.com/repos/ip7z/7zip/releases/latest")

    foreach ($apiUrl in $apiUrls) {
        try {
            $rel = Invoke-RestMethod -Uri $apiUrl -Headers $Headers -TimeoutSec 12
            if ($rel -and $rel.assets) {
                foreach ($asset in $rel.assets) {
                    if ([string]::Equals([string]$asset.name, $FileName, [StringComparison]::OrdinalIgnoreCase)) {
                        $digest = [string]$asset.digest
                        if ($digest -match '(?i)^sha256:([0-9a-f]{64})$') {
                            return @{ Hash = $matches[1].ToUpperInvariant(); Reason = 'ok' }
                        } else {
                            $lastReason = "GitHub API 已返回 $FileName，但该版本未提供 digest 字段（旧版本通常无 SHA-256 摘要）"
                        }
                    }
                }
            }
        } catch {
            $statusCode = $null
            try { if ($_.Exception.Response) { $statusCode = [int]$_.Exception.Response.StatusCode } } catch {}
            if ($statusCode -eq 403 -or $statusCode -eq 429) {
                $lastReason = "GitHub API 触发速率限制（HTTP $statusCode，未登录每小时限 60 次）"
            } else {
                $lastReason = "GitHub API 访问失败：$($_.Exception.Message)"
            }
        }
    }
    return @{ Hash = $null; Reason = $lastReason }
}

function Invoke-7zOfficialUpdate {
    param(
        [Parameter(Mandatory=$true)][string]$DownloadUrl,
        [Parameter(Mandatory=$true)][string]$FileName,
        [Parameter(Mandatory=$true)][string]$TargetVersion
    )
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
        [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor 12288
    } catch {}

    $uriObj = $null
    try { $uriObj = [Uri]$DownloadUrl } catch { return @{ Success = $false; Message = "下载地址无效：$DownloadUrl" } }
    $isTrustedOrg = [string]::Equals($uriObj.Host, 'www.7-zip.org', [StringComparison]::OrdinalIgnoreCase) -and $uriObj.AbsolutePath.StartsWith('/a/', [StringComparison]::OrdinalIgnoreCase)
    $isTrustedGh  = [string]::Equals($uriObj.Host, 'github.com', [StringComparison]::OrdinalIgnoreCase) -and $uriObj.AbsolutePath.StartsWith('/ip7z/7zip/releases/download/', [StringComparison]::OrdinalIgnoreCase)
    if ($uriObj.Scheme -ne 'https' -or -not ($isTrustedOrg -or $isTrustedGh)) {
        return @{ Success = $false; Message = "下载地址非官方可信 HTTPS 源（$DownloadUrl），已拒绝更新。" }
    }

    $smallUpFont = New-Object System.Drawing.Font("Microsoft YaHei UI", 8.5)
    $upForm = New-Object System.Windows.Forms.Form
    $upForm.Text = "正在更新 7-Zip $TargetVersion"
    $upForm.ClientSize = New-Object System.Drawing.Size(440, 146)
    $upForm.StartPosition = "CenterScreen"
    $upForm.TopMost = $true
    $upForm.FormBorderStyle = "FixedDialog"
    $upForm.MaximizeBox = $false
    $upForm.MinimizeBox = $false
    $upForm.Font = $script:uiFont
    $upForm.BackColor = [System.Drawing.Color]::FromArgb(248, 249, 251)

    $lblStep = New-Object System.Windows.Forms.Label
    $lblStep.Location = New-Object System.Drawing.Point(20, 16)
    $lblStep.Size = New-Object System.Drawing.Size(400, 24)
    $lblStep.ForeColor = [System.Drawing.Color]::FromArgb(31, 41, 55)
    $lblStep.Text = "[1/4] 正在准备下载 $FileName..."
    $upForm.Controls.Add($lblStep)

    $pb = New-Object System.Windows.Forms.ProgressBar
    $pb.Location = New-Object System.Drawing.Point(20, 48)
    $pb.Size = New-Object System.Drawing.Size(400, 20)
    $pb.Style = [System.Windows.Forms.ProgressBarStyle]::Marquee
    $pb.MarqueeAnimationSpeed = 25
    $upForm.Controls.Add($pb)

    $lblDetail = New-Object System.Windows.Forms.Label
    $lblDetail.Location = New-Object System.Drawing.Point(20, 74)
    $lblDetail.Size = New-Object System.Drawing.Size(400, 22)
    $lblDetail.Font = $smallUpFont
    $lblDetail.ForeColor = [System.Drawing.Color]::FromArgb(107, 114, 128)
    $lblDetail.Text = "正在连接 7-Zip 官网..."
    $upForm.Controls.Add($lblDetail)

    $btnCancel = New-Object System.Windows.Forms.Button
    $btnCancel.Location = New-Object System.Drawing.Point(324, 102)
    $btnCancel.Size = New-Object System.Drawing.Size(96, 30)
    $btnCancel.Text = "取消"
    Apply-ModernButtonStyle -Button $btnCancel -Variant 'Danger'
    $upForm.Controls.Add($btnCancel)

    $upState = @{ Cancelled = $false; AllowClose = $false }
    $btnCancel.Add_Click({
        $upState.Cancelled = $true
        $btnCancel.Enabled = $false
        $lblDetail.Text = "正在取消..."
    })
    $upForm.Add_FormClosing({
        param($sender, $e)
        if (-not $upState.AllowClose) {
            $e.Cancel = $true
            $upState.Cancelled = $true
            $btnCancel.Enabled = $false
            $lblDetail.Text = "正在取消..."
        }
    })

    $setStep = {
        param([string]$Step, [string]$Detail, [int]$Percent = -1)
        $lblStep.Text = $Step
        $lblDetail.Text = $Detail
        if ($Percent -ge 0 -and $Percent -le 100) {
            if ($pb.Style -ne [System.Windows.Forms.ProgressBarStyle]::Continuous) {
                $pb.Style = [System.Windows.Forms.ProgressBarStyle]::Continuous
            }
            $pb.Value = $Percent
        } else {
            if ($pb.Style -ne [System.Windows.Forms.ProgressBarStyle]::Marquee) {
                $pb.Style = [System.Windows.Forms.ProgressBarStyle]::Marquee
            }
        }
        [System.Windows.Forms.Application]::DoEvents()
    }

    $headers = @{ 'User-Agent' = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64)' }
    $installerDir = Join-Path ([System.IO.Path]::GetTempPath()) ("quicker_7z_upd_" + [guid]::NewGuid().ToString("N"))
    New-Item -ItemType Directory -Path $installerDir -Force -ErrorAction Stop | Out-Null
    $installer = Join-Path $installerDir $FileName
    $wc = $null
    try {
        $upForm.Show()
        $upForm.Activate()
        [System.Windows.Forms.Application]::DoEvents()

        # 1. 主线程分块流式下载（彻底避免 PowerShell 5.1 后台事件回调无 Runspace 崩溃）
        $req = $null; $resp = $null; $inStream = $null; $outStream = $null
        try {
            & $setStep -Step "[1/4] 正在下载 $FileName..." -Detail "正在建立 HTTPS 连接..." -Percent -1
            $req = [System.Net.HttpWebRequest]::Create([Uri]$DownloadUrl)
            $req.Method = 'GET'
            $req.UserAgent = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64)'
            $req.AllowAutoRedirect = $true
            $req.MaximumAutomaticRedirections = 10
            $req.Timeout = 15000
            $req.ReadWriteTimeout = 25000

            $resp = $req.GetResponse()
            $finalUri = $resp.ResponseUri
            $finalHost = if ($finalUri) { [string]$finalUri.Host } else { '' }
            $finalPath = if ($finalUri) { [string]$finalUri.AbsolutePath } else { '' }
            $okFinalOrg = [string]::Equals($finalHost, 'www.7-zip.org', [StringComparison]::OrdinalIgnoreCase) -and $finalPath.StartsWith('/a/', [StringComparison]::OrdinalIgnoreCase)
            $okFinalGh  = [string]::Equals($finalHost, 'github.com', [StringComparison]::OrdinalIgnoreCase) -and $finalPath.StartsWith('/ip7z/7zip/releases/download/', [StringComparison]::OrdinalIgnoreCase)
            $okFinalCdn = $finalHost.EndsWith('.githubusercontent.com', [StringComparison]::OrdinalIgnoreCase)
            if ($null -eq $finalUri -or $finalUri.Scheme -ne 'https' -or -not ($okFinalOrg -or $okFinalGh -or $okFinalCdn)) {
                return @{ Success = $false; Message = "重定向后的最终下载地址不在官方 HTTPS 白名单内（$finalUri），已拒绝更新。" }
            }
            $maxBytes = [int64](25 * 1024 * 1024)
            $totalBytes = [int64]$resp.ContentLength
            if ($totalBytes -gt $maxBytes) {
                return @{ Success = $false; Message = "安装包大小异常（$totalBytes 字节，超过 25 MB 上限），已拒绝更新。" }
            }
            $inStream = $resp.GetResponseStream()
            $outStream = [System.IO.File]::Create($installer)

            $buffer = New-Object byte[] 16384
            $received = [int64]0
            $lastUiTick = [DateTime]::UtcNow
            $startTime = [DateTime]::UtcNow

            while ($true) {
                if ($upState.Cancelled) {
                    return @{ Success = $false; Message = "已取消更新下载。" }
                }
                $read = $inStream.Read($buffer, 0, $buffer.Length)
                if ($read -le 0) { break }
                $received += $read
                if ($received -gt $maxBytes) {
                    return @{ Success = $false; Message = "下载数据超过 25 MB 安全上限，已自动中止。" }
                }
                $outStream.Write($buffer, 0, $read)

                $now = [DateTime]::UtcNow
                if (($now - $lastUiTick).TotalMilliseconds -ge 80) {
                    $lastUiTick = $now
                    $recMB = [Math]::Round($received / 1MB, 2)
                    $elapsed = [Math]::Max(0.2, ($now - $startTime).TotalSeconds)
                    $speedKB = [Math]::Round(($received / 1KB) / $elapsed, 0)
                    if ($totalBytes -gt 0) {
                        $totMB = [Math]::Round($totalBytes / 1MB, 2)
                        $pct = [int][Math]::Min(100, [Math]::Max(0, [Math]::Round(($received * 100.0) / $totalBytes)))
                        & $setStep -Step "[1/4] 正在下载 $FileName..." -Detail ("已下载 {0:0.00} MB / {1:0.00} MB（{2}%，{3} KB/s）" -f $recMB, $totMB, $pct, $speedKB) -Percent $pct
                    } else {
                        & $setStep -Step "[1/4] 正在下载 $FileName..." -Detail ("已下载 {0:0.00} MB（{1} KB/s）" -f $recMB, $speedKB) -Percent -1
                    }
                }
            }
            $outStream.Flush()
            if ($totalBytes -gt 0 -and $received -lt $totalBytes) {
                return @{ Success = $false; Message = "下载未完成（仅接收 $received / $totalBytes 字节），请检查网络连接后重试。" }
            }
        } finally {
            try { if ($null -ne $outStream) { $outStream.Close(); $outStream.Dispose() } } catch {}
            try { if ($null -ne $inStream) { $inStream.Close(); $inStream.Dispose() } } catch {}
            try { if ($null -ne $resp) { $resp.Close(); $resp.Dispose() } } catch {}
        }
        if (-not (Test-Path -LiteralPath $installer -PathType Leaf) -or (Get-Item -LiteralPath $installer).Length -lt 500KB) {
            return @{ Success = $false; Message = "安装包下载不完整，请检查网络连接后重试。" }
        }

        # 2. PE/MZ 文件头与数字签名校验
        & $setStep -Step "[2/4] 正在校验安装包与数字签名..." -Detail "正在检查 PE/MZ 文件头与发布者签名..." -Percent 100
        $fs = [System.IO.File]::OpenRead($installer)
        try {
            $b0 = $fs.ReadByte()
            $b1 = $fs.ReadByte()
        } finally {
            $fs.Dispose()
        }
        if ($b0 -ne 0x4D -or $b1 -ne 0x5A) {
            return @{ Success = $false; Message = "下载文件不是有效的 Windows 安装程序（非 PE/MZ 格式）。" }
        }
        $sig = Get-AuthenticodeSignature -LiteralPath $installer -ErrorAction Stop
        $sigStatus = [string]$sig.Status
        $sigTrustedValid = $false
        if ($sigStatus -ne 'NotSigned') {
            $subject = if ($sig.SignerCertificate) { [string]$sig.SignerCertificate.Subject } else { '无签名证书' }
            $isIgorPavlov = ($null -ne $sig.SignerCertificate) -and ($subject -match '(?i)(?:^|,\s*)CN\s*=\s*"?Igor\s+Pavlov"?(?:\s*,|$)')
            if ($sigStatus -eq 'Valid' -and $isIgorPavlov) {
                $sigTrustedValid = $true
            } else {
                return @{ Success = $false; Message = "安装包数字签名异常（状态：$sigStatus；发布者：$subject），已拒绝安装。" }
            }
        }

        # 3. 官方 SHA-256 哈希核验（NotSigned 安装包必须通过官方 SHA-256，否则严格失败关闭）
        & $setStep -Step "[3/4] 正在核对官方 SHA-256 哈希值..." -Detail "正在访问 GitHub 官方发布页比对哈希..." -Percent -1
        $actualHash = (Get-FileHash -LiteralPath $installer -Algorithm SHA256).Hash.ToUpperInvariant()
        $shaInfo = Get-Official7zSha256ForUpdate -FileName $FileName -Headers $headers
        $officialHash = if ($shaInfo) { $shaInfo.Hash } else { $null }
        $shaReason = if ($shaInfo -and $shaInfo.Reason) { $shaInfo.Reason } else { '未获取到官方 SHA-256 摘要' }
        if (-not [string]::IsNullOrWhiteSpace($officialHash)) {
            if (-not [string]::Equals($actualHash, $officialHash, [StringComparison]::OrdinalIgnoreCase)) {
                return @{ Success = $false; Message = "安装包 SHA-256 校验未通过，已中止更新。`r`n官方值：$officialHash`r`n实际值：$actualHash" }
            }
        } elseif ($sigTrustedValid) {
            $askMsg = "已从官方 HTTPS 下载 $FileName，且通过 Igor Pavlov 数字签名校验，但未能获取 GitHub SHA-256 摘要。`r`n原因：$shaReason`r`n`r`n是否仍继续安装更新？"
            $ans = Show-TopMessage -Message $askMsg -Title "SHA-256 核验提示" -Buttons ([System.Windows.Forms.MessageBoxButtons]::YesNo) -Icon ([System.Windows.Forms.MessageBoxIcon]::Warning)
            if ($ans -ne [System.Windows.Forms.DialogResult]::Yes) {
                return @{ Success = $false; Message = "未能核对官方 SHA-256 哈希值，已取消更新。" }
            }
        } else {
            return @{ Success = $false; Message = "安装包未包含有效数字签名（NotSigned），且无法从 GitHub 核对官方 SHA-256 摘要，已按安全策略中止更新。`r`n原因：$shaReason" }
        }

        # 4. 静默管理员安装（提示留意任务栏 UAC）
        & $setStep -Step "[4/4] 正在安装 7-Zip $TargetVersion..." -Detail "请留意弹出的 UAC 管理员授权窗口（若未弹出请查看任务栏闪烁图标）" -Percent -1
        $btnCancel.Enabled = $false
        $proc = Start-Process -FilePath $installer -ArgumentList '/S' -Verb RunAs -PassThru
        if ($null -eq $proc) {
            return @{ Success = $false; Message = "无法启动 7-Zip 安装程序。" }
        }
        while (-not $proc.HasExited) {
            [System.Windows.Forms.Application]::DoEvents()
            Start-Sleep -Milliseconds 150
        }
        if ($proc.ExitCode -ne 0) {
            return @{ Success = $false; Message = "7-Zip 安装程序返回异常退出码：$($proc.ExitCode)" }
        }
        return @{ Success = $true; Message = "已成功更新至 7-Zip $TargetVersion。" }
    } catch {
        return @{ Success = $false; Message = "更新失败：$($_.Exception.Message)" }
    } finally {
        $upState.AllowClose = $true
        try { if ($null -ne $wc) { $wc.Dispose() } } catch {}
        try { $upForm.Close(); $upForm.Dispose() } catch {}
        try { $smallUpFont.Dispose() } catch {}
        if ($null -ne $installerDir -and (Test-Path -LiteralPath $installerDir -PathType Container)) {
            Remove-Item -LiteralPath $installerDir -Recurse -Force -ErrorAction SilentlyContinue
        } elseif (Test-Path -LiteralPath $installer -PathType Leaf) {
            Remove-Item -LiteralPath $installer -Force -ErrorAction SilentlyContinue
        }
    }
}

function Show-7zUpdatePromptDialog {
    param(
        [Parameter(Mandatory=$true)][string]$CurrentVersion,
        [Parameter(Mandatory=$true)]$UpdateInfo
    )
    $dlg = New-Object System.Windows.Forms.Form
    try {
        $dlg.Text = "发现 7-Zip 更新"
        $dlg.Size = New-Object System.Drawing.Size(440, 210)
        $dlg.StartPosition = "CenterScreen"
        $dlg.TopMost = $true
        $dlg.FormBorderStyle = "FixedDialog"
        $dlg.MaximizeBox = $false
        $dlg.MinimizeBox = $false
        $dlg.Font = $script:uiFont

        $lblMsg = New-Object System.Windows.Forms.Label
        $lblMsg.Location = New-Object System.Drawing.Point(22, 20)
        $lblMsg.Size = New-Object System.Drawing.Size(385, 82)
        $srcLabel = if ($UpdateInfo.Source -eq 'github') { 'GitHub 官方发布页' } else { '7-Zip 官网' }
        $lblMsg.Text = "检测到 7-Zip 有新版本可用：`r`n`r`n当前版本：$CurrentVersion`r`n最新版本：$($UpdateInfo.Version)（来源：$srcLabel）`r`n`r`n更新将从官网 HTTPS 下载并进行官方 SHA-256 校验。"
        $dlg.Controls.Add($lblMsg)

        $btnNow = New-Object System.Windows.Forms.Button
        $btnNow.Location = New-Object System.Drawing.Point(22, 120)
        $btnNow.Size = New-Object System.Drawing.Size(96, 32)
        $btnNow.Text = "立即更新"
        $btnNow.Add_Click({ $dlg.Tag = "UpdateNow"; $dlg.Close() })
        $dlg.Controls.Add($btnNow)

        $btnWeb = New-Object System.Windows.Forms.Button
        $btnWeb.Location = New-Object System.Drawing.Point(128, 120)
        $btnWeb.Size = New-Object System.Drawing.Size(96, 32)
        $btnWeb.Text = "打开发布页"
        $btnWeb.Add_Click({ $dlg.Tag = "OpenPage"; $dlg.Close() })
        $dlg.Controls.Add($btnWeb)

        $btnIgnore = New-Object System.Windows.Forms.Button
        $btnIgnore.Location = New-Object System.Drawing.Point(234, 120)
        $btnIgnore.Size = New-Object System.Drawing.Size(96, 32)
        $btnIgnore.Text = "忽略此版本"
        $btnIgnore.Add_Click({ $dlg.Tag = "Ignore"; $dlg.Close() })
        $dlg.Controls.Add($btnIgnore)

        $btnLater = New-Object System.Windows.Forms.Button
        $btnLater.Location = New-Object System.Drawing.Point(340, 120)
        $btnLater.Size = New-Object System.Drawing.Size(70, 32)
        $btnLater.Text = "稍后"
        $btnLater.Add_Click({ $dlg.Tag = "Later"; $dlg.Close() })
        $dlg.Controls.Add($btnLater)

        $dlg.AcceptButton = $btnNow
        $dlg.CancelButton = $btnLater
        Apply-ModernTheme -Form $dlg -PrimaryButtons @($btnNow)
        $dlg.Add_Shown({ $dlg.Activate() })
        [void]$dlg.ShowDialog()
        return [string]$dlg.Tag
    } finally {
        $dlg.Dispose()
    }
}
# ========= 异步检查 7-Zip 更新模块结束 =========

try {
    function Resolve-Complete7zExe {
        param([string]$HintPath)
        if (-not [string]::IsNullOrWhiteSpace($HintPath)) {
            $cleanHint = $HintPath.Trim().Trim('"')
            if ([string]::Equals([System.IO.Path]::GetFileName($cleanHint), "7z.exe", [StringComparison]::OrdinalIgnoreCase) -and (Test-Path -LiteralPath $cleanHint -PathType Leaf)) {
                $hintDir = Split-Path -Parent $cleanHint
                if (Test-Path -LiteralPath (Join-Path $hintDir "7z.dll") -PathType Leaf) {
                    return $cleanHint
                }
            }
        }
        $regPaths = @(
            'HKLM:\SOFTWARE\7-Zip',
            'HKLM:\SOFTWARE\WOW6432Node\7-Zip',
            'HKCU:\SOFTWARE\7-Zip'
        )
        foreach ($rp in $regPaths) {
            if (Test-Path -LiteralPath $rp) {
                $p = (Get-ItemProperty -LiteralPath $rp -ErrorAction SilentlyContinue).Path
                if (-not [string]::IsNullOrWhiteSpace($p)) {
                    $cleanP = $p.Trim().Trim('"')
                    $candExe = Join-Path $cleanP '7z.exe'
                    $candDll = Join-Path $cleanP '7z.dll'
                    if ((Test-Path -LiteralPath $candExe -PathType Leaf) -and (Test-Path -LiteralPath $candDll -PathType Leaf)) {
                        return $candExe
                    }
                }
            }
        }
        $fallbackDirs = @(
            (Join-Path $env:ProgramFiles '7-Zip'),
            (Join-Path ${env:ProgramFiles(x86)} '7-Zip'),
            (Join-Path (Join-Path $env:LOCALAPPDATA 'Quicker') '7-Zip')
        )
        foreach ($fd in $fallbackDirs) {
            if (-not [string]::IsNullOrWhiteSpace($fd)) {
                $candExe = Join-Path $fd '7z.exe'
                $candDll = Join-Path $fd '7z.dll'
                if ((Test-Path -LiteralPath $candExe -PathType Leaf) -and (Test-Path -LiteralPath $candDll -PathType Leaf)) {
                    return $candExe
                }
            }
        }
        return $null
    }

    $z7 = Resolve-Complete7zExe -HintPath $rawExeHint
    $z7Dir = if (-not [string]::IsNullOrWhiteSpace($z7)) { Split-Path -Parent $z7 } else { "" }
    $zFMHint = $rawZfmHint
    $sfxModule = $null
    if (-not [string]::IsNullOrWhiteSpace($z7Dir)) {
        if (Test-Path -LiteralPath (Join-Path $z7Dir "7z.sfx") -PathType Leaf) {
            $sfxModule = "7z.sfx"
        } elseif (Test-Path -LiteralPath (Join-Path $z7Dir "7zCon.sfx") -PathType Leaf) {
            $sfxModule = "7zCon.sfx"
        }
    }
    $z7MajorVersion = 0
    if (-not [string]::IsNullOrWhiteSpace($z7) -and (Test-Path -LiteralPath $z7 -PathType Leaf)) {
        try {
            $z7VerInfo = (Get-Item -LiteralPath $z7 -ErrorAction SilentlyContinue).VersionInfo
            if ($null -ne $z7VerInfo) { $z7MajorVersion = [int]$z7VerInfo.FileMajorPart }
        } catch {}
    }

    $titleText          = "选择操作"
    $zipText            = "压缩"
    $unzipText          = "解压"
    $openMainText       = "打开主程序"
    $no7zFMMsg          = "无法打开主程序：未找到 7zFM.exe，请确认已安装完整版 7-Zip。"
    $missing7zExeMsg    = "无法执行操作：未找到核心程序 7z.exe，请重新选择或安装完整版 7-Zip。"
    $missing7zDllMsg    = "无法执行操作：缺少必需联动文件 7z.dll，将导致无法压缩或解压任何格式。请补全同目录下的 7z.dll 或重新安装完整版 7-Zip。"
    $missingFMDllMsg    = "无法打开主程序：7zFM.exe 同目录下缺少联动文件 7z.dll，请补全 7z.dll 或重新安装完整版 7-Zip。"
    $zipModeTitle       = "选择压缩方式"
    $sepZipText         = "分别压缩"
    $oneZipText         = "合并压缩"
    $zipNamePrompt      = "输入合并压缩包名称（不含后缀）"
    $dupNameMsg         = "已存在同名压缩包，请重新输入或加后缀"
    $invalidNameMsg     = "文件名包含非法字符或格式无效，请重新输入。"
    $noSelectionMsg     = "未获取到选中的文件或文件夹，请重新选择后再试。"
    $okBtnText          = "确定"
    $cancelBtnText      = "取消"
    $cancelMsg          = "已取消合并压缩"
    $noValidMsg         = "没有可压缩的有效文件"
    $needPwdPrompt      = "该压缩包需要密码，请输入密码（留空或取消则跳过）"
    $wrongPwdMsg        = "密码错误，请重新输入"
    $retryPwdPrompt     = "请重新输入密码（留空或取消则跳过）"
    $applyAllPwdText    = "将此密码应用至后续全部压缩包"
    $tipTitle           = "提示"

    # 压缩选项窗口文案
    $addZipTitle        = "添加到压缩包"
    $fmtLabelText       = "压缩格式(F):"
    $lvlLabelText       = "压缩等级(L):"
    $methodLabelText    = "压缩方法(M):"
    $threadsLabelText   = "CPU 线程数:"
    $memUseLabelText    = "压缩所需内存:"
    $volLabelText       = "分卷大小，字节(V):"
    $optGroupText       = "选项"
    $sfxOptText         = "创建自解压程序(X)"
    $shareOptText       = "压缩共享文件"
    $delSrcOptText      = "操作完成后删除源文件"
    $encGroupText       = "加密"
    $pwd1LabelText      = "输入密码:"
    $pwd2LabelText      = "重新输入:"
    $showPwdText        = "显示密码(S)"
    $encAlgLabelText    = "加密算法:"
    $encHeaderText      = "加密文件名(N)"
    $pwdMismatchMsg     = "两次输入的密码不一致，请重新输入"

    # 进度框与结果文案
    $progTitle          = "任务进度"
    $colIdxText         = "序号"
    $colNameText        = "文件名"
    $colStatusText      = "状态"
    $pauseBtnText       = "暂停"
    $resumeBtnText      = "恢复"
    $stopBtnText        = "终止结束"

    $waitStatusText     = "等待中"
    $pausedStatusText   = "已暂停"
    $runningUnzipText   = "正在解压..."
    $waitPwdStatusText  = "等待输入密码..."
    $runningZipText     = "正在压缩..."
    $waitNameStatusText = "等待重新命名..."

    $okMark             = "[成功]"
    $errMark            = "[错误]"
    $skipMark           = "[跳过]"
    $cancelMark         = "[取消]"
    $reasonPwdOrSkip    = "密码错误或留空"
    $reasonNotArchive   = "非压缩包或不支持的格式"
    $reasonNonFirstVol  = "非首卷分卷（请从首卷解压）"
    $reasonFilterSkip   = "过滤项目"
    $reasonDupSkip      = "已存在同名压缩包"
    $reasonStopped      = "已终止（用户终止任务）"
    $reasonZipErr       = "压缩出错（7-Zip返回异常）"
    $reasonUnzipErr     = "解压出错（7-Zip返回异常）"
    $reasonMoveErr      = "解压成功但移动文件失败"
    $reasonDelSrcErr    = "（注意：源文件删除失败）"
    $defaultArchiveName = "合并压缩"

    function Get-SafeParentDir {
        param([string]$Path)
        if ([string]::IsNullOrWhiteSpace($Path)) { return "" }
        try {
            $fullPath = [System.IO.Path]::GetFullPath($Path)
            $rootPath = [System.IO.Path]::GetPathRoot($fullPath)
            if (-not [string]::IsNullOrWhiteSpace($rootPath) -and [string]::Equals($fullPath.TrimEnd('\'), $rootPath.TrimEnd('\'), [StringComparison]::OrdinalIgnoreCase)) {
                return $rootPath
            }
            $parent = [System.IO.Directory]::GetParent($fullPath)
            if ($null -ne $parent) { return $parent.FullName }
            return $rootPath
        } catch {
            $trimmed = $Path.TrimEnd('\')
            if ($trimmed -match '^[A-Za-z]:$') { return ($trimmed + '\') }
            $parent = Split-Path -Parent $trimmed
            if ([string]::IsNullOrWhiteSpace($parent)) { return ($trimmed + '\') }
            return $parent
        }
    }

    function Test-ValidFileName {
        param([string]$Name)
        if ([string]::IsNullOrWhiteSpace($Name)) { return $false }
        if ($Name.EndsWith('.') -or $Name.EndsWith(' ')) { return $false }
        $n = $Name.Trim()
        if ($n -eq '.' -or $n -eq '..') { return $false }
        $deviceBase = ($n -split '\.', 2)[0].TrimEnd([char[]]@(' ', '.'))
        if ($deviceBase -match '^(?i:CON|PRN|AUX|NUL|COM[1-9\u00b9\u00b2\u00b3]|LPT[1-9\u00b9\u00b2\u00b3])$') { return $false }
        $invalidChars = [System.IO.Path]::GetInvalidFileNameChars()
        if ($n.IndexOfAny($invalidChars) -ge 0) { return $false }
        return $true
    }

    function Get-MemoryStatsMB {
        $totalMB = 0
        $freeMB = 0
        try {
            $os = Get-CimInstance -ClassName Win32_OperatingSystem -ErrorAction Stop
            $totalMB = [math]::Round(($os.TotalVisibleMemorySize * 1KB) / 1MB, 0)
            $freeMB  = [math]::Round(($os.FreePhysicalMemory * 1KB) / 1MB, 0)
        } catch {
            try {
                $cs = Get-CimInstance -ClassName Win32_ComputerSystem -ErrorAction Stop
                $totalMB = [math]::Round($cs.TotalPhysicalMemory / 1MB, 0)
                $freeMB  = [math]::Round($totalMB * 0.5, 0)
            } catch {
                $totalMB = 8192
                $freeMB  = 4096
            }
        }
        return @{
            TotalMB = [int]$totalMB
            FreeMB  = [int]$freeMB
        }
    }

    function Get-7zMemoryLimitMB {
        param(
            [hashtable]$MemoryStats,
            [int]$Percent = 80
        )
        $total = [math]::Max(64, [int]$MemoryStats.TotalMB)
        $free = [math]::Max(64, [int]$MemoryStats.FreeMB)
        $reserve = [math]::Max(512, [int][math]::Floor($total * 0.10))
        $usable = [math]::Max(64, ($free - $reserve))
        $pct = [math]::Max(10, [math]::Min(100, $Percent))
        return [int][math]::Max(64, [math]::Floor(($usable * $pct) / 100))
    }

    function Get-ArchiveSupportStatus {
        param(
            [string]$FullPath,
            [bool]$IsDirectory
        )
        if ($IsDirectory) { return 'NotArchive' }
        $name = (Split-Path -Leaf $FullPath).ToLowerInvariant()
        if ([string]::IsNullOrEmpty($name) -or (-not $name.Contains("."))) { return 'NotArchive' }

        if ($name -match '\.7z\.[0-9]{3,}$') {
            if ($name -match '\.7z\.0+1$') { return 'Supported' } else { return 'NonFirstVolume' }
        }
        if ($name -match '\.part[0-9]+\.rar$') {
            if ($name -match '\.part0*1\.rar$') { return 'Supported' } else { return 'NonFirstVolume' }
        }
        if ($name -match '\.r[0-9]{2}$') {
            $rarMain = [System.Text.RegularExpressions.Regex]::Replace($FullPath, '\.r[0-9]{2}$', '.rar', [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)
            if (Test-Path -LiteralPath $rarMain -PathType Leaf) { return 'NonFirstVolume' }
            if ($name -match '\.r00$') { return 'Supported' } else { return 'NonFirstVolume' }
        }
        if ($name -match '\.[0-9]{3,}$') {
            if ($name -match '\.0+1$') { return 'Supported' } else { return 'NonFirstVolume' }
        }

        $supportedExts = @(
            ".7z", ".zip", ".zipx", ".rar", ".arj", ".cab", ".chm", ".chw", ".chi", ".chq",
            ".cpio", ".cramfs", ".dmg", ".ext", ".ext2", ".ext3", ".ext4", ".fat", ".gpt",
            ".hfs", ".hfsx", ".hxs", ".hxi", ".hxr", ".hxq", ".hxw", ".lit", ".ihex",
            ".iso", ".lzh", ".lha", ".lzma", ".mbr", ".mslz", ".mub", ".msi", ".msp",
            ".doc", ".xls", ".ppt", ".docx", ".xlsx", ".pptx", ".odt", ".ods", ".epub", ".jar", ".xpi",
            ".nsis", ".exe", ".ntfs", ".rpm", ".ppmd", ".qcow",
            ".qcow2", ".qcow2c", ".squashfs", ".udf", ".scap", ".uefif", ".vdi", ".vhd",
            ".vhdx", ".vmdk", ".xar", ".pkg", ".z", ".taz", ".zst", ".tzst", ".b64", ".img",
            ".ar", ".a", ".deb", ".lib", ".tar", ".gz", ".gzip", ".tgz", ".bz2", ".bzip2",
            ".tbz", ".tbz2", ".xz", ".txz", ".wim", ".swm", ".esd", ".apfs", ".apm"
        )
        foreach ($ext in $supportedExts) {
            if ($name.EndsWith($ext)) { return 'Supported' }
        }
        return 'NotArchive'
    }

    function Show-TopInputBox {
        param(
            [string]$Prompt,
            [string]$Title,
            [string]$DefaultValue = ""
        )
        $inForm = New-Object System.Windows.Forms.Form
        try {
            $inForm.Text = $Title
            $inForm.Size = New-Object System.Drawing.Size(480, 215)
            $inForm.StartPosition = "CenterScreen"
            $inForm.TopMost = $true
            $inForm.FormBorderStyle = "FixedDialog"
            $inForm.MaximizeBox = $false
            $inForm.MinimizeBox = $false
            $inForm.Font = $script:uiFont

            $lbl = New-Object System.Windows.Forms.Label
            $lbl.Location = New-Object System.Drawing.Point(18, 16)
            $lbl.Size = New-Object System.Drawing.Size(428, 60)
            $lbl.AutoEllipsis = $true
            $lbl.Text = $Prompt
            $inForm.Controls.Add($lbl)

            $txt = New-Object System.Windows.Forms.TextBox
            $txt.Location = New-Object System.Drawing.Point(18, 84)
            $txt.Size = New-Object System.Drawing.Size(428, 26)
            $txt.Text = $DefaultValue
            $inForm.Controls.Add($txt)

            $btnOk = New-Object System.Windows.Forms.Button
            $btnOk.Location = New-Object System.Drawing.Point(254, 126)
            $btnOk.Size = New-Object System.Drawing.Size(90, 34)
            $btnOk.Text = $okBtnText
            $btnOk.DialogResult = [System.Windows.Forms.DialogResult]::OK
            $inForm.Controls.Add($btnOk)

            $btnCancel = New-Object System.Windows.Forms.Button
            $btnCancel.Location = New-Object System.Drawing.Point(356, 126)
            $btnCancel.Size = New-Object System.Drawing.Size(90, 34)
            $btnCancel.Text = $cancelBtnText
            $btnCancel.DialogResult = [System.Windows.Forms.DialogResult]::Cancel
            $inForm.Controls.Add($btnCancel)

            $inForm.AcceptButton = $btnOk
            $inForm.CancelButton = $btnCancel
            Apply-ModernTheme -Form $inForm -PrimaryButtons @($btnOk)

            $inForm.Add_Shown({
                $inForm.Activate()
                $txt.Focus()
                $txt.SelectAll()
            })

            $dr = $inForm.ShowDialog()
            if ($dr -eq [System.Windows.Forms.DialogResult]::OK) {
                return $txt.Text
            }
            return $null
        } finally {
            $inForm.Dispose()
        }
    }

    function Show-ZipDuplicateDialog {
        param(
            [string]$Prompt,
            [string]$Title = "压缩文件同名保护",
            [string]$DefaultValue = "",
            [bool]$DefaultApplyAll = $false
        )
        $dupForm = New-Object System.Windows.Forms.Form
        try {
            $dupForm.Text = $Title
            $dupForm.Size = New-Object System.Drawing.Size(520, 265)
            $dupForm.StartPosition = "CenterScreen"
            $dupForm.TopMost = $true
            $dupForm.FormBorderStyle = "FixedDialog"
            $dupForm.MaximizeBox = $false
            $dupForm.MinimizeBox = $false
            $dupForm.Font = $script:uiFont

            $lbl = New-Object System.Windows.Forms.Label
            $lbl.Location = New-Object System.Drawing.Point(18, 16)
            $lbl.Size = New-Object System.Drawing.Size(468, 72)
            $lbl.AutoEllipsis = $true
            $lbl.Text = $Prompt
            $dupForm.Controls.Add($lbl)

            $txt = New-Object System.Windows.Forms.TextBox
            $txt.Location = New-Object System.Drawing.Point(18, 96)
            $txt.Size = New-Object System.Drawing.Size(468, 26)
            $txt.Text = $DefaultValue
            $dupForm.Controls.Add($txt)

            $chkAll = New-Object System.Windows.Forms.CheckBox
            $chkAll.Location = New-Object System.Drawing.Point(18, 132)
            $chkAll.Size = New-Object System.Drawing.Size(468, 24)
            $chkAll.Text = "应用至后续全部自动追加后缀"
            $chkAll.Checked = $DefaultApplyAll
            $dupForm.Controls.Add($chkAll)

            $btnOk = New-Object System.Windows.Forms.Button
            $btnOk.Location = New-Object System.Drawing.Point(292, 172)
            $btnOk.Size = New-Object System.Drawing.Size(92, 34)
            $btnOk.Text = $okBtnText
            $btnOk.DialogResult = [System.Windows.Forms.DialogResult]::OK
            $dupForm.Controls.Add($btnOk)

            $btnCancel = New-Object System.Windows.Forms.Button
            $btnCancel.Location = New-Object System.Drawing.Point(394, 172)
            $btnCancel.Size = New-Object System.Drawing.Size(92, 34)
            $btnCancel.Text = $cancelBtnText
            $btnCancel.DialogResult = [System.Windows.Forms.DialogResult]::Cancel
            $dupForm.Controls.Add($btnCancel)

            $dupForm.AcceptButton = $btnOk
            $dupForm.CancelButton = $btnCancel
            Apply-ModernTheme -Form $dupForm -PrimaryButtons @($btnOk)

            $dupForm.Add_Shown({
                $dupForm.Activate()
                $txt.Focus()
                $txt.SelectAll()
            })

            $dr = $dupForm.ShowDialog()
            return @{
                Cancelled = ($dr -ne [System.Windows.Forms.DialogResult]::OK)
                Value     = $txt.Text
                ApplyAll  = [bool]$chkAll.Checked
            }
        } finally {
            $dupForm.Dispose()
        }
    }

    function Show-UnzipPasswordDialog {
        param(
            [string]$Prompt,
            [string]$Title,
            [bool]$DefaultApplyAll = $false
        )
        $pwdForm = New-Object System.Windows.Forms.Form
        try {
            $pwdForm.Text = $Title
            $pwdForm.Size = New-Object System.Drawing.Size(500, 245)
            $pwdForm.StartPosition = "CenterScreen"
            $pwdForm.TopMost = $true
            $pwdForm.FormBorderStyle = "FixedDialog"
            $pwdForm.MaximizeBox = $false
            $pwdForm.MinimizeBox = $false
            $pwdForm.Font = $script:uiFont

            $lbl = New-Object System.Windows.Forms.Label
            $lbl.Location = New-Object System.Drawing.Point(18, 16)
            $lbl.Size = New-Object System.Drawing.Size(448, 62)
            $lbl.AutoEllipsis = $true
            $lbl.Text = $Prompt
            $pwdForm.Controls.Add($lbl)

            $txt = New-Object System.Windows.Forms.TextBox
            $txt.Location = New-Object System.Drawing.Point(18, 86)
            $txt.Size = New-Object System.Drawing.Size(448, 26)
            $txt.Text = ""
            $pwdForm.Controls.Add($txt)

            $chkAll = New-Object System.Windows.Forms.CheckBox
            $chkAll.Location = New-Object System.Drawing.Point(18, 120)
            $chkAll.Size = New-Object System.Drawing.Size(448, 24)
            $chkAll.Text = $applyAllPwdText
            $chkAll.Checked = $DefaultApplyAll
            $pwdForm.Controls.Add($chkAll)

            $btnOk = New-Object System.Windows.Forms.Button
            $btnOk.Location = New-Object System.Drawing.Point(272, 158)
            $btnOk.Size = New-Object System.Drawing.Size(92, 34)
            $btnOk.Text = $okBtnText
            $btnOk.DialogResult = [System.Windows.Forms.DialogResult]::OK
            $pwdForm.Controls.Add($btnOk)

            $btnCancel = New-Object System.Windows.Forms.Button
            $btnCancel.Location = New-Object System.Drawing.Point(374, 158)
            $btnCancel.Size = New-Object System.Drawing.Size(92, 34)
            $btnCancel.Text = $cancelBtnText
            $btnCancel.DialogResult = [System.Windows.Forms.DialogResult]::Cancel
            $pwdForm.Controls.Add($btnCancel)

            $pwdForm.AcceptButton = $btnOk
            $pwdForm.CancelButton = $btnCancel
            Apply-ModernTheme -Form $pwdForm -PrimaryButtons @($btnOk)

            $pwdForm.Add_Shown({
                $pwdForm.Activate()
                $txt.Focus()
            })

            $dr = $pwdForm.ShowDialog()
            return @{
                Cancelled = ($dr -ne [System.Windows.Forms.DialogResult]::OK)
                Password  = $txt.Text
                ApplyAll  = [bool]$chkAll.Checked
            }
        } finally {
            $pwdForm.Dispose()
        }
    }

    function Show-TopMessage {
        param(
            [string]$Message,
            [string]$Title = $tipTitle,
            [System.Windows.Forms.MessageBoxIcon]$Icon = [System.Windows.Forms.MessageBoxIcon]::Information
        )
        $topOwner = New-Object System.Windows.Forms.Form
        $topOwner.TopMost = $true
        $topOwner.ShowInTaskbar = $false
        $topOwner.FormBorderStyle = "None"
        $topOwner.Size = New-Object System.Drawing.Size(1, 1)
        $topOwner.StartPosition = "Manual"
        $topOwner.Location = New-Object System.Drawing.Point(-2000, -2000)
        $topOwner.Show()
        $topOwner.Activate()
        try {
            [System.Windows.Forms.MessageBox]::Show($topOwner, $Message, $Title, [System.Windows.Forms.MessageBoxButtons]::OK, $Icon) | Out-Null
        } finally {
            $topOwner.Close()
            $topOwner.Dispose()
        }
    }

    function Show-ResultSummaryDialog {
        param(
            [System.Collections.Generic.List[string]]$ResultLines,
            [string]$ElapsedText = "00:00:00"
        )

        $successCount = 0
        $errorCount = 0
        $skippedCount = 0
        $cancelledCount = 0
        $parsedRows = New-Object 'System.Collections.Generic.List[object]'
        $copyLines = New-Object 'System.Collections.Generic.List[string]'

        foreach ($line in $ResultLines) {
            if ([string]::IsNullOrWhiteSpace($line)) { continue }
            $parts = $line -split [regex]::Escape($script:resultSep), 3
            if ($parts.Count -eq 3) {
                $colNo = $parts[0].Trim()
                $colName = $parts[1]
                $colRes = $parts[2]
                $isItemRow = ($colNo -match '^\d+$')
            } else {
                $colNo = "-"
                $colName = "系统提示"
                $colRes = $line
                $isItemRow = $false
            }

            if ($isItemRow) {
                if ($colRes.Contains($okMark)) {
                    $successCount++
                } elseif ($colRes.Contains($cancelMark) -or $colRes -match '已取消解压|已终止|取消当前压缩包') {
                    $cancelledCount++
                } elseif ($colRes.Contains($skipMark) -or $colRes -match '跳过') {
                    $skippedCount++
                } elseif ($colRes.Contains($errMark)) {
                    $errorCount++
                }
            }

            $parsedRows.Add(@{
                No     = $colNo
                Name   = $colName
                Result = $colRes
            })
            $copyLines.Add("$colNo`t$colName`t$colRes")
        }

        $displayElapsed = if ([string]::IsNullOrWhiteSpace($ElapsedText)) { "00:00:00" } else { $ElapsedText }

        $sumForm = New-Object System.Windows.Forms.Form
        $rowSpacer = New-Object System.Windows.Forms.ImageList
        try {
            $rowSpacer.ImageSize = New-Object System.Drawing.Size(1, 26)

            $sumForm.Text = $tipTitle
            $sumForm.Size = New-Object System.Drawing.Size(840, 500)
            $sumForm.MinimumSize = New-Object System.Drawing.Size(700, 400)
            $sumForm.StartPosition = "CenterScreen"
            $sumForm.TopMost = $true
            $sumForm.FormBorderStyle = "Sizable"
            $sumForm.MaximizeBox = $true
            $sumForm.MinimizeBox = $false

            $lvResults = New-Object System.Windows.Forms.ListView
            $lvResults.Location = New-Object System.Drawing.Point(14, 14)
            $lvResults.Size = New-Object System.Drawing.Size(796, 386)
            $lvResults.Anchor = ([System.Windows.Forms.AnchorStyles]::Top -bor [System.Windows.Forms.AnchorStyles]::Bottom -bor [System.Windows.Forms.AnchorStyles]::Left -bor [System.Windows.Forms.AnchorStyles]::Right)
            $lvResults.View = [System.Windows.Forms.View]::Details
            $lvResults.FullRowSelect = $true
            $lvResults.GridLines = $true
            $lvResults.HideSelection = $false
            $lvResults.Font = $script:uiFont
            $lvResults.SmallImageList = $rowSpacer
            [void]$lvResults.Columns.Add($colIdxText, 55)
            [void]$lvResults.Columns.Add($colNameText, 300)
            [void]$lvResults.Columns.Add("处理结果", 415)

            $altBg = [System.Drawing.Color]::FromArgb(248, 250, 252)
            $okColor = [System.Drawing.Color]::FromArgb(21, 128, 61)
            $errColor = [System.Drawing.Color]::FromArgb(185, 28, 28)
            $skipColor = [System.Drawing.Color]::FromArgb(180, 83, 9)
            $cancelColor = [System.Drawing.Color]::FromArgb(100, 116, 139)

            $rowIdx = 0
            $lvResults.BeginUpdate()
            try {
                foreach ($rowInfo in $parsedRows) {
                    $colNo = [string]$rowInfo.No
                    $colName = [string]$rowInfo.Name
                    $colRes = [string]$rowInfo.Result

                    $lvi = New-Object System.Windows.Forms.ListViewItem($colNo)
                    $lvi.UseItemStyleForSubItems = $false
                    if (($rowIdx % 2) -eq 1) {
                        $lvi.BackColor = $altBg
                    }
                    [void]$lvi.SubItems.Add($colName)
                    $resSub = $lvi.SubItems.Add($colRes)
                    if (($rowIdx % 2) -eq 1) {
                        $lvi.SubItems[1].BackColor = $altBg
                        $resSub.BackColor = $altBg
                    }

                    $resSub.ForeColor = Get-ResultStatusColor -StatusText $colRes -DefaultColor $lvResults.ForeColor

                    [void]$lvResults.Items.Add($lvi)
                    $rowIdx++
                }
            } finally {
                $lvResults.EndUpdate()
            }
            $sumForm.Controls.Add($lvResults)

            $lblStats = New-Object System.Windows.Forms.Label
            $lblStats.Location = New-Object System.Drawing.Point(16, 414)
            $lblStats.Size = New-Object System.Drawing.Size(570, 28)
            $lblStats.Anchor = ([System.Windows.Forms.AnchorStyles]::Bottom -bor [System.Windows.Forms.AnchorStyles]::Left -bor [System.Windows.Forms.AnchorStyles]::Right)
            $lblStats.TextAlign = [System.Drawing.ContentAlignment]::MiddleLeft
            $lblStats.Font = $script:uiFont
            $lblStats.Text = ("成功：{0}    错误：{1}    跳过：{2}    取消：{3}    总用时：{4}" -f $successCount, $errorCount, $skippedCount, $cancelledCount, $displayElapsed)
            $sumForm.Controls.Add($lblStats)

            $btnCopy = New-Object System.Windows.Forms.Button
            $btnCopy.Location = New-Object System.Drawing.Point(604, 411)
            $btnCopy.Size = New-Object System.Drawing.Size(96, 34)
            $btnCopy.Anchor = ([System.Windows.Forms.AnchorStyles]::Bottom -bor [System.Windows.Forms.AnchorStyles]::Right)
            $btnCopy.Text = "复制结果"
            $plainSummary = (($copyLines -join "`r`n") + "`r`n" + $lblStats.Text)
            $btnCopy.Add_Click({
                try {
                    [System.Windows.Forms.Clipboard]::SetText($plainSummary)
                    $btnCopy.Text = "已复制"
                } catch {}
            })
            $sumForm.Controls.Add($btnCopy)

            $btnClose = New-Object System.Windows.Forms.Button
            $btnClose.Location = New-Object System.Drawing.Point(710, 411)
            $btnClose.Size = New-Object System.Drawing.Size(100, 34)
            $btnClose.Anchor = ([System.Windows.Forms.AnchorStyles]::Bottom -bor [System.Windows.Forms.AnchorStyles]::Right)
            $btnClose.Text = $okBtnText
            $btnClose.DialogResult = [System.Windows.Forms.DialogResult]::OK
            $sumForm.Controls.Add($btnClose)
            $sumForm.AcceptButton = $btnClose
            $sumForm.CancelButton = $btnClose
            Apply-ModernTheme -Form $sumForm -PrimaryButtons @($btnClose)

            $sumForm.Add_Resize({
                $avail = $lvResults.ClientSize.Width - $lvResults.Columns[0].Width - $lvResults.Columns[1].Width - 6
                if ($avail -ge 180) {
                    $lvResults.Columns[2].Width = $avail
                }
            })

            $sumForm.Add_Shown({
                $sumForm.Activate()
                $btnClose.Focus()
            })
            [void]$sumForm.ShowDialog()
        } finally {
            $rowSpacer.Dispose()
            $sumForm.Dispose()
        }
    }

    function Find-7zFMPath {
        $fmCandidates = New-Object 'System.Collections.Generic.List[string]'
        $fmSeen = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)
        $addFm = {
            param([string]$p)
            if ([string]::IsNullOrWhiteSpace($p)) { return }
            $c = $p.Trim().Trim('"')
            if ([string]::Equals([IO.Path]::GetFileName($c), "7zFM.exe", [StringComparison]::OrdinalIgnoreCase) -and (Test-Path -LiteralPath $c -PathType Leaf)) {
                if ($fmSeen.Add($c)) { $fmCandidates.Add($c) }
            }
        }

        & $addFm $zFMHint
        if (-not [string]::IsNullOrWhiteSpace($z7Dir)) {
            & $addFm (Join-Path $z7Dir "7zFM.exe")
        }

        $regPaths = @(
            'HKLM:\SOFTWARE\7-Zip',
            'HKLM:\SOFTWARE\WOW6432Node\7-Zip',
            'HKCU:\SOFTWARE\7-Zip'
        )
        foreach ($rp in $regPaths) {
            if (Test-Path -LiteralPath $rp) {
                $p = (Get-ItemProperty -LiteralPath $rp -ErrorAction SilentlyContinue).Path
                if (-not [string]::IsNullOrWhiteSpace($p)) {
                    & $addFm (Join-Path ($p.Trim().Trim('"')) '7zFM.exe')
                }
            }
        }

        if ($env:ProgramFiles) { & $addFm (Join-Path (Join-Path $env:ProgramFiles '7-Zip') '7zFM.exe') }
        if (${env:ProgramFiles(x86)}) { & $addFm (Join-Path (Join-Path ${env:ProgramFiles(x86)} '7-Zip') '7zFM.exe') }

        $quickerDir = Join-Path $env:LOCALAPPDATA 'Quicker'
        & $addFm (Join-Path (Join-Path $quickerDir '7-Zip') '7zFM.exe')
        if (Test-Path -LiteralPath $quickerDir -PathType Container) {
            Get-ChildItem -LiteralPath $quickerDir -Filter '7zFM.exe' -File -Recurse -ErrorAction SilentlyContinue | ForEach-Object {
                & $addFm $_.FullName
            }
        }

        foreach ($cand in $fmCandidates) {
            $candDir = Split-Path -Parent $cand
            if (Test-Path -LiteralPath (Join-Path $candDir "7z.dll") -PathType Leaf) {
                return $cand
            }
        }
        if ($fmCandidates.Count -gt 0) {
            return $fmCandidates[0]
        }
        return $null
    }

    function Open-7zMainProgram {
        $z7FM = Find-7zFMPath
        if ([string]::IsNullOrWhiteSpace($z7FM) -or -not (Test-Path -LiteralPath $z7FM -PathType Leaf)) {
            Show-TopMessage -Message $no7zFMMsg -Title $tipTitle -Icon ([System.Windows.Forms.MessageBoxIcon]::Warning)
            return
        }
        $fmDir = Split-Path -Parent $z7FM
        if (-not (Test-Path -LiteralPath (Join-Path $fmDir "7z.dll") -PathType Leaf)) {
            Show-TopMessage -Message ($missingFMDllMsg + "`r`n" + $fmDir) -Title $tipTitle -Icon ([System.Windows.Forms.MessageBoxIcon]::Error)
            return
        }
        try {
            Start-Process -FilePath $z7FM -ErrorAction Stop
        } catch {
            Show-TopMessage -Message ("无法启动 7zFM.exe：" + $_.Exception.Message) -Title $tipTitle -Icon ([System.Windows.Forms.MessageBoxIcon]::Error)
        }
    }

    function Assert-7zReadyBeforeAction {
        if ([string]::IsNullOrWhiteSpace($z7) -or -not (Test-Path -LiteralPath $z7 -PathType Leaf)) {
            Show-TopMessage -Message ($missing7zExeMsg + "`r`n" + $z7) -Title $tipTitle -Icon ([System.Windows.Forms.MessageBoxIcon]::Error)
            return $false
        }
        $dllPath = Join-Path $z7Dir "7z.dll"
        if (-not (Test-Path -LiteralPath $dllPath -PathType Leaf)) {
            Show-TopMessage -Message ($missing7zDllMsg + "`r`n" + $z7Dir) -Title $tipTitle -Icon ([System.Windows.Forms.MessageBoxIcon]::Error)
            return $false
        }
        return $true
    }

    function Format-7zArgEscaped {
        param([string]$Arg)
        if ($null -eq $Arg) { return '""' }
        if ($Arg.Length -eq 0) { return '""' }
        if ($Arg -notmatch '[\s"]') { return $Arg }
        $sb = New-Object System.Text.StringBuilder
        [void]$sb.Append('"')
        $bsCount = 0
        for ($i = 0; $i -lt $Arg.Length; $i++) {
            $ch = $Arg[$i]
            if ($ch -eq '\') {
                $bsCount++
            } elseif ($ch -eq '"') {
                if ($bsCount -gt 0) {
                    [void]$sb.Append('\', $bsCount * 2)
                    $bsCount = 0
                }
                [void]$sb.Append('\"')
            } else {
                if ($bsCount -gt 0) {
                    [void]$sb.Append('\', $bsCount)
                    $bsCount = 0
                }
                [void]$sb.Append($ch)
            }
        }
        if ($bsCount -gt 0) {
            [void]$sb.Append('\', $bsCount * 2)
        }
        [void]$sb.Append('"')
        return $sb.ToString()
    }

    if (-not ('Quicker7zStreamReaderV2' -as [type])) {
        Add-Type -Language CSharp -TypeDefinition @'
using System;
using System.IO;
using System.Text;
using System.Threading;
using System.Collections.Concurrent;

public sealed class Quicker7zStreamReaderV2 : IDisposable
{
    private readonly StreamReader reader;
    private readonly Thread worker;
    private volatile bool completed;
    public readonly ConcurrentQueue<string> Lines = new ConcurrentQueue<string>();
    public bool Completed { get { return completed; } }

    public Quicker7zStreamReaderV2(StreamReader input)
    {
        reader = input;
        worker = new Thread(ReadLoop);
        worker.IsBackground = true;
        worker.Name = "7-Zip output reader";
        worker.Start();
    }

    private void ReadLoop()
    {
        StringBuilder line = new StringBuilder();
        bool previousWasCR = false;
        try
        {
            int value;
            while ((value = reader.Read()) >= 0)
            {
                char ch = (char)value;
                if (ch == '\r')
                {
                    Lines.Enqueue(line.ToString());
                    line.Length = 0;
                    previousWasCR = true;
                }
                else if (ch == '\n')
                {
                    if (!previousWasCR)
                    {
                        Lines.Enqueue(line.ToString());
                        line.Length = 0;
                    }
                    previousWasCR = false;
                }
                else
                {
                    previousWasCR = false;
                    line.Append(ch);
                    if (line.Length > 32768)
                    {
                        Lines.Enqueue(line.ToString());
                        line.Length = 0;
                    }
                }
            }
            if (line.Length > 0) Lines.Enqueue(line.ToString());
        }
        catch
        {
            try
            {
                byte[] drainBuf = new byte[4096];
                while (reader.BaseStream.Read(drainBuf, 0, drainBuf.Length) > 0) { }
            }
            catch { }
        }
        finally { completed = true; }
    }

    public bool TryDequeue(out string line) { return Lines.TryDequeue(out line); }
    public void Dispose()
    {
        try { if (worker.IsAlive) worker.Join(500); } catch { }
        try { reader.Dispose(); } catch { }
    }
}
'@ -ErrorAction Stop | Out-Null
    }

    if (-not ('Quicker7zProcessControl' -as [type])) {
        Add-Type -Language CSharp -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class Quicker7zProcessControl
{
    [DllImport("ntdll.dll")]
    public static extern int NtSuspendProcess(IntPtr processHandle);
    [DllImport("ntdll.dll")]
    public static extern int NtResumeProcess(IntPtr processHandle);
}
'@ -ErrorAction Stop | Out-Null
    }

    function Invoke-7zProcess {
        param(
            [string]$ExePath,
            [string[]]$ArgumentList,
            [bool]$PumpEvents = $true,
            [object[]]$ProgressItems = @()
        )
        $opLabel = if ($Mode -eq 'MergeUnzip') { '解压' } else { '压缩' }
        if ($null -ne $script:progressElapsedLabel) {
            $script:progressElapsedLabel.Text = '已用时间：00:00:00'
            $script:progressPercentLabel.Text = "$($opLabel)进度：正在启动"
            $script:progressCurrentLabel.Text = '当前处理：正在启动 7-Zip…'
            $script:progressBar.Value = 0
            [System.Windows.Forms.Application]::DoEvents()
        }

        $psi = New-Object System.Diagnostics.ProcessStartInfo
        $psi.FileName = $ExePath
        $psi.Arguments = (($ArgumentList | ForEach-Object { Format-7zArgEscaped -Arg $_ }) -join ' ')
        $psi.UseShellExecute = $false
        $psi.CreateNoWindow = $true
        $psi.RedirectStandardInput = $true
        $psi.RedirectStandardOutput = $true
        $psi.RedirectStandardError = $true
        $psi.StandardOutputEncoding = [System.Text.Encoding]::Default
        $psi.StandardErrorEncoding = [System.Text.Encoding]::Default

        $proc = New-Object System.Diagnostics.Process
        $proc.StartInfo = $psi
        $stdoutReader = $null
        $stderrReader = $null
        $outQueue = New-Object 'System.Collections.Generic.Queue[string]'
        $outputState = @{
            PasswordSignal = $false
            EncryptedSignal = $false
            ProgressPercent = -1
            ProgressLine = ''
        }
        $exitCode = -1
        $processSuspended = $false
        $script:zipActiveProgressRow = 0
        $script:zipActiveProgressOrdinal = 0
        $progressByLeaf = New-Object 'System.Collections.Generic.Dictionary[string, object]' ([StringComparer]::OrdinalIgnoreCase)
        if ($ProgressItems) {
            $ordIdx = 0
            foreach ($pi in $ProgressItems) {
                $ordIdx++
                $leaf = [string]$pi.Name
                if (-not [string]::IsNullOrWhiteSpace($leaf) -and (-not $progressByLeaf.ContainsKey($leaf))) {
                    $progressByLeaf[$leaf] = [pscustomobject]@{ RowIndex = [int]$pi.RowIndex; Name = $leaf; Ordinal = $ordIdx }
                }
            }
        }

        $consumeLine = {
            param([string]$line)
            if ($null -eq $line) { return }
            if ($outQueue.Count -ge 2000) { [void]$outQueue.Dequeue() }
            $outQueue.Enqueue($line)

            if ($line -match '(?i)wrong password|password is required|enter password|can not open encrypted archive|cannot open encrypted archive|data error in encrypted file|密码错误|需要密码|请输入密码|密碼錯誤') {
                $outputState.PasswordSignal = $true
            }
            if ($line -match '(?im)^Encrypted\s*=\s*\+$') {
                $outputState.EncryptedSignal = $true
            }
            $isProgressRecord = $false
            $progressTail = ''
            if ($line -match '(?i)(?:^|\s)(\d{1,3})%\s*(.*)$') {
                $pctValue = [int]$matches[1]
                if ($pctValue -ge 0 -and $pctValue -le 100) {
                    $isProgressRecord = $true
                    $outputState.ProgressPercent = $pctValue
                    $progressTail = ([string]$matches[2]).Trim()
                    $progressTail = [regex]::Replace($progressTail, '^\s*(?:(?:\d+\s*\+|\+)\s*)+', '')
                    if (-not [string]::IsNullOrWhiteSpace($progressTail)) {
                        $outputState.ProgressLine = $progressTail
                    }
                }
            }

            $normalizedProgressTail = [regex]::Replace([string]$progressTail, '^\s*(?:(?:\d+\s*\+|\+)\s*)+', '').Trim()
            if ($isProgressRecord -and ($progressByLeaf.Count -gt 0) -and (-not [string]::IsNullOrWhiteSpace($normalizedProgressTail))) {
                $matchedItem = $null
                $topSegment = ($normalizedProgressTail -split '[\\/]', 2)[0].Trim()
                $leafSegment = [System.IO.Path]::GetFileName($normalizedProgressTail)
                if (-not [string]::IsNullOrWhiteSpace($topSegment) -and $progressByLeaf.ContainsKey($topSegment)) {
                    $matchedItem = $progressByLeaf[$topSegment]
                } elseif (-not [string]::IsNullOrWhiteSpace($leafSegment) -and $progressByLeaf.ContainsKey($leafSegment)) {
                    $matchedItem = $progressByLeaf[$leafSegment]
                }
                if ($null -ne $matchedItem) {
                    $outputState.ProgressLine = $matchedItem.Name
                    if ($matchedItem.Ordinal -ge $script:zipActiveProgressOrdinal) {
                        if ([int]$matchedItem.RowIndex -ne $script:zipActiveProgressRow) {
                            if ($script:zipActiveProgressRow -gt 0) {
                                Set-ProgressStatus -RowIndex $script:zipActiveProgressRow -StatusText '已处理，等待压缩完成'
                            }
                            $script:zipActiveProgressRow = [int]$matchedItem.RowIndex
                            $script:zipActiveProgressOrdinal = $matchedItem.Ordinal
                            Set-ProgressStatus -RowIndex $script:zipActiveProgressRow -StatusText $runningZipText
                        }
                    }
                }
            } elseif ($isProgressRecord -and (-not [string]::IsNullOrWhiteSpace($normalizedProgressTail))) {
                $outputState.ProgressLine = $normalizedProgressTail
            }
        }

        try {
            [void]$proc.Start()
            try { $proc.StandardInput.Close() } catch {}
            $stdoutReader = [Quicker7zStreamReaderV2]::new($proc.StandardOutput)
            $stderrReader = [Quicker7zStreamReaderV2]::new($proc.StandardError)

            $processClock = [System.Diagnostics.Stopwatch]::StartNew()
            $lastProgressPaint = [DateTime]::MinValue
            $lastCurrentText = "当前处理：正在$($opLabel)，等待 7-Zip 进度…"

            while (-not $proc.HasExited) {
                $line = $null
                while ($stdoutReader.TryDequeue([ref]$line)) { & $consumeLine $line; $line = $null }
                while ($stderrReader.TryDequeue([ref]$line)) { & $consumeLine $line; $line = $null }

                if ($PumpEvents) {
                    [System.Windows.Forms.Application]::DoEvents()

                    if ($script:isPaused -and (-not $processSuspended) -and (-not $proc.HasExited)) {
                        $pauseStatus = [Quicker7zProcessControl]::NtSuspendProcess($proc.Handle)
                        if ($pauseStatus -ge 0) {
                            $processSuspended = $true
                            $processClock.Stop()
                            if ($null -ne $script:progressCurrentLabel) {
                                $script:progressCurrentLabel.Text = '当前处理：已暂停'
                            }
                        } else {
                            $script:isPaused = $false
                            $btnPause.Text = $pauseBtnText
                            if ($null -ne $script:progressCurrentLabel) {
                                $script:progressCurrentLabel.Text = "当前处理：暂停失败，继续$($opLabel)"
                            }
                        }
                    } elseif ((-not $script:isPaused) -and $processSuspended -and (-not $proc.HasExited)) {
                        $resumeStatus = [Quicker7zProcessControl]::NtResumeProcess($proc.Handle)
                        if ($resumeStatus -ge 0) {
                            $processSuspended = $false
                            $processClock.Start()
                        } else {
                            $script:isPaused = $true
                            $btnPause.Text = $resumeBtnText
                            if ($null -ne $script:progressCurrentLabel) {
                                $script:progressCurrentLabel.Text = '当前处理：恢复失败，仍处于暂停状态'
                            }
                        }
                    }

                    if ((-not $processSuspended) -and ($null -ne $script:progressElapsedLabel) -and (([DateTime]::Now - $lastProgressPaint).TotalMilliseconds -ge 150)) {
                        $lastProgressPaint = [DateTime]::Now
                        $script:progressElapsedLabel.Text = '已用时间：' + $processClock.Elapsed.ToString('hh\:mm\:ss')
                        if ($outputState.ProgressPercent -ge 0) {
                            $script:progressPercentLabel.Text = "$($opLabel)进度：$($outputState.ProgressPercent)%"
                            $script:progressBar.Value = [Math]::Max(0, [Math]::Min(100, [int]$outputState.ProgressPercent))
                            if (-not [string]::IsNullOrWhiteSpace($outputState.ProgressLine)) {
                                $lastCurrentText = '当前处理：' + $outputState.ProgressLine
                            }
                        } else {
                            $script:progressPercentLabel.Text = "$($opLabel)进度：正在读取…"
                        }
                        $script:progressCurrentLabel.Text = $lastCurrentText
                    }
                }

                if ($script:isStopped) {
                    if ($processSuspended) {
                        try { [void][Quicker7zProcessControl]::NtResumeProcess($proc.Handle) } catch {}
                        $processSuspended = $false
                    }
                    try { if (-not $proc.HasExited) { $proc.Kill() } } catch {}
                    try { $proc.WaitForExit() } catch {}
                    break
                }
                [void]$proc.WaitForExit(50)
            }

            try { $proc.WaitForExit() } catch {}
            $drainClock = [System.Diagnostics.Stopwatch]::StartNew()
            while (((-not $stdoutReader.Completed) -or (-not $stderrReader.Completed)) -and ($drainClock.Elapsed.TotalSeconds -lt 3)) {
                $line = $null
                while ($stdoutReader.TryDequeue([ref]$line)) { & $consumeLine $line; $line = $null }
                while ($stderrReader.TryDequeue([ref]$line)) { & $consumeLine $line; $line = $null }
                Start-Sleep -Milliseconds 10
            }
            $line = $null
            while ($stdoutReader.TryDequeue([ref]$line)) { & $consumeLine $line; $line = $null }
            while ($stderrReader.TryDequeue([ref]$line)) { & $consumeLine $line; $line = $null }

            if (-not $script:isStopped) {
                $exitCode = $proc.ExitCode
                if ($null -ne $script:progressElapsedLabel) {
                    $script:progressPercentLabel.Text = if ($exitCode -eq 0) { "$($opLabel)进度：100%（完成）" } else { "$($opLabel)进度：进程已结束" }
                    if ($exitCode -eq 0) { $script:progressBar.Value = 100 }
                    $script:progressElapsedLabel.Text = '已用时间：' + $processClock.Elapsed.ToString('hh\:mm\:ss')
                    $script:progressCurrentLabel.Text = if ($exitCode -eq 0) { "当前处理：$($opLabel)完成" } else { "当前处理：$($opLabel)进程结束，正在整理结果…" }
                    [System.Windows.Forms.Application]::DoEvents()
                }
            }
        } finally {
            try { if ($null -ne $stdoutReader) { $stdoutReader.Dispose() } } catch {}
            try { if ($null -ne $stderrReader) { $stderrReader.Dispose() } } catch {}
            try { $proc.Dispose() } catch {}
        }

        return @{
            ExitCode        = $exitCode
            Output          = $outQueue.ToArray()
            PasswordSignal  = [bool]$outputState.PasswordSignal
            EncryptedSignal = [bool]$outputState.EncryptedSignal
            Aborted         = [bool]$script:isStopped
        }
    }

    function Format-7zFailureReason {
        param(
            [string]$BaseReason,
            [object]$ExitCode,
            [object[]]$OutputLines
        )
        $codeStr = if ($null -eq $ExitCode) { "null" } else { [string]$ExitCode }
        $text = (($OutputLines | Where-Object { $null -ne $_ } | ForEach-Object { [string]$_ }) -join "`n").Trim()
        $detail = $null
        if ($text -match '(?i)can not load.*7z\.dll|cannot load.*7z\.dll|7z\.dll') {
            $detail = "缺少或无法加载 7z.dll"
        } elseif ($text -match '(?i)can not open the file as.*archive|cannot open the file as.*archive|is not archive') {
            $detail = "文件损坏或非有效压缩包"
        } elseif ($text -match '(?i)data error|crc failed') {
            $detail = "数据校验错误（CRC失败或文件损坏）"
        } elseif ($text -match '(?i)unsupported method') {
            $detail = "不支持的压缩算法"
        } elseif ($text -match '(?i)access is denied|being used by another process|sharing violation') {
            $detail = "文件被占用或权限不足"
        } elseif ($text -match '(?i)there is not enough space|no space left') {
            $detail = "磁盘空间不足"
        } elseif (-not [string]::IsNullOrWhiteSpace($text)) {
            $errLines = @($text -split "[\r\n]+" | Where-Object { $_ -match '(?i)error|fail|cannot|can not|warning' } | Select-Object -Last 1)
            if ($errLines.Count -gt 0) {
                $detail = $errLines[0].Trim()
            } else {
                $allLines = @($text -split "[\r\n]+" | Where-Object { -not [string]::IsNullOrWhiteSpace($_) } | Select-Object -Last 1)
                if ($allLines.Count -gt 0) { $detail = $allLines[0].Trim() }
            }
        }
        if (-not [string]::IsNullOrWhiteSpace($detail)) {
            if ($detail.Length -gt 80) { $detail = $detail.Substring(0, 80) + "..." }
            return "$BaseReason [ExitCode=$codeStr]: $detail"
        }
        return "$BaseReason [ExitCode=$codeStr]"
    }

    $selectedCount = 0
    [void][int]::TryParse($rawSelCount, [ref]$selectedCount)
    if (($selectedCount -le 0) -and [string]::IsNullOrWhiteSpace($rawSelList)) {
        Open-7zMainProgram
        Exit-Clean 0
    }

    if (-not (Assert-7zReadyBeforeAction)) {
        Exit-Clean 1
    }

    $files = New-Object 'System.Collections.Generic.List[System.IO.FileSystemInfo]'
    if (-not [string]::IsNullOrWhiteSpace($rawSelList)) {
        foreach ($rawItem in ($rawSelList -split '[\r\n|]+')) {
            $cleanP = $rawItem.Trim().Trim('"')
            if ([string]::IsNullOrWhiteSpace($cleanP)) { continue }
            if (Test-Path -LiteralPath $cleanP -PathType Container) {
                $files.Add((New-Object System.IO.DirectoryInfo($cleanP)))
            } elseif (Test-Path -LiteralPath $cleanP -PathType Leaf) {
                $files.Add((New-Object System.IO.FileInfo($cleanP)))
            }
        }
    }

    if ($files.Count -eq 0) {
        if ($selectedCount -le 0) {
            Open-7zMainProgram
            Exit-Clean 0
        }
        Show-TopMessage -Message $noSelectionMsg -Title $tipTitle -Icon ([System.Windows.Forms.MessageBoxIcon]::Warning)
        Exit-Clean 1
    }

    function Convert-VolumeTo7zArg {
        param([string]$VolInput)
        if ([string]::IsNullOrWhiteSpace($VolInput)) {
            return $null
        }
        $s = $VolInput.Trim()
        if ($s -match '^([0-9]+\s*[KMGkmg]?)\b') {
            $token = ($matches[1] -replace '\s+', '').ToUpper()
            if ($token -match '^[0-9]+$') {
                return ("-v" + $token + "b")
            }
            return ("-v" + $token)
        }
        return $null
    }

    function Show-ArchiveSettingsDialog {
        param([string]$DefaultPassword = "")

        $cpuCount = [Environment]::ProcessorCount
        if ($cpuCount -lt 1) { $cpuCount = 1 }
        $memStats = Get-MemoryStatsMB

        $dlg = New-Object System.Windows.Forms.Form
        try {
            $dlg.Text = $addZipTitle
            $dlg.Size = New-Object System.Drawing.Size(650, 465)
            $dlg.StartPosition = "CenterScreen"
            $dlg.TopMost = $true
            $dlg.FormBorderStyle = "FixedDialog"
            $dlg.MaximizeBox = $false
            $dlg.MinimizeBox = $false
            $dlg.Font = $script:uiFont

            $lblFmt = New-Object System.Windows.Forms.Label
            $lblFmt.Location = New-Object System.Drawing.Point(18, 20)
            $lblFmt.Size = New-Object System.Drawing.Size(120, 22)
            $lblFmt.Text = $fmtLabelText
            $dlg.Controls.Add($lblFmt)

            $cmbFmt = New-Object System.Windows.Forms.ComboBox
            $cmbFmt.Location = New-Object System.Drawing.Point(145, 17)
            $cmbFmt.Size = New-Object System.Drawing.Size(175, 24)
            $cmbFmt.DropDownStyle = [System.Windows.Forms.ComboBoxStyle]::DropDownList
            [void]$cmbFmt.Items.AddRange(@("zip", "7z", "tar"))
            $cmbFmt.SelectedItem = "zip"
            $dlg.Controls.Add($cmbFmt)

            $lblLvl = New-Object System.Windows.Forms.Label
            $lblLvl.Location = New-Object System.Drawing.Point(18, 56)
            $lblLvl.Size = New-Object System.Drawing.Size(120, 22)
            $lblLvl.Text = $lvlLabelText
            $dlg.Controls.Add($lblLvl)

            $cmbLvl = New-Object System.Windows.Forms.ComboBox
            $cmbLvl.Location = New-Object System.Drawing.Point(145, 53)
            $cmbLvl.Size = New-Object System.Drawing.Size(175, 24)
            $cmbLvl.DropDownStyle = [System.Windows.Forms.ComboBoxStyle]::DropDownList
            $lvlItems = @(
                "0 - 仅存储",
                "1 - 极速压缩",
                "2",
                "3 - 快速压缩",
                "4",
                "5 - 标准压缩",
                "6",
                "7 - 最大压缩",
                "8",
                "9 - 极限压缩"
            )
            [void]$cmbLvl.Items.AddRange($lvlItems)
            $cmbLvl.SelectedIndex = 5
            $dlg.Controls.Add($cmbLvl)

            $lblMethod = New-Object System.Windows.Forms.Label
            $lblMethod.Location = New-Object System.Drawing.Point(18, 92)
            $lblMethod.Size = New-Object System.Drawing.Size(120, 22)
            $lblMethod.Text = $methodLabelText
            $dlg.Controls.Add($lblMethod)

            $cmbMethod = New-Object System.Windows.Forms.ComboBox
            $cmbMethod.Location = New-Object System.Drawing.Point(145, 89)
            $cmbMethod.Size = New-Object System.Drawing.Size(175, 24)
            $cmbMethod.DropDownStyle = [System.Windows.Forms.ComboBoxStyle]::DropDownList
            $dlg.Controls.Add($cmbMethod)

            $lblThreads = New-Object System.Windows.Forms.Label
            $lblThreads.Location = New-Object System.Drawing.Point(18, 128)
            $lblThreads.Size = New-Object System.Drawing.Size(120, 22)
            $lblThreads.Text = $threadsLabelText
            $dlg.Controls.Add($lblThreads)

            $cmbThreads = New-Object System.Windows.Forms.ComboBox
            $cmbThreads.Location = New-Object System.Drawing.Point(145, 125)
            $cmbThreads.Size = New-Object System.Drawing.Size(175, 24)
            $cmbThreads.DropDownStyle = [System.Windows.Forms.ComboBoxStyle]::DropDownList
            $defaultThreads = [math]::Max(1, [int][math]::Ceiling($cpuCount / 2))
            [void]$cmbThreads.Items.Add("* $defaultThreads")
            $maxThreadList = [math]::Max($cpuCount, 16)
            for ($t = 1; $t -le $maxThreadList; $t++) {
                [void]$cmbThreads.Items.Add("$t")
            }
            $cmbThreads.SelectedIndex = 0
            $dlg.Controls.Add($cmbThreads)

            $lblMemUse = New-Object System.Windows.Forms.Label
            $lblMemUse.Location = New-Object System.Drawing.Point(18, 164)
            $lblMemUse.Size = New-Object System.Drawing.Size(120, 22)
            $lblMemUse.Text = $memUseLabelText
            $dlg.Controls.Add($lblMemUse)

            $cmbMemUse = New-Object System.Windows.Forms.ComboBox
            $cmbMemUse.Location = New-Object System.Drawing.Point(145, 161)
            $cmbMemUse.Size = New-Object System.Drawing.Size(175, 24)
            $cmbMemUse.DropDownStyle = [System.Windows.Forms.ComboBoxStyle]::DropDownList
            [void]$cmbMemUse.Items.AddRange(@("* 80%", "10%", "20%", "30%", "40%", "50%", "60%", "70%", "80%", "90%", "100%"))
            $cmbMemUse.SelectedIndex = 0
            $dlg.Controls.Add($cmbMemUse)

            $lblMemInfo = New-Object System.Windows.Forms.Label
            $lblMemInfo.Location = New-Object System.Drawing.Point(18, 190)
            $lblMemInfo.Size = New-Object System.Drawing.Size(305, 20)
            $dlg.Controls.Add($lblMemInfo)

            $lblVol = New-Object System.Windows.Forms.Label
            $lblVol.Location = New-Object System.Drawing.Point(18, 222)
            $lblVol.Size = New-Object System.Drawing.Size(125, 22)
            $lblVol.Text = $volLabelText
            $dlg.Controls.Add($lblVol)

            $cmbVol = New-Object System.Windows.Forms.ComboBox
            $cmbVol.Location = New-Object System.Drawing.Point(145, 219)
            $cmbVol.Size = New-Object System.Drawing.Size(175, 24)
            $cmbVol.DropDownStyle = [System.Windows.Forms.ComboBoxStyle]::DropDown
            [void]$cmbVol.Items.AddRange(@(
                "",
                "10M",
                "100M",
                "1000M",
                "650M - CD",
                "700M - CD",
                "4092M - FAT",
                "4480M - DVD",
                "8128M - DVD DL",
                "23040M - BD"
            ))
            $cmbVol.SelectedIndex = 0
            $dlg.Controls.Add($cmbVol)

            $grpOpt = New-Object System.Windows.Forms.GroupBox
            $grpOpt.Location = New-Object System.Drawing.Point(340, 14)
            $grpOpt.Size = New-Object System.Drawing.Size(278, 118)
            $grpOpt.Text = $optGroupText
            $dlg.Controls.Add($grpOpt)

            $chkSfx = New-Object System.Windows.Forms.CheckBox
            $chkSfx.Location = New-Object System.Drawing.Point(14, 24)
            $chkSfx.Size = New-Object System.Drawing.Size(240, 22)
            $chkSfx.Text = $sfxOptText
            $chkSfx.Checked = $false
            $grpOpt.Controls.Add($chkSfx)

            $chkShare = New-Object System.Windows.Forms.CheckBox
            $chkShare.Location = New-Object System.Drawing.Point(14, 52)
            $chkShare.Size = New-Object System.Drawing.Size(240, 22)
            $chkShare.Text = $shareOptText
            $chkShare.Checked = $false
            $grpOpt.Controls.Add($chkShare)

            $chkDelSrc = New-Object System.Windows.Forms.CheckBox
            $chkDelSrc.Location = New-Object System.Drawing.Point(14, 80)
            $chkDelSrc.Size = New-Object System.Drawing.Size(240, 22)
            $chkDelSrc.Text = $delSrcOptText
            $chkDelSrc.Checked = $false
            $grpOpt.Controls.Add($chkDelSrc)

            $grpEnc = New-Object System.Windows.Forms.GroupBox
            $grpEnc.Location = New-Object System.Drawing.Point(340, 140)
            $grpEnc.Size = New-Object System.Drawing.Size(278, 228)
            $grpEnc.Text = $encGroupText
            $dlg.Controls.Add($grpEnc)

            $lblP1 = New-Object System.Windows.Forms.Label
            $lblP1.Location = New-Object System.Drawing.Point(14, 20)
            $lblP1.Size = New-Object System.Drawing.Size(120, 18)
            $lblP1.Text = $pwd1LabelText
            $grpEnc.Controls.Add($lblP1)

            $txtP1 = New-Object System.Windows.Forms.TextBox
            $txtP1.Location = New-Object System.Drawing.Point(14, 40)
            $txtP1.Size = New-Object System.Drawing.Size(246, 23)
            $txtP1.Text = $DefaultPassword
            $txtP1.UseSystemPasswordChar = $true
            $grpEnc.Controls.Add($txtP1)

            $lblP2 = New-Object System.Windows.Forms.Label
            $lblP2.Location = New-Object System.Drawing.Point(14, 68)
            $lblP2.Size = New-Object System.Drawing.Size(120, 18)
            $lblP2.Text = $pwd2LabelText
            $grpEnc.Controls.Add($lblP2)

            $txtP2 = New-Object System.Windows.Forms.TextBox
            $txtP2.Location = New-Object System.Drawing.Point(14, 88)
            $txtP2.Size = New-Object System.Drawing.Size(246, 23)
            $txtP2.Text = $DefaultPassword
            $txtP2.UseSystemPasswordChar = $true
            $grpEnc.Controls.Add($txtP2)

            $chkShowPwd = New-Object System.Windows.Forms.CheckBox
            $chkShowPwd.Location = New-Object System.Drawing.Point(14, 118)
            $chkShowPwd.Size = New-Object System.Drawing.Size(150, 20)
            $chkShowPwd.Text = $showPwdText
            $chkShowPwd.Add_CheckedChanged({
                $hide = (-not $chkShowPwd.Checked)
                $txtP1.UseSystemPasswordChar = $hide
                $txtP2.UseSystemPasswordChar = $hide
            })
            $grpEnc.Controls.Add($chkShowPwd)

            $lblAlg = New-Object System.Windows.Forms.Label
            $lblAlg.Location = New-Object System.Drawing.Point(14, 146)
            $lblAlg.Size = New-Object System.Drawing.Size(95, 22)
            $lblAlg.Text = $encAlgLabelText
            $grpEnc.Controls.Add($lblAlg)

            $cmbAlg = New-Object System.Windows.Forms.ComboBox
            $cmbAlg.Location = New-Object System.Drawing.Point(114, 143)
            $cmbAlg.Size = New-Object System.Drawing.Size(146, 24)
            $cmbAlg.DropDownStyle = [System.Windows.Forms.ComboBoxStyle]::DropDownList
            [void]$cmbAlg.Items.AddRange(@("AES-256", "ZipCrypto"))
            $cmbAlg.SelectedItem = "AES-256"
            $grpEnc.Controls.Add($cmbAlg)

            $chkEncHeader = New-Object System.Windows.Forms.CheckBox
            $chkEncHeader.Location = New-Object System.Drawing.Point(14, 182)
            $chkEncHeader.Size = New-Object System.Drawing.Size(180, 22)
            $chkEncHeader.Text = $encHeaderText
            $chkEncHeader.Checked = $false
            $grpEnc.Controls.Add($chkEncHeader)

            $updateMethodAndMem = {
                $curFmt = [string]$cmbFmt.SelectedItem
                $prevMethod = [string]$cmbMethod.SelectedItem
                $cmbMethod.Items.Clear()
                if ($curFmt -eq "7z") {
                    [void]$cmbMethod.Items.AddRange(@("* LZMA2", "LZMA", "PPMd", "BZip2"))
                } elseif ($curFmt -eq "zip") {
                    [void]$cmbMethod.Items.AddRange(@("* Deflate", "LZMA", "PPMd", "BZip2"))
                } else {
                    [void]$cmbMethod.Items.Add("*")
                }
                if ($cmbMethod.Items.Contains($prevMethod)) {
                    $cmbMethod.SelectedItem = $prevMethod
                } else {
                    $cmbMethod.SelectedIndex = 0
                }

                $is7z = ($curFmt -eq "7z")
                $isZip = ($curFmt -eq "zip")
                $canEncrypt = ($is7z -or $isZip)
                $chkSfx.Enabled = ($is7z -and (-not [string]::IsNullOrEmpty($sfxModule)))
                if (-not $chkSfx.Enabled) { $chkSfx.Checked = $false }
                $grpEnc.Enabled = $canEncrypt
                if (-not $canEncrypt) {
                    $txtP1.Text = ""
                    $txtP2.Text = ""
                    $chkEncHeader.Checked = $false
                }
                $cmbAlg.Enabled = $isZip
                $chkEncHeader.Enabled = $is7z
                $lblLvl.Enabled = -not ($curFmt -eq "tar")
                $cmbLvl.Enabled = -not ($curFmt -eq "tar")
                $lblMethod.Enabled = -not ($curFmt -eq "tar")
                $cmbMethod.Enabled = -not ($curFmt -eq "tar")
                $lblThreads.Enabled = -not ($curFmt -eq "tar")
                $cmbThreads.Enabled = -not ($curFmt -eq "tar")
                $lblMemUse.Enabled = $is7z
                $cmbMemUse.Enabled = $is7z
                $lblMemInfo.Enabled = $is7z

                $pct = 80
                if ([string]$cmbMemUse.SelectedItem -match '([0-9]+)%') {
                    $pct = [int]$matches[1]
                }
                $estMB = Get-7zMemoryLimitMB -MemoryStats $memStats -Percent $pct
                $lblMemInfo.Text = "$estMB MB / $($memStats.FreeMB) MB / $($memStats.TotalMB) MB"
            }

            $cmbFmt.Add_SelectedIndexChanged($updateMethodAndMem)
            $cmbMemUse.Add_SelectedIndexChanged($updateMethodAndMem)
            & $updateMethodAndMem

            $btnOk = New-Object System.Windows.Forms.Button
            $btnOk.Location = New-Object System.Drawing.Point(432, 382)
            $btnOk.Size = New-Object System.Drawing.Size(88, 32)
            $btnOk.Text = $okBtnText
            $btnOk.Add_Click({
                if ($txtP1.Text -ne $txtP2.Text) {
                    Show-TopMessage -Message $pwdMismatchMsg -Title $tipTitle -Icon ([System.Windows.Forms.MessageBoxIcon]::Warning)
                    $txtP2.Focus()
                    $txtP2.SelectAll()
                    return
                }
                $dlg.DialogResult = [System.Windows.Forms.DialogResult]::OK
                $dlg.Close()
            })
            $dlg.Controls.Add($btnOk)

            $btnCancel = New-Object System.Windows.Forms.Button
            $btnCancel.Location = New-Object System.Drawing.Point(530, 382)
            $btnCancel.Size = New-Object System.Drawing.Size(88, 32)
            $btnCancel.Text = $cancelBtnText
            $btnCancel.DialogResult = [System.Windows.Forms.DialogResult]::Cancel
            $dlg.Controls.Add($btnCancel)

            $dlg.AcceptButton = $btnOk
            $dlg.CancelButton = $btnCancel
            Apply-ModernTheme -Form $dlg -PrimaryButtons @($btnOk)

            $dlg.Add_Shown({
                $dlg.Activate()
                $cmbFmt.Focus()
            })

            $dr = $dlg.ShowDialog()
            if ($dr -ne [System.Windows.Forms.DialogResult]::OK) {
                return $null
            }

            $p1 = $txtP1.Text
            $fmtVal = [string]$cmbFmt.SelectedItem
            $lvlVal = [string]$cmbLvl.SelectedItem
            $methodRaw = ([string]$cmbMethod.SelectedItem).TrimStart('*').Trim()
            $threadSelection = [string]$cmbThreads.SelectedItem
            $threadsRaw = if ($threadSelection.TrimStart().StartsWith('*')) { '' } else { $threadSelection.Trim() }
            $memPct = 80
            if ([string]$cmbMemUse.SelectedItem -match '([0-9]+)%') {
                $memPct = [int]$matches[1]
            }
            $volVal = [string]$cmbVol.Text
            $algVal = [string]$cmbAlg.SelectedItem
            $encHdr = [bool]$chkEncHeader.Checked
            $createSfx = [bool]$chkSfx.Checked
            $shareFiles = [bool]$chkShare.Checked
            $deleteSource = [bool]$chkDelSrc.Checked

            $mxLevel = 5
            if ($lvlVal -match '^([0-9])') {
                $mxLevel = [int]$matches[1]
            }
            $memLimitMB = Get-7zMemoryLimitMB -MemoryStats $memStats -Percent $memPct

            return @{
                Format        = $fmtVal
                Level         = $mxLevel
                Method        = $methodRaw
                Threads       = $threadsRaw
                MemLimitMB    = $memLimitMB
                VolumeArg     = (Convert-VolumeTo7zArg -VolInput $volVal)
                CreateSfx     = ($createSfx -and ($fmtVal -eq "7z") -and (-not [string]::IsNullOrEmpty($sfxModule)))
                SfxModule     = $sfxModule
                ShareFiles    = $shareFiles
                DeleteSource  = $deleteSource
                Password      = $p1
                UsePassword   = (-not [string]::IsNullOrEmpty($p1))
                Algorithm     = $algVal
                EncryptHeader = $encHdr
            }
        } finally {
            $dlg.Dispose()
        }
    }

    function Remove-PermanentDir {
        param([string]$TargetPath)
        if ([string]::IsNullOrWhiteSpace($TargetPath)) { return }
        $full = Normalize-SafePath -Path $TargetPath
        $root = [System.IO.Path]::GetPathRoot($full)
        if ([string]::IsNullOrEmpty($full) -or (-not [string]::IsNullOrEmpty($root) -and [string]::Equals($full, $root, [StringComparison]::OrdinalIgnoreCase))) {
            throw "安全拦截：禁止递归删除根目录（$TargetPath）。"
        }
        if (Test-Path -LiteralPath $full) {
            $itemObj = Get-Item -LiteralPath $full -Force -ErrorAction SilentlyContinue
            if ($null -ne $itemObj -and (($itemObj.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -ne 0)) {
                Remove-Item -LiteralPath $full -Force -ErrorAction SilentlyContinue
                return
            }
            Get-ChildItem -LiteralPath $full -Force -Recurse -ErrorAction SilentlyContinue | ForEach-Object {
                try {
                    if (($_.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -eq 0) {
                        $_.Attributes = 'Normal'
                    }
                } catch {}
            }
            try { if ($null -ne $itemObj) { $itemObj.Attributes = 'Normal' } } catch {}
            Remove-Item -LiteralPath $full -Recurse -Force -ErrorAction SilentlyContinue
        }
    }

    function Remove-PermanentTarget {
        param([string]$TargetPath)
        if (-not [string]::IsNullOrEmpty($TargetPath) -and (Test-Path -LiteralPath $TargetPath)) {
            if (Test-Path -LiteralPath $TargetPath -PathType Container) {
                Remove-PermanentDir -TargetPath $TargetPath
            } else {
                try { (Get-Item -LiteralPath $TargetPath -Force).Attributes = 'Normal' } catch {}
                Remove-Item -LiteralPath $TargetPath -Force -ErrorAction SilentlyContinue
            }
        }
        return (-not (Test-Path -LiteralPath $TargetPath))
    }

    function Get-OutputExtension {
        param([hashtable]$Opts)
        if ($Opts.CreateSfx -and ($Opts.Format -eq "7z")) {
            return "exe"
        }
        return $Opts.Format
    }

    function Get-ArchiveAndVolumeSnapshot {
        param(
            [string]$OutDir,
            [string]$BaseName,
            [string]$ExtName
        )
        $set = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)
        if ([string]::IsNullOrWhiteSpace($OutDir) -or -not (Test-Path -LiteralPath $OutDir -PathType Container)) { return $set }
        $singlePath = Join-Path $OutDir "$BaseName.$ExtName"
        if (Test-Path -LiteralPath $singlePath -PathType Leaf) {
            [void]$set.Add([System.IO.Path]::GetFullPath($singlePath))
        }
        $volumePattern = '^' + [regex]::Escape("$BaseName.$ExtName.") + '[0-9]{3,}$'
        try {
            foreach ($fp in [System.IO.Directory]::EnumerateFiles($OutDir)) {
                if ([System.IO.Path]::GetFileName($fp) -match $volumePattern) {
                    [void]$set.Add([System.IO.Path]::GetFullPath($fp))
                }
            }
        } catch {}
        return $set
    }

    function Test-ArchiveIntegrityQuick {
        param([string]$OutDir, [string]$BaseName, [string]$ExtName)
        $archivePath = Join-Path $OutDir "$BaseName.$ExtName"
        if (-not (Test-Path -LiteralPath $archivePath -PathType Leaf)) {
            $firstVol = Join-Path $OutDir "$BaseName.$ExtName.001"
            if (Test-Path -LiteralPath $firstVol -PathType Leaf) {
                $archivePath = $firstVol
            } else {
                return $false
            }
        }
        try {
            if ((Get-Item -LiteralPath $archivePath -Force -ErrorAction Stop).Length -le 0) { return $false }
        } catch { return $false }
        $testArgs = @('t', '-y', '-bso0', '-bse0', $archivePath)
        try {
            $psi = New-Object System.Diagnostics.ProcessStartInfo
            $psi.FileName = $z7
            $psi.UseShellExecute = $false
            $psi.CreateNoWindow = $true
            $psi.Arguments = ($testArgs | ForEach-Object { if ($_ -match '[\s"]') { '"' + ($_ -replace '"', '"') + '"' } else { $_ } }) -join ' '
            $tp = [System.Diagnostics.Process]::Start($psi)
            if ($null -eq $tp) { return $false }
            $tp.WaitForExit()
            return ($tp.ExitCode -eq 0)
        } catch {
            return $false
        }
    }

    function Remove-ArchiveAndVolumes {
        param(
            [string]$OutDir,
            [string]$BaseName,
            [string]$ExtName,
            [System.Collections.Generic.HashSet[string]]$PreExistingSet = $null
        )
        $singlePath = Join-Path $OutDir "$BaseName.$ExtName"
        if (Test-Path -LiteralPath $singlePath -PathType Leaf) {
            $spFull = [System.IO.Path]::GetFullPath($singlePath)
            if ($null -eq $PreExistingSet -or -not $PreExistingSet.Contains($spFull)) {
                Remove-Item -LiteralPath $spFull -Force -ErrorAction SilentlyContinue
            }
        }
        $volumePattern = '^' + [regex]::Escape("$BaseName.$ExtName.") + '[0-9]{3,}$'
        try {
            foreach ($fp in [System.IO.Directory]::EnumerateFiles($OutDir)) {
                if ([System.IO.Path]::GetFileName($fp) -match $volumePattern) {
                    $fpFull = [System.IO.Path]::GetFullPath($fp)
                    if ($null -eq $PreExistingSet -or -not $PreExistingSet.Contains($fpFull)) {
                        Remove-Item -LiteralPath $fpFull -Force -ErrorAction SilentlyContinue
                    }
                }
            }
        } catch {}
    }

    function Test-ArchiveOrVolumesExist {
        param(
            [string]$OutDir,
            [string]$BaseName,
            [string]$ExtName
        )
        $singlePath = Join-Path $OutDir "$BaseName.$ExtName"
        if (Test-Path -LiteralPath $singlePath) { return $true }

        $volumePattern = '^' + [regex]::Escape("$BaseName.$ExtName.") + '[0-9]{3,}$'
        try {
            foreach ($fp in [System.IO.Directory]::EnumerateFiles($OutDir)) {
                if ([System.IO.Path]::GetFileName($fp) -match $volumePattern) { return $true }
            }
        } catch {}
        return $false
    }

    function Build-7zCompressArgs {
        param(
            [hashtable]$Opts,
            [string]$OutArchivePath,
            [string[]]$InputPaths,
            [bool]$ExcludeSysFiles = $false,
            [string]$ListFilePath = ""
        )
        $argsList = New-Object System.Collections.Generic.List[string]
        $argsList.Add("a")
        $argsList.Add("-bsp1")
        $argsList.Add("-sccWIN")
        $argsList.Add("-t" + $Opts.Format)
        if ($Opts.Format -ne "tar") {
            $argsList.Add("-mx=" + $Opts.Level)
        }

        if (-not [string]::IsNullOrEmpty($Opts.Method) -and ($Opts.Format -in @("7z", "zip"))) {
            $mVal = $Opts.Method.ToUpperInvariant()
            $mPrefix = if ($Opts.Format -eq "zip") { "-mm=" } else { "-m0=" }
            if ($mVal -eq "LZMA2") { $argsList.Add($mPrefix + "LZMA2") }
            elseif ($mVal -eq "LZMA") { $argsList.Add($mPrefix + "LZMA") }
            elseif ($mVal -eq "PPMD") { $argsList.Add($mPrefix + "PPMd") }
            elseif ($mVal -eq "BZIP2") { $argsList.Add($mPrefix + "BZip2") }
            elseif ($mVal -eq "DEFLATE") { $argsList.Add($mPrefix + "Deflate") }
        }

        if (-not [string]::IsNullOrEmpty($Opts.Threads) -and ($Opts.Format -in @("7z", "zip"))) {
            $argsList.Add("-mmt=" + $Opts.Threads)
        }

        if (($Opts.MemLimitMB -gt 0) -and ($Opts.Format -eq "7z") -and ($z7MajorVersion -ge 23)) {
            $argsList.Add("-mmemuse=" + $Opts.MemLimitMB + "m")
        }

        if (-not [string]::IsNullOrEmpty($Opts.VolumeArg)) {
            $argsList.Add($Opts.VolumeArg)
        }

        if ($Opts.CreateSfx -and ($Opts.Format -eq "7z") -and (-not [string]::IsNullOrEmpty($Opts.SfxModule))) {
            $argsList.Add("-sfx" + $Opts.SfxModule)
        }

        if ($Opts.ShareFiles) {
            $argsList.Add("-ssw")
        }

        if ($Opts.UsePassword -and ($Opts.Format -in @("zip", "7z"))) {
            $argsList.Add("-p" + $Opts.Password)
            if ($Opts.Format -eq "zip") {
                if ($Opts.Algorithm -eq "AES-256") {
                    $argsList.Add("-mem=AES256")
                } else {
                    $argsList.Add("-mem=ZipCrypto")
                }
            } elseif (($Opts.Format -eq "7z") -and $Opts.EncryptHeader) {
                $argsList.Add("-mhe=on")
            }
        }

        $argsList.Add($OutArchivePath)
        if (-not [string]::IsNullOrWhiteSpace($ListFilePath)) {
            $argsList.Add("-scsUTF-8")
            $argsList.Add("@" + $ListFilePath)
        } else {
            foreach ($p in $InputPaths) {
                $argsList.Add($p)
            }
        }

        if ($ExcludeSysFiles) {
            $argsList.Add("-xr!Thumbs.db")
            $argsList.Add("-xr!desktop.ini")
            $argsList.Add("-xr!.DS_Store")
        }

        return $argsList.ToArray()
    }

    $results = New-Object System.Collections.Generic.List[string]
    $script:showFinalSummary = $true
    $idx = 0

    $script:updatedZ7Path = $null
    $script:updatedZ7Dir = $null
    $script:updatedZ7MajorVersion = 0
    $local7zVer = Get-Local7zVersionInfo -ExePath $z7
    $updateFont = New-Object System.Drawing.Font("Microsoft YaHei UI", 8.5)
    $btnFont = New-Object System.Drawing.Font("Microsoft YaHei UI", 9.5, [System.Drawing.FontStyle]::Regular)
    $btnPrimaryFont = New-Object System.Drawing.Font("Microsoft YaHei UI", 9.5, [System.Drawing.FontStyle]::Bold)
    $form = New-Object System.Windows.Forms.Form
    try {
        $compactClientH = 76
        $expandedClientH = 112
        $clientW = 380

        $form.Text = $titleText
        $form.ClientSize = New-Object System.Drawing.Size($clientW, $compactClientH)
        $form.StartPosition = "CenterScreen"
        $form.TopMost = $true
        $form.FormBorderStyle = "FixedDialog"
        $form.MaximizeBox = $false
        $form.MinimizeBox = $false
        $form.Font = $script:uiFont
        $form.BackColor = [System.Drawing.Color]::FromArgb(248, 249, 251)

        # 主按钮：压缩（强调蓝）
        $btnZip = New-Object System.Windows.Forms.Button
        $btnZip.Location = New-Object System.Drawing.Point(20, 18)
        $btnZip.Size = New-Object System.Drawing.Size(106, 40)
        $btnZip.Text = $zipText
        $btnZip.Font = $btnPrimaryFont
        $btnZip.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat
        $btnZip.BackColor = [System.Drawing.Color]::FromArgb(0, 103, 192)
        $btnZip.ForeColor = [System.Drawing.Color]::White
        $btnZip.FlatAppearance.BorderSize = 0
        $btnZip.FlatAppearance.MouseOverBackColor = [System.Drawing.Color]::FromArgb(0, 90, 168)
        $btnZip.FlatAppearance.MouseDownBackColor = [System.Drawing.Color]::FromArgb(0, 78, 145)
        $btnZip.Cursor = [System.Windows.Forms.Cursors]::Hand
        $btnZip.UseVisualStyleBackColor = $false
        $btnZip.Add_Click({ $form.Tag = "Zip"; $form.Close() })
        $form.Controls.Add($btnZip)

        # 次按钮：解压
        $btnUnzip = New-Object System.Windows.Forms.Button
        $btnUnzip.Location = New-Object System.Drawing.Point(137, 18)
        $btnUnzip.Size = New-Object System.Drawing.Size(106, 40)
        $btnUnzip.Text = $unzipText
        $btnUnzip.Font = $btnFont
        $btnUnzip.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat
        $btnUnzip.BackColor = [System.Drawing.Color]::White
        $btnUnzip.ForeColor = [System.Drawing.Color]::FromArgb(31, 41, 55)
        $btnUnzip.FlatAppearance.BorderSize = 1
        $btnUnzip.FlatAppearance.BorderColor = [System.Drawing.Color]::FromArgb(209, 213, 219)
        $btnUnzip.FlatAppearance.MouseOverBackColor = [System.Drawing.Color]::FromArgb(241, 245, 249)
        $btnUnzip.FlatAppearance.MouseDownBackColor = [System.Drawing.Color]::FromArgb(226, 232, 240)
        $btnUnzip.Cursor = [System.Windows.Forms.Cursors]::Hand
        $btnUnzip.UseVisualStyleBackColor = $false
        $btnUnzip.Add_Click({ $form.Tag = "MergeUnzip"; $form.Close() })
        $form.Controls.Add($btnUnzip)

        # 次按钮：打开主程序
        $btnOpenMain = New-Object System.Windows.Forms.Button
        $btnOpenMain.Location = New-Object System.Drawing.Point(254, 18)
        $btnOpenMain.Size = New-Object System.Drawing.Size(106, 40)
        $btnOpenMain.Text = $openMainText
        $btnOpenMain.Font = $btnFont
        $btnOpenMain.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat
        $btnOpenMain.BackColor = [System.Drawing.Color]::White
        $btnOpenMain.ForeColor = [System.Drawing.Color]::FromArgb(31, 41, 55)
        $btnOpenMain.FlatAppearance.BorderSize = 1
        $btnOpenMain.FlatAppearance.BorderColor = [System.Drawing.Color]::FromArgb(209, 213, 219)
        $btnOpenMain.FlatAppearance.MouseOverBackColor = [System.Drawing.Color]::FromArgb(241, 245, 249)
        $btnOpenMain.FlatAppearance.MouseDownBackColor = [System.Drawing.Color]::FromArgb(226, 232, 240)
        $btnOpenMain.Cursor = [System.Windows.Forms.Cursors]::Hand
        $btnOpenMain.UseVisualStyleBackColor = $false
        $btnOpenMain.Add_Click({ $form.Tag = "OpenMain"; $form.Close() })
        $form.Controls.Add($btnOpenMain)

        # 底部更新栏分隔线与提示标签（按需展开，无更新时自动收起零留白）
        $updateDivider = New-Object System.Windows.Forms.Panel
        $updateDivider.Location = New-Object System.Drawing.Point(20, 72)
        $updateDivider.Size = New-Object System.Drawing.Size(340, 1)
        $updateDivider.BackColor = [System.Drawing.Color]::FromArgb(226, 232, 240)
        $updateDivider.Visible = $false
        $form.Controls.Add($updateDivider)

        $lblUpdate = New-Object System.Windows.Forms.LinkLabel
        $lblUpdate.Location = New-Object System.Drawing.Point(16, 79)
        $lblUpdate.Size = New-Object System.Drawing.Size(348, 24)
        $lblUpdate.TextAlign = [System.Drawing.ContentAlignment]::MiddleCenter
        $lblUpdate.Font = $updateFont
        $lblUpdate.BackColor = [System.Drawing.Color]::Transparent
        $lblUpdate.LinkBehavior = [System.Windows.Forms.LinkBehavior]::HoverUnderline
        $lblUpdate.LinkColor = [System.Drawing.Color]::FromArgb(0, 103, 192)
        $lblUpdate.ActiveLinkColor = [System.Drawing.Color]::FromArgb(0, 72, 138)
        $lblUpdate.DisabledLinkColor = [System.Drawing.Color]::FromArgb(107, 114, 128)
        $lblUpdate.Text = ""
        $lblUpdate.Visible = $false
        $form.Controls.Add($lblUpdate)

        $setUpdateBarVisible = {
            param([bool]$Show)
            $updateDivider.Visible = $Show
            $lblUpdate.Visible = $Show
            $targetH = if ($Show) { $expandedClientH } else { $compactClientH }
            if ($form.ClientSize.Height -ne $targetH) {
                $form.ClientSize = New-Object System.Drawing.Size($clientW, $targetH)
            }
        }

        $setUpdateHint = {
            param($Info)
            if ($null -eq $Info -or [string]::IsNullOrWhiteSpace($Info.Version)) { return }
            $remoteVo = ConvertTo-7zVersionObject -VersionText $Info.Version
            if ($null -eq $remoteVo -or $null -eq $local7zVer.VersionObj) { return }
            if ($remoteVo -gt $local7zVer.VersionObj) {
                $script:pendingUpdateInfo = $Info
                $lblUpdate.LinkColor = [System.Drawing.Color]::FromArgb(0, 103, 192)
                $lblUpdate.Text = "发现 7-Zip 新版本 $($Info.Version)（当前 $($local7zVer.Display)），点击更新"
                $lblUpdate.Links.Clear()
                [void]$lblUpdate.Links.Add(0, $lblUpdate.Text.Length)
                & $setUpdateBarVisible -Show $true
            }
        }

        $lblUpdate.Add_LinkClicked({
            if ($null -eq $script:pendingUpdateInfo) { return }
            $info = $script:pendingUpdateInfo
            $cacheNow = Read-7zUpdateCache
            $prevCheck = if ($cacheNow -and $cacheNow.lastCheckUtc) { [string]$cacheNow.lastCheckUtc } else { [DateTime]::UtcNow.ToString("o") }
            $action = Show-7zUpdatePromptDialog -CurrentVersion $local7zVer.Display -UpdateInfo $info
            if ($action -eq "OpenPage") {
                try { Start-Process 'https://www.7-zip.org/download.html' | Out-Null } catch {}
            } elseif ($action -eq "Ignore") {
                Save-7zUpdateCache -LastCheckUtc $prevCheck -LatestVersion $info.Version -DownloadUrl $info.DownloadUrl -FileName $info.FileName -IgnoredVersion $info.Version
                $script:pendingUpdateInfo = $null
                & $setUpdateBarVisible -Show $false
            } elseif ($action -eq "UpdateNow") {
                $lblUpdate.Links.Clear()
                $lblUpdate.ForeColor = [System.Drawing.Color]::FromArgb(100, 116, 139)
                $lblUpdate.Text = "正在下载并校验 7-Zip $($info.Version)..."
                & $setUpdateBarVisible -Show $true
                [System.Windows.Forms.Application]::DoEvents()
                $upRes = Invoke-7zOfficialUpdate -DownloadUrl $info.DownloadUrl -FileName $info.FileName -TargetVersion $info.Version
                if ($upRes.Success) {
                    $newZ7 = Resolve-Complete7zExe -HintPath $z7
                    if (-not [string]::IsNullOrWhiteSpace($newZ7)) {
                        $script:updatedZ7Path = $newZ7
                        $script:updatedZ7Dir = Split-Path -Parent $newZ7
                        $newVerInfo = Get-Local7zVersionInfo -ExePath $newZ7
                        $local7zVer.VersionObj = $newVerInfo.VersionObj
                        $local7zVer.Display = $newVerInfo.Display
                        $local7zVer.Major = $newVerInfo.Major
                        $script:updatedZ7MajorVersion = $newVerInfo.Major
                    }
                    Save-7zUpdateCache -LastCheckUtc ([DateTime]::UtcNow.ToString("o")) -LatestVersion $info.Version -DownloadUrl $info.DownloadUrl -FileName $info.FileName -IgnoredVersion ""
                    $script:pendingUpdateInfo = $null
                    $lblUpdate.ForeColor = [System.Drawing.Color]::FromArgb(22, 128, 61)
                    $lblUpdate.Text = "已更新至 7-Zip $($info.Version)"
                } else {
                    Show-TopMessage -Message $upRes.Message -Title "7-Zip 更新提示" -Icon ([System.Windows.Forms.MessageBoxIcon]::Warning)
                    $lblUpdate.ForeColor = [System.Drawing.Color]::FromArgb(0, 103, 192)
                    $lblUpdate.Text = "发现 7-Zip 新版本 $($info.Version)（当前 $($local7zVer.Display)），点击重试"
                    $lblUpdate.Links.Clear()
                    [void]$lblUpdate.Links.Add(0, $lblUpdate.Text.Length)
                }
            }
        })

        $form.Add_Shown({
            $form.Activate()
            if ($null -eq $local7zVer.VersionObj) { return }

            $cache = Read-7zUpdateCache
            $needNetworkCheck = $true
            $ignoredVer = ""
            if ($null -ne $cache) {
                $ignoredVer = if ($cache.ignoredVersion) { [string]$cache.ignoredVersion } else { "" }
                if (-not [string]::IsNullOrWhiteSpace($cache.latestVersion) -and -not [string]::IsNullOrWhiteSpace($cache.downloadUrl)) {
                    $cachedVo = ConvertTo-7zVersionObject -VersionText ([string]$cache.latestVersion)
                    if ($null -ne $cachedVo -and $cachedVo -gt $local7zVer.VersionObj -and -not [string]::Equals([string]$cache.latestVersion, $ignoredVer, [StringComparison]::OrdinalIgnoreCase)) {
                        $cachedInfo = @{
                            Version     = [string]$cache.latestVersion
                            DownloadUrl = [string]$cache.downloadUrl
                            FileName    = if ($cache.fileName) { [string]$cache.fileName } else { [System.IO.Path]::GetFileName(([Uri]$cache.downloadUrl).AbsolutePath) }
                            Source      = '7-zip.org'
                        }
                        & $setUpdateHint -Info $cachedInfo
                    }
                }
                if (-not [string]::IsNullOrWhiteSpace($cache.lastCheckUtc)) {
                    try {
                        $lastDt = [DateTime]::Parse([string]$cache.lastCheckUtc, $null, [System.Globalization.DateTimeStyles]::RoundtripKind).ToUniversalTime()
                        if (([DateTime]::UtcNow - $lastDt).TotalHours -lt $script:updateCacheIntervalHours) {
                            $needNetworkCheck = $false
                        }
                    } catch {}
                }
            }

            if ($needNetworkCheck) {
                $started = Start-7zUpdateCheckAsync -Is64Bit ([Environment]::Is64BitOperatingSystem)
                if ($started) {
                    if ($null -eq $script:pendingUpdateInfo) {
                        $lblUpdate.Links.Clear()
                        $lblUpdate.ForeColor = [System.Drawing.Color]::FromArgb(107, 114, 128)
                        $lblUpdate.Text = "正在后台检查 7-Zip 更新…"
                        & $setUpdateBarVisible -Show $true
                    }
                    $timer = New-Object System.Windows.Forms.Timer
                    $timer.Interval = 250
                    $timer.Add_Tick({
                        if ($null -eq $script:updateAsyncResult -or -not $script:updateAsyncResult.IsCompleted) { return }
                        $resObj = $null
                        try {
                            $resList = $script:updatePowerShell.EndInvoke($script:updateAsyncResult)
                            if ($resList -and $resList.Count -gt 0) {
                                $resObj = $resList[0]
                            }
                        } catch {
                            $resObj = $null
                        } finally {
                            Stop-7zUpdateCheckAsync
                        }

                        if ($null -ne $resObj -and $resObj.Ok) {
                            $newVer = [string]$resObj.Version
                            $curCache = Read-7zUpdateCache
                            $curIgnored = if ($curCache -and $curCache.ignoredVersion) { [string]$curCache.ignoredVersion } else { "" }
                            Save-7zUpdateCache -LastCheckUtc ([DateTime]::UtcNow.ToString("o")) -LatestVersion $newVer -DownloadUrl ([string]$resObj.DownloadUrl) -FileName ([string]$resObj.FileName) -IgnoredVersion $curIgnored
                            $rVo = ConvertTo-7zVersionObject -VersionText $newVer
                            if ($null -ne $rVo -and $rVo -gt $local7zVer.VersionObj -and -not [string]::Equals($newVer, $curIgnored, [StringComparison]::OrdinalIgnoreCase)) {
                                & $setUpdateHint -Info $resObj
                            } elseif ($null -eq $script:pendingUpdateInfo) {
                                & $setUpdateBarVisible -Show $false
                            }
                        } elseif ($null -eq $script:pendingUpdateInfo) {
                            & $setUpdateBarVisible -Show $false
                        }
                    })
                    $script:updateCheckTimer = $timer
                    $timer.Start()
                }
            }
        })

        $form.Add_FormClosing({
            Stop-7zUpdateCheckAsync
        })

        [void]$form.ShowDialog()
        $Mode = $form.Tag
        if (-not [string]::IsNullOrWhiteSpace($script:updatedZ7Path)) {
            $z7 = $script:updatedZ7Path
            $z7Dir = $script:updatedZ7Dir
            $z7MajorVersion = $script:updatedZ7MajorVersion
        }
    } finally {
        Stop-7zUpdateCheckAsync
        try { if ($null -ne $updateFont) { $updateFont.Dispose() } } catch {}
        try { if ($null -ne $btnFont) { $btnFont.Dispose() } } catch {}
        try { if ($null -ne $btnPrimaryFont) { $btnPrimaryFont.Dispose() } } catch {}
        $form.Dispose()
    }

    if ([string]::IsNullOrEmpty($Mode)) {
        Exit-Clean 0
    }
    if ($Mode -eq "OpenMain") {
        Open-7zMainProgram
        Exit-Clean 0
    }

    $ZipMode = $null
    if ($Mode -eq "Zip") {
        $subForm = New-Object System.Windows.Forms.Form
        try {
            $subForm.Text = $zipModeTitle
            $subForm.ClientSize = New-Object System.Drawing.Size(292, 76)
            $subForm.StartPosition = "CenterScreen"
            $subForm.TopMost = $true
            $subForm.FormBorderStyle = "FixedDialog"
            $subForm.MaximizeBox = $false
            $subForm.MinimizeBox = $false
            $subForm.Font = $script:uiFont

            $btnSep = New-Object System.Windows.Forms.Button
            $btnSep.Location = New-Object System.Drawing.Point(20, 18)
            $btnSep.Size = New-Object System.Drawing.Size(120, 40)
            $btnSep.Text = $sepZipText
            $btnSep.Add_Click({ $subForm.Tag = "Separate"; $subForm.Close() })
            $subForm.Controls.Add($btnSep)

            $btnOne = New-Object System.Windows.Forms.Button
            $btnOne.Location = New-Object System.Drawing.Point(152, 18)
            $btnOne.Size = New-Object System.Drawing.Size(120, 40)
            $btnOne.Text = $oneZipText
            $btnOne.Add_Click({ $subForm.Tag = "Single"; $subForm.Close() })
            $subForm.Controls.Add($btnOne)

            Apply-ModernTheme -Form $subForm -PrimaryButtons @($btnSep)
            $subForm.Add_Shown({ $subForm.Activate() })
            [void]$subForm.ShowDialog()
            $ZipMode = $subForm.Tag
        } finally {
            $subForm.Dispose()
        }
        if ([string]::IsNullOrEmpty($ZipMode)) {
            Exit-Clean 0
        }
    }

    $firstPath = (Normalize-SafePath -Path $files[0].FullName)
    $outDir = Get-SafeParentDir -Path $firstPath

    $zipOpts = $null
    $archiveBase = $null
    $outZip = $null

    if ($Mode -eq "Zip") {
        $zipOpts = Show-ArchiveSettingsDialog -DefaultPassword ""
        if ($null -eq $zipOpts) {
            Exit-Clean 0
        }
        $extName = Get-OutputExtension -Opts $zipOpts

        if ($ZipMode -eq "Single") {
            while ($true) {
                $defVal = if ([string]::IsNullOrEmpty($archiveBase)) { $defaultArchiveName } else { $archiveBase }
                $inputName = Show-TopInputBox -Prompt $zipNamePrompt -Title $oneZipText -DefaultValue $defVal
                if ($null -eq $inputName) {
                    Show-TopMessage -Message $cancelMsg -Title $tipTitle -Icon ([System.Windows.Forms.MessageBoxIcon]::Information)
                    Exit-Clean 0
                }
                $inputName = $inputName.Trim()
                if ([string]::IsNullOrEmpty($inputName)) {
                    $inputName = $defaultArchiveName
                }
                if (-not (Test-ValidFileName -Name $inputName)) {
                    Show-TopMessage -Message $invalidNameMsg -Title $tipTitle -Icon ([System.Windows.Forms.MessageBoxIcon]::Warning)
                    $archiveBase = $defaultArchiveName
                    continue
                }
                $archiveBase = $inputName
                if (Test-ArchiveOrVolumesExist -OutDir $outDir -BaseName $archiveBase -ExtName $extName) {
                    Show-TopMessage -Message ($archiveBase + "." + $extName + "`r`n$dupNameMsg") -Title $tipTitle -Icon ([System.Windows.Forms.MessageBoxIcon]::Warning)
                    $archiveBase = $archiveBase + "_1"
                    continue
                }
                $outZip = Join-Path $outDir ($archiveBase + "." + $extName)
                break
            }
        }
    }

    $script:isPaused = $false
    $script:isStopped = $false
    $script:allowCloseProgForm = $false
    $script:lastStatusPump = [DateTime]::MinValue

    $progRowSpacer = New-Object System.Windows.Forms.ImageList
    $progRowSpacer.ImageSize = New-Object System.Drawing.Size(1, 26)

    $progForm = New-Object System.Windows.Forms.Form
    $progForm.Text = $progTitle
    $progForm.Size = New-Object System.Drawing.Size(840, 500)
    $progForm.MinimumSize = New-Object System.Drawing.Size(700, 400)
    $progForm.StartPosition = "CenterScreen"
    $progForm.TopMost = $true
    $progForm.FormBorderStyle = "Sizable"
    $progForm.MaximizeBox = $true
    $progForm.MinimizeBox = $true
    $progForm.Font = $script:uiFont
    $progForm.Add_FormClosing({
        param($sender, $e)
        if (-not $script:allowCloseProgForm) {
            $e.Cancel = $true
            $script:isStopped = $true
            $script:isPaused = $false
        }
    })

    $listView = New-Object System.Windows.Forms.ListView
    $listView.Location = New-Object System.Drawing.Point(14, 14)
    $listView.Size = New-Object System.Drawing.Size(796, 300)
    $listView.Anchor = ([System.Windows.Forms.AnchorStyles]::Top -bor [System.Windows.Forms.AnchorStyles]::Bottom -bor [System.Windows.Forms.AnchorStyles]::Left -bor [System.Windows.Forms.AnchorStyles]::Right)
    $listView.View = [System.Windows.Forms.View]::Details
    $listView.FullRowSelect = $true
    $listView.GridLines = $true
    $listView.HideSelection = $false
    $listView.Font = $script:uiFont
    $listView.SmallImageList = $progRowSpacer
    [void]$listView.Columns.Add($colIdxText, 55)
    [void]$listView.Columns.Add($colNameText, 300)
    [void]$listView.Columns.Add($colStatusText, 415)
    $progForm.Controls.Add($listView)

    $progForm.Add_Resize({
        $avail = $listView.ClientSize.Width - $listView.Columns[0].Width - $listView.Columns[1].Width - 6
        if ($avail -ge 180) {
            $listView.Columns[2].Width = $avail
        }
    })

    $script:progressElapsedLabel = New-Object System.Windows.Forms.Label
    $script:progressElapsedLabel.Location = New-Object System.Drawing.Point(16, 324)
    $script:progressElapsedLabel.Size = New-Object System.Drawing.Size(260, 22)
    $script:progressElapsedLabel.Anchor = ([System.Windows.Forms.AnchorStyles]::Bottom -bor [System.Windows.Forms.AnchorStyles]::Left)
    $script:progressElapsedLabel.Text = '已用时间：00:00:00'
    $progForm.Controls.Add($script:progressElapsedLabel)

    $script:progressPercentLabel = New-Object System.Windows.Forms.Label
    $script:progressPercentLabel.Location = New-Object System.Drawing.Point(540, 324)
    $script:progressPercentLabel.Size = New-Object System.Drawing.Size(270, 22)
    $script:progressPercentLabel.Anchor = ([System.Windows.Forms.AnchorStyles]::Bottom -bor [System.Windows.Forms.AnchorStyles]::Right)
    $script:progressPercentLabel.TextAlign = [System.Drawing.ContentAlignment]::MiddleRight
    $script:progressPercentLabel.Text = '任务进度：等待启动'
    $progForm.Controls.Add($script:progressPercentLabel)

    $script:progressCurrentLabel = New-Object System.Windows.Forms.Label
    $script:progressCurrentLabel.Location = New-Object System.Drawing.Point(16, 350)
    $script:progressCurrentLabel.Size = New-Object System.Drawing.Size(794, 22)
    $script:progressCurrentLabel.Anchor = ([System.Windows.Forms.AnchorStyles]::Bottom -bor [System.Windows.Forms.AnchorStyles]::Left -bor [System.Windows.Forms.AnchorStyles]::Right)
    $script:progressCurrentLabel.AutoEllipsis = $true
    $script:progressCurrentLabel.Text = '当前处理：等待启动'
    $progForm.Controls.Add($script:progressCurrentLabel)

    $script:progressBar = New-Object System.Windows.Forms.ProgressBar
    $script:progressBar.Location = New-Object System.Drawing.Point(16, 378)
    $script:progressBar.Size = New-Object System.Drawing.Size(794, 18)
    $script:progressBar.Anchor = ([System.Windows.Forms.AnchorStyles]::Bottom -bor [System.Windows.Forms.AnchorStyles]::Left -bor [System.Windows.Forms.AnchorStyles]::Right)
    $script:progressBar.Minimum = 0
    $script:progressBar.Maximum = 100
    $script:progressBar.Style = [System.Windows.Forms.ProgressBarStyle]::Continuous
    $progForm.Controls.Add($script:progressBar)

    $btnPause = New-Object System.Windows.Forms.Button
    $btnPause.Location = New-Object System.Drawing.Point(598, 410)
    $btnPause.Size = New-Object System.Drawing.Size(96, 34)
    $btnPause.Anchor = ([System.Windows.Forms.AnchorStyles]::Bottom -bor [System.Windows.Forms.AnchorStyles]::Right)
    $btnPause.Text = $pauseBtnText
    $progForm.Controls.Add($btnPause)

    $btnStop = New-Object System.Windows.Forms.Button
    $btnStop.Location = New-Object System.Drawing.Point(704, 410)
    $btnStop.Size = New-Object System.Drawing.Size(106, 34)
    $btnStop.Anchor = ([System.Windows.Forms.AnchorStyles]::Bottom -bor [System.Windows.Forms.AnchorStyles]::Right)
    $btnStop.Text = $stopBtnText
    $progForm.Controls.Add($btnStop)
    Apply-ModernTheme -Form $progForm -DangerButtons @($btnStop)

    $btnPause.Add_Click({
        if (-not $script:isPaused) {
            $script:isPaused = $true
            $btnPause.Text = $resumeBtnText
        } else {
            $script:isPaused = $false
            $btnPause.Text = $pauseBtnText
        }
    })

    $btnStop.Add_Click({
        $script:isStopped = $true
        $script:isPaused = $false
        $btnPause.Enabled = $false
        $btnStop.Enabled = $false
    })

    $progAltBg = [System.Drawing.Color]::FromArgb(248, 250, 252)
    $progOkColor = [System.Drawing.Color]::FromArgb(21, 128, 61)
    $progErrColor = [System.Drawing.Color]::FromArgb(185, 28, 28)
    $progSkipColor = [System.Drawing.Color]::FromArgb(180, 83, 9)
    $progCancelColor = [System.Drawing.Color]::FromArgb(100, 116, 139)

    $rowMap = @{}
    $rowCounter = 0
    $listView.BeginUpdate()
    try {
        foreach ($f in $files) {
            $rowCounter++
            $fName = Split-Path -Leaf ($f.FullName.TrimEnd('\'))
            if ([string]::IsNullOrEmpty($fName)) { $fName = $f.FullName }
            $lvi = New-Object System.Windows.Forms.ListViewItem("$rowCounter")
            $lvi.UseItemStyleForSubItems = $false
            if ((($rowCounter - 1) % 2) -eq 1) {
                $lvi.BackColor = $progAltBg
            }
            $nameSub = $lvi.SubItems.Add($fName)
            $statusSub = $lvi.SubItems.Add($waitStatusText)
            if ((($rowCounter - 1) % 2) -eq 1) {
                $nameSub.BackColor = $progAltBg
                $statusSub.BackColor = $progAltBg
            }
            [void]$listView.Items.Add($lvi)
            $rowMap[$rowCounter] = $lvi
        }
    } finally {
        $listView.EndUpdate()
    }

    function Set-ProgressStatus {
        param(
            [int]$RowIndex,
            [string]$StatusText
        )
        if ($rowMap.ContainsKey($RowIndex)) {
            $targetRow = $rowMap[$RowIndex]
            $statusSub = $targetRow.SubItems[2]
            $statusSub.Text = $StatusText
            $statusSub.ForeColor = Get-ResultStatusColor -StatusText $StatusText -DefaultColor ([System.Drawing.SystemColors]::WindowText)
            $targetRow.EnsureVisible()
        }
        if (([DateTime]::Now - $script:lastStatusPump).TotalMilliseconds -ge 80) {
            $script:lastStatusPump = [DateTime]::Now
            [System.Windows.Forms.Application]::DoEvents()
        }
    }

    function Wait-IfPausedOrStopped {
        param([int]$ActiveRow = 0)
        $prevStatus = $null
        $prevColor = [System.Drawing.SystemColors]::WindowText
        if (($ActiveRow -gt 0) -and $rowMap.ContainsKey($ActiveRow)) {
            $prevStatus = $rowMap[$ActiveRow].SubItems[2].Text
            $prevColor = $rowMap[$ActiveRow].SubItems[2].ForeColor
        }
        while ($script:isPaused -and (-not $script:isStopped)) {
            if (($ActiveRow -gt 0) -and $rowMap.ContainsKey($ActiveRow) -and ($rowMap[$ActiveRow].SubItems[2].Text -ne $pausedStatusText)) {
                $rowMap[$ActiveRow].SubItems[2].Text = $pausedStatusText
                $rowMap[$ActiveRow].SubItems[2].ForeColor = [System.Drawing.SystemColors]::WindowText
            }
            [System.Windows.Forms.Application]::DoEvents()
            Start-Sleep -Milliseconds 120
        }
        if ((-not $script:isStopped) -and ($ActiveRow -gt 0) -and $rowMap.ContainsKey($ActiveRow) -and ($null -ne $prevStatus)) {
            if ($rowMap[$ActiveRow].SubItems[2].Text -eq $pausedStatusText) {
                $rowMap[$ActiveRow].SubItems[2].Text = $prevStatus
                $rowMap[$ActiveRow].SubItems[2].ForeColor = $prevColor
                [System.Windows.Forms.Application]::DoEvents()
            }
        }
        return (-not $script:isStopped)
    }

    function Mark-RemainingAsStopped {
        param([int]$StartIndex)
        for ($k = $StartIndex; $k -le $files.Count; $k++) {
            $kName = Split-Path -Leaf ($files[$k - 1].FullName.TrimEnd('\'))
            if ([string]::IsNullOrEmpty($kName)) { $kName = $files[$k - 1].FullName }
            $msg = "$cancelMark $reasonStopped"
            Set-ProgressStatus -RowIndex $k -StatusText $msg
            Add-ResultRecord -TargetList $results -IndexText "$k" -FileName $kName -StatusText $msg
        }
    }

    function Get-UniqueArchiveBaseName {
        param(
            [string]$ItemDir,
            [string]$InitialBase,
            [string]$ExtName
        )
        for ($n = 1; $n -le 99999; $n++) {
            $candidate = ($InitialBase + "_" + $n)
            if (-not (Test-ArchiveOrVolumesExist -OutDir $ItemDir -BaseName $candidate -ExtName $ExtName)) {
                return $candidate
            }
        }
        throw "无法为同名压缩包生成唯一名称：$InitialBase.$ExtName"
    }

    function Resolve-UniqueTargetName {
        param(
            [int]$RowIndex,
            [string]$ItemDir,
            [string]$InitialBase,
            [string]$ExtName,
            [string]$DisplayName
        )
        $targetBase = $InitialBase
        while ($true) {
            if (-not (Test-ArchiveOrVolumesExist -OutDir $ItemDir -BaseName $targetBase -ExtName $ExtName)) {
                return $targetBase
            }
            if (-not (Wait-IfPausedOrStopped -ActiveRow $RowIndex)) {
                return $null
            }
            if ($script:zipAutoSuffixForAll) {
                return (Get-UniqueArchiveBaseName -ItemDir $ItemDir -InitialBase $targetBase -ExtName $ExtName)
            }
            Set-ProgressStatus -RowIndex $RowIndex -StatusText $waitNameStatusText
            $suggestedBase = Get-UniqueArchiveBaseName -ItemDir $ItemDir -InitialBase $targetBase -ExtName $ExtName
            $dupPrompt = "目标目录中已存在同名压缩包：$targetBase.$ExtName`r`n`r`n请输入新名称（不含后缀），留空或取消将跳过当前项目："
            $dupRes = Show-ZipDuplicateDialog -Prompt $dupPrompt -Title "压缩文件同名保护" -DefaultValue $suggestedBase -DefaultApplyAll $false
            if ($dupRes.Cancelled -or [string]::IsNullOrWhiteSpace($dupRes.Value)) {
                return $null
            }
            $candidate = $dupRes.Value.Trim()
            if (-not (Test-ValidFileName -Name $candidate)) {
                Show-TopMessage -Message $invalidNameMsg -Title $tipTitle -Icon ([System.Windows.Forms.MessageBoxIcon]::Warning)
                continue
            }
            if (Test-ArchiveOrVolumesExist -OutDir $ItemDir -BaseName $candidate -ExtName $ExtName) {
                Show-TopMessage -Message ($candidate + "." + $extName + "`r`n$dupNameMsg") -Title $tipTitle -Icon ([System.Windows.Forms.MessageBoxIcon]::Warning)
                $targetBase = $candidate
                continue
            }
            if ($dupRes.ApplyAll) {
                $script:zipAutoSuffixForAll = $true
            }
            return $candidate
        }
    }

    function Get-UniqueExtractTargetPath {
        param([string]$TargetPath, [bool]$IsDirectory)
        $parent = Split-Path -Parent $TargetPath
        $leaf = Split-Path -Leaf $TargetPath
        if ($IsDirectory) {
            $base = $leaf
            $ext = ''
        } else {
            $ext = [System.IO.Path]::GetExtension($leaf)
            $base = [System.IO.Path]::GetFileNameWithoutExtension($leaf)
        }
        for ($n = 1; $n -le 99999; $n++) {
            $newLeaf = if ($IsDirectory) { "$base ($n)" } else { "$base ($n)$ext" }
            $candidate = Join-Path $parent $newLeaf
            if (-not (Test-Path -LiteralPath $candidate)) { return $candidate }
        }
        throw "无法为同名项目生成唯一名称：$TargetPath"
    }

    function Show-ExtractConflictChoice {
        param([string]$PromptText)
        $form = New-Object System.Windows.Forms.Form
        try {
            $form.Text = '解压文件冲突保护'
            $form.Size = New-Object System.Drawing.Size(600, 400)
            $form.StartPosition = 'CenterScreen'
            $form.FormBorderStyle = 'FixedDialog'
            $form.MaximizeBox = $false; $form.MinimizeBox = $false
            $form.TopMost = $true
            $form.Font = $script:uiFont

            $txtPrompt = New-Object System.Windows.Forms.TextBox
            $txtPrompt.Location = New-Object System.Drawing.Point(18, 16)
            $txtPrompt.Size = New-Object System.Drawing.Size(548, 244)
            $txtPrompt.Multiline = $true
            $txtPrompt.ReadOnly = $true
            $txtPrompt.ScrollBars = [System.Windows.Forms.ScrollBars]::Vertical
            $txtPrompt.BorderStyle = [System.Windows.Forms.BorderStyle]::None
            $txtPrompt.BackColor = $form.BackColor
            $txtPrompt.TabStop = $false
            $txtPrompt.Text = $PromptText

            $check = New-Object System.Windows.Forms.CheckBox
            $check.Location = New-Object System.Drawing.Point(18, 270)
            $check.Size = New-Object System.Drawing.Size(548, 24)
            $check.Text = '应用至后续全部文件（本次批量解压任务）'
            $check.Checked = $false

            $btnRename = New-Object System.Windows.Forms.Button
            $btnRename.Text = '自动添加后缀'; $btnRename.Location = New-Object System.Drawing.Point(18, 308); $btnRename.Size = New-Object System.Drawing.Size(150, 34)
            $btnSkip = New-Object System.Windows.Forms.Button
            $btnSkip.Text = '跳过冲突'; $btnSkip.Location = New-Object System.Drawing.Point(182, 308); $btnSkip.Size = New-Object System.Drawing.Size(120, 34)
            $btnCancel = New-Object System.Windows.Forms.Button
            $btnCancel.Text = '取消当前压缩包'; $btnCancel.Location = New-Object System.Drawing.Point(316, 308); $btnCancel.Size = New-Object System.Drawing.Size(155, 34)
            $script:extractConflictDialogResult = 'Cancel'
            $btnRename.Add_Click({ $script:extractConflictDialogResult = 'Rename'; $form.DialogResult = [System.Windows.Forms.DialogResult]::OK; $form.Close() })
            $btnSkip.Add_Click({ $script:extractConflictDialogResult = 'Skip'; $form.DialogResult = [System.Windows.Forms.DialogResult]::OK; $form.Close() })
            $btnCancel.Add_Click({ $script:extractConflictDialogResult = 'Cancel'; $form.Close() })
            $form.Controls.AddRange(@($txtPrompt,$check,$btnRename,$btnSkip,$btnCancel))
            Apply-ModernTheme -Form $form -PrimaryButtons @($btnRename) -DangerButtons @($btnCancel)
            $form.Add_Shown({
                $form.Activate()
                $btnRename.Focus()
            })
            [void]$form.ShowDialog()
            return @{ Mode = $script:extractConflictDialogResult; ApplyToAll = [bool]$check.Checked }
        } finally {
            $form.Dispose()
        }
    }

    function Move-StageToMergeDir {
        param(
            [string]$StageDir,
            [string]$MergeDir
        )
        $stageNorm = Normalize-SafePath -Path $StageDir
        $mergeNorm = Normalize-SafePath -Path $MergeDir
        if (-not (Test-Path -LiteralPath $stageNorm -PathType Container)) {
            throw "临时解压目录不存在：$stageNorm"
        }
        if (-not (Test-Path -LiteralPath $mergeNorm -PathType Container)) {
            New-Item -ItemType Directory -Path $mergeNorm -Force -ErrorAction Stop | Out-Null
        }
        $mergeObj = Get-Item -LiteralPath $mergeNorm -Force -ErrorAction Stop
        if (($mergeObj.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -ne 0) {
            throw "安全拦截：合并目标目录本身为符号链接/重解析点（$mergeNorm）。"
        }
        $mergePrefix = if ($mergeNorm.EndsWith('')) { $mergeNorm } else { $mergeNorm + '' }

        $stageItems = @(Get-ChildItem -LiteralPath $stageNorm -Force -Recurse -ErrorAction Stop | Sort-Object { $_.FullName.Length }, FullName)
        foreach ($si in $stageItems) {
            if (($si.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -ne 0) {
                throw "安全拦截：压缩包内包含符号链接/重解析点条目（$($si.Name)），已拒绝合并解压。"
            }
        }
        $conflicts = New-Object System.Collections.Generic.List[string]
        foreach ($stageItem in $stageItems) {
            $relativePath = $stageItem.FullName.Substring($stageNorm.Length).TrimStart('\')
            $targetPath = Join-Path $mergeNorm $relativePath
            $exists = Test-Path -LiteralPath $targetPath
            if ($exists) {
                $targetIsDir = Test-Path -LiteralPath $targetPath -PathType Container
                if ((-not $stageItem.PSIsContainer) -or (-not $targetIsDir)) {
                    $conflicts.Add($relativePath)
                }
            }
        }

        $collisionMode = 'None'
        if ($conflicts.Count -gt 0) {
            $examples = @($conflicts | Select-Object -First 6)
            $extra = if ($conflicts.Count -gt 6) { "`r`n……另有 $($conflicts.Count - 6) 项" } else { '' }
            $prompt = "解压目录中发现 $($conflicts.Count) 个同名或类型冲突项目：`r`n`r`n" + ($examples -join "`r`n") + $extra + "`r`n`r`n请选择冲突处理方式。原有文件始终不会被覆盖。"
            if ($script:extractCollisionModeForAll -in @('Rename','Skip')) {
                $collisionMode = $script:extractCollisionModeForAll
            } else {
                $choiceResult = Show-ExtractConflictChoice -PromptText $prompt
                if ($choiceResult.ApplyToAll -and ($choiceResult.Mode -in @('Rename','Skip'))) {
                    $script:extractCollisionModeForAll = $choiceResult.Mode
                }
                if ($choiceResult.Mode -eq 'Cancel') {
                    return @{ Cancelled = $true; Renamed = 0; Skipped = $stageItems.Count }
                }
                $collisionMode = $choiceResult.Mode
            }
        }

        $pathMap = @{}
        $createdDirs = New-Object System.Collections.Generic.List[string]
        $movedFiles = New-Object System.Collections.Generic.List[hashtable]
        $extractedFileCount = 0
        $createdDirCount = 0
        $renamedCount = 0
        $skippedCount = 0
        try {
        foreach ($stageItem in $stageItems) {
            $relativePath = $stageItem.FullName.Substring($stageNorm.Length).TrimStart('\')
            $relativeParent = Split-Path -Parent $relativePath
            $parentTarget = $mergeNorm
            if ((-not [string]::IsNullOrWhiteSpace($relativeParent)) -and $pathMap.ContainsKey($relativeParent)) {
                $parentTarget = $pathMap[$relativeParent]
                if ([string]::IsNullOrWhiteSpace($parentTarget)) {
                    $pathMap[$relativePath] = $null
                    $skippedCount++
                    continue
                }
            }
            $targetPath = Join-Path $parentTarget (Split-Path -Leaf $relativePath)
            $targetExists = Test-Path -LiteralPath $targetPath
            $targetIsDir = if ($targetExists) { Test-Path -LiteralPath $targetPath -PathType Container } else { $false }

            if ($stageItem.PSIsContainer) {
                if ($targetExists -and (-not $targetIsDir)) {
                    if ($collisionMode -eq 'Skip') {
                        $pathMap[$relativePath] = $null
                        $skippedCount++
                        continue
                    }
                    if ($collisionMode -eq 'Rename') {
                        $targetPath = Get-UniqueExtractTargetPath -TargetPath $targetPath -IsDirectory $true
                        $renamedCount++
                    }
                }
                $tpNorm = [System.IO.Path]::GetFullPath($targetPath)
                if (-not $tpNorm.StartsWith($mergePrefix, [StringComparison]::OrdinalIgnoreCase)) {
                    throw "安全拦截：检测到越界目标路径（$tpNorm）。"
                }
                if (-not (Test-Path -LiteralPath $tpNorm -PathType Container)) {
                    New-Item -ItemType Directory -Path $tpNorm -ErrorAction Stop | Out-Null
                    $createdDirs.Add($tpNorm)
                    $createdDirCount++
                }
                $pathMap[$relativePath] = $targetPath
            } else {
                if ($targetExists) {
                    if ($collisionMode -eq 'Skip') {
                        $skippedCount++
                        continue
                    }
                    if ($collisionMode -eq 'Rename') {
                        $targetPath = Get-UniqueExtractTargetPath -TargetPath $targetPath -IsDirectory $false
                        $renamedCount++
                    } else {
                        throw "检测到未处理的同名文件，已保护原文件：$targetPath"
                    }
                }
                $targetParent = Split-Path -Parent $targetPath
                if (-not (Test-Path -LiteralPath $targetParent -PathType Container)) {
                    New-Item -ItemType Directory -Path $targetParent -Force -ErrorAction Stop | Out-Null
                }
                $tpFileNorm = [System.IO.Path]::GetFullPath($targetPath)
                if (-not $tpFileNorm.StartsWith($mergePrefix, [StringComparison]::OrdinalIgnoreCase)) {
                    throw "安全拦截：检测到越界目标文件路径（$tpFileNorm）。"
                }
                [System.IO.File]::Move($stageItem.FullName, $tpFileNorm)
                $movedFiles.Add(@{ Src = $stageItem.FullName; Dst = $tpFileNorm })
                $extractedFileCount++
            }
        }
        } catch {
            $moveErr = $_.Exception.Message
            $rbFails = New-Object System.Collections.Generic.List[string]
            for ($ri = $movedFiles.Count - 1; $ri -ge 0; $ri--) {
                $mv = $movedFiles[$ri]
                try {
                    if (Test-Path -LiteralPath $mv.Dst -PathType Leaf) {
                        Move-Item -LiteralPath $mv.Dst -Destination $mv.Src -Force -ErrorAction Stop
                    }
                } catch {
                    $rbFails.Add($mv.Dst)
                }
            }
            for ($di = $createdDirs.Count - 1; $di -ge 0; $di--) {
                $cd = $createdDirs[$di]
                try {
                    if ((Test-Path -LiteralPath $cd -PathType Container) -and (@(Get-ChildItem -LiteralPath $cd -Force -ErrorAction SilentlyContinue).Count -eq 0)) {
                        Remove-Item -LiteralPath $cd -Force -ErrorAction Stop
                    }
                } catch {
                    $rbFails.Add($cd)
                }
            }
            if ($rbFails.Count -gt 0) {
                throw "$moveErr（回滚未完全清理的残留路径：$($rbFails -join '; ')）"
            }
            throw $moveErr
        }

        return @{
            Cancelled      = $false
            ExtractedFiles = $extractedFileCount
            CreatedDirs    = $createdDirCount
            Renamed        = $renamedCount
            Skipped        = $skippedCount
        }
    }

    $script:extractCollisionModeForAll = $null
    $script:zipAutoSuffixForAll = $false

    $script:taskClock = [System.Diagnostics.Stopwatch]::StartNew()
    $progForm.Show()
    [System.Windows.Forms.Application]::DoEvents()

    try {
        if ($Mode -eq "MergeUnzip") {
            if ($files.Count -gt 1) {
                $mergeDir = Join-Path $outDir "解压合并"
            } else {
                $mergeDir = $outDir
            }

            $batchPwd = $null
            $applyBatchPwd = $false

            foreach ($item in $files) {
                $idx++
                if (-not (Wait-IfPausedOrStopped -ActiveRow $idx)) {
                    Mark-RemainingAsStopped -StartIndex $idx
                    break
                }

                $fullPath = $item.FullName.TrimEnd('\')
                $pkgName = Split-Path -Leaf $fullPath
                $isDir = ($item -is [System.IO.DirectoryInfo]) -or (Test-Path -LiteralPath $fullPath -PathType Container)

                $supportStatus = Get-ArchiveSupportStatus -FullPath $fullPath -IsDirectory $isDir
                if ($supportStatus -ne 'Supported') {
                    $skipDetail = if ($supportStatus -eq 'NonFirstVolume') { $reasonNonFirstVol } else { $reasonNotArchive }
                    $msg = "$skipMark $skipDetail"
                    Set-ProgressStatus -RowIndex $idx -StatusText $msg
                    Add-ResultRecord -TargetList $results -IndexText "$idx" -FileName $pkgName -StatusText $msg
                    continue
                }

                Set-ProgressStatus -RowIndex $idx -StatusText $runningUnzipText
                if (-not (Test-Path -LiteralPath $mergeDir)) {
                    New-Item -ItemType Directory -Path $mergeDir -Force | Out-Null
                }
                $stageDir = Join-Path $mergeDir (".__tmp_" + [guid]::NewGuid().ToString("N"))
                New-Item -ItemType Directory -Path $stageDir -Force | Out-Null

                $is7zArchive = ($pkgName -match '(?i)\.7z(?:\.\d{3,})?$')
                $isZipArchive = ($pkgName -match '(?i)\.zip(?:\.\d{3,})?$')
                $isEncrypted7z = $false
                $isPasswordRequired = $false
                $usedBatchThisItem = $false
                $extractExitCode = 0
                $last7zOutput = @()

                if ($is7zArchive) {
                    $listRes = Invoke-7zProcess -ExePath $z7 -ArgumentList @("l", "-slt", "-sccWIN", $fullPath)
                    $last7zOutput = $listRes.Output
                    $isEncrypted7z = [bool]($listRes.EncryptedSignal -or $listRes.PasswordSignal)

                    if ($script:isStopped) {
                        Remove-PermanentDir -TargetPath $stageDir
                        Mark-RemainingAsStopped -StartIndex $idx
                        break
                    }

                    if ($applyBatchPwd -and (-not [string]::IsNullOrEmpty($batchPwd))) {
                        $usedBatchThisItem = $true
                        $runRes = Invoke-7zProcess -ExePath $z7 -ArgumentList @("x", $fullPath, "-o$stageDir", "-sccWIN", "-y", "-bsp1", ("-p" + $batchPwd))
                        $last7zOutput = $runRes.Output
                        $extractExitCode = $runRes.ExitCode
                    } elseif ($isEncrypted7z) {
                        $extractExitCode = 1
                    } else {
                        $runRes = Invoke-7zProcess -ExePath $z7 -ArgumentList @("x", $fullPath, "-o$stageDir", "-sccWIN", "-y", "-bsp1")
                        $last7zOutput = $runRes.Output
                        $extractExitCode = $runRes.ExitCode
                    }
                } elseif ($isZipArchive) {
                    if ($applyBatchPwd -and (-not [string]::IsNullOrEmpty($batchPwd))) {
                        $usedBatchThisItem = $true
                        $z7Args = @("x", $fullPath, "-o$stageDir", "-mcp=936", "-sccWIN", "-y", "-bsp1", ("-p" + $batchPwd))
                    } else {
                        $z7Args = @("x", $fullPath, "-o$stageDir", "-mcp=936", "-sccWIN", "-y", "-bsp1")
                    }
                    $runRes = Invoke-7zProcess -ExePath $z7 -ArgumentList $z7Args
                    $last7zOutput = $runRes.Output
                    $extractExitCode = $runRes.ExitCode
                    $isPasswordRequired = [bool]$runRes.PasswordSignal
                } else {
                    if ($applyBatchPwd -and (-not [string]::IsNullOrEmpty($batchPwd))) {
                        $usedBatchThisItem = $true
                        $z7Args = @("x", $fullPath, "-o$stageDir", "-sccWIN", "-y", "-bsp1", ("-p" + $batchPwd))
                    } else {
                        $z7Args = @("x", $fullPath, "-o$stageDir", "-sccWIN", "-y", "-bsp1")
                    }
                    $runRes = Invoke-7zProcess -ExePath $z7 -ArgumentList $z7Args
                    $last7zOutput = $runRes.Output
                    $extractExitCode = $runRes.ExitCode
                    $isPasswordRequired = [bool]$runRes.PasswordSignal
                }

                if ($script:isStopped) {
                    Remove-PermanentDir -TargetPath $stageDir
                    Mark-RemainingAsStopped -StartIndex $idx
                    break
                }

                $skipped = $false
                $shouldAskPassword = ($isEncrypted7z -or $isPasswordRequired)
                if (($extractExitCode -ne 0) -and $shouldAskPassword) {
                    $firstAsk = $true
                    while ($extractExitCode -ne 0) {
                        Remove-PermanentDir -TargetPath $stageDir
                        New-Item -ItemType Directory -Path $stageDir -Force | Out-Null

                        if (-not (Wait-IfPausedOrStopped -ActiveRow $idx)) {
                            $skipped = $true
                            break
                        }

                        if ((-not $firstAsk) -or $usedBatchThisItem) {
                            if ($usedBatchThisItem) {
                                $applyBatchPwd = $false
                                $batchPwd = $null
                                $usedBatchThisItem = $false
                            }
                            Set-ProgressStatus -RowIndex $idx -StatusText "$errMark $wrongPwdMsg"
                            Show-TopMessage -Message $wrongPwdMsg -Title $tipTitle -Icon ([System.Windows.Forms.MessageBoxIcon]::Warning)
                            $promptText = "$pkgName`r`n$retryPwdPrompt"
                        } else {
                            $firstAsk = $false
                            $promptText = "$pkgName`r`n$needPwdPrompt"
                        }

                        Set-ProgressStatus -RowIndex $idx -StatusText $waitPwdStatusText
                        $pwdRes = Show-UnzipPasswordDialog -Prompt $promptText -Title $unzipText -DefaultApplyAll $applyBatchPwd
                        if ($pwdRes.Cancelled -or [string]::IsNullOrEmpty($pwdRes.Password)) {
                            $skipped = $true
                            break
                        }

                        $tryPwd = $pwdRes.Password
                        $applyBatchPwd = $pwdRes.ApplyAll
                        if ($applyBatchPwd) {
                            $batchPwd = $tryPwd
                        }

                        if (-not (Wait-IfPausedOrStopped -ActiveRow $idx)) {
                            $skipped = $true
                            break
                        }

                        Set-ProgressStatus -RowIndex $idx -StatusText $runningUnzipText
                        if ($isZipArchive) {
                            $z7ArgsRetry = @("x", $fullPath, "-o$stageDir", "-mcp=936", "-sccWIN", "-y", "-bsp1", ("-p" + $tryPwd))
                        } else {
                            $z7ArgsRetry = @("x", $fullPath, "-o$stageDir", "-sccWIN", "-y", "-bsp1", ("-p" + $tryPwd))
                        }
                        $retryRes = Invoke-7zProcess -ExePath $z7 -ArgumentList $z7ArgsRetry
                        $last7zOutput = $retryRes.Output
                        $extractExitCode = $retryRes.ExitCode

                        if ($script:isStopped) {
                            $skipped = $true
                            break
                        }

                        if (($extractExitCode -ne 0) -and (-not $retryRes.PasswordSignal)) {
                            break
                        }
                    }
                }

                if ($script:isStopped) {
                    Remove-PermanentDir -TargetPath $stageDir
                    Mark-RemainingAsStopped -StartIndex $idx
                    break
                }

                if ($skipped) {
                    Remove-PermanentDir -TargetPath $stageDir
                    $msg = "$skipMark $reasonPwdOrSkip"
                    Set-ProgressStatus -RowIndex $idx -StatusText $msg
                    Add-ResultRecord -TargetList $results -IndexText "$idx" -FileName $pkgName -StatusText $msg
                } elseif ($extractExitCode -ne 0) {
                    Remove-PermanentDir -TargetPath $stageDir
                    $detailReason = Format-7zFailureReason -BaseReason $reasonUnzipErr -ExitCode $extractExitCode -OutputLines $last7zOutput
                    $msg = "$errMark $detailReason"
                    Set-ProgressStatus -RowIndex $idx -StatusText $msg
                    Add-ResultRecord -TargetList $results -IndexText "$idx" -FileName $pkgName -StatusText $msg
                } else {
                    try {
                        $mergeResult = Move-StageToMergeDir -StageDir $stageDir -MergeDir $mergeDir
                        Remove-PermanentDir -TargetPath $stageDir
                        if ($mergeResult.Cancelled) {
                            $cancelText = "$cancelMark 已取消解压，未覆盖现有文件"
                            Set-ProgressStatus -RowIndex $idx -StatusText $cancelText
                            Add-ResultRecord -TargetList $results -IndexText "$idx" -FileName $pkgName -StatusText $cancelText
                        } elseif (($mergeResult.ExtractedFiles -eq 0) -and ($mergeResult.CreatedDirs -eq 0) -and ($mergeResult.Skipped -gt 0)) {
                            $skipText = "$skipMark 跳过冲突 $($mergeResult.Skipped) 项（未解压新文件）"
                            Set-ProgressStatus -RowIndex $idx -StatusText $skipText
                            Add-ResultRecord -TargetList $results -IndexText "$idx" -FileName $pkgName -StatusText $skipText
                        } else {
                            $detailParts = New-Object System.Collections.Generic.List[string]
                            if ($mergeResult.Renamed -gt 0) { $detailParts.Add("自动加后缀 $($mergeResult.Renamed) 项") }
                            if ($mergeResult.Skipped -gt 0) { $detailParts.Add("跳过冲突 $($mergeResult.Skipped) 项") }
                            $okDetail = if ($detailParts.Count -gt 0) { "$okMark（$($detailParts -join '，')）" } else { $okMark }
                            Set-ProgressStatus -RowIndex $idx -StatusText $okDetail
                            Add-ResultRecord -TargetList $results -IndexText "$idx" -FileName $pkgName -StatusText $okDetail
                        }
                    } catch {
                        Remove-PermanentDir -TargetPath $stageDir
                        $msg = "$errMark $reasonMoveErr`: $($_.Exception.Message)"
                        Set-ProgressStatus -RowIndex $idx -StatusText $msg
                        Add-ResultRecord -TargetList $results -IndexText "$idx" -FileName $pkgName -StatusText $msg
                    }
                }
            }
        } else {
            $extName = Get-OutputExtension -Opts $zipOpts

            if ($ZipMode -eq "Single") {
                Remove-ArchiveAndVolumes -OutDir $outDir -BaseName $archiveBase -ExtName $extName

                $validTargets = New-Object System.Collections.Generic.List[string]
                $validIndices = New-Object System.Collections.Generic.List[int]

                foreach ($item in $files) {
                    $idx++
                    if (-not (Wait-IfPausedOrStopped -ActiveRow $idx)) {
                        Mark-RemainingAsStopped -StartIndex $idx
                        $validTargets.Clear()
                        break
                    }

                    $fullPath = $item.FullName.TrimEnd('\')
                    $itemName = Split-Path -Leaf $fullPath
                    $isDir = ($item -is [System.IO.DirectoryInfo]) -or (Test-Path -LiteralPath $fullPath -PathType Container)

                    if ($isDir -or ($itemName -notin @("Thumbs.db", "desktop.ini", ".DS_Store"))) {
                        $validTargets.Add($fullPath)
                        $validIndices.Add($idx)
                        Set-ProgressStatus -RowIndex $idx -StatusText "已加入合并压缩队列"
                    } else {
                        $msg = "$skipMark $reasonFilterSkip"
                        Set-ProgressStatus -RowIndex $idx -StatusText $msg
                        Add-ResultRecord -TargetList $results -IndexText "$idx" -FileName $itemName -StatusText $msg
                    }
                }

                if (($validTargets.Count -gt 0) -and (-not $script:isStopped)) {
                    $mergeListFile = New-Temp7zListFile -Paths $validTargets.ToArray()
                    try {
                        $z7Args = Build-7zCompressArgs -Opts $zipOpts -OutArchivePath $outZip -InputPaths $validTargets.ToArray() -ExcludeSysFiles $true -ListFilePath $mergeListFile
                        $progressItemList = New-Object 'System.Collections.Generic.List[object]'
                        foreach ($validRowIndex in $validIndices) {
                            $validItemPath = $files[$validRowIndex - 1].FullName.TrimEnd('\')
                            $progressItemList.Add([pscustomobject]@{
                                RowIndex = [int]$validRowIndex
                                Name = (Split-Path -Leaf $validItemPath)
                                FullPath = $validItemPath
                            })
                        }
                        $progressItems = $progressItemList.ToArray()
                        $runRes = Invoke-7zProcess -ExePath $z7 -ArgumentList $z7Args -ProgressItems $progressItems
                        $last7zOutput = $runRes.Output
                        $zipExitCode = $runRes.ExitCode
                    } finally {
                        Remove-TempMergeListFile -ListPath $mergeListFile
                    }

                    if ($script:isStopped) {
                        Remove-ArchiveAndVolumes -OutDir $outDir -BaseName $archiveBase -ExtName $extName
                        foreach ($vIdx in $validIndices) {
                            $vName = Split-Path -Leaf ((Normalize-SafePath -Path $files[$vIdx - 1].FullName))
                            $msg = "$cancelMark $reasonStopped"
                            Set-ProgressStatus -RowIndex $vIdx -StatusText $msg
                            Add-ResultRecord -TargetList $results -IndexText "$vIdx" -FileName $vName -StatusText $msg
                        }
                    } elseif ($zipExitCode -eq 0) {
                        $delFailCount = 0
                        $verifyOk = $true
                        if ($zipOpts.DeleteSource) {
                            $verifyOk = Test-ArchiveIntegrityQuick -OutDir $outDir -BaseName $archiveBase -ExtName $extName
                            if ($verifyOk) {
                                foreach ($srcPath in $validTargets) {
                                    if (-not (Remove-PermanentTarget -TargetPath $srcPath)) {
                                        $delFailCount++
                                    }
                                }
                            }
                        }
                        $okText = if (-not $verifyOk) { "$okMark 压缩包完整性复核未通过，已保留源文件" } elseif ($delFailCount -gt 0) { "$okMark $reasonDelSrcErr" } else { $okMark }
                        foreach ($vIdx in $validIndices) {
                            $vName = Split-Path -Leaf ((Normalize-SafePath -Path $files[$vIdx - 1].FullName))
                            Set-ProgressStatus -RowIndex $vIdx -StatusText $okText
                            Add-ResultRecord -TargetList $results -IndexText "$vIdx" -FileName $vName -StatusText $okText
                        }
                    } else {
                        Remove-ArchiveAndVolumes -OutDir $outDir -BaseName $archiveBase -ExtName $extName -PreExistingSet $singlePreSnapshot
                        $detailZipReason = Format-7zFailureReason -BaseReason $reasonZipErr -ExitCode $zipExitCode -OutputLines $last7zOutput
                        foreach ($vIdx in $validIndices) {
                            $vName = Split-Path -Leaf ((Normalize-SafePath -Path $files[$vIdx - 1].FullName))
                            $msg = "$errMark $detailZipReason"
                            Set-ProgressStatus -RowIndex $vIdx -StatusText $msg
                            Add-ResultRecord -TargetList $results -IndexText "$vIdx" -FileName $vName -StatusText $msg
                        }
                    }
                } elseif ((-not $script:isStopped) -and ($results.Count -eq 0)) {
                    $script:showFinalSummary = $false
                    $script:allowCloseProgForm = $true
                    $progForm.Close()
                    Show-TopMessage -Message $noValidMsg -Title $tipTitle -Icon ([System.Windows.Forms.MessageBoxIcon]::Warning)
                    Exit-Clean 0
                }
            } else {
                foreach ($item in $files) {
                    $idx++
                    try {
                        if (-not (Wait-IfPausedOrStopped -ActiveRow $idx)) {
                            Mark-RemainingAsStopped -StartIndex $idx
                            break
                        }

                        $fullPath = $item.FullName.TrimEnd('\')
                        $itemDir = Get-SafeParentDir -Path $fullPath
                        $itemName = Split-Path -Leaf $fullPath
                        $isDir = ($item -is [System.IO.DirectoryInfo]) -or (Test-Path -LiteralPath $fullPath -PathType Container)

                        if ((-not $isDir) -and ($itemName -in @("Thumbs.db", "desktop.ini", ".DS_Store"))) {
                            $msg = "$skipMark $reasonFilterSkip"
                            Set-ProgressStatus -RowIndex $idx -StatusText $msg
                            Add-ResultRecord -TargetList $results -IndexText "$idx" -FileName $itemName -StatusText $msg
                            continue
                        }

                        Set-ProgressStatus -RowIndex $idx -StatusText $runningZipText
                        $initialBase = if ($isDir) { $itemName } else { [System.IO.Path]::GetFileNameWithoutExtension($fullPath) }
                        if ([string]::IsNullOrEmpty($initialBase)) { $initialBase = $itemName }

                        $targetBase = Resolve-UniqueTargetName -RowIndex $idx -ItemDir $itemDir -InitialBase $initialBase -ExtName $extName -DisplayName $itemName
                        if ($script:isStopped) {
                            Mark-RemainingAsStopped -StartIndex $idx
                            break
                        }
                        if ([string]::IsNullOrEmpty($targetBase)) {
                            $msg = "$skipMark $reasonDupSkip"
                            Set-ProgressStatus -RowIndex $idx -StatusText $msg
                            Add-ResultRecord -TargetList $results -IndexText "$idx" -FileName $itemName -StatusText $msg
                            continue
                        }

                        if (-not (Wait-IfPausedOrStopped -ActiveRow $idx)) {
                            Mark-RemainingAsStopped -StartIndex $idx
                            break
                        }

                        $targetZip = Join-Path $itemDir ($targetBase + "." + $extName)
                        Set-ProgressStatus -RowIndex $idx -StatusText $runningZipText
                        $z7Args = Build-7zCompressArgs -Opts $zipOpts -OutArchivePath $targetZip -InputPaths @($fullPath) -ExcludeSysFiles $isDir
                        $singleProgressItem = @([pscustomobject]@{
                            RowIndex = [int]$idx
                            Name = $itemName
                            FullPath = $fullPath
                        })
                        $itemPreSnapshot = Get-ArchiveAndVolumeSnapshot -OutDir $itemDir -BaseName $targetBase -ExtName $extName
                        $runRes = Invoke-7zProcess -ExePath $z7 -ArgumentList $z7Args -ProgressItems $singleProgressItem
                        $last7zOutput = $runRes.Output
                        $zipExitCode = $runRes.ExitCode

                        if ($script:isStopped) {
                            Remove-ArchiveAndVolumes -OutDir $itemDir -BaseName $targetBase -ExtName $extName -PreExistingSet $itemPreSnapshot
                            Mark-RemainingAsStopped -StartIndex $idx
                            break
                        }

                        if ($zipExitCode -eq 0) {
                            $delOk = $true
                            $verifyOk = $true
                            if ($zipOpts.DeleteSource) {
                                $verifyOk = Test-ArchiveIntegrityQuick -OutDir $itemDir -BaseName $targetBase -ExtName $extName
                                if ($verifyOk) {
                                    $delOk = Remove-PermanentTarget -TargetPath $fullPath
                                }
                            }
                            $okText = if (-not $verifyOk) { "$okMark 压缩包完整性复核未通过，已保留源文件" } elseif ($delOk) { $okMark } else { "$okMark $reasonDelSrcErr" }
                            Set-ProgressStatus -RowIndex $idx -StatusText $okText
                            Add-ResultRecord -TargetList $results -IndexText "$idx" -FileName $itemName -StatusText $okText
                        } else {
                            Remove-ArchiveAndVolumes -OutDir $itemDir -BaseName $targetBase -ExtName $extName -PreExistingSet $itemPreSnapshot
                            $detailZipReason = Format-7zFailureReason -BaseReason $reasonZipErr -ExitCode $zipExitCode -OutputLines $last7zOutput
                            $msg = "$errMark $detailZipReason"
                            Set-ProgressStatus -RowIndex $idx -StatusText $msg
                            Add-ResultRecord -TargetList $results -IndexText "$idx" -FileName $itemName -StatusText $msg
                        }
                    } catch {
                        $itemName = if ($null -ne $item) { Split-Path -Leaf ([string]$item.FullName) } else { "第 $idx 项" }
                        $detail = $_.Exception.Message
                        $msg = "$errMark 处理异常：$detail"
                        try { Set-ProgressStatus -RowIndex $idx -StatusText $msg } catch {}
                        Add-ResultRecord -TargetList $results -IndexText "$idx" -FileName $itemName -StatusText $msg
                        continue
                    }
                }
            }
        }
    } catch {
        $fatalMessage = $_.Exception.Message
        Add-ResultRecord -TargetList $results -IndexText "-" -FileName "系统提示" -StatusText "执行流程异常：$fatalMessage"
    } finally {
        $script:allowCloseProgForm = $true
        try { $progForm.Close() } catch {}
        try { $progForm.Dispose() } catch {}
        try { if ($null -ne $progRowSpacer) { $progRowSpacer.Dispose() } } catch {}

        $elapsedText = "00:00:00"
        try {
            if ($null -ne $script:taskClock) {
                $script:taskClock.Stop()
                $elapsedTotal = $script:taskClock.Elapsed
                if ($elapsedTotal.TotalDays -ge 1) {
                    $elapsedText = ('{0}天 {1:00}:{2:00}:{3:00}' -f [int][Math]::Floor($elapsedTotal.TotalDays), $elapsedTotal.Hours, $elapsedTotal.Minutes, $elapsedTotal.Seconds)
                } else {
                    $elapsedText = ('{0:00}:{1:00}:{2:00}' -f [int][Math]::Floor($elapsedTotal.TotalHours), $elapsedTotal.Minutes, $elapsedTotal.Seconds)
                }
            }
        } catch {}

        if ($script:showFinalSummary) {
            if ($results.Count -gt 0) {
                Show-ResultSummaryDialog -ResultLines $results -ElapsedText $elapsedText
            } else {
                Show-TopMessage -Message "操作已结束，但没有生成可汇总的结果。请检查所选项目及执行日志。" -Title $tipTitle -Icon ([System.Windows.Forms.MessageBoxIcon]::Warning)
            }
        }
    }
} finally {
    Stop-7zUpdateCheckAsync
    Remove-TempMergeListFile
    try { if ($null -ne $script:uiBoldFont) { $script:uiBoldFont.Dispose(); $script:uiBoldFont = $null } } catch {}
    try { if ($null -ne $script:uiFont) { $script:uiFont.Dispose(); $script:uiFont = $null } } catch {}
}
