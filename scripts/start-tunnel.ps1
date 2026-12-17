#Requires -Version 5.1
param(
    [switch]$NoPause
)

$RootDir = Split-Path -Parent $PSScriptRoot

function Test-DpiScordDir {
    param([string]$Path)
    if ([string]::IsNullOrWhiteSpace($Path)) { return $false }
    return (Test-Path (Join-Path $Path "byedpi\ciadpi.exe")) -and
           (Test-Path (Join-Path $Path "byedpi\sing-box.exe")) -and
           (Test-Path (Join-Path $Path "byedpi\sing-box.json"))
}

function Find-DpiScordDir {
    # 1. Ortam degiskeni veya opsiyonel dpiscord-path.txt
    if (Test-DpiScordDir $env:DPISCORD_DIR) { return $env:DPISCORD_DIR }

    $overrideFile = Join-Path $RootDir "dpiscord-path.txt"
    if (Test-Path $overrideFile) {
        $custom = (Get-Content $overrideFile -Raw).Trim().Trim('"')
        if (Test-DpiScordDir $custom) { return $custom }
    }

    # 2. Masaustu ve Baslangic "Discord (DPI).lnk" kisayollarindan otomatik tespit
    $shortcutPaths = @(
        (Join-Path ([Environment]::GetFolderPath('Desktop')) "Discord (DPI).lnk"),
        (Join-Path $env:APPDATA "Microsoft\Windows\Start Menu\Programs\Startup\Discord (DPI).lnk")
    )
    try {
        $ws = New-Object -ComObject WScript.Shell
        foreach ($lnk in $shortcutPaths) {
            if (Test-Path $lnk) {
                $sc = $ws.CreateShortcut($lnk)
                foreach ($cand in @($sc.WorkingDirectory, (Split-Path -Parent $sc.TargetPath))) {
                    if (Test-DpiScordDir $cand) { return $cand }
                }
            }
        }
    } catch {}

    # 3. Yaygin klasorler
    $commonDirs = @(
        (Join-Path $env:USERPROFILE "Downloads\DPIscord"),
        (Join-Path $env:USERPROFILE "Desktop\DPIscord"),
        (Join-Path $env:USERPROFILE "Documents\DPIscord"),
        (Join-Path $env:USERPROFILE "DPIscord"),
        "C:\DPIscord"
    )
    foreach ($d in $commonDirs) {
        if (Test-DpiScordDir $d) { return $d }
    }

    return $null
}

$listen8848 = Get-NetTCPConnection -LocalPort 8848 -State Listen -ErrorAction SilentlyContinue
$listen8849 = Get-NetTCPConnection -LocalPort 8849 -State Listen -ErrorAction SilentlyContinue

if ($listen8848 -and $listen8849) {
    Write-Host "[+] DPIscord tuneli zaten calisiyor (8848 & 8849). Hicbir degisiklik yapilmadi." -ForegroundColor Green
    if (-not $NoPause) { Read-Host "Cikmak icin Enter'a basin" }
    exit 0
}

$DpiScordDir = Find-DpiScordDir
if (-not $DpiScordDir) {
    Write-Host "[!] DPIscord klasoru otomatik bulunamadi." -ForegroundColor Red
    Write-Host "    Once https://github.com/alimali54/DPIscord kurulumunu yapin" -ForegroundColor Yellow
    Write-Host "    veya DPIscord klasor yolunu DPIblox\dpiscord-path.txt dosyasina yazin." -ForegroundColor Yellow
    if (-not $NoPause) { Read-Host "Cikmak icin Enter'a basin" }
    exit 1
}

$VbsPath = Join-Path $DpiScordDir "opendiscord.vbs"
$CiadpiExe = Join-Path $DpiScordDir "byedpi\ciadpi.exe"
$SingboxExe = Join-Path $DpiScordDir "byedpi\sing-box.exe"
$SingboxCfg = Join-Path $DpiScordDir "byedpi\sing-box.json"

Write-Host "[*] DPIscord bulundu: $DpiScordDir" -ForegroundColor DarkGray

# opendiscord.vbs icinden DPIscord'un kendi calisan stratejisini oku
$ciadpiArgs = "-r 1+s -p 8848"
if (Test-Path $VbsPath) {
    $line = Get-Content $VbsPath | Where-Object { $_ -match 'ciadpi\.exe' } | Select-Object -First 1
    if ($line -and $line -match 'ciadpi\.exe""\s+([^"]+)"') {
        $ciadpiArgs = $Matches[1].Trim()
    }
}

if (-not $listen8848) {
    Write-Host "[*] ciadpi baslatiliyor ($ciadpiArgs)..." -ForegroundColor Cyan
    Start-Process -FilePath $CiadpiExe -ArgumentList $ciadpiArgs -WindowStyle Hidden
    Start-Sleep -Milliseconds 500
}

if (-not $listen8849) {
    Write-Host "[*] sing-box baslatiliyor (127.0.0.1:8849)..." -ForegroundColor Cyan
    Start-Process -FilePath $SingboxExe -ArgumentList "run -c `"$SingboxCfg`"" -WindowStyle Hidden
    Start-Sleep -Milliseconds 500
}

$check8849 = Get-NetTCPConnection -LocalPort 8849 -State Listen -ErrorAction SilentlyContinue
if ($check8849) {
    Write-Host "[+] Tunel hazir! Discord'u acmadan Roblox / Roblox Studio kullanabilirsiniz." -ForegroundColor Green
} else {
    Write-Host "[!] Port 8849 dinlemiyor. DPIscord kisayolunuzu kontrol edin." -ForegroundColor Red
}

if (-not $NoPause) { Read-Host "Cikmak icin Enter'a basin" }
