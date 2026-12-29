[CmdletBinding()]
param(
    [string] $PackagePath
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$logPath = $null
try {
    if ([string]::IsNullOrWhiteSpace($PackagePath)) {
        $PackagePath = Join-Path $PSScriptRoot 'Moonlight.msi'
    }
    $PackagePath = (Resolve-Path -LiteralPath $PackagePath).Path
    $installer = New-Object -ComObject WindowsInstaller.Installer
    $database = $installer.OpenDatabase($PackagePath, 0)
    $view = $database.OpenView('SELECT `Value` FROM `Property` WHERE `Property` = ''ProductCode''')
    $view.Execute()
    $record = $view.Fetch()
    if (-not $record) { throw 'The MSI has no ProductCode.' }
    $productCode = $record.StringData(1)
    $parsedProductCode = [Guid]::Empty
    if (-not [Guid]::TryParse($productCode, [ref]$parsedProductCode)) {
        throw 'The MSI has an invalid ProductCode.'
    }
    $view.Close()
    [void][Runtime.InteropServices.Marshal]::ReleaseComObject($record)
    [void][Runtime.InteropServices.Marshal]::ReleaseComObject($view)
    [void][Runtime.InteropServices.Marshal]::ReleaseComObject($database)

    # MSI secure repair requires the filename used for the original install.
    # Consult Windows Installer rather than renaming every published package.
    $packageName = 'Moonlight.msi'
    try {
        $registeredName = $installer.ProductInfo($productCode, 'PackageName')
        if ($registeredName) { $packageName = $registeredName }
    } catch {
        # A new product has no registered source filename yet.
    }
    [void][Runtime.InteropServices.Marshal]::ReleaseComObject($installer)
    if ([IO.Path]::GetFileName($packageName) -ne $packageName -or
        [IO.Path]::GetExtension($packageName) -ne '.msi') {
        throw 'Windows Installer returned an invalid package filename.'
    }

    # Keep the source outside AppData, which packaged shells can virtualize.
    # Windows Installer's SYSTEM service must see the same physical path.
    $cacheRoot = Join-Path $env:USERPROFILE '.moonlight-installer'
    $cacheDirectory = Join-Path (Join-Path $cacheRoot 'packages') $productCode
    $logDirectory = Join-Path $PSScriptRoot 'Moonlight-install-logs'
    New-Item -ItemType Directory -Path $cacheDirectory -Force | Out-Null
    New-Item -ItemType Directory -Path $logDirectory -Force | Out-Null
    $cachedPackage = Join-Path $cacheDirectory $packageName
    if ($PackagePath -ne $cachedPackage) {
        Copy-Item -LiteralPath $PackagePath -Destination $cachedPackage -Force
    }
    $logPath = Join-Path $logDirectory ('install-{0}-{1}.log' -f (Get-Date -Format 'yyyyMMdd-HHmmss'), $PID)
    Write-Host "Installing Moonlight. Approve the Windows administrator prompt if shown."
    Write-Host "Log: $logPath"
    $process = Start-Process -FilePath 'msiexec.exe' -ArgumentList @(
        '/i', ('"' + $cachedPackage + '"'), '/passive', '/norestart',
        '/L*V', ('"' + $logPath + '"')
    ) -Wait -PassThru
    switch ($process.ExitCode) {
        0 { Write-Host 'Moonlight installation completed successfully.' -ForegroundColor Green }
        3010 { Write-Host 'Moonlight installation completed. Windows requests a restart.' -ForegroundColor Yellow }
        1602 { throw 'Installation was cancelled.' }
        1618 { throw 'Another Windows installation is running. Wait for it to finish and try again.' }
        default { throw "Windows Installer failed with code $($process.ExitCode)." }
    }
    exit 0
} catch {
    Write-Host $_.Exception.Message -ForegroundColor Red
    if ($logPath) { Write-Host "Diagnostic log: $logPath" }
    exit 1
}
