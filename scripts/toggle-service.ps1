#Requires -Version 5.1
$ErrorActionPreference = 'Stop'

$currentPrincipal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $currentPrincipal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Start-Process powershell.exe -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`"" -Verb RunAs
    exit
}

$svc = Get-Service -Name "ProxiFyreService" -ErrorAction SilentlyContinue
if (-not $svc) {
    Write-Host "[!] ProxiFyreService bulunamadi. Once 1-Kurulum.bat dosyasini calistirin." -ForegroundColor Red
    Read-Host "Cikmak icin Enter'a basin"
    exit 1
}

try {
    if ($svc.Status -eq 'Running') {
        Write-Host "[*] ProxiFyreService durduruluyor..." -ForegroundColor Yellow
        Stop-Service -Name "ProxiFyreService" -Force
        Start-Sleep -Seconds 1
        $svc = Get-Service -Name "ProxiFyreService"
        if ($svc.Status -eq 'Stopped') {
            Write-Host "[+] ProxiFyreService DURDURULDU. (Roblox yonlendirmesi kapali)" -ForegroundColor Green
        } else {
            Write-Host "[!] Servis tam durdurulamadi. Guncel durum: $($svc.Status)" -ForegroundColor Yellow
        }
    } else {
        if ($svc.StartType -eq 'Disabled') {
            Set-Service -Name "ProxiFyreService" -StartupType Manual
        }
        Write-Host "[*] ProxiFyreService baslatiliyor..." -ForegroundColor Cyan
        Start-Service -Name "ProxiFyreService"
        Start-Sleep -Seconds 1
        $svc = Get-Service -Name "ProxiFyreService"
        if ($svc.Status -eq 'Running') {
            Write-Host "[+] ProxiFyreService BASLATILDI. (Sadece Roblox & Roblox Studio yonlendiriliyor)" -ForegroundColor Green

            # Tunel kapaliysa otomatik baslat
            $listen8849 = Get-NetTCPConnection -LocalPort 8849 -State Listen -ErrorAction SilentlyContinue
            if (-not $listen8849) {
                Write-Host "[*] Yerel DPI tuneli kapali gorunuyor, otomatik baslatiliyor..." -ForegroundColor Cyan
                & powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot "start-tunnel.ps1") -NoPause
            }
        } else {
            Write-Host "[!] ProxiFyreService baslatilamadi! Guncel durum: $($svc.Status)" -ForegroundColor Red
            Write-Host "    Ilk kurulumdan sonra bilgisayari yeniden baslatmayi veya 1-Kurulum.bat'i tekrar calistirmayi deneyin." -ForegroundColor Yellow
        }
    }
} catch {
    Write-Host "[!] Islem hatasi: $($_.Exception.Message)" -ForegroundColor Red
}

Read-Host "Cikmak icin Enter'a basin"
