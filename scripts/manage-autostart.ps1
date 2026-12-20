#Requires -Version 5.1
param(
    [switch]$Enable,
    [switch]$Disable,
    [string]$TargetUser = ""
)

$ErrorActionPreference = 'Stop'

$currentPrincipal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $currentPrincipal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    throw "manage-autostart.ps1 yonetici izni gerektirir."
}

$RootDir = Split-Path -Parent $PSScriptRoot
$TrayExe = Join-Path $RootDir "DPIblox.exe"
$TunnelScript = Join-Path $PSScriptRoot "start-tunnel.ps1"

$TaskTunnel = "DPIblox-Tunnel"
$TaskTray = "DPIblox-Tray"

if (-not $Enable -and -not $Disable) {
    $Enable = $true
}

if ($Disable) {
    foreach ($t in @($TaskTunnel, $TaskTray)) {
        if (Get-ScheduledTask -TaskName $t -ErrorAction SilentlyContinue) {
            Unregister-ScheduledTask -TaskName $t -Confirm:$false
            Write-Host "[+] Zamanlanmis gorev kaldirildi: $t" -ForegroundColor Yellow
        }
    }
    $svc = Get-Service -Name "ProxiFyreService" -ErrorAction SilentlyContinue
    if ($svc) {
        Set-Service -Name "ProxiFyreService" -StartupType Manual
    }
    # Eski Startup klasoru kisayolini da temizle
    $oldLnk = Join-Path $env:APPDATA "Microsoft\Windows\Start Menu\Programs\Startup\DPIblox Tunel.lnk"
    if (Test-Path $oldLnk) { Remove-Item $oldLnk -Force -ErrorAction SilentlyContinue }
    exit 0
}

if (-not (Test-Path $TrayExe)) {
    & powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot "build-tray.ps1")
}

# 1. ProxiFyreService'i Automatic yap (Windows acilisinda otomatik baslar)
$svc = Get-Service -Name "ProxiFyreService" -ErrorAction SilentlyContinue
if ($svc) {
    Set-Service -Name "ProxiFyreService" -StartupType Automatic
    Write-Host "[+] ProxiFyreService -> Automatic (PC acilisinda otomatik baslar)" -ForegroundColor Green
}

# 2. DPIblox-Tunnel: Sistem acilisinda (oturum acmadan once!) ciadpi + sing-box baslatir
#    Boylece Discord'un kendi autostart Update.exe sureci bile 'Update Failed' almadan baglanir!
$tunnelAction = New-ScheduledTaskAction -Execute "powershell.exe" -Argument "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$TunnelScript`" -Silent" -WorkingDirectory $RootDir
$tunnelTrigger = New-ScheduledTaskTrigger -AtStartup
$tunnelPrincipal = New-ScheduledTaskPrincipal -UserId "NT AUTHORITY\SYSTEM" -LogonType ServiceAccount -RunLevel Highest
$tunnelSettings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit (New-TimeSpan -Seconds 0) -RestartCount 3 -RestartInterval (New-TimeSpan -Minutes 1)

Register-ScheduledTask -TaskName $TaskTunnel -Action $tunnelAction -Trigger $tunnelTrigger -Principal $tunnelPrincipal -Settings $tunnelSettings -Description "DPIblox yerel ByeDPI + sing-box tunelini Windows acilisinda baslatir." -Force | Out-Null
Write-Host "[+] Gorev olusturuldu: $TaskTunnel (Windows Acilisi / SYSTEM)" -ForegroundColor Green

# 3. DPIblox-Tray: Kullanici oturum actiginda sag altta tepsi simgesini UAC'siz (Highest) baslatir
if ([string]::IsNullOrWhiteSpace($TargetUser)) {
    $TargetUser = "$env:USERDOMAIN\$env:USERNAME"
}
$trayAction = New-ScheduledTaskAction -Execute $TrayExe -WorkingDirectory $RootDir
$trayTrigger = New-ScheduledTaskTrigger -AtLogOn -User $TargetUser
$trayPrincipal = New-ScheduledTaskPrincipal -UserId $TargetUser -LogonType Interactive -RunLevel Highest
$traySettings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit (New-TimeSpan -Seconds 0) -MultipleInstances IgnoreNew

Register-ScheduledTask -TaskName $TaskTray -Action $trayAction -Trigger $trayTrigger -Principal $trayPrincipal -Settings $traySettings -Description "DPIblox sistem tepsisi uygulamasini oturum acilisinda baslatir." -Force | Out-Null
Write-Host "[+] Gorev olusturuldu: $TaskTray (Oturum Acilisi / Sag Alt Simge)" -ForegroundColor Green

# Eski Startup klasoru kisayolini temizle (cift baslama olmasin)
$oldLnk = Join-Path $env:APPDATA "Microsoft\Windows\Start Menu\Programs\Startup\DPIblox Tunel.lnk"
if (Test-Path $oldLnk) { Remove-Item $oldLnk -Force -ErrorAction SilentlyContinue }
