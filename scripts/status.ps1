#Requires -Version 5.1
param(
    [switch]$NoPause
)

Write-Host "=== DPIblox v2.1 Durum Kontrolu ===" -ForegroundColor Cyan

# 1. Portlar
$p8848 = Get-NetTCPConnection -LocalPort 8848 -State Listen -ErrorAction SilentlyContinue
$p8849 = Get-NetTCPConnection -LocalPort 8849 -State Listen -ErrorAction SilentlyContinue
$p8850 = Get-NetTCPConnection -LocalPort 8850 -State Listen -ErrorAction SilentlyContinue

if ($p8848) { Write-Host "[OK]   ciadpi.exe (ByeDPI) dinliyor      : Port 8848" -ForegroundColor Green }
else        { Write-Host "[YOK]  ciadpi.exe calismiyor             : Port 8848" -ForegroundColor Red }

if ($p8849) { Write-Host "[OK]   sing-box.exe dinliyor             : 127.0.0.1:8849" -ForegroundColor Green }
else        { Write-Host "[YOK]  sing-box.exe calismiyor           : 127.0.0.1:8849" -ForegroundColor Red }

$pacUrl = (Get-ItemProperty "HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings" -Name AutoConfigURL -ErrorAction SilentlyContinue).AutoConfigURL
if ($p8850 -and $pacUrl -like "http://127.0.0.1:8850/proxy.pac*") {
    Write-Host "[OK]   Tarayici PAC (Gofile+Roblox Web)  : Aktif (Port 8850)" -ForegroundColor Green
} else {
    Write-Host "[PASIF] Tarayici PAC (Gofile+Roblox Web) : Kapali" -ForegroundColor Yellow
}

# 2. ProxiFyre servisi
$svc = Get-Service -Name "ProxiFyreService" -ErrorAction SilentlyContinue
if ($svc) {
    if ($svc.Status -eq 'Running') {
        Write-Host "[OK]   ProxiFyreService                  : Calisiyor ($($svc.StartType))" -ForegroundColor Green
    } else {
        Write-Host "[PASIF] ProxiFyreService                 : $($svc.Status) ($($svc.StartType))" -ForegroundColor Yellow
    }
} else {
    Write-Host "[YOK]  ProxiFyreService kurulu degil (1-Kurulum.bat calistirin)" -ForegroundColor Yellow
}

# 3. Sag alt tepsi uygulamasi
$tray = Get-Process -Name "DPIblox" -ErrorAction SilentlyContinue
if ($tray) { Write-Host "[OK]   DPIblox Tepsi (Sag Alt Simge)     : Calisiyor" -ForegroundColor Green }
else       { Write-Host "[PASIF] DPIblox Tepsi (Sag Alt Simge)    : Kapali" -ForegroundColor Yellow }

# 4. Otomatik baslatma gorevleri
$tTunnel = Get-ScheduledTask -TaskName "DPIblox-Tunnel" -ErrorAction SilentlyContinue
$tTray = Get-ScheduledTask -TaskName "DPIblox-Tray" -ErrorAction SilentlyContinue
if ($tTunnel -and $tTray) {
    Write-Host "[OK]   Windows Acilisinda Otomatik       : Aktif (Tunnel + Tepsi)" -ForegroundColor Green
} else {
    Write-Host "[PASIF] Windows Acilisinda Otomatik      : Kapali" -ForegroundColor Yellow
}

# 5. Cakisma kontrolu
$gdpi = Get-Process -Name "goodbyedpi", "winws" -ErrorAction SilentlyContinue
if ($gdpi) {
    Write-Host "[UYARI] Cakisan DPI araci calisiyor      : $($gdpi.Name -join ', ')" -ForegroundColor Yellow
} else {
    Write-Host "[OK]   Cakisan DPI araci                 : Yok" -ForegroundColor Green
}

# 6. RAM Kullanimi
Write-Host ""
Write-Host "[*] Toplam Arka Plan RAM Kullanimi:" -ForegroundColor Cyan
$totalRam = 0.0
foreach ($name in @("ciadpi", "sing-box", "ProxiFyre", "DPIblox")) {
    $procs = Get-Process -Name $name -ErrorAction SilentlyContinue
    if ($procs) {
        $mb = [math]::Round((($procs | Measure-Object WorkingSet64 -Sum).Sum / 1MB), 1)
        $totalRam += $mb
        Write-Host ("    {0,-16} : {1,5:N1} MB" -f "$name.exe", $mb) -ForegroundColor Gray
    }
}
Write-Host ("    {0,-16} : {1,5:N1} MB" -f "TOPLAM", $totalRam) -ForegroundColor White

# 7. Canli erisim testi (Discord + Roblox + Gofile)
if ($p8849) {
    Write-Host ""
    Write-Host "[*] 127.0.0.1:8849 uzerinden Discord + Roblox + Gofile testi:" -ForegroundColor Cyan
    $tests = @(
        @{ Label = "updates.discord.com"; Url = "https://updates.discord.com/distributions/app/manifests/latest?channel=stable&platform=win&arch=x64" },
        @{ Label = "discord.com";         Url = "https://discord.com/api/v9/experiments" },
        @{ Label = "www.roblox.com";      Url = "https://www.roblox.com/" },
        @{ Label = "apis.roblox.com";     Url = "https://apis.roblox.com/" },
        @{ Label = "gofile.io";           Url = "https://gofile.io/" }
    )
    foreach ($t in $tests) {
        $resp = & curl.exe -I -sS -x http://127.0.0.1:8849 --connect-timeout 5 --max-time 7 $t.Url 2>&1 | Where-Object { $_ -match '^HTTP/' } | Select-Object -Last 1
        if (-not $resp) { $resp = "HATA" }
        Write-Host ("    {0,-22} -> {1}" -f $t.Label, $resp) -ForegroundColor White
    }
}

if (-not $NoPause) {
    Write-Host ""
    Read-Host "Cikmak icin Enter'a basin"
}
