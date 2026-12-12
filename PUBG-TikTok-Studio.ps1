<#
    PUBG Mobile & TikTok LIVE Studio - 115+ FPS Yayın Kilidi
    ---------------------------------------------------------
    Windows 10 / 11 - PowerShell 5.1 - Windows Forms GUI - Tek dosya

    KESİN KURAL: Bu uygulama ekran çözünürlüğüne, DPI ölçeklendirmeye,
    F11 / tam ekran ayarlarına ve pencere konumlarına DOKUNMAZ.
    Yalnızca arka plan servis/işlem, güç planı, işlem önceliği,
    GPU tercihi ve Oyun Modu ayarlarını değiştirir. Hepsi geri alınabilir.
#>

# ------------------------------------------------------------------
# 0) Yönetici yetkisi (Administrator) - değilse kendini yükseltir
# ------------------------------------------------------------------
$principal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    $self = $PSCommandPath
    if ([string]::IsNullOrEmpty($self)) {
        # .exe olarak derlenmişse kendi yolunu yükseltilmiş başlat
        $exe = [System.Diagnostics.Process]::GetCurrentProcess().MainModule.FileName
        Start-Process -FilePath $exe -Verb RunAs
    } else {
        Start-Process -FilePath "powershell.exe" -Verb RunAs -ArgumentList "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$self`""
    }
    exit
}

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[System.Windows.Forms.Application]::EnableVisualStyles()

# ------------------------------------------------------------------
# Yerel (native) yardımcılar: RAM önbellek temizliği + pencere küçültme
# ------------------------------------------------------------------
if (-not ("YayinKilidi.Native" -as [type])) {
Add-Type -Language CSharp -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
namespace YayinKilidi {
  public static class Native {
    [DllImport("psapi.dll")] public static extern bool EmptyWorkingSet(IntPtr hProcess);
    [DllImport("ntdll.dll")] static extern uint NtSetSystemInformation(int infoClass, ref int info, int length);
    [DllImport("user32.dll")] public static extern bool ShowWindowAsync(IntPtr hWnd, int nCmdShow);
    [DllImport("user32.dll")] public static extern bool IsIconic(IntPtr hWnd);
    [DllImport("kernel32.dll")] static extern IntPtr GetCurrentProcess();
    [DllImport("advapi32.dll", SetLastError = true)] static extern bool OpenProcessToken(IntPtr h, uint access, out IntPtr token);
    [DllImport("advapi32.dll", SetLastError = true, CharSet = CharSet.Unicode)] static extern bool LookupPrivilegeValue(string sys, string name, out long luid);
    [StructLayout(LayoutKind.Sequential, Pack = 4)] struct TokPriv { public int Count; public long Luid; public int Attr; }
    [DllImport("advapi32.dll", SetLastError = true)] static extern bool AdjustTokenPrivileges(IntPtr token, bool disableAll, ref TokPriv newState, int len, IntPtr prev, IntPtr retLen);

    public static bool EnablePrivilege(string name) {
      IntPtr token;
      if (!OpenProcessToken(GetCurrentProcess(), 0x0020 | 0x0008, out token)) return false;
      TokPriv tp; tp.Count = 1; tp.Attr = 2;
      if (!LookupPrivilegeValue(null, name, out tp.Luid)) return false;
      return AdjustTokenPrivileges(token, false, ref tp, 0, IntPtr.Zero, IntPtr.Zero);
    }
    // 80 = SystemMemoryListInformation ; 4 = MemoryPurgeStandbyList
    public static uint PurgeStandbyList() {
      EnablePrivilege("SeProfileSingleProcessPrivilege");
      int cmd = 4;
      return NtSetSystemInformation(80, ref cmd, 4);
    }
  }
}
"@
}

# ------------------------------------------------------------------
# Sabitler
# ------------------------------------------------------------------
$AppTitle    = "PUBG Mobile & TikTok LIVE Studio - 115+ FPS Yayın Kilidi"
$DataDir     = Join-Path $env:ProgramData "PubgTikTokYayinKilidi"
$BackupFile  = Join-Path $DataDir "yedek.xml"
$GpuKey      = "HKCU:\Software\Microsoft\DirectX\UserGpuPreferences"
$HvciKey     = "HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\HypervisorEnforcedCodeIntegrity"
$HighPerfGuid = "8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c"
$BalancedGuid = "381b4222-f694-41f0-9685-ff5bb260df2e"

# GameLoop motor işlemleri (yüksek öncelik + GPU tercihi)
$GameLoopEngineNames = @("GLABoxHeadless","AndroidEmulatorEn","AndroidEmulatorEx","AndroidEmulator","GameLoopVm","aow_exe")
# GameLoop'a ait tüm işlemler (kapatılmayacak)
$GameLoopAllNames    = $GameLoopEngineNames + @("AppMarket","GameLoop","QMEmulatorService","TBSWebRenderer","syzs_dl_svr")
# TikTok LIVE Studio işlem adları
$TikTokNames         = @("TikTok LIVE Studio","TikTok LIVE Studio Launcher","TikTokLIVEStudio","TikTokLiveStudio")
# PUBG oyun penceresi işlemleri (yalnızca oyun açıkken çalışır)
$PubgWindowNames     = @("AndroidEmulatorEn","AndroidEmulatorEx","AndroidEmulator","aow_exe")
# PUBG Mobile paket adı (Türkiye / Global sürüm)
$PubgPackage         = "com.tencent.ig"

# Kapatılacak FPS düşmanları (tarayıcılar, bulut, asistan, diğer emülatörler)
$KillList = @(
    "msedge","chrome","firefox","opera","opera_gx","brave","vivaldi","yandex",
    "OneDrive","Copilot","M365Copilot","MEmu","MEmuHeadless","MEmuConsole",
    "Widgets","WidgetService","PhoneExperienceHost","YourPhone","Cortana"
)

# ------------------------------------------------------------------
# Arayüz (Koyu tema) - yalnızca bu pencere; sistem DPI ayarına dokunulmaz
# ------------------------------------------------------------------
$cBg      = [System.Drawing.Color]::FromArgb(16,16,22)
$cPanel   = [System.Drawing.Color]::FromArgb(26,26,36)
$cText    = [System.Drawing.Color]::FromArgb(230,230,240)
$cMuted   = [System.Drawing.Color]::FromArgb(140,140,160)
$cGreen   = [System.Drawing.Color]::FromArgb(57,255,140)
$cBlue    = [System.Drawing.Color]::FromArgb(80,180,255)
$cYellow  = [System.Drawing.Color]::FromArgb(255,205,70)
$cRed     = [System.Drawing.Color]::FromArgb(255,90,100)
$cAccent  = [System.Drawing.Color]::FromArgb(254,44,85)   # TikTok kırmızısı
$cAccent2 = [System.Drawing.Color]::FromArgb(37,244,238)  # TikTok turkuazı

$form = New-Object System.Windows.Forms.Form
$form.Text = $AppTitle
$form.StartPosition = "CenterScreen"
$form.ClientSize = New-Object System.Drawing.Size(820, 700)
$form.MinimumSize = New-Object System.Drawing.Size(700, 600)
$form.BackColor = $cBg
$form.ForeColor = $cText
$form.Font = New-Object System.Drawing.Font("Segoe UI", 9.5)
$form.AutoScaleMode = [System.Windows.Forms.AutoScaleMode]::Font

$lblTitle = New-Object System.Windows.Forms.Label
$lblTitle.Text = "PUBG MOBILE  ×  TIKTOK LIVE STUDIO"
$lblTitle.Font = New-Object System.Drawing.Font("Segoe UI", 20, [System.Drawing.FontStyle]::Bold)
$lblTitle.ForeColor = $cAccent2
$lblTitle.AutoSize = $true
$lblTitle.Location = New-Object System.Drawing.Point(24, 18)
$form.Controls.Add($lblTitle)

$lblSub = New-Object System.Windows.Forms.Label
$lblSub.Text = "115+ FPS Yayın Kilidi  •  Çözünürlük / DPI / tam ekran / pencere konumu DEĞİŞTİRİLMEZ"
$lblSub.ForeColor = $cMuted
$lblSub.AutoSize = $true
$lblSub.Location = New-Object System.Drawing.Point(27, 62)
$form.Controls.Add($lblSub)

# Adım göstergeleri
$stepNames = @(
    "1. Arka Plan FPS Düşmanlarını Temizle",
    "2. Sanallaştırma Çakışması (vmcompute & Hyper-V) Kapatıcı",
    "3. CPU Öncelik ve Güç Kilidi (Yüksek Performans)",
    "4. GPU (Ekran Kartı) Tam Güç Zorlayıcı",
    "5. Sadece TikTok LIVE Studio ve GameLoop Başlatıcı"
)
$stepLabels = @()
$pnlSteps = New-Object System.Windows.Forms.Panel
$pnlSteps.BackColor = $cPanel
$pnlSteps.Location = New-Object System.Drawing.Point(24, 92)
$pnlSteps.Size = New-Object System.Drawing.Size(772, 150)
$pnlSteps.Anchor = "Top,Left,Right"
$form.Controls.Add($pnlSteps)
for ($i = 0; $i -lt $stepNames.Count; $i++) {
    $l = New-Object System.Windows.Forms.Label
    $l.Text = "○  " + $stepNames[$i]
    $l.ForeColor = $cMuted
    $l.Font = New-Object System.Drawing.Font("Segoe UI", 10.5)
    $l.AutoSize = $true
    $l.Location = New-Object System.Drawing.Point(16, (12 + $i * 26))
    $pnlSteps.Controls.Add($l)
    $stepLabels += $l
}

$btnStart = New-Object System.Windows.Forms.Button
$btnStart.Text = "YAYIN MODUNU BAŞLAT - 115+ FPS KİLİDİ"
$btnStart.Font = New-Object System.Drawing.Font("Segoe UI", 16, [System.Drawing.FontStyle]::Bold)
$btnStart.ForeColor = [System.Drawing.Color]::White
$btnStart.BackColor = $cAccent
$btnStart.FlatStyle = "Flat"
$btnStart.FlatAppearance.BorderSize = 0
$btnStart.Location = New-Object System.Drawing.Point(24, 256)
$btnStart.Size = New-Object System.Drawing.Size(772, 72)
$btnStart.Anchor = "Top,Left,Right"
$btnStart.Cursor = [System.Windows.Forms.Cursors]::Hand
$form.Controls.Add($btnStart)

$btnRestore = New-Object System.Windows.Forms.Button
$btnRestore.Text = "Ayarları Varsayılana Döndür"
$btnRestore.ForeColor = $cText
$btnRestore.BackColor = [System.Drawing.Color]::FromArgb(45,45,60)
$btnRestore.FlatStyle = "Flat"
$btnRestore.FlatAppearance.BorderColor = [System.Drawing.Color]::FromArgb(80,80,100)
$btnRestore.Location = New-Object System.Drawing.Point(24, 338)
$btnRestore.Size = New-Object System.Drawing.Size(230, 34)
$btnRestore.Cursor = [System.Windows.Forms.Cursors]::Hand
$form.Controls.Add($btnRestore)

$chkLock = New-Object System.Windows.Forms.CheckBox
$chkLock.Text = "Öncelik kilidini canlı tut (yeniden açılan işlemlere de uygula)"
$chkLock.ForeColor = $cText
$chkLock.Checked = $true
$chkLock.AutoSize = $true
$chkLock.Location = New-Object System.Drawing.Point(270, 345)
$form.Controls.Add($chkLock)

$progress = New-Object System.Windows.Forms.ProgressBar
$progress.Location = New-Object System.Drawing.Point(24, 382)
$progress.Size = New-Object System.Drawing.Size(772, 10)
$progress.Anchor = "Top,Left,Right"
$progress.Maximum = 5
$form.Controls.Add($progress)

$lblLog = New-Object System.Windows.Forms.Label
$lblLog.Text = "CANLI DURUM PANELİ"
$lblLog.ForeColor = $cMuted
$lblLog.Font = New-Object System.Drawing.Font("Segoe UI", 8.5, [System.Drawing.FontStyle]::Bold)
$lblLog.AutoSize = $true
$lblLog.Location = New-Object System.Drawing.Point(24, 402)
$form.Controls.Add($lblLog)

$log = New-Object System.Windows.Forms.RichTextBox
$log.Location = New-Object System.Drawing.Point(24, 422)
$log.Size = New-Object System.Drawing.Size(772, 260)
$log.Anchor = "Top,Bottom,Left,Right"
$log.BackColor = [System.Drawing.Color]::FromArgb(8,8,12)
$log.ForeColor = $cText
$log.BorderStyle = "None"
$log.ReadOnly = $true
$log.Font = New-Object System.Drawing.Font("Consolas", 9.5)
$form.Controls.Add($log)

# ------------------------------------------------------------------
# Yardımcı fonksiyonlar
# ------------------------------------------------------------------
function Write-Log {
    param([string]$Text, [ValidateSet("ok","info","warn","err","head")][string]$Type = "info")
    $color = switch ($Type) { "ok" {$cGreen} "info" {$cBlue} "warn" {$cYellow} "err" {$cRed} "head" {$cAccent2} }
    $prefix = switch ($Type) { "ok" {"[✓] "} "info" {"[i] "} "warn" {"[!] "} "err" {"[x] "} "head" {"▶ "} }
    $log.SelectionStart = $log.TextLength
    $log.SelectionLength = 0
    $log.SelectionColor = $cMuted
    $log.AppendText((Get-Date -Format "HH:mm:ss") + "  ")
    $log.SelectionColor = $color
    $log.AppendText($prefix + $Text + [Environment]::NewLine)
    $log.ScrollToCaret()
    [System.Windows.Forms.Application]::DoEvents()
}

function Wait-Ui([double]$Seconds) {
    $end = (Get-Date).AddSeconds($Seconds)
    while ((Get-Date) -lt $end) { [System.Windows.Forms.Application]::DoEvents(); Start-Sleep -Milliseconds 100 }
}

function Set-StepState([int]$Index, [string]$State) {
    $l = $stepLabels[$Index]
    switch ($State) {
        "run"  { $l.Text = "◐  " + $stepNames[$Index]; $l.ForeColor = $cYellow }
        "done" { $l.Text = "●  " + $stepNames[$Index]; $l.ForeColor = $cGreen }
        "warn" { $l.Text = "◑  " + $stepNames[$Index]; $l.ForeColor = $cYellow }
        default { $l.Text = "○  " + $stepNames[$Index]; $l.ForeColor = $cMuted }
    }
    [System.Windows.Forms.Application]::DoEvents()
}

# --- Yedek (ilk çalıştırmadaki orijinal değerler saklanır, üzerine yazılmaz)
$script:Backup = @{}
function Load-Backup {
    if (Test-Path $BackupFile) {
        try { $script:Backup = Import-Clixml -Path $BackupFile } catch { $script:Backup = @{} }
    } else { $script:Backup = @{} }
    if ($null -eq $script:Backup.Gpu) { $script:Backup.Gpu = @{} }
}
function Save-Backup {
    if (-not (Test-Path $DataDir)) { New-Item -ItemType Directory -Path $DataDir -Force | Out-Null }
    $script:Backup | Export-Clixml -Path $BackupFile -Force
}
function Remember([string]$Key, $Value) {
    if (-not $script:Backup.ContainsKey($Key)) { $script:Backup[$Key] = $Value }
}
function Get-RegValue([string]$Path, [string]$Name) {
    try { return (Get-ItemProperty -Path $Path -Name $Name -ErrorAction Stop).$Name } catch { return $null }
}
function Set-RegDword([string]$Path, [string]$Name, [int]$Value) {
    if (-not (Test-Path $Path)) { New-Item -Path $Path -Force | Out-Null }
    New-ItemProperty -Path $Path -Name $Name -Value $Value -PropertyType DWord -Force | Out-Null
}
function Restore-RegDword([string]$Path, [string]$Name, $Value) {
    if ($null -eq $Value) { Remove-ItemProperty -Path $Path -Name $Name -ErrorAction SilentlyContinue }
    else { Set-RegDword $Path $Name ([int]$Value) }
}

function Test-Protected([System.Diagnostics.Process]$p) {
    $n = $p.ProcessName
    if ($GameLoopAllNames -contains $n) { return $true }
    if ($TikTokNames -contains $n) { return $true }
    if ($n -like "TikTok LIVE Studio*") { return $true }
    if ($n -like "AndroidEmulator*") { return $true }
    try {
        $path = $p.Path
        if ($path -and ($path -like "*TxGameAssistant*" -or $path -like "*GameLoop*" -or $path -like "*TikTok LIVE Studio*")) { return $true }
    } catch {}
    return $false
}

function Test-TikTokStudio([System.Diagnostics.Process]$p) {
    if ($TikTokNames -contains $p.ProcessName) { return $true }
    if ($p.ProcessName -like "TikTok LIVE Studio*") { return $true }
    try { if ($p.Path -and $p.Path -like "*TikTok LIVE Studio*") { return $true } } catch {}
    return $false
}
function Get-TikTokProcesses {
    Get-Process -ErrorAction SilentlyContinue | Where-Object { Test-TikTokStudio $_ }
}
function Get-TikTokMainProcesses {
    # Asıl uygulama: "TikTok LIVE Studio.exe" (yardımcı işlemler hariç)
    Get-TikTokProcesses | Where-Object { $_.ProcessName -eq "TikTok LIVE Studio" -or $_.ProcessName -eq "TikTok LIVE Studio Launcher" }
}

# --- Kurulu uygulama yollarını bulma
function Get-UninstallEntries([string]$Pattern) {
    $roots = @(
        "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*",
        "HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*",
        "HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*"
    )
    foreach ($r in $roots) {
        Get-ItemProperty -Path $r -ErrorAction SilentlyContinue | Where-Object { $_.DisplayName -like $Pattern }
    }
}

function Get-InstallDirs([string]$Pattern, [string[]]$Fallbacks) {
    $dirs = New-Object System.Collections.Generic.List[string]
    foreach ($e in (Get-UninstallEntries $Pattern)) {
        if ($e.InstallLocation) { $dirs.Add(($e.InstallLocation.Trim('"').TrimEnd('\'))) }
        if ($e.DisplayIcon) {
            $ico = ($e.DisplayIcon -split ',')[0].Trim('"')
            if ($ico -and (Test-Path $ico)) { $dirs.Add((Split-Path $ico -Parent)) }
        }
        if ($e.UninstallString) {
            $u = $e.UninstallString
            if ($u -match '^"([^"]+)"') { $u = $Matches[1] } else { $u = ($u -split ' ')[0] }
            if ($u -and (Test-Path $u)) { $dirs.Add((Split-Path $u -Parent)) }
        }
    }
    foreach ($f in $Fallbacks) { if ($f -and (Test-Path $f)) { $dirs.Add($f) } }
    $dirs | Where-Object { $_ -and (Test-Path $_) } | ForEach-Object {
        # Sürüm klasörünün içindeysek (ör. ...\TikTok LIVE Studio\0.95.8) bir üst klasörü de tara
        $_
        $parent = Split-Path $_ -Parent
        if ($parent -and ((Split-Path $_ -Leaf) -match '^\d+(\.\d+)+$')) { $parent }
    } | Select-Object -Unique
}

function Find-Exes([string[]]$Dirs, [string[]]$FileNames) {
    $found = New-Object System.Collections.Generic.List[string]
    foreach ($d in $Dirs) {
        foreach ($fn in $FileNames) {
            Get-ChildItem -Path $d -Filter $fn -Recurse -Depth 4 -File -ErrorAction SilentlyContinue |
                ForEach-Object { $found.Add($_.FullName) }
        }
    }
    $found | Select-Object -Unique
}

$pf   = $env:ProgramFiles
$pf86 = ${env:ProgramFiles(x86)}
$lap  = $env:LOCALAPPDATA

function Get-GameLoopDirs {
    Get-InstallDirs "*GameLoop*" @(
        (Join-Path $pf "TxGameAssistant"), (Join-Path $pf86 "TxGameAssistant"),
        "C:\TxGameAssistant", (Join-Path $pf "GameLoop"), (Join-Path $pf86 "GameLoop")
    )
}
function Get-TikTokDirs {
    Get-InstallDirs "TikTok LIVE Studio*" @(
        (Join-Path $pf "TikTok LIVE Studio"), (Join-Path $pf86 "TikTok LIVE Studio"),
        (Join-Path $lap "Programs\TikTok LIVE Studio"), (Join-Path $lap "TikTok LIVE Studio")
    )
}

function Find-Shortcut([string[]]$Patterns, [string[]]$TargetLike = @("*")) {
    $shell = New-Object -ComObject WScript.Shell
    $places = @(
        [Environment]::GetFolderPath("Desktop"),
        [Environment]::GetFolderPath("CommonDesktopDirectory"),
        [Environment]::GetFolderPath("StartMenu"),
        [Environment]::GetFolderPath("CommonStartMenu")
    ) | Where-Object { $_ -and (Test-Path $_) }
    foreach ($pat in $Patterns) {
        foreach ($pl in $places) {
            $lnks = Get-ChildItem -Path $pl -Filter "*.lnk" -Recurse -Depth 3 -ErrorAction SilentlyContinue |
                    Where-Object { $_.BaseName -like $pat }
            foreach ($lnk in $lnks) {
                $t = ""
                try { $t = $shell.CreateShortcut($lnk.FullName).TargetPath } catch {}
                foreach ($tl in $TargetLike) { if ($t -like $tl) { return $lnk.FullName } }
            }
        }
    }
    return $null
}

# --- Öncelik kilidi (canlı)
$script:PriorityApplied = @{}
function Apply-Priorities([switch]$Quiet) {
    $changed = 0
    foreach ($p in (Get-Process -ErrorAction SilentlyContinue)) {
        $target = $null
        if ($GameLoopEngineNames -contains $p.ProcessName) { $target = [System.Diagnostics.ProcessPriorityClass]::High }
        elseif (Test-TikTokStudio $p) { $target = [System.Diagnostics.ProcessPriorityClass]::AboveNormal }
        if ($null -eq $target) { continue }
        try {
            if ($p.PriorityClass -ne $target) {
                $p.PriorityClass = $target
                $changed++
                $label = if ($target -eq "High") { "Yüksek" } else { "Normalin Üstünde" }
                if (-not $Quiet -or -not $script:PriorityApplied.ContainsKey($p.Id)) {
                    Write-Log ("Öncelik: {0}.exe (PID {1}) → {2}" -f $p.ProcessName, $p.Id, $label) "ok"
                }
                $script:PriorityApplied[$p.Id] = $true
            }
        } catch {
            if (-not $Quiet) { Write-Log ("{0}.exe önceliği değiştirilemedi: {1}" -f $p.ProcessName, $_.Exception.Message) "warn" }
        }
    }
    return $changed
}

$lockTimer = New-Object System.Windows.Forms.Timer
$lockTimer.Interval = 15000
$lockTimer.Add_Tick({ if ($chkLock.Checked) { [void](Apply-Priorities -Quiet) } })

# ------------------------------------------------------------------
# ADIM 1 - Arka Plan FPS Düşmanlarını Temizle
# ------------------------------------------------------------------
function Step1 {
    Write-Log "ADIM 1: Arka Plan FPS Düşmanlarını Temizle" "head"
    $killed = 0
    foreach ($name in $KillList) {
        $procs = Get-Process -Name $name -ErrorAction SilentlyContinue
        foreach ($p in $procs) {
            if (Test-Protected $p) { continue }
            try { $p.Kill(); $killed++ } catch {}
        }
        if ($procs) { Write-Log ("Kapatıldı: {0}.exe ({1} işlem)" -f $name, @($procs).Count) "ok" }
    }
    if ($killed -eq 0) { Write-Log "Kapatılacak gereksiz arka plan uygulaması bulunamadı." "info" }
    Wait-Ui 1

    Write-Log "Arka plan işlemlerinin çalışma belleği boşaltılıyor (GameLoop & TikTok hariç)..." "info"
    $trimmed = 0
    foreach ($p in (Get-Process -ErrorAction SilentlyContinue)) {
        if ($p.Id -le 4 -or $p.Id -eq $PID) { continue }
        if (@("dwm","audiodg","csrss","explorer","System","Registry","MemCompression") -contains $p.ProcessName) { continue }
        if (Test-Protected $p) { continue }
        try { if ([YayinKilidi.Native]::EmptyWorkingSet($p.Handle)) { $trimmed++ } } catch {}
    }
    Write-Log ("{0} işlemin belleği sıkıştırıldı." -f $trimmed) "ok"

    $before = [math]::Round((Get-CimInstance Win32_OperatingSystem).FreePhysicalMemory / 1024)
    $r = [YayinKilidi.Native]::PurgeStandbyList()
    $after = [math]::Round((Get-CimInstance Win32_OperatingSystem).FreePhysicalMemory / 1024)
    if ($r -eq 0) { Write-Log ("Windows bellek önbelleği (Standby List) temizlendi. Boş RAM: {0} MB → {1} MB" -f $before, $after) "ok" }
    else { Write-Log ("Bellek önbelleği temizlenemedi (kod 0x{0:X})." -f $r) "warn" }
    [GC]::Collect()
    return $true
}

# ------------------------------------------------------------------
# ADIM 2 - Sanallaştırma Çakışması (vmcompute & Hyper-V) Kapatıcı
# ------------------------------------------------------------------
function Get-HypervisorLaunchType {
    $out = & bcdedit.exe /enum "{current}" 2>$null
    foreach ($line in $out) {
        if ($line -match '^\s*hypervisorlaunchtype\s+(\S+)') { return $Matches[1] }
    }
    return "__yok__"
}

function Step2 {
    Write-Log "ADIM 2: Sanallaştırma Çakışması (vmcompute & Hyper-V) Kapatıcı" "head"
    $needReboot = $false

    $svc = Get-Service -Name "vmcompute" -ErrorAction SilentlyContinue
    if ($svc) {
        $startType = (Get-CimInstance Win32_Service -Filter "Name='vmcompute'").StartMode
        Remember "vmcomputeStart" $startType
        try {
            if ($svc.Status -ne "Stopped") { Stop-Service -Name vmcompute -Force -ErrorAction Stop }
            Set-Service -Name vmcompute -StartupType Disabled -ErrorAction Stop
            Write-Log "vmcompute (Hyper-V Ana Bilgisayar İşlem Hizmeti) durduruldu ve devre dışı bırakıldı." "ok"
        } catch { Write-Log ("vmcompute durdurulamadı: {0}" -f $_.Exception.Message) "warn" }
    } else {
        Write-Log "vmcompute servisi bu sistemde yok (Hyper-V kurulu değil) - sorun yok." "info"
    }

    $hlt = Get-HypervisorLaunchType
    Remember "hypervisorlaunchtype" $hlt
    if ($hlt -ne "Off") {
        & bcdedit.exe /set "{current}" hypervisorlaunchtype off | Out-Null
        if ($LASTEXITCODE -eq 0) { Write-Log "Hypervisor açılışta başlatılmayacak (hypervisorlaunchtype = off)." "ok"; $needReboot = $true }
        else { Write-Log "Hypervisor ayarı değiştirilemedi (Secure Boot / BitLocker politikası olabilir)." "warn" }
    } else { Write-Log "Hypervisor zaten kapalı." "info" }

    $hvci = Get-RegValue $HvciKey "Enabled"
    Remember "hvciEnabled" $hvci
    if ($hvci -ne 0) {
        try {
            Set-RegDword $HvciKey "Enabled" 0
            Write-Log "Çekirdek Yalıtımı / Bellek Bütünlüğü (HVCI) kapatıldı." "ok"
            $needReboot = $true
        } catch { Write-Log ("Bellek Bütünlüğü kapatılamadı: {0}" -f $_.Exception.Message) "warn" }
    } else { Write-Log "Bellek Bütünlüğü zaten kapalı." "info" }

    Save-Backup
    if ($needReboot) {
        Write-Log "Hypervisor ve Bellek Bütünlüğü değişikliği bilgisayarı YENİDEN BAŞLATTIKTAN sonra tam etkili olur." "warn"
        $script:NeedReboot = $true
    }
    return $true
}

# ------------------------------------------------------------------
# ADIM 3 - CPU Öncelik ve Güç Kilidi
# ------------------------------------------------------------------
function Get-ActiveSchemeGuid {
    $o = & powercfg.exe /getactivescheme
    if ($o -match '([0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12})') { return $Matches[1] }
    return $null
}
function Get-ProcThrottle([string]$Scheme, [string]$Setting) {
    $o = & powercfg.exe /q $Scheme SUB_PROCESSOR $Setting 2>$null
    $hex = [regex]::Matches(($o -join "`n"), '0x[0-9a-fA-F]{8}') | ForEach-Object { $_.Value }
    if ($hex.Count -ge 2) {
        return @{ AC = [Convert]::ToInt32($hex[-2], 16); DC = [Convert]::ToInt32($hex[-1], 16) }
    }
    return $null
}

function Step3 {
    Write-Log "ADIM 3: CPU Öncelik ve Güç Kilidi (Yüksek Performans)" "head"
    $active = Get-ActiveSchemeGuid
    Remember "powerScheme" $active

    $list = & powercfg.exe /list
    $target = $HighPerfGuid
    if (-not ($list -match $HighPerfGuid)) {
        $dup = & powercfg.exe -duplicatescheme $HighPerfGuid
        if ($dup -match '([0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12})') {
            $target = $Matches[1]
            Write-Log "Gizli 'Yüksek Performans' güç planı etkinleştirildi." "info"
        }
    }
    if (-not $script:Backup.ContainsKey("procMin")) {
        $script:Backup["procScheme"] = $target
        $script:Backup["procMin"] = Get-ProcThrottle $target "PROCTHROTTLEMIN"
        $script:Backup["procMax"] = Get-ProcThrottle $target "PROCTHROTTLEMAX"
    }
    & powercfg.exe /setactive $target | Out-Null
    if ($LASTEXITCODE -eq 0) { Write-Log "Güç planı: Yüksek Performans" "ok" }
    else { Write-Log "Yüksek Performans planı etkinleştirilemedi." "warn" }

    foreach ($s in @("PROCTHROTTLEMIN","PROCTHROTTLEMAX")) {
        & powercfg.exe /setacvalueindex $target SUB_PROCESSOR $s 100 | Out-Null
        & powercfg.exe /setdcvalueindex $target SUB_PROCESSOR $s 100 | Out-Null
    }
    & powercfg.exe /setactive $target | Out-Null
    Write-Log "İşlemci durumu: Minimum %100 / Maksimum %100 sabitlendi." "ok"
    Save-Backup

    $c = Apply-Priorities
    if ($c -eq 0) {
        $gl = Get-Process -Name $GameLoopEngineNames -ErrorAction SilentlyContinue
        if (-not $gl) { Write-Log "GameLoop motoru henüz çalışmıyor; açıldığında öncelik otomatik atanacak." "info" }
        else { Write-Log "Öncelikler zaten doğru ayarlı." "info" }
    }
    Write-Log "GameLoop motoru = Yüksek, TikTok LIVE Studio = Normalin Üstünde (çakışma önlendi)." "info"
    return $true
}

# ------------------------------------------------------------------
# ADIM 4 - GPU Tam Güç Zorlayıcı
# ------------------------------------------------------------------
function Step4Gpu([switch]$Quiet) {
    $exes = New-Object System.Collections.Generic.List[string]

    # Çalışan işlemlerden yollar
    foreach ($p in (Get-Process -ErrorAction SilentlyContinue)) {
        if (($GameLoopEngineNames -contains $p.ProcessName) -or (Test-TikTokStudio $p) -or ($p.ProcessName -eq "AppMarket")) {
            try { if ($p.Path) { $exes.Add($p.Path) } } catch {}
        }
    }
    # Kurulum klasörlerinden yollar
    $glFiles = $GameLoopEngineNames | ForEach-Object { "$_.exe" }
    foreach ($f in (Find-Exes (Get-GameLoopDirs) ($glFiles + @("AppMarket.exe")))) { $exes.Add($f) }
    foreach ($f in (Find-Exes (Get-TikTokDirs) @("TikTok LIVE Studio.exe","TikTokLIVEStudio.exe"))) { $exes.Add($f) }

    $exes = $exes | Select-Object -Unique
    if (-not $exes) {
        if (-not $Quiet) { Write-Log "GameLoop / TikTok LIVE Studio dosyası bulunamadı. Kurulu olduklarından emin olun." "warn" }
    } else {
        if (-not (Test-Path $GpuKey)) { New-Item -Path $GpuKey -Force | Out-Null }
        foreach ($e in $exes) {
            $isNew = -not $script:Backup.Gpu.ContainsKey($e)
            if ($isNew) { $script:Backup.Gpu[$e] = Get-RegValue $GpuKey $e }
            if ((Get-RegValue $GpuKey $e) -ne "GpuPreference=2;") {
                New-ItemProperty -Path $GpuKey -Name $e -Value "GpuPreference=2;" -PropertyType String -Force | Out-Null
                Write-Log ("Yüksek Performanslı GPU: {0}" -f $e) "ok"
            } elseif (-not $Quiet) { Write-Log ("Yüksek Performanslı GPU (zaten): {0}" -f $e) "info" }
        }
        Save-Backup
    }
    return $true
}

function Step4 {
    Write-Log "ADIM 4: GPU (Ekran Kartı) Tam Güç Zorlayıcı" "head"
    [void](Step4Gpu)

    # Oyun Modu
    $gb = "HKCU:\Software\Microsoft\GameBar"
    Remember "AutoGameModeEnabled" (Get-RegValue $gb "AutoGameModeEnabled")
    Remember "AllowAutoGameMode" (Get-RegValue $gb "AllowAutoGameMode")
    Set-RegDword $gb "AutoGameModeEnabled" 1
    Set-RegDword $gb "AllowAutoGameMode" 1
    Write-Log "Windows Oyun Modu açıldı." "ok"

    # Xbox Game Bar arka plan kaydı
    $gcs = "HKCU:\System\GameConfigStore"
    $dvr = "HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR"
    Remember "GameDVR_Enabled" (Get-RegValue $gcs "GameDVR_Enabled")
    Remember "AppCaptureEnabled" (Get-RegValue $dvr "AppCaptureEnabled")
    Remember "HistoricalCaptureEnabled" (Get-RegValue $dvr "HistoricalCaptureEnabled")
    Set-RegDword $gcs "GameDVR_Enabled" 0
    Set-RegDword $dvr "AppCaptureEnabled" 0
    Set-RegDword $dvr "HistoricalCaptureEnabled" 0
    Write-Log "Xbox Game Bar arka plan kaydı (Game DVR) kapatıldı." "ok"

    Save-Backup
    return $true
}

# ------------------------------------------------------------------
# ADIM 5 - Sadece TikTok LIVE Studio ve GameLoop Başlatıcı
# ------------------------------------------------------------------
function Start-App([string]$Path, [string]$Arguments) {
    $wd = Split-Path $Path -Parent
    if ([string]::IsNullOrEmpty($Arguments)) { Start-Process -FilePath $Path -WorkingDirectory $wd -ErrorAction Stop }
    else { Start-Process -FilePath $Path -ArgumentList $Arguments -WorkingDirectory $wd -ErrorAction Stop }
}

function Get-AppMarketPath {
    $p = Get-Process -Name "AppMarket" -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($p) { try { if ($p.Path) { return $p.Path } } catch {} }
    $cands = @(
        (Join-Path $pf "TxGameAssistant\AppMarket\AppMarket.exe"),
        (Join-Path $pf86 "TxGameAssistant\AppMarket\AppMarket.exe"),
        "C:\TxGameAssistant\AppMarket\AppMarket.exe"
    )
    foreach ($c in $cands) { if ($c -and (Test-Path $c)) { return $c } }
    return (Find-Exes (Get-GameLoopDirs) @("AppMarket.exe") | Select-Object -First 1)
}

function Find-TikTokExe {
    $dirs = Get-TikTokDirs
    # Önce Launcher (her zaman en güncel sürümü açar), sonra asıl exe - en yeni sürüm klasörü
    $l = Find-Exes $dirs @("TikTok LIVE Studio Launcher.exe") | Select-Object -First 1
    if ($l) { return $l }
    $e = Find-Exes $dirs @("TikTok LIVE Studio.exe") | Sort-Object { (Get-Item $_).LastWriteTime } -Descending | Select-Object -First 1
    return $e
}

function Minimize-TikTok([int]$TimeoutSec) {
    $end = (Get-Date).AddSeconds($TimeoutSec)
    while ((Get-Date) -lt $end) {
        $w = Get-TikTokProcesses | Where-Object { $_.MainWindowHandle -ne [IntPtr]::Zero -and $_.MainWindowTitle }
        if ($w) {
            foreach ($p in $w) { [void][YayinKilidi.Native]::ShowWindowAsync($p.MainWindowHandle, 6) }  # 6 = SW_MINIMIZE
            Write-Log "TikTok LIVE Studio penceresi simge durumuna küçültüldü (yayın arka planda devam eder)." "ok"
            return
        }
        Wait-Ui 1
    }
    Write-Log "TikTok LIVE Studio penceresi bulunamadı; küçültme atlandı." "warn"
}

function Step5 {
    Write-Log "ADIM 5: Sadece TikTok LIVE Studio ve GameLoop Başlatıcı" "head"

    # --- GameLoop + PUBG Mobile
    $engine = Get-Process -Name $PubgWindowNames -ErrorAction SilentlyContinue
    if ($engine) {
        Write-Log "PUBG Mobile (GameLoop motoru) zaten çalışıyor." "info"
    } else {
        $started = $false
        # 1. Tercih: GameLoop'un kendi PUBG kısayolu
        $lnk = Find-Shortcut @("*PUBG*") @("*AppMarket*","*TxGameAssistant*")
        if ($lnk) {
            try { Start-App $lnk ""; $started = $true; Write-Log ("PUBG Mobile başlatılıyor (kısayol: {0})" -f (Split-Path $lnk -Leaf)) "ok" }
            catch { Write-Log ("Kısayol açılamadı: {0}" -f $_.Exception.Message) "warn" }
        }
        # 2. Tercih: AppMarket.exe -startpkg (GameLoop açıksa da çalışır)
        if (-not $started) {
            $am = Get-AppMarketPath
            if ($am) {
                try {
                    Start-App $am ("-startpkg {0} -from DesktopLink" -f $PubgPackage)
                    $started = $true
                    Write-Log "PUBG Mobile doğrudan başlatılıyor (GameLoop → PUBG MOBILE)." "ok"
                } catch { Write-Log ("GameLoop başlatılamadı: {0}" -f $_.Exception.Message) "err" }
            } else { Write-Log "GameLoop kurulumu (AppMarket.exe) bulunamadı." "err" }
        }
    }

    # --- TikTok LIVE Studio
    if (Get-TikTokMainProcesses) {
        Write-Log "TikTok LIVE Studio zaten açık." "info"
    } else {
        $tt = Find-TikTokExe
        if (-not $tt) { $tt = Find-Shortcut @("*TikTok LIVE Studio*","*TikTok Live*") @("*") }
        if ($tt) {
            try { Start-App $tt ""; Write-Log ("TikTok LIVE Studio başlatıldı: {0}" -f $tt) "ok" }
            catch { Write-Log ("TikTok LIVE Studio açılamadı: {0}" -f $_.Exception.Message) "err" }
        } else {
            Write-Log "TikTok LIVE Studio bulunamadı. Kurulu değilse: https://www.tiktok.com/studio/download" "err"
        }
    }

    # --- PUBG motorunun açılmasını bekle (en fazla 60 sn)
    Write-Log "PUBG Mobile motorunun açılması bekleniyor..." "info"
    $end = (Get-Date).AddSeconds(60)
    while ((Get-Date) -lt $end -and -not (Get-Process -Name $PubgWindowNames -ErrorAction SilentlyContinue)) { Wait-Ui 1 }
    if (Get-Process -Name $PubgWindowNames -ErrorAction SilentlyContinue) {
        Write-Log "PUBG Mobile motoru çalışıyor." "ok"
    } else {
        Write-Log "PUBG Mobile 60 sn içinde açılmadı. GameLoop'ta PUBG MOBILE → 'Aç' butonuna basın; kilit açıldığında otomatik devreye girer." "warn"
    }

    Minimize-TikTok 30
    [void](Apply-Priorities)
    # Yeni açılan exe yollarını GPU tercihine de ekle
    try { [void](Step4Gpu -Quiet) } catch {}

    if ($chkLock.Checked) {
        $lockTimer.Start()
        Write-Log "Öncelik kilidi AKTİF: her 15 sn'de GameLoop=Yüksek, TikTok=Normalin Üstünde korunuyor." "ok"
    }
    return $true
}

# ------------------------------------------------------------------
# Varsayılana Döndür
# ------------------------------------------------------------------
function Restore-All {
    Write-Log "AYARLAR VARSAYILANA DÖNDÜRÜLÜYOR" "head"
    $lockTimer.Stop()
    Load-Backup
    $hasBackup = Test-Path $BackupFile
    if (-not $hasBackup) { Write-Log "Yedek bulunamadı; Windows varsayılanları uygulanıyor." "warn" }

    # Güç planı
    if ($script:Backup.procMin) {
        $s = $script:Backup.procScheme
        & powercfg.exe /setacvalueindex $s SUB_PROCESSOR PROCTHROTTLEMIN $script:Backup.procMin.AC | Out-Null
        & powercfg.exe /setdcvalueindex $s SUB_PROCESSOR PROCTHROTTLEMIN $script:Backup.procMin.DC | Out-Null
    }
    if ($script:Backup.procMax) {
        $s = $script:Backup.procScheme
        & powercfg.exe /setacvalueindex $s SUB_PROCESSOR PROCTHROTTLEMAX $script:Backup.procMax.AC | Out-Null
        & powercfg.exe /setdcvalueindex $s SUB_PROCESSOR PROCTHROTTLEMAX $script:Backup.procMax.DC | Out-Null
    }
    $scheme = if ($script:Backup.powerScheme) { $script:Backup.powerScheme } else { $BalancedGuid }
    & powercfg.exe /setactive $scheme | Out-Null
    Write-Log "Güç planı ve işlemci durumu eski haline getirildi." "ok"

    # vmcompute
    $svc = Get-Service -Name vmcompute -ErrorAction SilentlyContinue
    if ($svc) {
        $st = switch ($script:Backup.vmcomputeStart) { "Auto" {"Automatic"} "Disabled" {"Disabled"} default {"Manual"} }
        try { Set-Service -Name vmcompute -StartupType $st; Write-Log ("vmcompute başlangıç türü: {0}" -f $st) "ok" }
        catch { Write-Log "vmcompute geri yüklenemedi." "warn" }
    }

    # Hypervisor & HVCI (yalnızca yedek varsa)
    if ($hasBackup -and $script:Backup.ContainsKey("hypervisorlaunchtype")) {
        $h = $script:Backup.hypervisorlaunchtype
        if ($h -eq "__yok__") { & bcdedit.exe /deletevalue "{current}" hypervisorlaunchtype | Out-Null }
        else { & bcdedit.exe /set "{current}" hypervisorlaunchtype $h | Out-Null }
        Write-Log "Hypervisor açılış ayarı eski haline getirildi." "ok"
        $script:NeedReboot = $true
    }
    if ($hasBackup -and $script:Backup.ContainsKey("hvciEnabled")) {
        Restore-RegDword $HvciKey "Enabled" $script:Backup.hvciEnabled
        Write-Log "Bellek Bütünlüğü ayarı eski haline getirildi." "ok"
        $script:NeedReboot = $true
    }

    # GPU tercihleri
    if ($script:Backup.Gpu -and $script:Backup.Gpu.Count -gt 0) {
        foreach ($k in @($script:Backup.Gpu.Keys)) {
            $v = $script:Backup.Gpu[$k]
            if ($null -eq $v) { Remove-ItemProperty -Path $GpuKey -Name $k -ErrorAction SilentlyContinue }
            else { New-ItemProperty -Path $GpuKey -Name $k -Value $v -PropertyType String -Force | Out-Null }
        }
        Write-Log "GPU tercih kayıtları eski haline getirildi." "ok"
    }

    # Oyun Modu / Game DVR
    $gb  = "HKCU:\Software\Microsoft\GameBar"
    $gcs = "HKCU:\System\GameConfigStore"
    $dvr = "HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR"
    if ($hasBackup) {
        Restore-RegDword $gb  "AutoGameModeEnabled"      $script:Backup.AutoGameModeEnabled
        Restore-RegDword $gb  "AllowAutoGameMode"        $script:Backup.AllowAutoGameMode
        Restore-RegDword $gcs "GameDVR_Enabled"          $script:Backup.GameDVR_Enabled
        Restore-RegDword $dvr "AppCaptureEnabled"        $script:Backup.AppCaptureEnabled
        Restore-RegDword $dvr "HistoricalCaptureEnabled" $script:Backup.HistoricalCaptureEnabled
    } else {
        Set-RegDword $gcs "GameDVR_Enabled" 1
        Remove-ItemProperty -Path $dvr -Name "AppCaptureEnabled" -ErrorAction SilentlyContinue
    }
    Write-Log "Oyun Modu ve Xbox Game Bar ayarları eski haline getirildi." "ok"

    # Öncelikler
    foreach ($p in (Get-Process -ErrorAction SilentlyContinue)) {
        if (($GameLoopEngineNames -contains $p.ProcessName) -or (Test-TikTokStudio $p)) {
            try { $p.PriorityClass = [System.Diagnostics.ProcessPriorityClass]::Normal } catch {}
        }
    }
    Write-Log "İşlem öncelikleri Normal'e döndürüldü." "ok"

    if ($hasBackup) { Remove-Item $BackupFile -Force -ErrorAction SilentlyContinue }
    $script:Backup = @{ Gpu = @{} }
    for ($i = 0; $i -lt 5; $i++) { Set-StepState $i "idle" }
    $progress.Value = 0
    if ($script:NeedReboot) { Write-Log "Sanallaştırma ayarlarının geri gelmesi için bilgisayarı yeniden başlatın." "warn" }
    Write-Log "Tüm ayarlar varsayılana döndürüldü." "ok"
}

# ------------------------------------------------------------------
# Buton olayları
# ------------------------------------------------------------------
$script:NeedReboot = $false

$btnStart.Add_Click({
    $msg = "Yayın modu başlatılacak.`n`n" +
           "• Tarayıcılar (Edge, Chrome vb.), OneDrive, Copilot ve MEmu KAPATILACAK. Kaydedilmemiş işlerinizi kaydedin.`n" +
           "• Hyper-V / Bellek Bütünlüğü kapatılacak (WSL2, Docker ve Windows Korumalı Alan çalışmaz; güvenlik bir miktar azalır). " +
           "'Ayarları Varsayılana Döndür' ile geri alabilirsiniz.`n" +
           "• Çözünürlük, DPI, tam ekran ve pencere konumlarına DOKUNULMAZ.`n`nDevam edilsin mi?"
    $ans = [System.Windows.Forms.MessageBox]::Show($form, $msg, $AppTitle, "YesNo", "Warning")
    if ($ans -ne "Yes") { Write-Log "İşlem kullanıcı tarafından iptal edildi." "warn"; return }

    $btnStart.Enabled = $false; $btnRestore.Enabled = $false
    $btnStart.Text = "ÇALIŞIYOR..."
    $script:NeedReboot = $false
    Load-Backup
    $progress.Value = 0
    $steps = @(${function:Step1}, ${function:Step2}, ${function:Step3}, ${function:Step4}, ${function:Step5})
    for ($i = 0; $i -lt $steps.Count; $i++) {
        Set-StepState $i "run"
        try {
            [void](& $steps[$i])
            Set-StepState $i "done"
        } catch {
            Write-Log ("Adım {0} hatası: {1}" -f ($i + 1), $_.Exception.Message) "err"
            Set-StepState $i "warn"
        }
        $progress.Value = $i + 1
        Wait-Ui 0.3
    }
    Write-Log "YAYIN MODU HAZIR - İyi yayınlar!" "head"
    if ($script:NeedReboot) {
        $r = [System.Windows.Forms.MessageBox]::Show($form,
            "Hyper-V / Bellek Bütünlüğü değişikliği yeniden başlatmadan sonra tam etkili olur.`n`nŞimdi yeniden başlatılsın mı?",
            $AppTitle, "YesNo", "Question")
        if ($r -eq "Yes") { Restart-Computer -Force }
    }
    $btnStart.Text = "YAYIN MODU AKTİF ✓  (tekrar uygula)"
    $btnStart.BackColor = [System.Drawing.Color]::FromArgb(20,150,90)
    $btnStart.Enabled = $true; $btnRestore.Enabled = $true
})

$btnRestore.Add_Click({
    $ans = [System.Windows.Forms.MessageBox]::Show($form, "Tüm değişiklikler geri alınsın mı?", $AppTitle, "YesNo", "Question")
    if ($ans -ne "Yes") { return }
    $btnStart.Enabled = $false; $btnRestore.Enabled = $false
    try { Restore-All } catch { Write-Log ("Geri yükleme hatası: {0}" -f $_.Exception.Message) "err" }
    $btnStart.Text = "YAYIN MODUNU BAŞLAT - 115+ FPS KİLİDİ"
    $btnStart.BackColor = $cAccent
    $btnStart.Enabled = $true; $btnRestore.Enabled = $true
})

$chkLock.Add_CheckedChanged({
    if ($chkLock.Checked) { $lockTimer.Start(); Write-Log "Öncelik kilidi açıldı." "info" }
    else { $lockTimer.Stop(); Write-Log "Öncelik kilidi kapatıldı." "info" }
})

$form.Add_FormClosing({ $lockTimer.Stop(); $lockTimer.Dispose() })

$form.Add_Shown({
    Write-Log "Hazır. Yönetici yetkisi: AKTİF" "ok"
    Write-Log ("Sistem: {0}" -f (Get-CimInstance Win32_OperatingSystem).Caption) "info"
    $gpu = (Get-CimInstance Win32_VideoController | Select-Object -ExpandProperty Name) -join " | "
    Write-Log ("Ekran kartı: {0}" -f $gpu) "info"
    if (Test-Path $BackupFile) { Write-Log "Önceki yayın modu yedeği bulundu (geri alma kullanılabilir)." "info" }
    Write-Log "Başlamak için büyük kırmızı butona basın." "info"
})

[void]$form.ShowDialog()
