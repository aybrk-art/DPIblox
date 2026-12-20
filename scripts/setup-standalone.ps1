#Requires -Version 5.1
param(
    [switch]$ForceRetest,
    [switch]$NoPause
)

$ErrorActionPreference = 'Stop'

$RootDir = Split-Path -Parent $PSScriptRoot
$ByedpiDir = Join-Path $RootDir "byedpi"
$DlDir = Join-Path $RootDir "downloads"
$CiadpiExe = Join-Path $ByedpiDir "ciadpi.exe"
$SingboxExe = Join-Path $ByedpiDir "sing-box.exe"
$SingboxCfg = Join-Path $ByedpiDir "sing-box.json"
$StrategiesFile = Join-Path $ByedpiDir "strategies.txt"
$SavedStrategyFile = Join-Path $ByedpiDir "strategy.txt"

$ByedpiUrl = "https://github.com/hufrea/byedpi/releases/download/v0.17.3/byedpi-17.3-x86_64-w64.zip"
$ByedpiSha = "70d2c94147193cb915f9c6eb5144b8d404dacbcfa90bda2383b6b211afafa456"

$SingboxUrl = "https://github.com/SagerNet/sing-box/releases/download/v1.14.9/sing-box-1.14.9-windows-amd64.zip"
$SingboxSha = "51fe912f6b357aca1863a747e9e521603c922fdc1557eecbef5f1271186c76f1"

if (-not (Test-Path $ByedpiDir)) { New-Item -ItemType Directory -Path $ByedpiDir | Out-Null }
if (-not (Test-Path $DlDir)) { New-Item -ItemType Directory -Path $DlDir | Out-Null }

function Get-VerifiedZip {
    param(
        [string]$Url,
        [string]$ExpectedSha,
        [string]$OutZip,
        [string]$Label
    )
    $needDownload = $true
    if (Test-Path $OutZip) {
        $existingHash = (Get-FileHash -Path $OutZip -Algorithm SHA256).Hash.ToLowerInvariant()
        if ($existingHash -eq $ExpectedSha) {
            $needDownload = $false
        }
    }
    if ($needDownload) {
        Write-Host "[*] $Label indiriliyor..." -ForegroundColor Cyan
        & curl.exe -fSL "$Url" -o "$OutZip"
        if ($LASTEXITCODE -ne 0) { throw "$Label indirilemedi." }
    }
    $actualHash = (Get-FileHash -Path $OutZip -Algorithm SHA256).Hash.ToLowerInvariant()
    if ($actualHash -ne $ExpectedSha) {
        Remove-Item $OutZip -Force -ErrorAction SilentlyContinue
        throw "$Label SHA256 dogrulamasi basarisiz! Beklenen: $ExpectedSha | Gelen: $actualHash"
    }
    Write-Host "[+] $Label SHA256 dogrulandi." -ForegroundColor Green
}

Write-Host "============================================================" -ForegroundColor Cyan
Write-Host "  DPIblox Tunel Kurulumu (ByeDPI + sing-box — Discord+Roblox)" -ForegroundColor Cyan
Write-Host "============================================================" -ForegroundColor Cyan

# 1. ByeDPI (ciadpi.exe) indir
if (-not (Test-Path $CiadpiExe)) {
    $byedpiZip = Join-Path $DlDir "byedpi-17.3-x86_64-w64.zip"
    Get-VerifiedZip -Url $ByedpiUrl -ExpectedSha $ByedpiSha -OutZip $byedpiZip -Label "ByeDPI v0.17.3"

    $extractTmp = Join-Path $DlDir "tmp_byedpi"
    if (Test-Path $extractTmp) { Remove-Item $extractTmp -Recurse -Force }
    Expand-Archive -Path $byedpiZip -DestinationPath $extractTmp -Force
    $found = Get-ChildItem -Path $extractTmp -Recurse -Filter "ciadpi.exe" | Select-Object -First 1
    if (-not $found) { throw "byedpi zip icinde ciadpi.exe bulunamadi." }
    Copy-Item -Path $found.FullName -Destination $CiadpiExe -Force
    Remove-Item $extractTmp -Recurse -Force
    Write-Host "[+] ciadpi.exe hazir." -ForegroundColor Green
} else {
    Write-Host "[+] ciadpi.exe zaten mevcut." -ForegroundColor Green
}

# 2. sing-box.exe indir
if (-not (Test-Path $SingboxExe)) {
    $sbZip = Join-Path $DlDir "sing-box-1.14.9-windows-amd64.zip"
    Get-VerifiedZip -Url $SingboxUrl -ExpectedSha $SingboxSha -OutZip $sbZip -Label "sing-box v1.14.9"

    $extractTmp = Join-Path $DlDir "tmp_singbox"
    if (Test-Path $extractTmp) { Remove-Item $extractTmp -Recurse -Force }
    Expand-Archive -Path $sbZip -DestinationPath $extractTmp -Force
    $found = Get-ChildItem -Path $extractTmp -Recurse -Filter "sing-box.exe" | Select-Object -First 1
    if (-not $found) { throw "sing-box zip icinde sing-box.exe bulunamadi." }
    Copy-Item -Path $found.FullName -Destination $SingboxExe -Force
    Remove-Item $extractTmp -Recurse -Force
    Write-Host "[+] sing-box.exe hazir." -ForegroundColor Green
} else {
    Write-Host "[+] sing-box.exe zaten mevcut." -ForegroundColor Green
}

if (-not (Test-Path $SingboxCfg)) {
    throw "byedpi\sing-box.json bulunamadi!"
}

# 3. Strateji tespiti (Hem Discord hem Roblox icin dogrulanir!)
$needStrategy = $ForceRetest -or (-not (Test-Path $SavedStrategyFile))
if ($needStrategy) {
    if (-not (Test-Path $StrategiesFile)) {
        throw "byedpi\strategies.txt bulunamadi!"
    }

    Stop-Process -Name "ciadpi" -Force -ErrorAction SilentlyContinue
    Stop-Process -Name "sing-box" -Force -ErrorAction SilentlyContinue
    Start-Sleep -Milliseconds 400

    $sbProc = Start-Process -FilePath $SingboxExe -ArgumentList "run -c `"$SingboxCfg`"" -WindowStyle Hidden -PassThru
    Start-Sleep -Milliseconds 700

    $strategies = Get-Content -Path $StrategiesFile | ForEach-Object { $_.Trim() } | Where-Object { $_ -and -not $_.StartsWith('#') }
    Write-Host ""
    Write-Host "[*] ISS hattiniz icin Discord + Roblox ortak stratejisi araniyor ($($strategies.Count) aday)..." -ForegroundColor Yellow

    $winningStrat = $null
    $idx = 0
    foreach ($strat in $strategies) {
        $idx++
        Write-Host ("    ({0}/{1}) Deneniyor: {2}" -f $idx, $strategies.Count, $strat) -ForegroundColor Gray

        $ciaProc = Start-Process -FilePath $CiadpiExe -ArgumentList "$strat -p 8848" -WindowStyle Hidden -PassThru
        Start-Sleep -Milliseconds 700

        $ok = $false
        if (-not $ciaProc.HasExited) {
            $r1 = & curl.exe -I -sS --socks5-hostname 127.0.0.1:8849 --connect-timeout 4 --max-time 6 "https://updates.discord.com/distributions/app/manifests/latest?channel=stable&platform=win&arch=x64" 2>$null | Select-Object -First 1
            if ($r1 -and $r1 -match '^HTTP/') {
                $r2 = & curl.exe -I -sS --socks5-hostname 127.0.0.1:8849 --connect-timeout 4 --max-time 6 "https://discord.com/api/v9/experiments" 2>$null | Select-Object -First 1
                if ($r2 -and $r2 -match '^HTTP/') {
                    $r3 = & curl.exe -I -sS --socks5-hostname 127.0.0.1:8849 --connect-timeout 4 --max-time 6 "https://www.roblox.com/" 2>$null | Select-Object -First 1
                    if ($r3 -and $r3 -match '^HTTP/') {
                        $r4 = & curl.exe -I -sS --socks5-hostname 127.0.0.1:8849 --connect-timeout 4 --max-time 6 "https://apis.roblox.com/" 2>$null | Select-Object -First 1
                        if ($r4 -and $r4 -match '^HTTP/') {
                            $ok = $true
                        }
                    }
                }
            }
        }

        if ($ok) {
            $winningStrat = $strat
            Write-Host "[+] Discord + Roblox icin calisan strateji bulundu: $winningStrat" -ForegroundColor Green
            [System.IO.File]::WriteAllText($SavedStrategyFile, $winningStrat, (New-Object System.Text.UTF8Encoding($false)))
            break
        } else {
            if (-not $ciaProc.HasExited) {
                Stop-Process -Id $ciaProc.Id -Force -ErrorAction SilentlyContinue
            }
            Start-Sleep -Milliseconds 200
        }
    }

    if (-not $winningStrat) {
        if ($sbProc -and -not $sbProc.HasExited) {
            Stop-Process -Id $sbProc.Id -Force -ErrorAction SilentlyContinue
        }
        Write-Host "[!] Hicbir strateji otomatik dogrulanamadi. Varsayilan '-r 1+s' kaydediliyor." -ForegroundColor Yellow
        [System.IO.File]::WriteAllText($SavedStrategyFile, "-r 1+s", (New-Object System.Text.UTF8Encoding($false)))
        exit 2
    }
}

Write-Host "[+] DPIblox tuneli hazir! (127.0.0.1:8849)" -ForegroundColor Green
if (-not $NoPause) { Read-Host "Cikmak icin Enter'a basin" }
