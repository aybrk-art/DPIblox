#Requires -Version 5.1
param(
    [switch]$Auto,
    [switch]$RemoveOldFolders,
    [string]$DnsProvider = ""
)

$ErrorActionPreference = 'Stop'

# Yonetici (Admin) yetkisi kontrolu
$currentPrincipal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $currentPrincipal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Host "[*] Yonetici izni isteniyor (UAC)..." -ForegroundColor Yellow
    $argList = "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`""
    if ($Auto) { $argList += " -Auto" }
    if ($RemoveOldFolders) { $argList += " -RemoveOldFolders" }
    if ($DnsProvider) { $argList += " -DnsProvider `"$DnsProvider`"" }
    Start-Process powershell.exe -ArgumentList $argList -Verb RunAs
    exit
}

$RootDir = Split-Path -Parent $PSScriptRoot
$ConfigSource = Join-Path $RootDir "app-config.json"
$TrayExe = Join-Path $RootDir "DPIblox.exe"
$ProxiFyreVer = "2.11.0"
$SetupName = "ProxiFyre-$ProxiFyreVer-win-x64-setup.exe"
$SetupUrl = "https://github.com/wiresock/proxifyre/releases/download/v$ProxiFyreVer/$SetupName"
$ShaUrl = "$SetupUrl.sha256"

function Get-ProxiFyreDir {
    $svc = Get-CimInstance Win32_Service -Filter "Name='ProxiFyreService'" -ErrorAction SilentlyContinue
    if ($svc -and $svc.PathName) {
        $rawPath = $svc.PathName.Trim()
        if ($rawPath.StartsWith('"')) {
            $exePath = ($rawPath -split '"')[1]
        } else {
            $exePath = ($rawPath -split ' ')[0]
        }
        if ($exePath -and (Test-Path $exePath)) {
            return Split-Path -Parent $exePath
        }
    }
    foreach ($candidate in @("$env:ProgramFiles\ProxiFyre", "${env:ProgramFiles(x86)}\ProxiFyre")) {
        if (Test-Path (Join-Path $candidate "ProxiFyre.exe")) {
            return $candidate
        }
    }
    return $null
}

Write-Host "==================================================================" -ForegroundColor Cyan
Write-Host "  DPIblox v2.1 Kurulumu — Birlesik Otomatik Sistem" -ForegroundColor Cyan
Write-Host "  Discord + Roblox + Studio + Tarayici (Gofile/Roblox) | 0 ms Ping" -ForegroundColor Cyan
Write-Host "==================================================================" -ForegroundColor Cyan
Write-Host ""

# 1. Eski / cakisan DPI araclarini ve Discord version.dll enjeksiyonunu temizle
Write-Host "[1/6] Eski / cakisan DPI araclari temizleniyor..." -ForegroundColor Yellow
$doRemoveFolders = $RemoveOldFolders
if (-not $doRemoveFolders -and -not $Auto) {
    $hasOldDpi = (Test-Path (Join-Path $env:USERPROFILE "Downloads\DPIscord")) -or (Test-Path (Join-Path ([Environment]::GetFolderPath('Desktop')) "dpi"))
    if ($hasOldDpi) {
        $rmAns = Read-Host "Eski DPIscord / GoodbyeDPI klasorleri de silinsin mi? (E/H) [Varsayilan: E]"
        if ([string]::IsNullOrWhiteSpace($rmAns) -or $rmAns -match '^[Ee]$') {
            $doRemoveFolders = $true
        }
    }
}
$cleanupArgs = @("-NoProfile", "-ExecutionPolicy", "Bypass", "-File", (Join-Path $PSScriptRoot "cleanup-old-dpi.ps1"))
if ($doRemoveFolders) { $cleanupArgs += "-RemoveOldFolders" }
& powershell.exe @cleanupArgs

# 2. ProxiFyre kurulumu
Write-Host ""
$pfDir = Get-ProxiFyreDir
if (-not $pfDir) {
    Write-Host "[2/6] ProxiFyre bulunamadi. Resmi kurulum indiriliyor (v$ProxiFyreVer)..." -ForegroundColor Yellow
    $dlDir = Join-Path $RootDir "downloads"
    if (-not (Test-Path $dlDir)) { New-Item -ItemType Directory -Path $dlDir | Out-Null }

    $setupPath = Join-Path $dlDir $SetupName
    $shaPath = Join-Path $dlDir "$SetupName.sha256"

    & curl.exe -fSL "$SetupUrl" -o "$setupPath"
    if ($LASTEXITCODE -ne 0) { throw "ProxiFyre kurulum dosyasi indirilemedi." }

    & curl.exe -fSL "$ShaUrl" -o "$shaPath"
    if ($LASTEXITCODE -ne 0) { throw "SHA256 dogrulama dosyasi indirilemedi." }

    $expectedHash = ((Get-Content $shaPath -Raw).Trim() -split '\s+')[0].ToLowerInvariant()
    $actualHash = (Get-FileHash -Path $setupPath -Algorithm SHA256).Hash.ToLowerInvariant()
    if ($expectedHash -ne $actualHash) {
        Remove-Item $setupPath -Force -ErrorAction SilentlyContinue
        throw "SHA256 dogrulamasi basarisiz! Beklenen: $expectedHash | Gelen: $actualHash"
    }
    Write-Host "[+] SHA256 dogrulandi: $actualHash" -ForegroundColor Green
    Write-Host "[*] Resmi ProxiFyre kurulumu baslatiliyor. Lutfen kurulumu tamamlayin..." -ForegroundColor Yellow
    Start-Process -FilePath $setupPath -Wait

    $pfDir = Get-ProxiFyreDir
    if (-not $pfDir) {
        Write-Host "[!] ProxiFyre kurulum klasoru otomatik bulunamadi." -ForegroundColor Red
        if (-not $Auto) { Read-Host "Cikmak icin Enter'a basin" }
        exit 1
    }
} else {
    Write-Host "[2/6] ProxiFyre zaten kurulu: $pfDir" -ForegroundColor Green
}

# 3. Birlesik app-config.json (Discord + Roblox + Studio) uygula ve servisi Automatic + Running yap
Write-Host ""
Write-Host "[3/6] Birlesik yapilandirma (Discord + Roblox + Studio) uygulaniyor..." -ForegroundColor Yellow
$targetConfig = Join-Path $pfDir "app-config.json"

$svcObj = Get-Service -Name "ProxiFyreService" -ErrorAction SilentlyContinue
if ($svcObj -and $svcObj.Status -eq 'Running') {
    Stop-Service -Name "ProxiFyreService" -Force
    Start-Sleep -Seconds 1
}

if (Test-Path $targetConfig) {
    $backupPath = "$targetConfig.bak.$(Get-Date -Format 'yyyyMMdd-HHmmss')"
    Copy-Item -Path $targetConfig -Destination $backupPath -Force
    Write-Host "    Eski ayar yedeklendi: $backupPath" -ForegroundColor DarkGray
}

Copy-Item -Path $ConfigSource -Destination $targetConfig -Force
Write-Host "[+] app-config.json kopyalandi -> $targetConfig" -ForegroundColor Green

$svcObj = Get-Service -Name "ProxiFyreService" -ErrorAction SilentlyContinue
if ($svcObj) {
    Set-Service -Name "ProxiFyreService" -StartupType Automatic
    try {
        Start-Service -Name "ProxiFyreService"
        Start-Sleep -Seconds 2
        $svcObj = Get-Service -Name "ProxiFyreService"
        Write-Host "[+] ProxiFyreService: $($svcObj.Status) (StartType: Automatic)" -ForegroundColor Green
    } catch {
        Write-Host "[!] ProxiFyreService baslatilamadi: $($_.Exception.Message)" -ForegroundColor Red
        Write-Host "    Ilk kurulumdan sonra bilgisayari yeniden baslatmaniz gerekebilir." -ForegroundColor Yellow
    }
}

# 4. ByeDPI + sing-box kurulumu ve Discord+Roblox strateji tespiti
Write-Host ""
Write-Host "[4/6] Yerel ByeDPI + sing-box tuneli hazirlaniyor..." -ForegroundColor Yellow
& powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot "setup-standalone.ps1") -NoPause

# 5. Sistem tepsisi uygulamasi (DPIblox.exe) + Windows acilisinda otomatik baslatma
Write-Host ""
Write-Host "[5/6] Sag alt sistem tepsisi (DPIblox.exe) ve otomatik baslatma kuruluyor..." -ForegroundColor Yellow
$srcTray = Join-Path $RootDir "src\DPIbloxTray.cs"
$needBuild = (-not (Test-Path $TrayExe)) -or ((Test-Path $srcTray) -and ((Get-Item $srcTray).LastWriteTimeUtc -gt (Get-Item $TrayExe).LastWriteTimeUtc))
if ($needBuild) {
    & powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot "build-tray.ps1")
}

$enableAutostart = $true
if (-not $Auto) {
    $autoAns = Read-Host "PC acilinca otomatik baslasin ve sag altta simge ciksin mi? (E/H) [Varsayilan: E]"
    if ($autoAns -match '^[Hh]$') { $enableAutostart = $false }
}

if ($enableAutostart) {
    & powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot "manage-autostart.ps1") -Enable
}

# 6. Sifreli DNS (DoH) - Tum fiziksel ag bagdastiricilarina (Wi-Fi + Ethernet)
Write-Host ""
Write-Host "[6/6] Sifreli DNS (DoH) Ayari" -ForegroundColor Yellow
$dnsChoice = $DnsProvider
if ([string]::IsNullOrWhiteSpace($dnsChoice)) {
    if ($Auto) {
        $dnsChoice = "1"
    } else {
        Write-Host "    [1] Cloudflare DoH (1.1.1.1 / 1.0.0.1) - Onerilen (Varsayilan)" -ForegroundColor White
        Write-Host "    [2] Google DoH     (8.8.8.8 / 8.8.4.4) - Cloudflare sorun cikarirsa" -ForegroundColor White
        Write-Host "    [H] Degistirme" -ForegroundColor DarkGray
        $dnsChoice = Read-Host "Seciminiz (1 / 2 / H) [Varsayilan: 1]"
        if ([string]::IsNullOrWhiteSpace($dnsChoice)) { $dnsChoice = "1" }
    }
}

if ($dnsChoice -eq '1' -or $dnsChoice -eq '2') {
    $physAdapters = Get-NetAdapter | Where-Object {
        $_.HardwareInterface -eq $true -and
        $_.InterfaceDescription -notmatch 'VirtualBox|VMware|Hyper-V|Loopback|Wintun|TAP|WireGuard|VPN|Bluetooth'
    }
    if ($dnsChoice -eq '1') {
        $ips = @("1.1.1.1", "1.0.0.1")
        $tpl = "https://cloudflare-dns.com/dns-query"
        $label = "Cloudflare DoH (1.1.1.1 / 1.0.0.1)"
    } else {
        $ips = @("8.8.8.8", "8.8.4.4")
        $tpl = "https://dns.google/dns-query"
        $label = "Google DoH (8.8.8.8 / 8.8.4.4)"
    }

    foreach ($ad in $physAdapters) {
        try {
            Set-DnsClientServerAddress -InterfaceIndex $ad.ifIndex -ServerAddresses $ips -ErrorAction Stop
            Write-Host "    [+] DNS atandi ($($ad.Name)): $($ips -join ', ')" -ForegroundColor Green
        } catch {}
    }
    try {
        netsh dns add encryption server=$($ips[0]) dohtemplate=$tpl autoupgrade=yes udpfallback=no | Out-Null
        netsh dns add encryption server=$($ips[1]) dohtemplate=$tpl autoupgrade=yes udpfallback=no | Out-Null
        Write-Host "[+] $label etkinlestirildi." -ForegroundColor Green
    } catch {
        Write-Host "[!] DoH sablonu zaten kayitli veya uyari olustu, DNS atandi." -ForegroundColor Yellow
    }
}

# DPIblox tepsi uygulamasini hemen baslat (tunel + servis hazir!)
Write-Host ""
Write-Host "[*] DPIblox sistem tepsisi uygulamasi baslatiliyor..." -ForegroundColor Cyan
if ($enableAutostart) {
    # Zamanlanmis gorev uzerinden baslat (oturum icinde Highest yetki ile)
    & schtasks.exe /Run /TN "DPIblox-Tray" | Out-Null
} else {
    Start-Process -FilePath $TrayExe -WorkingDirectory $RootDir
}
Start-Sleep -Seconds 3

Write-Host ""
Write-Host "=== Baglanti ve RAM Kontrolu ===" -ForegroundColor Cyan
& powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot "status.ps1") -NoPause

# Discord'u normal kisayolundan baslat (Update Failed olmadan acildigini gormek icin)
$discordUpdate = Join-Path $env:LOCALAPPDATA "Discord\Update.exe"
$discordRunning = Get-Process -Name "Discord" -ErrorAction SilentlyContinue
if ((Test-Path $discordUpdate) -and (-not $discordRunning)) {
    Write-Host ""
    Write-Host "[*] Discord normal sekilde baslatiliyor..." -ForegroundColor Cyan
    Start-Process -FilePath $discordUpdate -ArgumentList "--processStart Discord.exe"
}

Write-Host ""
Write-Host "KURULUM TAMAMLANDI!" -ForegroundColor Green
Write-Host "Artik PC acilinca Discord, Roblox ve Roblox Studio otomatik baglanir." -ForegroundColor Green
Write-Host "Sag alt saat yanindaki yesil 'D' simgesinden her seyi kontrol edebilirsiniz." -ForegroundColor Green
if (-not $Auto) { Read-Host "Cikmak icin Enter'a basin" }
