param(
    [ValidateSet('both', 'all', 'rt', 'fpga', 'vivado')]
    [string]$PackageSet = 'both',
    [string]$LogDirectory,
    [switch]$VerifyOnly
)

$ErrorActionPreference = 'Stop'

function Invoke-Nipkg {
    & nipkg @args
    if ($LASTEXITCODE -ne 0) {
        throw "nipkg $($args -join ' ') failed (exit $LASTEXITCODE)."
    }
}

$packages = @(
    @{ Set = 'rt'; Id = 'ni-labview-2026-rt-module-en'; Version = '26.1.3.49152-0+f0'; Feed = 'ni-l/ni-labview-2026-rt-module' }
    @{ Set = 'fpga'; Id = 'ni-labview-2026-fpga-module'; Version = '26.1.0.49421-0+f269'; Feed = 'ni-l/ni-labview-2026-fpga-module' }
    @{ Set = 'vivado'; Id = 'ni-vivado-2021.1-cg'; Version = '26.1.0.49239-0+f87'; Feed = 'ni-v/ni-vivado-2021.1-cg' }
)
if ($PackageSet -eq 'both') {
    $packages = @($packages | Where-Object { $_.Set -ne 'rt' })
} elseif ($PackageSet -ne 'all') {
    $packages = @($packages | Where-Object { $_.Set -eq $PackageSet })
}

$installOptions = @('--accept-eulas', '-y')
if ($LogDirectory -and -not $VerifyOnly) {
    $logStart = [DateTime]::UtcNow
    $policy = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Installer'
    if (-not (Test-Path -LiteralPath $policy)) {
        New-Item -Path $policy -Force | Out-Null
    }
    New-ItemProperty -Path $policy -Name Logging -Value 'voicewarmupx' -PropertyType String -Force | Out-Null
    $installOptions += '--verbose'
}

try {
    if (-not $VerifyOnly) {
        foreach ($package in $packages) {
            $feedName = "crio-test-$($package.Id.Replace('.', '-'))"
            Invoke-Nipkg feed-add "--name=$feedName" "https://download.ni.com/support/nipkg/products/$($package.Feed)/26.1/released"
        }
        Invoke-Nipkg update
        $pins = @($packages | ForEach-Object { "$($_.Id):windows_x64=$($_.Version)" })
        Invoke-Nipkg install @installOptions @pins
    }
    $installed = Invoke-Nipkg list-installed
    if ($LogDirectory) {
        $installed | Set-Content -LiteralPath (Join-Path $LogDirectory 'installed-packages.txt')
    }
    foreach ($package in $packages) {
        $id = [regex]::Escape($package.Id)
        $version = [regex]::Escape($package.Version)
        if (-not ($installed -cmatch "^$id`t$version`twindows_x64(?:`t|$)")) {
            throw "Installed inventory is missing $($package.Id) $($package.Version) (windows_x64)."
        }
        Write-Host "Verified $($package.Id) $($package.Version) (windows_x64)."
    }
} finally {
    if ($LogDirectory -and -not $VerifyOnly) {
        $sources = @(
            @{ Path = "$env:LOCALAPPDATA\National Instruments\NI Package Manager\Logs"; Filter = '*.txt'; Name = 'nipm-user' }
            @{ Path = "$env:ProgramData\National Instruments\NI Package Manager\Settings\NIPkgLogs"; Filter = '*.txt'; Name = 'nipm-system' }
            @{ Path = $env:TEMP; Filter = 'MSI*.log'; Name = 'msi-user' }
            @{ Path = "$env:SystemRoot\Temp"; Filter = 'MSI*.log'; Name = 'msi-system' }
        )
        foreach ($source in $sources) {
            if (-not (Test-Path -LiteralPath $source.Path -PathType Container)) { continue }
            $files = @(Get-ChildItem -LiteralPath $source.Path -Filter $source.Filter -File |
                Where-Object { $_.LastWriteTimeUtc -ge $logStart })
            if ($files.Count) {
                $destination = Join-Path $LogDirectory $source.Name
                New-Item -Path $destination -ItemType Directory -Force | Out-Null
                $files | Copy-Item -Destination $destination
            }
        }
    }
}
