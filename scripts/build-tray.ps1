#Requires -Version 5.1
$ErrorActionPreference = 'Stop'

$RootDir = Split-Path -Parent $PSScriptRoot
$SrcFile = Join-Path $RootDir "src\DPIbloxTray.cs"
$OutExe = Join-Path $RootDir "DPIblox.exe"

$csc = "C:\Windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe"
if (-not (Test-Path $csc)) {
    $csc = "C:\Windows\Microsoft.NET\Framework\v4.0.30319\csc.exe"
}
if (-not (Test-Path $csc)) {
    throw ".NET Framework 4.x csc.exe bulunamadi!"
}

Write-Host "[*] DPIblox.exe derleniyor ($csc)..." -ForegroundColor Cyan
& $csc /nologo /target:winexe /optimize+ `
    /out:"$OutExe" `
    /r:System.dll `
    /r:System.Core.dll `
    /r:System.Drawing.dll `
    /r:System.Windows.Forms.dll `
    /r:System.ServiceProcess.dll `
    "$SrcFile"

if ($LASTEXITCODE -ne 0 -or -not (Test-Path $OutExe)) {
    throw "DPIblox.exe derlemesi basarisiz oldu!"
}

$sizeKb = [math]::Round((Get-Item $OutExe).Length / 1KB, 1)
Write-Host "[+] DPIblox.exe basariyla derlendi ($sizeKb KB) -> $OutExe" -ForegroundColor Green
