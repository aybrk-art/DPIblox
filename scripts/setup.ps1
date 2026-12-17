#Requires -Version 5.1
$ErrorActionPreference = 'Stop'

# Yonetici (Admin) yetkisi kontrolu
$currentPrincipal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $currentPrincipal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Host "[*] Yonetici izni isteniyor (UAC)..." -ForegroundColor Yellow
    Start-Process powershell.exe -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`"" -Verb RunAs
    exit
}

$RootDir = Split-Path -Parent $PSScriptRoot
$ConfigSource = Join-Path $RootDir "app-config.json"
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

Write-Host "============================================================" -ForegroundColor Cyan
Write-Host "  DPIblox v1.1.0 Kurulumu (DPIscord Uyumlu + Bagimsiz Mod)" -ForegroundColor Cyan
Write-Host "  Sadece Roblox & Roblox Studio | Diger oyunlara 0 etki" -ForegroundColor Cyan
Write-Host "============================================================" -ForegroundColor Cyan
Write-Host ""

# 1. ProxiFyre kurulu mu kontrol et
$pfDir = Get-ProxiFyreDir
if (-not $pfDir) {
    Write-Host "[1/5] ProxiFyre bulunamadi. Resmi kurulum indiriliyor (v$ProxiFyreVer)..." -ForegroundColor Yellow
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
        Write-Host "    Kurulumu tamamladiysaniz bu scripti tekrar calistirin." -ForegroundColor Yellow
        Read-Host "Cikmak icin Enter'a basin"
        exit 1
    }
} else {
    Write-Host "[1/5] ProxiFyre zaten kurulu: $pfDir" -ForegroundColor Green
}

# 2. app-config.json kopyala ve ProxiFyreService baslat
Write-Host ""
Write-Host "[2/5] Roblox & Roblox Studio yapilandirmasi uygulaniyor..." -ForegroundColor Yellow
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
    if ($svcObj.StartType -eq 'Disabled') {
        Set-Service -Name "ProxiFyreService" -StartupType Automatic
    }
    try {
        Start-Service -Name "ProxiFyreService"
        Start-Sleep -Seconds 2
        $svcObj = Get-Service -Name "ProxiFyreService"
        Write-Host "[+] ProxiFyreService durumu: $($svcObj.Status)" -ForegroundColor Green
    } catch {
        Write-Host "[!] ProxiFyreService baslatilamadi: $($_.Exception.Message)" -ForegroundColor Red
        Write-Host "    Ilk kurulumdan sonra bilgisayari yeniden baslatmaniz gerekebilir." -ForegroundColor Yellow
    }
} else {
    Write-Host "[!] ProxiFyreService bulunamadi. ProxiFyre arayuzunden servisi etkinlestirebilirsiniz." -ForegroundColor Yellow
}

# 3. Tunel kontrolu (DPIscord varsa onu kullanir, yoksa Bagimsiz Modu otomatik kurar!)
Write-Host ""
Write-Host "[3/5] Yerel DPI tuneli (127.0.0.1:8849) hazirlaniyor..." -ForegroundColor Yellow
$listen8849 = Get-NetTCPConnection -LocalPort 8849 -State Listen -ErrorAction SilentlyContinue
if (-not $listen8849) {
    & powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot "start-tunnel.ps1") -NoPause
} else {
    Write-Host "[+] Tunel zaten calisiyor (127.0.0.1:8849) - dokunulmadi." -ForegroundColor Green
}

# 4. Bagimsiz modda kurulduysa Windows acilisina ekleme secenegi
Write-Host ""
$isStandalone = Test-Path (Join-Path $RootDir "byedpi\ciadpi.exe")
if ($isStandalone) {
    Write-Host "[4/5] Windows Acilisina Ekleme (Bagimsiz Mod)" -ForegroundColor Yellow
    Write-Host "    DPIscord kurulu olmadigi icin PC her acildiginda DPIblox tunelinin" -ForegroundColor Gray
    Write-Host "    otomatik (arka planda sessizce) baslamasini ister misiniz?" -ForegroundColor Gray
    $startupAns = Read-Host "Baslangica eklensin mi? (E/H)"
    if ($startupAns -match '^[Ee]$') {
        $startupDir = Join-Path $env:APPDATA "Microsoft\Windows\Start Menu\Programs\Startup"
        $lnkPath = Join-Path $startupDir "DPIblox Tunel.lnk"
        $ws = New-Object -ComObject WScript.Shell
        $sc = $ws.CreateShortcut($lnkPath)
        $sc.TargetPath = "powershell.exe"
        $sc.Arguments = "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$PSScriptRoot\start-tunnel.ps1`" -Silent"
        $sc.WorkingDirectory = $RootDir
        $sc.WindowStyle = 7
        $sc.Save()
        Write-Host "[+] Baslangica eklendi: $lnkPath" -ForegroundColor Green
    }
} else {
    Write-Host "[4/5] DPIscord ile ortak mod aktif (ek baslangic kisayoluna gerek yok)." -ForegroundColor Green
}

# 5. Opsiyonel sifreli DNS (DoH)
Write-Host ""
Write-Host "[5/5] Sifreli DNS (DoH) Ayari (Opsiyonel)" -ForegroundColor Yellow
Write-Host "    ISS'niz DNS engeli uyguluyorsa Windows'un yerlesik sifreli DNS (DoH) ozelligi gerekir." -ForegroundColor Gray
Write-Host "    (Oyun pingini artirmaz, sadece alan adlarini guvenli cozer.)" -ForegroundColor Gray
Write-Host "    [1] Cloudflare DoH (1.1.1.1 / 1.0.0.1) - Onerilen" -ForegroundColor White
Write-Host "    [2] Google DoH     (8.8.8.8 / 8.8.4.4) - Cloudflare sorun cikarirsa" -ForegroundColor White
Write-Host "    [H] Degistirme" -ForegroundColor DarkGray
$dnsChoice = Read-Host "Seciminiz (1 / 2 / H)"

if ($dnsChoice -eq '1' -or $dnsChoice -eq '2') {
    $activeAdapter = Get-NetAdapter | Where-Object { $_.Status -eq 'Up' -and $_.InterfaceDescription -notmatch 'VirtualBox|VMware|Hyper-V|Loopback|Wintun' } | Select-Object -First 1
    if ($activeAdapter) {
        Write-Host "    Bagdastirici: $($activeAdapter.Name)" -ForegroundColor Cyan
        if ($dnsChoice -eq '1') {
            $ips = @("1.1.1.1", "1.0.0.1")
            $tpl = "https://cloudflare-dns.com/dns-query"
            $label = "Cloudflare DoH (1.1.1.1 / 1.0.0.1)"
        } else {
            $ips = @("8.8.8.8", "8.8.4.4")
            $tpl = "https://dns.google/dns-query"
            $label = "Google DoH (8.8.8.8 / 8.8.4.4)"
        }
        Set-DnsClientServerAddress -InterfaceIndex $activeAdapter.ifIndex -ServerAddresses $ips
        try {
            netsh dns add encryption server=$($ips[0]) dohtemplate=$tpl autoupgrade=yes udpfallback=no | Out-Null
            netsh dns add encryption server=$($ips[1]) dohtemplate=$tpl autoupgrade=yes udpfallback=no | Out-Null
            Write-Host "[+] $label etkinlestirildi." -ForegroundColor Green
        } catch {
            Write-Host "[!] DoH sablonu eklenirken uyari olustu, yine de DNS atandi." -ForegroundColor Yellow
        }
    } else {
        Write-Host "[!] Aktif fiziksel ag bagdastiricisi bulunamadi." -ForegroundColor Red
    }
}

Write-Host ""
Write-Host "=== Baglanti Testi ===" -ForegroundColor Cyan
& powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot "status.ps1") -NoPause

Write-Host ""
Write-Host "Kurulum tamamlandi! Artik Roblox ve Roblox Studio'yu deneyebilirsiniz." -ForegroundColor Green
Read-Host "Cikmak icin Enter'a basin"
