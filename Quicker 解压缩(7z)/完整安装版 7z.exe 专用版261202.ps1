$$
# =========V20161202=========
# 解压识别完整安装版支持格式:RAR、ISO、WIM、ARJ、CAB、CHM、CPIO、RPM、DEB、LZH、DMG、VHD、VHDX、VMDK、Z、ZSTD 等
# 增加 RAR 分卷、7z 分卷和 .001 分卷的首卷识别，避免把后续卷重复当作独立压缩包。
# 压缩界面仍保留 ZIP、7z、TAR 三种创建格式，自解压仍只允许 7z


Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[void][System.Reflection.Assembly]::LoadWithPartialName("Microsoft.VisualBasic")

function Resolve-Complete7zExe {
    param([string]$HintPath)
    if (-not [string]::IsNullOrWhiteSpace($HintPath) -and (Test-Path -LiteralPath $HintPath -PathType Leaf)) {
        $hintDir = Split-Path -Parent $HintPath
        if (Test-Path -LiteralPath (Join-Path $hintDir "7z.dll") -PathType Leaf) {
            return $HintPath
        }
    }
    $regPaths = @(
        'HKLM:\SOFTWARE\7-Zip',
        'HKLM:\SOFTWARE\WOW6432Node\7-Zip',
        'HKCU:\SOFTWARE\7-Zip'
    )
    foreach ($rp in $regPaths) {
        if (Test-Path $rp) {
            $p = (Get-ItemProperty $rp -ErrorAction SilentlyContinue).Path
            if ($p) {
                $candExe = Join-Path $p '7z.exe'
                $candDll = Join-Path $p '7z.dll'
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
    return $HintPath
}

$z7 = Resolve-Complete7zExe -HintPath ('{exePath}'.Trim())
$z7Dir = if (-not [string]::IsNullOrWhiteSpace($z7)) { Split-Path -Parent $z7 } else { "" }
$zFMHint = '{zFMPath}'.Trim()
$sfxModule = $null
if (Test-Path -LiteralPath (Join-Path $z7Dir "7z.sfx")) {
    $sfxModule = "7z.sfx"
} elseif (Test-Path -LiteralPath (Join-Path $z7Dir "7zCon.sfx")) {
    $sfxModule = "7zCon.sfx"
}

$titleText          = [regex]::Unescape("\u9009\u62e9\u64cd\u4f5c")
$zipText            = [regex]::Unescape("\u538b\u7f29")
$unzipText          = [regex]::Unescape("\u89e3\u538b\u5408\u5e76")
$openMainText       = [regex]::Unescape("\u6253\u5f00\u4e3b\u7a0b\u5e8f")
$no7zFMMsg          = [regex]::Unescape("\u65e0\u6cd5\u6253\u5f00\u4e3b\u7a0b\u5e8f\uff1a\u672a\u627e\u5230 7zFM.exe\uff0c\u8bf7\u786e\u8ba4\u5df2\u5b89\u88c5\u5b8c\u6574\u7248 7-Zip\u3002")
$missing7zExeMsg    = [regex]::Unescape("\u65e0\u6cd5\u6267\u884c\u64cd\u4f5c\uff1a\u672a\u627e\u5230\u6838\u5fc3\u7a0b\u5e8f 7z.exe\uff0c\u8bf7\u91cd\u65b0\u9009\u62e9\u6216\u5b89\u88c5\u5b8c\u6574\u7248 7-Zip\u3002")
$missing7zDllMsg    = [regex]::Unescape("\u65e0\u6cd5\u6267\u884c\u64cd\u4f5c\uff1a\u7f3a\u5c11\u5fc5\u9700\u8054\u52a8\u6587\u4ef6 7z.dll\uff0c\u5c06\u5bfc\u81f4\u65e0\u6cd5\u538b\u7f29\u6216\u89e3\u538b\u4efb\u4f55\u683c\u5f0f\u3002\u8bf7\u8865\u5168\u540c\u76ee\u5f55\u4e0b\u7684 7z.dll \u6216\u91cd\u65b0\u5b89\u88c5\u5b8c\u6574\u7248 7-Zip\u3002")
$missingFMDllMsg    = [regex]::Unescape("\u65e0\u6cd5\u6253\u5f00\u4e3b\u7a0b\u5e8f\uff1a7zFM.exe \u540c\u76ee\u5f55\u4e0b\u7f3a\u5c11\u8054\u52a8\u6587\u4ef6 7z.dll\uff0c\u8bf7\u8865\u5168 7z.dll \u6216\u91cd\u65b0\u5b89\u88c5\u5b8c\u6574\u7248 7-Zip\u3002")
$zipModeTitle       = [regex]::Unescape("\u9009\u62e9\u538b\u7f29\u65b9\u5f0f")
$sepZipText         = [regex]::Unescape("\u5206\u522b\u538b\u7f29")
$oneZipText         = [regex]::Unescape("\u5408\u5e76\u538b\u7f29")
$zipNamePrompt      = [regex]::Unescape("\u8f93\u5165\u5408\u5e76\u538b\u7f29\u530d\u540d\u79f0\uff08\u4e0d\u542b\u540e\u7f00\uff09")
$dupNameMsg         = [regex]::Unescape("\u5df2\u5b58\u5728\u540c\u540d\u538b\u7f29\u5305\uff0c\u8bf7\u91cd\u65b0\u8f93\u5165\u6216\u52a0\u540e\u7f00")
$sepDupPrompt       = [regex]::Unescape("\u5df2\u5b58\u5728\u540c\u540d\u538b\u7f29\u5305\uff0c\u8bf7\u8f93\u5165\u65b0\u540d\u79f0\u6216\u52a0\u540e\u7f00\uff08\u7559\u7a7a\u6216\u53d6\u6d88\u5219\u8df3\u8fc7\uff09")
$okBtnText          = [regex]::Unescape("\u786e\u5b9a")
$cancelBtnText      = [regex]::Unescape("\u53d6\u6d88")
$cancelMsg          = [regex]::Unescape("\u5df2\u53d6\u6d88\u5408\u5e76\u538b\u7f29")
$noValidMsg         = [regex]::Unescape("\u6ca1\u6709\u53ef\u538b\u7f29\u7684\u6709\u6548\u6587\u4ef6")
$needPwdPrompt      = [regex]::Unescape("\u8be5\u538b\u7f29\u5305\u9700\u8981\u5bc6\u7801\uff0c\u8bf7\u8f93\u5165\u5bc6\u7801\uff08\u7559\u7a7a\u6216\u53d6\u6d88\u5219\u8df3\u8fc7\uff09")
$wrongPwdMsg        = [regex]::Unescape("\u5bc6\u7801\u9519\u8bef\uff0c\u8bf7\u91cd\u65b0\u8f93\u5165")
$retryPwdPrompt     = [regex]::Unescape("\u8bf7\u91cd\u65b0\u8f93\u5165\u5bc6\u7801\uff08\u7559\u7a7a\u6216\u53d6\u6d88\u5219\u8df3\u8fc7\uff09")
$applyAllPwdText    = [regex]::Unescape("\u5c06\u6b64\u5bc6\u7801\u5e94\u7528\u5230\u540e\u7eed\u5168\u90e8\u538b\u7f29\u5305")
$tipTitle           = [regex]::Unescape("\u63d0\u793a")

# 压缩选项窗口文案
$addZipTitle        = [regex]::Unescape("\u6dfb\u52a0\u5230\u538b\u7f29\u5305")
$fmtLabelText       = [regex]::Unescape("\u538b\u7f29\u683c\u5f0f(F):")
$lvlLabelText       = [regex]::Unescape("\u538b\u7f29\u7b49\u7ea7(L):")
$methodLabelText    = [regex]::Unescape("\u538b\u7f29\u65b9\u6cd5(M):")
$threadsLabelText   = [regex]::Unescape("\u0043\u0050\u0055\u0020\u7ebf\u7a0b\u6570:")
$memUseLabelText    = [regex]::Unescape("\u538b\u7f29\u6240\u9700\u5185\u5b58:")
$volLabelText       = [regex]::Unescape("\u5206\u5377\u5927\u5c0f\uff0c\u5b57\u8282(V):")
$optGroupText       = [regex]::Unescape("\u9009\u9879")
$sfxOptText         = [regex]::Unescape("\u521b\u5efa\u81ea\u89e3\u538b\u7a0b\u5e8f(X)")
$shareOptText       = [regex]::Unescape("\u538b\u7f29\u5171\u4eab\u6587\u4ef6")
$delSrcOptText      = [regex]::Unescape("\u64cd\u4f5c\u5b8c\u6210\u540e\u5220\u9664\u6e90\u6587\u4ef6")
$encGroupText       = [regex]::Unescape("\u52a0\u5bc6")
$pwd1LabelText      = [regex]::Unescape("\u8f93\u5165\u5bc6\u7801:")
$pwd2LabelText      = [regex]::Unescape("\u91cd\u65b0\u8f93\u5165:")
$showPwdText        = [regex]::Unescape("\u663e\u793a\u5bc6\u7801(S)")
$encAlgLabelText    = [regex]::Unescape("\u52a0\u5bc6\u7b97\u6cd5:")
$encHeaderText      = [regex]::Unescape("\u52a0\u5bc6\u6587\u4ef6\u540d(N)")
$pwdMismatchMsg     = [regex]::Unescape("\u4e24\u6b21\u8f93\u5165\u7684\u5bc6\u7801\u4e0d\u4e00\u81f4\uff0c\u8bf7\u91cd\u65b0\u8f93\u5165")

# 进度框与结果文案
$progTitle          = [regex]::Unescape("\u4efb\u52a1\u8fdb\u5ea6")
$colIdxText         = [regex]::Unescape("\u5e8f\u53f7")
$colNameText        = [regex]::Unescape("\u6587\u4ef6\u540d")
$colStatusText      = [regex]::Unescape("\u72b6\u6001")
$pauseBtnText       = [regex]::Unescape("\u6682\u505c")
$resumeBtnText      = [regex]::Unescape("\u6062\u590d")
$stopBtnText        = [regex]::Unescape("\u7ec8\u6b62\u7ed3\u675f")

$waitStatusText     = [regex]::Unescape("\u7b49\u5f85\u4e2d")
$pausedStatusText   = [regex]::Unescape("\u5df2\u6682\u505c")
$runningUnzipText   = [regex]::Unescape("\u6b63\u5728\u89e3\u538b...")
$waitPwdStatusText  = [regex]::Unescape("\u7b49\u5f85\u8f93\u5165\u5bc6\u7801...")
$runningZipText     = [regex]::Unescape("\u6b63\u5728\u538b\u7f29...")
$waitNameStatusText = [regex]::Unescape("\u7b49\u5f85\u91cd\u65b0\u547d\u540d...")

$okMark             = [regex]::Unescape("\u2705")
$errMark            = [regex]::Unescape("\u274c")
$reasonPwdOrSkip    = [regex]::Unescape("\u8df3\u8fc7\uff08\u5bc6\u7801\u9519\u8bef\u6216\u7559\u7a7a\uff09")
$reasonNotArchive   = [regex]::Unescape("\u8df3\u8fc7\uff08\u975e\u538b\u7f29\u5305\u6216\u4e0d\u652f\u6301\u7684\u683c\u5f0f\uff09")
$reasonFilterSkip   = [regex]::Unescape("\u8df3\u8fc7\uff08\u8fc7\u6ee4\u9879\u76ee\uff09")
$reasonDupSkip      = [regex]::Unescape("\u8df3\u8fc7\uff08\u5df2\u5b58\u5728\u540c\u540d\u538b\u7f29\u5305\uff09")
$reasonStopped      = [regex]::Unescape("\u5df2\u7ec8\u6b62\uff08\u7528\u6237\u7ec8\u6b62\u4efb\u52a1\uff09")
$reasonZipErr       = [regex]::Unescape("\u538b\u7f29\u51fa\u9519\uff087-Zip\u8fd4\u56de\u5f02\u5e38\uff09")
$reasonUnzipErr     = [regex]::Unescape("\u89e3\u538b\u51fa\u9519\uff087-Zip\u8fd4\u56de\u5f02\u5e38\uff09")

$defaultArchiveName = [regex]::Unescape("\u5408\u5e76\u538b\u7f29")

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

function Test-IsSupportedArchiveFile {
    param(
        [string]$FullPath,
        [bool]$IsDirectory
    )
    if ($IsDirectory) { return $false }
    $name = (Split-Path -Leaf $FullPath).ToLowerInvariant()
    if ([string]::IsNullOrEmpty($name) -or (-not $name.Contains("."))) { return $false }

    # 完整安装版 7-Zip（7z.exe + 同目录 7z.dll）支持的解压格式。
    # 多卷格式：7z 分卷、RAR 分卷、SPLIT .001；只接受首卷，避免重复处理后续卷。
    if ($name -match '\.7z\.[0-9]{3,}$') { return ($name -match '\.7z\.001$') }
    if ($name -match '\.part[0-9]+\.rar$') { return ($name -match '\.part0*1\.rar$') }
    if ($name -match '\.r[0-9]{2}$') { return ($name -match '\.r00$') }
    if ($name -match '\.[0-9]{3}$') { return ($name -match '\.001$') }

    # 完整版支持的扩展名（包含只读/解压格式）。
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
        if ($name.EndsWith($ext)) { return $true }
    }
    return $false
}

function Show-TopInputBox {
    param(
        [string]$Prompt,
        [string]$Title,
        [string]$DefaultValue = ""
    )
    $inForm = New-Object System.Windows.Forms.Form
    $inForm.Text = $Title
    $inForm.Size = New-Object System.Drawing.Size(390, 180)
    $inForm.StartPosition = "CenterScreen"
    $inForm.TopMost = $true
    $inForm.FormBorderStyle = "FixedDialog"
    $inForm.MaximizeBox = $false
    $inForm.MinimizeBox = $false

    $lbl = New-Object System.Windows.Forms.Label
    $lbl.Location = New-Object System.Drawing.Point(18, 16)
    $lbl.Size = New-Object System.Drawing.Size(345, 34)
    $lbl.Text = $Prompt
    $inForm.Controls.Add($lbl)

    $txt = New-Object System.Windows.Forms.TextBox
    $txt.Location = New-Object System.Drawing.Point(18, 54)
    $txt.Size = New-Object System.Drawing.Size(340, 26)
    $txt.Text = $DefaultValue
    $inForm.Controls.Add($txt)

    $btnOk = New-Object System.Windows.Forms.Button
    $btnOk.Location = New-Object System.Drawing.Point(182, 96)
    $btnOk.Size = New-Object System.Drawing.Size(82, 32)
    $btnOk.Text = $okBtnText
    $btnOk.DialogResult = [System.Windows.Forms.DialogResult]::OK
    $inForm.Controls.Add($btnOk)

    $btnCancel = New-Object System.Windows.Forms.Button
    $btnCancel.Location = New-Object System.Drawing.Point(276, 96)
    $btnCancel.Size = New-Object System.Drawing.Size(82, 32)
    $btnCancel.Text = $cancelBtnText
    $btnCancel.DialogResult = [System.Windows.Forms.DialogResult]::Cancel
    $inForm.Controls.Add($btnCancel)

    $inForm.AcceptButton = $btnOk
    $inForm.CancelButton = $btnCancel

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
}

function Show-UnzipPasswordDialog {
    param(
        [string]$Prompt,
        [string]$Title,
        [bool]$DefaultApplyAll = $false
    )
    $pwdForm = New-Object System.Windows.Forms.Form
    $pwdForm.Text = $Title
    $pwdForm.Size = New-Object System.Drawing.Size(420, 215)
    $pwdForm.StartPosition = "CenterScreen"
    $pwdForm.TopMost = $true
    $pwdForm.FormBorderStyle = "FixedDialog"
    $pwdForm.MaximizeBox = $false
    $pwdForm.MinimizeBox = $false

    $lbl = New-Object System.Windows.Forms.Label
    $lbl.Location = New-Object System.Drawing.Point(18, 14)
    $lbl.Size = New-Object System.Drawing.Size(375, 38)
    $lbl.Text = $Prompt
    $pwdForm.Controls.Add($lbl)

    $txt = New-Object System.Windows.Forms.TextBox
    $txt.Location = New-Object System.Drawing.Point(18, 58)
    $txt.Size = New-Object System.Drawing.Size(370, 26)
    $txt.Text = ""
    $pwdForm.Controls.Add($txt)

    $chkAll = New-Object System.Windows.Forms.CheckBox
    $chkAll.Location = New-Object System.Drawing.Point(18, 92)
    $chkAll.Size = New-Object System.Drawing.Size(360, 24)
    $chkAll.Text = $applyAllPwdText
    $chkAll.Checked = $DefaultApplyAll
    $pwdForm.Controls.Add($chkAll)

    $btnOk = New-Object System.Windows.Forms.Button
    $btnOk.Location = New-Object System.Drawing.Point(212, 128)
    $btnOk.Size = New-Object System.Drawing.Size(84, 32)
    $btnOk.Text = $okBtnText
    $btnOk.DialogResult = [System.Windows.Forms.DialogResult]::OK
    $pwdForm.Controls.Add($btnOk)

    $btnCancel = New-Object System.Windows.Forms.Button
    $btnCancel.Location = New-Object System.Drawing.Point(304, 128)
    $btnCancel.Size = New-Object System.Drawing.Size(84, 32)
    $btnCancel.Text = $cancelBtnText
    $btnCancel.DialogResult = [System.Windows.Forms.DialogResult]::Cancel
    $pwdForm.Controls.Add($btnCancel)

    $pwdForm.AcceptButton = $btnOk
    $pwdForm.CancelButton = $btnCancel

    $pwdForm.Add_Shown({
        $pwdForm.Activate()
        $txt.Focus()
    })

    $dr = $pwdForm.ShowDialog()
    $result = @{
        Cancelled = ($dr -ne [System.Windows.Forms.DialogResult]::OK)
        Password  = $txt.Text
        ApplyAll  = [bool]$chkAll.Checked
    }
    $pwdForm.Dispose()
    return $result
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

function Find-7zFMPath {
    if (-not [string]::IsNullOrWhiteSpace($zFMHint) -and
        (Test-Path -LiteralPath $zFMHint -PathType Leaf) -and
        [string]::Equals([IO.Path]::GetFileName($zFMHint), "7zFM.exe", [StringComparison]::OrdinalIgnoreCase)) {
        $hintFMDir = Split-Path -Parent $zFMHint
        if (Test-Path -LiteralPath (Join-Path $hintFMDir "7z.dll") -PathType Leaf) {
            return $zFMHint
        }
    }

    if (-not [string]::IsNullOrWhiteSpace($z7Dir)) {
        $siblingFM = Join-Path $z7Dir "7zFM.exe"
        if (Test-Path -LiteralPath $siblingFM -PathType Leaf) {
            return $siblingFM
        }
    }

    $regPaths = @(
        'HKLM:\SOFTWARE\7-Zip',
        'HKLM:\SOFTWARE\WOW6432Node\7-Zip',
        'HKCU:\SOFTWARE\7-Zip'
    )
    foreach ($rp in $regPaths) {
        if (Test-Path $rp) {
            $p = (Get-ItemProperty $rp -ErrorAction SilentlyContinue).Path
            if ($p) {
                $cand = Join-Path $p '7zFM.exe'
                if (Test-Path -LiteralPath $cand -PathType Leaf) {
                    return $cand
                }
            }
        }
    }

    $quickerDir = Join-Path $env:LOCALAPPDATA 'Quicker'
    $knownFM = Join-Path (Join-Path $quickerDir '7-Zip') '7zFM.exe'
    if (Test-Path -LiteralPath $knownFM -PathType Leaf) {
        return $knownFM
    }
    if (Test-Path -LiteralPath $quickerDir -PathType Container) {
        $hit = Get-ChildItem -LiteralPath $quickerDir -Filter '7zFM.exe' -File -Recurse -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($hit) { return $hit.FullName }
    }

    $dirs = New-Object 'System.Collections.Generic.List[string]'
    foreach ($candidate in @([Environment]::GetFolderPath('Desktop'), (Join-Path $env:USERPROFILE 'Downloads'))) {
        if (-not [string]::IsNullOrWhiteSpace($candidate)) { $dirs.Add($candidate) }
    }
    foreach ($drive in [IO.DriveInfo]::GetDrives()) {
        if (-not $drive.IsReady -or $drive.DriveType -in @([IO.DriveType]::CDRom, [IO.DriveType]::Network)) { continue }
        $root = $drive.RootDirectory.FullName
        $dirs.Add($root)
        foreach ($sub in @('Tools','Software','Program','Green','Apps')) {
            $candidate = Join-Path $root $sub
            if (Test-Path -LiteralPath $candidate -PathType Container) { $dirs.Add($candidate) }
        }
    }
    $seen = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)
    foreach ($dir in $dirs) {
        if (-not $seen.Add($dir) -or -not (Test-Path -LiteralPath $dir -PathType Container)) { continue }
        $direct = Join-Path $dir '7zFM.exe'
        if (Test-Path -LiteralPath $direct -PathType Leaf) { return $direct }
        $hit = Get-ChildItem -LiteralPath $dir -Filter '7zFM.exe' -File -Depth 1 -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($hit) { return $hit.FullName }
    }
    return $null
}

function Open-7zMainProgram {
    $z7FM = Find-7zFMPath
    if ([string]::IsNullOrWhiteSpace($z7FM) -or -not (Test-Path -LiteralPath $z7FM -PathType Leaf)) {
        Show-TopMessage -Message $no7zFMMsg -Title $tipTitle -Icon ([System.Windows.Forms.MessageBoxIcon]::Warning)
        return
    }
    $z7FMDir = Split-Path -Parent $z7FM
    $fmDll = Join-Path $z7FMDir "7z.dll"
    if (-not (Test-Path -LiteralPath $fmDll -PathType Leaf)) {
        Show-TopMessage -Message ($missingFMDllMsg + "`r`n" + $z7FMDir) -Title $tipTitle -Icon ([System.Windows.Forms.MessageBoxIcon]::Warning)
        return
    }
    Start-Process -FilePath $z7FM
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
        $detail = [regex]::Unescape("\u7f3a\u5c11\u6216\u65e0\u6cd5\u52a0\u8f7d 7z.dll")
    } elseif ($text -match '(?i)can not open the file as.*archive|cannot open the file as.*archive|is not archive') {
        $detail = [regex]::Unescape("\u6587\u4ef6\u635f\u574f\u6216\u975e\u6709\u6548\u538b\u7f29\u5305")
    } elseif ($text -match '(?i)data error|crc failed') {
        $detail = [regex]::Unescape("\u6570\u636e\u6821\u9a8c\u9519\u8bef\uff08CRC\u5931\u8d25\u6216\u6587\u4ef6\u635f\u574f\uff09")
    } elseif ($text -match '(?i)unsupported method') {
        $detail = [regex]::Unescape("\u4e0d\u652f\u6301\u7684\u538b\u7f29\u7b97\u6cd5")
    } elseif ($text -match '(?i)access is denied|being used by another process|sharing violation') {
        $detail = [regex]::Unescape("\u6587\u4ef6\u88ab\u5360\u7528\u6216\u6743\u9650\u4e0d\u8db3")
    } elseif ($text -match '(?i)there is not enough space|no space left') {
        $detail = [regex]::Unescape("\u78c1\u76d8\u7a7a\u95f4\u4e0d\u8db3")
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
[void][int]::TryParse('{selectedCount}'.Trim(), [ref]$selectedCount)
if ($selectedCount -le 0) {
    Open-7zMainProgram
    exit 0
}

if (-not (Assert-7zReadyBeforeAction)) {
    exit 1
}

$files = Get-Clipboard -Format FileDropList
if (-not $files) {
    exit 1
}

function Convert-VolumeTo7zArg {
    param([string]$VolInput)
    if ([string]::IsNullOrWhiteSpace($VolInput)) {
        return $null
    }
    $s = $VolInput.Trim()
    if ($s -match '^([0-9]+(?:\.[0-9]+)?\s*[KMGkmg]?)\b') {
        $token = ($matches[1] -replace '\s+', '').ToUpper()
        if ($token -match '^[0-9]+(?:\.[0-9]+)?$') {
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

    while ($true) {
        $dlg = New-Object System.Windows.Forms.Form
        $dlg.Text = $addZipTitle
        $dlg.Size = New-Object System.Drawing.Size(650, 465)
        $dlg.StartPosition = "CenterScreen"
        $dlg.TopMost = $true
        $dlg.FormBorderStyle = "FixedDialog"
        $dlg.MaximizeBox = $false
        $dlg.MinimizeBox = $false

        # 左侧参数区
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
            [regex]::Unescape("0 - \u4ec5\u5b58\u50a8"),
            [regex]::Unescape("1 - \u6781\u901f\u538b\u7f29"),
            "2",
            [regex]::Unescape("3 - \u5feb\u901f\u538b\u7f29"),
            "4",
            [regex]::Unescape("5 - \u6807\u51c6\u538b\u7f29"),
            "6",
            [regex]::Unescape("7 - \u6700\u5927\u538b\u7f29"),
            "8",
            [regex]::Unescape("9 - \u6781\u9650\u538b\u7f29")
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
        [void]$cmbThreads.Items.Add("* $cpuCount")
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
        $cmbVol.DropDownStyle = [System.Windows.Forms.ComboBoxStyle]::DropDownList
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

        # 右侧上部：选项分组框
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

        # 右侧下部：加密分组框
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

        # 按完整安装版 7-Zip 的创建参数能力联动选项，禁用不适用的控件并清除残留勾选。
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
            $chkSfx.Enabled = ($is7z -and -not [string]::IsNullOrEmpty($sfxModule))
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
            $estMB = [math]::Round(($memStats.TotalMB * $pct) / 100, 0)
            $lblMemInfo.Text = "$estMB MB / $($memStats.FreeMB) MB / $($memStats.TotalMB) MB"
        }

        $cmbFmt.Add_SelectedIndexChanged($updateMethodAndMem)
        $cmbMemUse.Add_SelectedIndexChanged($updateMethodAndMem)
        & $updateMethodAndMem

        # 底部：确定 / 取消
        $btnOk = New-Object System.Windows.Forms.Button
        $btnOk.Location = New-Object System.Drawing.Point(432, 382)
        $btnOk.Size = New-Object System.Drawing.Size(88, 32)
        $btnOk.Text = $okBtnText
        $btnOk.DialogResult = [System.Windows.Forms.DialogResult]::OK
        $dlg.Controls.Add($btnOk)

        $btnCancel = New-Object System.Windows.Forms.Button
        $btnCancel.Location = New-Object System.Drawing.Point(530, 382)
        $btnCancel.Size = New-Object System.Drawing.Size(88, 32)
        $btnCancel.Text = $cancelBtnText
        $btnCancel.DialogResult = [System.Windows.Forms.DialogResult]::Cancel
        $dlg.Controls.Add($btnCancel)

        $dlg.AcceptButton = $btnOk
        $dlg.CancelButton = $btnCancel

        $dlg.Add_Shown({
            $dlg.Activate()
            $cmbFmt.Focus()
        })

        $dr = $dlg.ShowDialog()
        if ($dr -ne [System.Windows.Forms.DialogResult]::OK) {
            $dlg.Dispose()
            return $null
        }

        $p1 = $txtP1.Text
        $p2 = $txtP2.Text
        $fmtVal = [string]$cmbFmt.SelectedItem
        $lvlVal = [string]$cmbLvl.SelectedItem
        $methodRaw = ([string]$cmbMethod.SelectedItem).TrimStart('*').Trim()
        $threadsRaw = ([string]$cmbThreads.SelectedItem).TrimStart('*').Trim()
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

        $dlg.Dispose()

        if ($p1 -ne $p2) {
            Show-TopMessage -Message $pwdMismatchMsg -Title $tipTitle -Icon ([System.Windows.Forms.MessageBoxIcon]::Warning)
            continue
        }

        $mxLevel = 5
        if ($lvlVal -match '^([0-9])') {
            $mxLevel = [int]$matches[1]
        }

        $memLimitMB = [math]::Max(64, [int][math]::Floor(($memStats.TotalMB * $memPct) / 100))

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
    }
}

function Remove-PermanentDir {
    param([string]$TargetPath)
    if (-not [string]::IsNullOrEmpty($TargetPath) -and (Test-Path -LiteralPath $TargetPath)) {
        Get-ChildItem -LiteralPath $TargetPath -Force -Recurse -ErrorAction SilentlyContinue | ForEach-Object {
            try { $_.Attributes = 'Normal' } catch {}
        }
        try { (Get-Item -LiteralPath $TargetPath -Force).Attributes = 'Normal' } catch {}
        Remove-Item -LiteralPath $TargetPath -Recurse -Force -ErrorAction SilentlyContinue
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
}

function Get-OutputExtension {
    param([hashtable]$Opts)
    if ($Opts.CreateSfx -and ($Opts.Format -eq "7z")) {
        return "exe"
    }
    return $Opts.Format
}

function Remove-ArchiveAndVolumes {
    param(
        [string]$OutDir,
        [string]$BaseName,
        [string]$ExtName
    )
    $singlePath = Join-Path $OutDir "$BaseName.$ExtName"
    if (Test-Path -LiteralPath $singlePath) {
        Remove-Item -LiteralPath $singlePath -Force -ErrorAction SilentlyContinue
    }
    Get-ChildItem -LiteralPath $OutDir -Force -ErrorAction SilentlyContinue | Where-Object {
        $_.Name -like "$BaseName.$ExtName.*"
    } | ForEach-Object {
        Remove-Item -LiteralPath $_.FullName -Force -ErrorAction SilentlyContinue
    }
}

function Test-ArchiveOrVolumesExist {
    param(
        [string]$OutDir,
        [string]$BaseName,
        [string]$ExtName
    )
    $singlePath = Join-Path $OutDir "$BaseName.$ExtName"
    if (Test-Path -LiteralPath $singlePath) {
        return $true
    }
    $volMatch = Get-ChildItem -LiteralPath $OutDir -Force -ErrorAction SilentlyContinue | Where-Object {
        $_.Name -like "$BaseName.$ExtName.*"
    } | Select-Object -First 1
    return ($null -ne $volMatch)
}

function Build-7zCompressArgs {
    param(
        [hashtable]$Opts,
        [string]$OutArchivePath,
        [string[]]$InputPaths,
        [bool]$ExcludeSysFiles = $false
    )
    $argsList = New-Object System.Collections.Generic.List[string]
    $argsList.Add("a")
    $argsList.Add("-t" + $Opts.Format)
    if ($Opts.Format -ne "tar") {
        $argsList.Add("-mx=" + $Opts.Level)
    }

    if (-not [string]::IsNullOrEmpty($Opts.Method) -and ($Opts.Format -in @("7z", "zip"))) {
        $mVal = $Opts.Method.ToUpperInvariant()
        if ($mVal -eq "LZMA2") { $argsList.Add("-m0=LZMA2") }
        elseif ($mVal -eq "LZMA") { $argsList.Add("-m0=LZMA") }
        elseif ($mVal -eq "PPMD") { $argsList.Add("-m0=PPMd") }
        elseif ($mVal -eq "BZIP2") { $argsList.Add("-m0=BZip2") }
        elseif ($mVal -eq "DEFLATE") { $argsList.Add("-m0=Deflate") }
    }

    if (-not [string]::IsNullOrEmpty($Opts.Threads) -and ($Opts.Format -in @("7z", "zip"))) {
        $argsList.Add("-mmt=" + $Opts.Threads)
    }

    if ($Opts.MemLimitMB -gt 0 -and ($Opts.Format -eq "7z")) {
        $argsList.Add("-mmemuse=" + $Opts.MemLimitMB + "m")
    }

    if (-not [string]::IsNullOrEmpty($Opts.VolumeArg)) {
        $argsList.Add($Opts.VolumeArg)
    }

    if ($Opts.CreateSfx -and ($Opts.Format -eq "7z") -and -not [string]::IsNullOrEmpty($Opts.SfxModule)) {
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
        } elseif ($Opts.Format -eq "7z" -and $Opts.EncryptHeader) {
            $argsList.Add("-mhe=on")
        }
    }

    $argsList.Add($OutArchivePath)
    foreach ($p in $InputPaths) {
        $argsList.Add($p)
    }

    if ($ExcludeSysFiles) {
        $argsList.Add("-xr!Thumbs.db")
        $argsList.Add("-xr!desktop.ini")
        $argsList.Add("-xr!.DS_Store")
    }

    return $argsList.ToArray()
}

$results = New-Object System.Collections.Generic.List[string]
$idx = 0

$form = New-Object System.Windows.Forms.Form
$form.Text = $titleText
$form.Size = New-Object System.Drawing.Size(408, 140)
$form.StartPosition = "CenterScreen"
$form.TopMost = $true
$form.FormBorderStyle = "FixedDialog"
$form.MaximizeBox = $false
$form.MinimizeBox = $false

$btnZip = New-Object System.Windows.Forms.Button
$btnZip.Location = New-Object System.Drawing.Point(25, 35)
$btnZip.Size = New-Object System.Drawing.Size(100, 40)
$btnZip.Text = $zipText
$btnZip.Add_Click({ $form.Tag = "Zip"; $form.Close() })
$form.Controls.Add($btnZip)

$btnUnzip = New-Object System.Windows.Forms.Button
$btnUnzip.Location = New-Object System.Drawing.Point(143, 35)
$btnUnzip.Size = New-Object System.Drawing.Size(100, 40)
$btnUnzip.Text = $unzipText
$btnUnzip.Add_Click({ $form.Tag = "MergeUnzip"; $form.Close() })
$form.Controls.Add($btnUnzip)

$btnOpenMain = New-Object System.Windows.Forms.Button
$btnOpenMain.Location = New-Object System.Drawing.Point(261, 35)
$btnOpenMain.Size = New-Object System.Drawing.Size(105, 40)
$btnOpenMain.Text = $openMainText
$btnOpenMain.Add_Click({ $form.Tag = "OpenMain"; $form.Close() })
$form.Controls.Add($btnOpenMain)

[void]$form.ShowDialog()
$Mode = $form.Tag
if ([string]::IsNullOrEmpty($Mode)) {
    exit 0
}
if ($Mode -eq "OpenMain") {
    Open-7zMainProgram
    exit 0
}

$ZipMode = $null
if ($Mode -eq "Zip") {
    $subForm = New-Object System.Windows.Forms.Form
    $subForm.Text = $zipModeTitle
    $subForm.Size = New-Object System.Drawing.Size(320, 140)
    $subForm.StartPosition = "CenterScreen"
    $subForm.TopMost = $true
    $subForm.FormBorderStyle = "FixedDialog"
    $subForm.MaximizeBox = $false
    $subForm.MinimizeBox = $false

    $btnSep = New-Object System.Windows.Forms.Button
    $btnSep.Location = New-Object System.Drawing.Point(30, 35)
    $btnSep.Size = New-Object System.Drawing.Size(115, 40)
    $btnSep.Text = $sepZipText
    $btnSep.Add_Click({ $subForm.Tag = "Separate"; $subForm.Close() })
    $subForm.Controls.Add($btnSep)

    $btnOne = New-Object System.Windows.Forms.Button
    $btnOne.Location = New-Object System.Drawing.Point(165, 35)
    $btnOne.Size = New-Object System.Drawing.Size(115, 40)
    $btnOne.Text = $oneZipText
    $btnOne.Add_Click({ $subForm.Tag = "Single"; $subForm.Close() })
    $subForm.Controls.Add($btnOne)

    [void]$subForm.ShowDialog()
    $ZipMode = $subForm.Tag
    if ([string]::IsNullOrEmpty($ZipMode)) {
        exit 0
    }
}

$firstPath = $files[0].FullName.TrimEnd('\')
$outDir = Split-Path -Parent $firstPath

$zipOpts = $null
$archiveBase = $null
$outZip = $null

if ($Mode -eq "Zip") {
    $zipOpts = Show-ArchiveSettingsDialog -DefaultPassword ""
    if ($null -eq $zipOpts) {
        exit 0
    }
    $extName = Get-OutputExtension -Opts $zipOpts

    if ($ZipMode -eq "Single") {
        $archiveBase = Show-TopInputBox -Prompt $zipNamePrompt -Title $oneZipText -DefaultValue $defaultArchiveName
        if ($null -eq $archiveBase) {
            Show-TopMessage -Message $cancelMsg -Title $tipTitle -Icon ([System.Windows.Forms.MessageBoxIcon]::Information)
            exit 0
        }
        $archiveBase = $archiveBase.Trim()
        if ([string]::IsNullOrEmpty($archiveBase)) {
            $archiveBase = $defaultArchiveName
        }

        $outZip = Join-Path $outDir ($archiveBase + "." + $extName)
        while (Test-ArchiveOrVolumesExist -OutDir $outDir -BaseName $archiveBase -ExtName $extName) {
            Show-TopMessage -Message ($archiveBase + "." + $extName + "`r`n$dupNameMsg") -Title $tipTitle -Icon ([System.Windows.Forms.MessageBoxIcon]::Warning)
            $nextName = Show-TopInputBox -Prompt $zipNamePrompt -Title $oneZipText -DefaultValue ($archiveBase + "_1")
            if ($null -eq $nextName) {
                Show-TopMessage -Message $cancelMsg -Title $tipTitle -Icon ([System.Windows.Forms.MessageBoxIcon]::Information)
                exit 0
            }
            $nextName = $nextName.Trim()
            if ([string]::IsNullOrEmpty($nextName)) {
                $nextName = $archiveBase + "_1"
            }
            $archiveBase = $nextName
            $outZip = Join-Path $outDir ($archiveBase + "." + $extName)
        }
    }
}

$script:isPaused = $false
$script:isStopped = $false
$script:allowCloseProgForm = $false

$progForm = New-Object System.Windows.Forms.Form
$progForm.Text = $progTitle
$progForm.Size = New-Object System.Drawing.Size(650, 385)
$progForm.StartPosition = "CenterScreen"
$progForm.TopMost = $true
$progForm.FormBorderStyle = "FixedDialog"
$progForm.MaximizeBox = $false
$progForm.MinimizeBox = $true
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
$listView.Size = New-Object System.Drawing.Size(606, 276)
$listView.View = [System.Windows.Forms.View]::Details
$listView.FullRowSelect = $true
$listView.GridLines = $true
[void]$listView.Columns.Add($colIdxText, 55)
[void]$listView.Columns.Add($colNameText, 210)
[void]$listView.Columns.Add($colStatusText, 335)
$progForm.Controls.Add($listView)

$btnPause = New-Object System.Windows.Forms.Button
$btnPause.Location = New-Object System.Drawing.Point(290, 302)
$btnPause.Size = New-Object System.Drawing.Size(95, 32)
$btnPause.Text = $pauseBtnText
$progForm.Controls.Add($btnPause)

$btnStop = New-Object System.Windows.Forms.Button
$btnStop.Location = New-Object System.Drawing.Point(398, 302)
$btnStop.Size = New-Object System.Drawing.Size(105, 32)
$btnStop.Text = $stopBtnText
$progForm.Controls.Add($btnStop)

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

$rowMap = @{}
$rowCounter = 0
foreach ($f in $files) {
    $rowCounter++
    $fName = Split-Path -Leaf ($f.FullName.TrimEnd('\'))
    $lvi = New-Object System.Windows.Forms.ListViewItem("$rowCounter")
    [void]$lvi.SubItems.Add($fName)
    [void]$lvi.SubItems.Add($waitStatusText)
    [void]$listView.Items.Add($lvi)
    $rowMap[$rowCounter] = $lvi
}

function Set-ProgressStatus {
    param(
        [int]$RowIndex,
        [string]$StatusText
    )
    if ($rowMap.ContainsKey($RowIndex)) {
        $targetRow = $rowMap[$RowIndex]
        $targetRow.SubItems[2].Text = $StatusText
        $targetRow.EnsureVisible()
    }
    $progForm.Refresh()
    [System.Windows.Forms.Application]::DoEvents()
}

function Wait-IfPausedOrStopped {
    param([int]$ActiveRow = 0)
    $prevStatus = $null
    if ($ActiveRow -gt 0 -and $rowMap.ContainsKey($ActiveRow)) {
        $prevStatus = $rowMap[$ActiveRow].SubItems[2].Text
    }
    while ($script:isPaused -and (-not $script:isStopped)) {
        if ($ActiveRow -gt 0 -and $rowMap.ContainsKey($ActiveRow) -and $rowMap[$ActiveRow].SubItems[2].Text -ne $pausedStatusText) {
            $rowMap[$ActiveRow].SubItems[2].Text = $pausedStatusText
        }
        $progForm.Refresh()
        [System.Windows.Forms.Application]::DoEvents()
        Start-Sleep -Milliseconds 120
    }
    if (-not $script:isStopped -and $ActiveRow -gt 0 -and $rowMap.ContainsKey($ActiveRow) -and $null -ne $prevStatus) {
        if ($rowMap[$ActiveRow].SubItems[2].Text -eq $pausedStatusText) {
            $rowMap[$ActiveRow].SubItems[2].Text = $prevStatus
            $progForm.Refresh()
            [System.Windows.Forms.Application]::DoEvents()
        }
    }
    return (-not $script:isStopped)
}

function Mark-RemainingAsStopped {
    param([int]$StartIndex)
    for ($k = $StartIndex; $k -le $files.Count; $k++) {
        $kName = Split-Path -Leaf ($files[$k - 1].FullName.TrimEnd('\'))
        $msg = "$errMark $reasonStopped"
        Set-ProgressStatus -RowIndex $k -StatusText $msg
        $results.Add("$k $kName - $msg")
    }
}

$progForm.Show()
$progForm.Refresh()
[System.Windows.Forms.Application]::DoEvents()

if ($Mode -eq "MergeUnzip") {
    $mergeDir = Join-Path $outDir ([regex]::Unescape("\u89e3\u538b\u5408\u5e76"))
    if (-not (Test-Path -LiteralPath $mergeDir)) {
        New-Item -ItemType Directory -Path $mergeDir -Force | Out-Null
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

        if (-not (Test-IsSupportedArchiveFile -FullPath $fullPath -IsDirectory $isDir)) {
            $msg = "$errMark $reasonNotArchive"
            Set-ProgressStatus -RowIndex $idx -StatusText $msg
            $results.Add("$idx $pkgName - $msg")
            continue
        }

        Set-ProgressStatus -RowIndex $idx -StatusText $runningUnzipText
        $stageDir = Join-Path $mergeDir (".__tmp_" + [guid]::NewGuid().ToString("N"))
        New-Item -ItemType Directory -Path $stageDir -Force | Out-Null

        # 7z 与 ZIP 的无密码检测方式不同：不能用虚构密码探测 7z，
        # 否则未加密的 7z 也可能被误判为需要密码。
        $is7zArchive = ($pkgName -match '(?i)\.7z(?:\.\d{3,})?$')
        $isZipArchive = ($pkgName -match '(?i)\.zip(?:\.\d{3,})?$')
        $isEncrypted7z = $false
        $isPasswordRequired = $false
        $usedBatchThisItem = $false
        $extractExitCode = 0

        if ($is7zArchive) {
            # 技术列表可识别普通文件加密；加密文件头时，无密码列目录也会报 encrypted/wrong password。
            $listOutput = @(& $z7 l -slt $fullPath 2>&1)
            $listExitCode = $LASTEXITCODE
            $listText = ($listOutput | ForEach-Object { [string]$_ }) -join "`n"
            $isEncrypted7z = ($listText -match '(?im)^Encrypted\s*=\s*\+$' -or
                              $listText -match '(?i)encrypted archive|wrong password|password is required|enter password|密码|加密|密碼')

            if ($applyBatchPwd -and -not [string]::IsNullOrEmpty($batchPwd)) {
                $usedBatchThisItem = $true
                $z7Args = @("x", $fullPath, "-o$stageDir", "-y", ("-p" + $batchPwd))
                $last7zOutput = @(& $z7 @z7Args 2>&1)
                $extractExitCode = $LASTEXITCODE
            } elseif ($isEncrypted7z) {
                # 直接进入密码输入，不先用假密码试解压。
                $extractExitCode = 1
            } else {
                # 未加密 7z：不传 -p 参数正常解压。
                $z7Args = @("x", $fullPath, "-o$stageDir", "-y")
                $last7zOutput = @(& $z7 @z7Args 2>&1)
                $extractExitCode = $LASTEXITCODE
            }
        } elseif ($isZipArchive) {
            # ZIP 可能加密：沿用原有探测方式，保持 ZIP 密码兼容性。
            if ($applyBatchPwd -and (-not [string]::IsNullOrEmpty($batchPwd))) {
                $usedBatchThisItem = $true
                $z7Args = @("x", $fullPath, "-o$stageDir", "-mcp=936", "-y", ("-p" + $batchPwd))
            } else {
                $z7Args = @("x", $fullPath, "-o$stageDir", "-mcp=936", "-y", "-p__TRY_NO_PWD__")
            }
            $zipOutput = @(& $z7 @z7Args 2>&1)
            $last7zOutput = $zipOutput
            $extractExitCode = $LASTEXITCODE
            $zipText = ($zipOutput | ForEach-Object { [string]$_ }) -join "`n"
            $isPasswordRequired = ($zipText -match '(?i)wrong password|password is required|enter password|encrypted|密码|加密|密碼')
        } else {
            # 其他完整格式先正常解压；仅当 7-Zip 明确报告密码/加密时才进入密码输入流程。
            $z7Args = @("x", $fullPath, "-o$stageDir", "-y")
            $otherOutput = @(& $z7 @z7Args 2>&1)
            $last7zOutput = $otherOutput
            $extractExitCode = $LASTEXITCODE
            $otherText = ($otherOutput | ForEach-Object { [string]$_ }) -join "`n"
            $isPasswordRequired = ($otherText -match '(?i)wrong password|password is required|enter password|encrypted|密码|加密|密碼')
        }

        if ($script:isStopped) {
            Remove-PermanentDir -TargetPath $stageDir
            Mark-RemainingAsStopped -StartIndex $idx
            break
        }

        $skipped = $false
        # 7z 未加密包解压失败时，不能误报密码错误；只有确认加密或原有格式探测失败才询问密码。
        $shouldAskPassword = ($isEncrypted7z -or $isPasswordRequired)
        if ($extractExitCode -ne 0 -and $shouldAskPassword) {
            $firstAsk = $true
            while ($extractExitCode -ne 0) {
                Remove-PermanentDir -TargetPath $stageDir
                New-Item -ItemType Directory -Path $stageDir -Force | Out-Null

                if (-not (Wait-IfPausedOrStopped -ActiveRow $idx)) {
                    $skipped = $true
                    break
                }

                if (-not $firstAsk -or $usedBatchThisItem) {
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
                if ($is7zArchive) {
                    # 7z 不指定 -mcp=936，避免改变密码/文件名字符集处理。
                    $z7ArgsRetry = @("x", $fullPath, "-o$stageDir", "-y", ("-p" + $tryPwd))
                } elseif ($isZipArchive) {
                    # 仅 ZIP 沿用原有代码页参数，保持已验证的 ZIP 密码兼容性。
                    $z7ArgsRetry = @("x", $fullPath, "-o$stageDir", "-mcp=936", "-y", ("-p" + $tryPwd))
                } else {
                    $z7ArgsRetry = @("x", $fullPath, "-o$stageDir", "-y", ("-p" + $tryPwd))
                }
                $last7zOutput = @(& $z7 @z7ArgsRetry 2>&1)
                $extractExitCode = $LASTEXITCODE

                if ($script:isStopped) {
                    $skipped = $true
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
            $msg = "$errMark $reasonPwdOrSkip"
            Set-ProgressStatus -RowIndex $idx -StatusText $msg
            $results.Add("$idx $pkgName - $msg")
        } elseif ($extractExitCode -ne 0) {
            Remove-PermanentDir -TargetPath $stageDir
            $detailReason = Format-7zFailureReason -BaseReason $reasonUnzipErr -ExitCode $extractExitCode -OutputLines $last7zOutput
            $msg = "$errMark $detailReason"
            Set-ProgressStatus -RowIndex $idx -StatusText $msg
            $results.Add("$idx $pkgName - $msg")
        } else {
            Get-ChildItem -LiteralPath $stageDir -Force | ForEach-Object {
                $destPath = Join-Path $mergeDir $_.Name
                if (Test-Path -LiteralPath $destPath) {
                    if ($_.PSIsContainer) {
                        Get-ChildItem -LiteralPath $_.FullName -Force -Recurse | ForEach-Object {
                            $rel = $_.FullName.Substring($stageDir.Length).TrimStart('\')
                            $targetItem = Join-Path $mergeDir $rel
                            if ($_.PSIsContainer) {
                                if (-not (Test-Path -LiteralPath $targetItem)) {
                                    New-Item -ItemType Directory -Path $targetItem -Force | Out-Null
                                }
                            } else {
                                Move-Item -LiteralPath $_.FullName -Destination $targetItem -Force
                            }
                        }
                    } else {
                        Move-Item -LiteralPath $_.FullName -Destination $destPath -Force
                    }
                } else {
                    Move-Item -LiteralPath $_.FullName -Destination $destPath -Force
                }
            }
            Remove-PermanentDir -TargetPath $stageDir
            Set-ProgressStatus -RowIndex $idx -StatusText $okMark
            $results.Add("$idx $pkgName - $okMark")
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

            if ($isDir) {
                $validTargets.Add($fullPath)
                $validIndices.Add($idx)
                Set-ProgressStatus -RowIndex $idx -StatusText $runningZipText
            } else {
                $ext = [System.IO.Path]::GetExtension($fullPath)
                # 7-Zip 的 a（Add）命令可添加任意扩展名的普通文件；不按扩展名排除可执行文件或已有压缩包。
                if ($itemName -notin @("Thumbs.db", "desktop.ini", ".DS_Store")) {
                    $validTargets.Add($fullPath)
                    $validIndices.Add($idx)
                    Set-ProgressStatus -RowIndex $idx -StatusText $runningZipText
                } else {
                    $msg = "$errMark $reasonFilterSkip"
                    Set-ProgressStatus -RowIndex $idx -StatusText $msg
                    $results.Add("$idx $itemName - $msg")
                }
            }
        }

        if ($validTargets.Count -gt 0 -and (-not $script:isStopped)) {
            $z7Args = Build-7zCompressArgs -Opts $zipOpts -OutArchivePath $outZip -InputPaths $validTargets.ToArray() -ExcludeSysFiles $true
            $last7zOutput = @(& $z7 @z7Args 2>&1)

            if ($script:isStopped) {
                Remove-ArchiveAndVolumes -OutDir $outDir -BaseName $archiveBase -ExtName $extName
                foreach ($vIdx in $validIndices) {
                    $vName = Split-Path -Leaf ($files[$vIdx - 1].FullName.TrimEnd('\'))
                    $msg = "$errMark $reasonStopped"
                    Set-ProgressStatus -RowIndex $vIdx -StatusText $msg
                    $results.Add("$vIdx $vName - $msg")
                }
            } elseif ($LASTEXITCODE -eq 0) {
                if ($zipOpts.DeleteSource) {
                    foreach ($srcPath in $validTargets) {
                        Remove-PermanentTarget -TargetPath $srcPath
                    }
                }
                foreach ($vIdx in $validIndices) {
                    $vName = Split-Path -Leaf ($files[$vIdx - 1].FullName.TrimEnd('\'))
                    Set-ProgressStatus -RowIndex $vIdx -StatusText $okMark
                    $results.Add("$vIdx $vName - $okMark")
                }
            } else {
                Remove-ArchiveAndVolumes -OutDir $outDir -BaseName $archiveBase -ExtName $extName
                $detailZipReason = Format-7zFailureReason -BaseReason $reasonZipErr -ExitCode $LASTEXITCODE -OutputLines $last7zOutput
                foreach ($vIdx in $validIndices) {
                    $vName = Split-Path -Leaf ($files[$vIdx - 1].FullName.TrimEnd('\'))
                    $msg = "$errMark $detailZipReason"
                    Set-ProgressStatus -RowIndex $vIdx -StatusText $msg
                    $results.Add("$vIdx $vName - $msg")
                }
            }
        } elseif (-not $script:isStopped -and $results.Count -eq 0) {
            $script:allowCloseProgForm = $true
            $progForm.Close()
            $progForm.Dispose()
            Show-TopMessage -Message $noValidMsg -Title $tipTitle -Icon ([System.Windows.Forms.MessageBoxIcon]::Warning)
            exit 0
        }
    } else {
        foreach ($item in $files) {
            $idx++
            if (-not (Wait-IfPausedOrStopped -ActiveRow $idx)) {
                Mark-RemainingAsStopped -StartIndex $idx
                break
            }

            $fullPath = $item.FullName.TrimEnd('\')
            $itemDir = Split-Path -Parent $fullPath
            $itemName = Split-Path -Leaf $fullPath

            Set-ProgressStatus -RowIndex $idx -StatusText $runningZipText

            if ($item -is [System.IO.DirectoryInfo] -or (Test-Path -LiteralPath $fullPath -PathType Container)) {
                $targetBase = $itemName
                $targetZip = Join-Path $itemDir ($targetBase + "." + $extName)
                $skipDup = $false

                while (Test-ArchiveOrVolumesExist -OutDir $itemDir -BaseName $targetBase -ExtName $extName) {
                    if (-not (Wait-IfPausedOrStopped -ActiveRow $idx)) {
                        $skipDup = $true
                        break
                    }
                    Set-ProgressStatus -RowIndex $idx -StatusText $waitNameStatusText
                    Show-TopMessage -Message ($targetBase + "." + $extName + "`r`n$dupNameMsg") -Title $tipTitle -Icon ([System.Windows.Forms.MessageBoxIcon]::Warning)
                    $newBase = Show-TopInputBox -Prompt "$itemName`r`n$sepDupPrompt" -Title $sepZipText -DefaultValue ($targetBase + "_1")
                    if ([string]::IsNullOrWhiteSpace($newBase)) {
                        $skipDup = $true
                        break
                    }
                    $targetBase = $newBase.Trim()
                    $targetZip = Join-Path $itemDir ($targetBase + "." + $extName)
                }

                if ($script:isStopped) {
                    Mark-RemainingAsStopped -StartIndex $idx
                    break
                }

                if ($skipDup) {
                    $msg = "$errMark $reasonDupSkip"
                    Set-ProgressStatus -RowIndex $idx -StatusText $msg
                    $results.Add("$idx $itemName - $msg")
                    continue
                }

                if (-not (Wait-IfPausedOrStopped -ActiveRow $idx)) {
                    Mark-RemainingAsStopped -StartIndex $idx
                    break
                }

                Set-ProgressStatus -RowIndex $idx -StatusText $runningZipText
                $z7Args = Build-7zCompressArgs -Opts $zipOpts -OutArchivePath $targetZip -InputPaths @($fullPath) -ExcludeSysFiles $true
                $last7zOutput = @(& $z7 @z7Args 2>&1)

                if ($script:isStopped) {
                    Remove-ArchiveAndVolumes -OutDir $itemDir -BaseName $targetBase -ExtName $extName
                    Mark-RemainingAsStopped -StartIndex $idx
                    break
                }

                if ($LASTEXITCODE -eq 0) {
                    if ($zipOpts.DeleteSource) {
                        Remove-PermanentTarget -TargetPath $fullPath
                    }
                    Set-ProgressStatus -RowIndex $idx -StatusText $okMark
                    $results.Add("$idx $itemName - $okMark")
                } else {
                    Remove-ArchiveAndVolumes -OutDir $itemDir -BaseName $targetBase -ExtName $extName
                    $detailZipReason = Format-7zFailureReason -BaseReason $reasonZipErr -ExitCode $LASTEXITCODE -OutputLines $last7zOutput
                    $msg = "$errMark $detailZipReason"
                    Set-ProgressStatus -RowIndex $idx -StatusText $msg
                    $results.Add("$idx $itemName - $msg")
                }
            } else {
                $baseName = [System.IO.Path]::GetFileNameWithoutExtension($fullPath)
                $ext = [System.IO.Path]::GetExtension($fullPath)
                # 7-Zip 的 a（Add）命令可添加任意扩展名的普通文件；不按扩展名排除可执行文件或已有压缩包。
                if ($itemName -notin @("Thumbs.db", "desktop.ini", ".DS_Store")) {
                    $targetBase = $baseName
                    $targetZip = Join-Path $itemDir ($targetBase + "." + $extName)
                    $skipDup = $false

                    while (Test-ArchiveOrVolumesExist -OutDir $itemDir -BaseName $targetBase -ExtName $extName) {
                        if (-not (Wait-IfPausedOrStopped -ActiveRow $idx)) {
                            $skipDup = $true
                            break
                        }
                        Set-ProgressStatus -RowIndex $idx -StatusText $waitNameStatusText
                        Show-TopMessage -Message ($targetBase + "." + $extName + "`r`n$dupNameMsg") -Title $tipTitle -Icon ([System.Windows.Forms.MessageBoxIcon]::Warning)
                        $newBase = Show-TopInputBox -Prompt "$itemName`r`n$sepDupPrompt" -Title $sepZipText -DefaultValue ($targetBase + "_1")
                        if ([string]::IsNullOrWhiteSpace($newBase)) {
                            $skipDup = $true
                            break
                        }
                        $targetBase = $newBase.Trim()
                        $targetZip = Join-Path $itemDir ($targetBase + "." + $extName)
                    }

                    if ($script:isStopped) {
                        Mark-RemainingAsStopped -StartIndex $idx
                        break
                    }

                    if ($skipDup) {
                        $msg = "$errMark $reasonDupSkip"
                        Set-ProgressStatus -RowIndex $idx -StatusText $msg
                        $results.Add("$idx $itemName - $msg")
                        continue
                    }

                    if (-not (Wait-IfPausedOrStopped -ActiveRow $idx)) {
                        Mark-RemainingAsStopped -StartIndex $idx
                        break
                    }

                    Set-ProgressStatus -RowIndex $idx -StatusText $runningZipText
                    $z7Args = Build-7zCompressArgs -Opts $zipOpts -OutArchivePath $targetZip -InputPaths @($fullPath) -ExcludeSysFiles $false
                    $last7zOutput = @(& $z7 @z7Args 2>&1)

                    if ($script:isStopped) {
                        Remove-ArchiveAndVolumes -OutDir $itemDir -BaseName $targetBase -ExtName $extName
                        Mark-RemainingAsStopped -StartIndex $idx
                        break
                    }

                    if ($LASTEXITCODE -eq 0) {
                        if ($zipOpts.DeleteSource) {
                            Remove-PermanentTarget -TargetPath $fullPath
                        }
                        Set-ProgressStatus -RowIndex $idx -StatusText $okMark
                        $results.Add("$idx $itemName - $okMark")
                    } else {
                        Remove-ArchiveAndVolumes -OutDir $itemDir -BaseName $targetBase -ExtName $extName
                        $detailZipReason = Format-7zFailureReason -BaseReason $reasonZipErr -ExitCode $LASTEXITCODE -OutputLines $last7zOutput
                        $msg = "$errMark $detailZipReason"
                        Set-ProgressStatus -RowIndex $idx -StatusText $msg
                        $results.Add("$idx $itemName - $msg")
                    }
                } else {
                    $msg = "$errMark $reasonFilterSkip"
                    Set-ProgressStatus -RowIndex $idx -StatusText $msg
                    $results.Add("$idx $itemName - $msg")
                }
            }
        }
    }
}

$script:allowCloseProgForm = $true
$progForm.Close()
$progForm.Dispose()

$summaryText = ($results -join "`r`n")
Show-TopMessage -Message $summaryText -Title $tipTitle -Icon ([System.Windows.Forms.MessageBoxIcon]::Information)
