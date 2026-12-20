#Requires -Version 5.1
param(
    [switch]$RemoveOldFolders
)

$ErrorActionPreference = 'SilentlyContinue'

Write-Host "=== Eski / Cakisan DPI Araclari Temizleniyor ===" -ForegroundColor Cyan

# 1. Cakisan surecleri kapat
foreach ($p in @("goodbyedpi", "winws", "ciadpi", "sing-box", "DPIblox")) {
    $running = Get-Process -Name $p -ErrorAction SilentlyContinue
    if ($running) {
        Stop-Process -Name $p -Force -ErrorAction SilentlyContinue
        Write-Host "[+] Durduruldu: $p.exe" -ForegroundColor Yellow
    }
}

# 2. GoodbyeDPI / WinDivert / Zapret servislerini temizle
foreach ($svcName in @("GoodbyeDPI", "WinDivert", "WinDivert14", "zapret", "winws")) {
    $s = Get-Service -Name $svcName -ErrorAction SilentlyContinue
    if ($s) {
        Stop-Service -Name $svcName -Force -ErrorAction SilentlyContinue
        & sc.exe delete $svcName | Out-Null
        Write-Host "[+] Servis kaldirildi: $svcName" -ForegroundColor Yellow
    }
}

# 3. Discord icinde DPIscord'un biraktigi version.dll ve drover.ini dosyalarini temizle
#    (Update Failed ve cift-proxy sorununu kesin cozer!)
$discordBases = @(
    (Join-Path $env:LOCALAPPDATA "Discord"),
    (Join-Path $env:LOCALAPPDATA "DiscordPTB"),
    (Join-Path $env:LOCALAPPDATA "DiscordCanary")
)

$foundInjected = @()
foreach ($base in $discordBases) {
    if (Test-Path $base) {
        $foundInjected += Get-ChildItem -Path $base -Recurse -Depth 2 -File -ErrorAction SilentlyContinue |
            Where-Object { $_.Name -ieq "version.dll" -or $_.Name -ieq "drover.ini" }
    }
}

if ($foundInjected.Count -gt 0) {
    # version.dll kilitliyse Discord'u gecici kapat
    $discordProcs = Get-Process -Name "Discord", "DiscordPTB", "DiscordCanary", "Update" -ErrorAction SilentlyContinue |
        Where-Object { $_.Path -and $_.Path -match '\\Discord' }
    if ($discordProcs) {
        Write-Host "[*] Discord icindeki eski version.dll temizlenmek uzere Discord gecici kapatiliyor..." -ForegroundColor Yellow
        $discordProcs | Stop-Process -Force -ErrorAction SilentlyContinue
        Start-Sleep -Seconds 2
    }

    foreach ($f in $foundInjected) {
        try {
            Remove-Item -Path $f.FullName -Force -ErrorAction Stop
            Write-Host "[+] Temizlendi: $($f.FullName)" -ForegroundColor Green
        } catch {
            Write-Host "[!] Silinemedi (kilitli): $($f.FullName)" -ForegroundColor Red
        }
    }
} else {
    Write-Host "[OK] Discord klasorunde eski version.dll / drover.ini yok." -ForegroundColor Green
}

# 4. DPIscord kisayollarini (Masaustu & Startup) temizle
$desktop = [Environment]::GetFolderPath('Desktop')
$startup = Join-Path $env:APPDATA "Microsoft\Windows\Start Menu\Programs\Startup"
foreach ($lnk in @(
    (Join-Path $desktop "Discord (DPI).lnk"),
    (Join-Path $startup "Discord (DPI).lnk")
)) {
    if (Test-Path $lnk) {
        Remove-Item -Path $lnk -Force -ErrorAction SilentlyContinue
        Write-Host "[+] Eski kisayol kaldirildi: $lnk" -ForegroundColor Yellow
    }
}

# 5. Takili kalmis Windows Sistem Proxy varsa kapat
$regPath = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings"
$proxyEnable = (Get-ItemProperty -Path $regPath -Name ProxyEnable -ErrorAction SilentlyContinue).ProxyEnable
if ($proxyEnable -eq 1) {
    Set-ItemProperty -Path $regPath -Name ProxyEnable -Value 0
    Write-Host "[+] Takili kalmis Windows sistem proxy kapatildi." -ForegroundColor Yellow
}

# 6. Opsiyonel: eski DPIscord / GoodbyeDPI klasorlerini kaldir
if ($RemoveOldFolders) {
    $oldDirs = @(
        (Join-Path $env:USERPROFILE "Downloads\DPIscord"),
        (Join-Path $desktop "dpi")
    )
    foreach ($d in $oldDirs) {
        if (Test-Path $d) {
            Remove-Item -Path $d -Recurse -Force -ErrorAction SilentlyContinue
            Write-Host "[+] Eski klasor kaldirildi: $d" -ForegroundColor Yellow
        }
    }
}
