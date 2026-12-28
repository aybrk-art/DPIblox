#Requires -Version 5.1
$ErrorActionPreference = 'SilentlyContinue'

$currentPrincipal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $currentPrincipal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Start-Process powershell.exe -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`"" -Verb RunAs
    exit
}

Write-Host "=== DPIblox Kaldiriliyor ===" -ForegroundColor Yellow

# 1. Otomatik baslatma gorevlerini kaldir
& powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot "manage-autostart.ps1") -Disable

# 2. Tarayici PAC ayarini temizle (sadece DPIblox tarafindan eklendiyse)
$regPath = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings"
$pacUrl = (Get-ItemProperty -Path $regPath -Name AutoConfigURL -ErrorAction SilentlyContinue).AutoConfigURL
if ($pacUrl -and $pacUrl -like "http://127.0.0.1:8850/proxy.pac*") {
    Remove-ItemProperty -Path $regPath -Name AutoConfigURL -ErrorAction SilentlyContinue
    Write-Host "[+] Tarayici PAC (AutoConfigURL) ayari temizlendi." -ForegroundColor Green
}

# 3. Surecleri ve servisi durdur
Stop-Process -Name "DPIblox" -Force -ErrorAction SilentlyContinue
Stop-Process -Name "sing-box" -Force -ErrorAction SilentlyContinue
Stop-Process -Name "ciadpi" -Force -ErrorAction SilentlyContinue

$svc = Get-Service -Name "ProxiFyreService" -ErrorAction SilentlyContinue
if ($svc) {
    Stop-Service -Name "ProxiFyreService" -Force -ErrorAction SilentlyContinue
    Set-Service -Name "ProxiFyreService" -StartupType Manual -ErrorAction SilentlyContinue
    Write-Host "[+] ProxiFyreService durduruldu ve Manual yapildi." -ForegroundColor Green
}

Write-Host ""
Write-Host "[+] DPIblox otomatik baslatma, tarayici PAC ayari ve arka plan surecleri kaldirildi." -ForegroundColor Green
Write-Host "    Isterseniz Windows Ayarlar > Uygulamalar uzerinden ProxiFyre'i da kaldirabilirsiniz." -ForegroundColor Gray
Read-Host "Cikmak icin Enter'a basin"
