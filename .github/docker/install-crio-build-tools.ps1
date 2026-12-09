$ErrorActionPreference = 'Stop'

function Invoke-Nipkg {
    & nipkg @args
    if ($LASTEXITCODE -ne 0) {
        throw "nipkg $($args -join ' ') failed (exit $LASTEXITCODE)."
    }
}

$packages = @(
    @{ Id = 'ni-labview-2026-rt-module-en'; Version = '26.1.3.49152-0+f0'; Feed = 'ni-l/ni-labview-2026-rt-module' }
    @{ Id = 'ni-labview-2026-fpga-module'; Version = '26.1.0.49421-0+f269'; Feed = 'ni-l/ni-labview-2026-fpga-module' }
    @{ Id = 'ni-vivado-2021.1-cg'; Version = '26.1.0.49239-0+f87'; Feed = 'ni-v/ni-vivado-2021.1-cg' }
)
foreach ($package in $packages) {
    $feedName = "crio-test-$($package.Id.Replace('.', '-'))"
    Invoke-Nipkg feed-add "--name=$feedName" "https://download.ni.com/support/nipkg/products/$($package.Feed)/26.1/released"
}
Invoke-Nipkg update
$pins = $packages | ForEach-Object { "$($_.Id):windows_x64=$($_.Version)" }
Invoke-Nipkg install --accept-eulas -y @pins

$installed = Invoke-Nipkg list-installed
foreach ($package in $packages) {
    $id = [regex]::Escape($package.Id)
    $version = [regex]::Escape($package.Version)
    if (-not ($installed -cmatch "^$id`t$version`twindows_x64(?:`t|$)")) {
        throw "Installed inventory is missing $($package.Id) $($package.Version) (windows_x64)."
    }
    Write-Host "Verified $($package.Id) $($package.Version) (windows_x64)."
}
