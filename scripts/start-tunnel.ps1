#Requires -Version 5.1
param(
    [switch]$NoPause,
    [switch]$Silent
)

$RootDir = Split-Path -Parent $PSScriptRoot
$LocalByedpiDir = Join-Path $RootDir "byedpi"

function Write-Info {
    param([string]$Msg, [string]$Color = "White")
    if (-not $Silent) { Write-Host $Msg -ForegroundColor $Color }
}

function Test-DpiScordDir {
    param([string]$Path)
    if ([string]::IsNullOrWhiteSpace($Path)) { return $false }
    return (Test-Path (Join-Path $Path "byedpi\ciadpi.exe")) -and
           (Test-Path (Join-Path $Path "byedpi\sing-box.exe")) -and
           (Test-Path (Join-Path $Path "byedpi\sing-box.json"))
}

function Find-DpiScordDir {
    if (Test-DpiScordDir $env:DPISCORD_DIR) { return $env:DPISCORD_DIR }

    $overrideFile = Join-Path $RootDir "dpiscord-path.txt"
    if (Test-Path $overrideFile) {
        $custom = (Get-Content $overrideFile -Raw).Trim().Trim('"')
        if (Test-DpiScordDir $custom) { return $custom }
    }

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
    Write-Info "[+] Tunel zaten calisiyor (8848 & 8849). Hicbir degisiklik yapilmadi." "Green"
    if (-not $NoPause -and -not $Silent) { Read-Host "Cikmak icin Enter'a basin" }
    exit 0
}

# 1) Once DPIscord var mi bak (varsa mevcut DPIscord ile ortak calisir)
$DpiScordDir = Find-DpiScordDir
if ($DpiScordDir) {
    $VbsPath = Join-Path $DpiScordDir "opendiscord.vbs"
    $CiadpiExe = Join-Path $DpiScordDir "byedpi\ciadpi.exe"
    $SingboxExe = Join-Path $DpiScordDir "byedpi\sing-box.exe"
    $SingboxCfg = Join-Path $DpiScordDir "byedpi\sing-box.json"

    Write-Info "[*] Mod: DPIscord ile ortak ($DpiScordDir)" "DarkGray"

    $ciadpiArgs = "-r 1+s -p 8848"
    if (Test-Path $VbsPath) {
        $line = Get-Content $VbsPath | Where-Object { $_ -match 'ciadpi\.exe' } | Select-Object -First 1
        if ($line -and $line -match 'ciadpi\.exe""\s+([^"]+)"') {
            $ciadpiArgs = $Matches[1].Trim()
        }
    }

    if (-not $listen8848) {
        Write-Info "[*] ciadpi baslatiliyor ($ciadpiArgs)..." "Cyan"
        Start-Process -FilePath $CiadpiExe -ArgumentList $ciadpiArgs -WindowStyle Hidden
        Start-Sleep -Milliseconds 500
    }
    if (-not $listen8849) {
        Write-Info "[*] sing-box baslatiliyor (127.0.0.1:8849)..." "Cyan"
        Start-Process -FilePath $SingboxExe -ArgumentList "run -c `"$SingboxCfg`"" -WindowStyle Hidden
        Start-Sleep -Milliseconds 500
    }
} else {
    # 2) DPIscord yok -> Bagimsiz (Standalone) DPIblox\byedpi modu!
    $CiadpiExe = Join-Path $LocalByedpiDir "ciadpi.exe"
    $SingboxExe = Join-Path $LocalByedpiDir "sing-box.exe"
    $SingboxCfg = Join-Path $LocalByedpiDir "sing-box.json"
    $StrategyFile = Join-Path $LocalByedpiDir "strategy.txt"

    if (-not (Test-Path $CiadpiExe) -or -not (Test-Path $SingboxExe) -or -not (Test-Path $StrategyFile)) {
        if ($Silent) { exit 1 }
        Write-Info "[*] DPIscord bulunamadi -> Bagimsiz mod otomatik kuruluyor..." "Yellow"
        & powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot "setup-standalone.ps1") -NoPause
    }

    if ((Test-Path $CiadpiExe) -and (Test-Path $SingboxExe)) {
        $strat = "-r 1+s"
        if (Test-Path $StrategyFile) {
            $saved = (Get-Content $StrategyFile -Raw).Trim()
            if ($saved) { $strat = $saved }
        }

        Write-Info "[*] Mod: DPIblox Bagimsiz ($LocalByedpiDir)" "DarkGray"
        $listen8848 = Get-NetTCPConnection -LocalPort 8848 -State Listen -ErrorAction SilentlyContinue
        $listen8849 = Get-NetTCPConnection -LocalPort 8849 -State Listen -ErrorAction SilentlyContinue

        if (-not $listen8848) {
            Write-Info "[*] ciadpi baslatiliyor ($strat -p 8848)..." "Cyan"
            Start-Process -FilePath $CiadpiExe -ArgumentList "$strat -p 8848" -WindowStyle Hidden
            Start-Sleep -Milliseconds 500
        }
        if (-not $listen8849) {
            Write-Info "[*] sing-box baslatiliyor (127.0.0.1:8849)..." "Cyan"
            Start-Process -FilePath $SingboxExe -ArgumentList "run -c `"$SingboxCfg`"" -WindowStyle Hidden
            Start-Sleep -Milliseconds 500
        }
    }
}

$check8849 = Get-NetTCPConnection -LocalPort 8849 -State Listen -ErrorAction SilentlyContinue
if ($check8849) {
    Write-Info "[+] Tunel hazir! Roblox / Roblox Studio kullanabilirsiniz." "Green"
} else {
    Write-Info "[!] Port 8849 dinlemiyor. 1-Kurulum.bat dosyasini calistirip tekrar deneyin." "Red"
}

if (-not $NoPause -and -not $Silent) { Read-Host "Cikmak icin Enter'a basin" }
