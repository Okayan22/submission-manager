param(
    [string]$ExePath,
    [switch]$Unregister
)

$scheme = 'pace'
$registryPath = "HKCU:\Software\Classes\$scheme"

if ($Unregister) {
    if (Test-Path $registryPath) {
        Remove-Item -Path $registryPath -Recurse -Force
    }
    Write-Host "Removed the per-user '$scheme://' protocol registration."
    exit 0
}

if ([string]::IsNullOrWhiteSpace($ExePath)) {
    throw 'Pass -ExePath with the built pace.exe path.'
}

$resolvedExe = (Resolve-Path -LiteralPath $ExePath).Path
if (-not (Test-Path -LiteralPath $resolvedExe -PathType Leaf)) {
    throw "App executable not found: $resolvedExe"
}

New-Item -Path $registryPath -Force | Out-Null
Set-Item -Path $registryPath -Value "URL:$scheme protocol"
New-ItemProperty -Path $registryPath -Name 'URL Protocol' -Value '' -PropertyType String -Force | Out-Null

$commandPath = Join-Path $registryPath 'shell\open\command'
New-Item -Path $commandPath -Force | Out-Null
Set-Item -Path $commandPath -Value ('"{0}" "%1"' -f $resolvedExe)

Write-Host "Registered '$scheme://' for this Windows user: $resolvedExe"
