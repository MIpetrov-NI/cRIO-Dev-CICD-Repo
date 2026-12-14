param(
    [ValidateSet('both', 'all', 'rt', 'rt_subset', 'fpga', 'fpga_rt_subset', 'vivado', 'interface_plan')]
    [string]$PackageSet = 'both',
    [string]$LogDirectory,
    [switch]$VerifyOnly
)

$ErrorActionPreference = 'Stop'

if ($PackageSet -eq 'fpga_rt_subset') {
    & $PSCommandPath -PackageSet fpga -VerifyOnly:$VerifyOnly
    & $PSCommandPath -PackageSet rt_subset -VerifyOnly:$VerifyOnly -LogDirectory $LogDirectory
    return
}

function Invoke-Nipkg {
    & nipkg @args
    if ($LASTEXITCODE -ne 0) {
        throw "nipkg $($args -join ' ') failed (exit $LASTEXITCODE)."
    }
}

if ($PackageSet -eq 'interface_plan') {
    if ($VerifyOnly) { throw 'interface_plan already runs in simulation mode.' }
    Invoke-Nipkg feed-add --name=crio-test-compactrio-26-3 'https://download.ni.com/support/nipkg/products/ni-c/ni-compactrio/26.3/released'
    Invoke-Nipkg update
    Invoke-Nipkg install --simulate --verbose --accept-eulas -y `
        'ni-compactrio-labview-support:windows_x64=26.3.0.49339-0+f187' `
        'ni-rio-fpga-driver:windows_x64=26.3.0.49349-0+f197'
    return
}

$packages = @(
    @{ Set = 'rt'; Id = 'ni-labview-2026-rt-module-en'; Version = '26.1.3.49152-0+f0'; Feed = 'ni-l/ni-labview-2026-rt-module' }
    @{ Set = 'fpga'; Id = 'ni-labview-2026-fpga-module'; Version = '26.1.0.49421-0+f269'; Feed = 'ni-l/ni-labview-2026-fpga-module' }
    @{ Set = 'vivado'; Id = 'ni-vivado-2021.1-cg'; Version = '26.1.0.49239-0+f87'; Feed = 'ni-v/ni-vivado-2021.1-cg' }
)
if ($PackageSet -eq 'rt_subset') {
    $rtFeed = ($packages | Where-Object { $_.Set -eq 'rt' }).Feed
    $packages = @(
        @{ Id = 'ni-lvrt-26.1.0-linux-labview-support'; Version = '26.1.0.49357-0+f205'; Feed = $rtFeed }
        @{ Id = 'ni-labview-2026-rt-module-providers-en'; Version = '26.1.0.49365-0+f213'; Feed = $rtFeed }
        @{ Id = 'ni-labview-2026-rt-module-lic'; Version = '26.1.0.49353-0+f201'; Feed = $rtFeed }
    )
} elseif ($PackageSet -eq 'both') {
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
        $installed = Invoke-Nipkg list-installed
        if ($PackageSet -eq 'rt_subset' -and ($installed -match '^ni-visa-shared-components\s')) {
            throw 'The worker already has NI-VISA Shared Components; it cannot prove the subset works without them.'
        }
        $missing = @($packages | Where-Object {
            $id = [regex]::Escape($_.Id)
            $version = [regex]::Escape($_.Version)
            -not ($installed -cmatch "^$id`t$version`twindows_x64(?:`t|$)")
        })
        if (-not $VerifyOnly -and $missing.Count -gt 0) {
            foreach ($package in ($missing | Sort-Object -Property { $_.Feed } -Unique)) {
            $feedName = "crio-test-$($package.Id.Replace('.', '-'))"
            Invoke-Nipkg feed-add "--name=$feedName" "https://download.ni.com/support/nipkg/products/$($package.Feed)/26.1/released"
        }
        Invoke-Nipkg update
        $pins = @($packages | ForEach-Object { "$($_.Id):windows_x64=$($_.Version)" })
        if ($PackageSet -eq 'rt_subset') {
            $plan = Invoke-Nipkg install --simulate @installOptions @pins
            $plan | Write-Output
            if ($LogDirectory) {
                $plan | Set-Content -LiteralPath (Join-Path $LogDirectory 'transaction-plan.txt')
            }
            if ($plan -match '\bni-visa-shared-components\b') {
                throw 'The RT subset still resolves NI-VISA Shared Components. No package install was attempted.'
            }
            if (-not ($plan -match '^\s*The following packages will be installed:')) {
                throw 'NIPM did not report an install transaction for the RT subset. No package install was attempted.'
            }
        }
        Invoke-Nipkg install @installOptions @pins
        $installed = Invoke-Nipkg list-installed
    }
    if ($LogDirectory) {
        $installed | Set-Content -LiteralPath (Join-Path $LogDirectory 'installed-packages.txt')
    }
    if ($PackageSet -eq 'rt_subset' -and ($installed -match '^ni-visa-shared-components\s')) {
        throw 'NI-VISA Shared Components appeared in the resulting inventory; the RT subset did not avoid it.'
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
