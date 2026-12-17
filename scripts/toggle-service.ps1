#Requires -Version 5.1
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

if ($svc.Status -eq 'Running') {
    Write-Host "[*] ProxiFyreService durduruluyor..." -ForegroundColor Yellow
    Stop-Service -Name "ProxiFyreService" -Force
    Write-Host "[+] ProxiFyreService DURDURULDU. (Roblox yonlendirmesi kapali)" -ForegroundColor Green
} else {
    Write-Host "[*] ProxiFyreService baslatiliyor..." -ForegroundColor Cyan
    Start-Service -Name "ProxiFyreService"
    Write-Host "[+] ProxiFyreService BASLATILDI. (Sadece Roblox & Roblox Studio yonlendiriliyor)" -ForegroundColor Green
}

Read-Host "Cikmak icin Enter'a basin"
