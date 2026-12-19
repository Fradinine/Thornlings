[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [string]$GodotExe,

    [Parameter(Mandatory)]
    [string]$OutputDirectory
)

$ErrorActionPreference = 'Stop'

$engine = (Get-Item -LiteralPath $GodotExe).FullName
$project = Join-Path (Split-Path -Parent $PSScriptRoot) 'godot'
$noticesScript = Join-Path $PSScriptRoot 'godot-notices.gd'
$checkScript = Join-Path $PSScriptRoot 'verify-release-pack.gd'
$raidSmokeScript = Join-Path $project 'tests/generated_raid_smoke.gd'
$output = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($OutputDirectory)

if (Test-Path -LiteralPath $output) {
    throw "Choose a new output folder so files from a previous build cannot enter this package."
}
$output = $output.TrimEnd([char[]]@('\', '/'))
$parent = Split-Path -Parent $output
$packageName = Split-Path -Leaf $output
$staging = Join-Path $parent ('.' + $packageName + '-staging-' + [guid]::NewGuid().ToString('N'))
[IO.Directory]::CreateDirectory($staging) | Out-Null
Write-Host "Building and checking the package in $staging"

$executable = Join-Path $staging 'Thornlings.exe'
$pack = Join-Path $staging 'Thornlings.pck'
$notices = Join-Path $staging 'GODOT_NOTICES.txt'

& $engine --headless --path $project --editor --import --quit
if ($LASTEXITCODE -ne 0) {
    throw "Godot import failed with exit code $LASTEXITCODE."
}

& $engine --headless --path $project --export-release 'Windows x86_64' $executable
if ($LASTEXITCODE -ne 0) {
    throw "Windows release export failed with exit code $LASTEXITCODE."
}

$artifactNames = 'Thornlings.exe', 'Thornlings.pck', 'GODOT_NOTICES.txt'
$testAppData = Join-Path ([IO.Path]::GetTempPath()) ('Thornlings pack checks ' + [guid]::NewGuid().ToString('N'))
[IO.Directory]::CreateDirectory($testAppData) | Out-Null
Write-Host "Using temporary Windows app data for package checks: $testAppData"

$playerAppData = $env:APPDATA
Push-Location -LiteralPath $staging
try {
    # Godot resolves user:// under APPDATA on Windows.
    $env:APPDATA = $testAppData

    & $engine --headless --path $project --script $noticesScript -- $notices
    if ($LASTEXITCODE -ne 0) {
        throw "Writing the Godot notices failed with exit code $LASTEXITCODE."
    }

    foreach ($name in $artifactNames) {
        $artifact = Get-Item -LiteralPath (Join-Path $staging $name)
        if ($artifact.Length -le 0) {
            throw "The package contains an empty $name."
        }
    }

    $metadata = [Diagnostics.FileVersionInfo]::GetVersionInfo($executable)
    if ($metadata.ProductName -cne 'Thornlings' -or $metadata.FileDescription -cne 'Thornlings') {
        throw "The Windows executable is missing its Thornlings product name or file description."
    }

    $checkReport = & $engine --headless --main-pack $pack --script $checkScript --quit-after 1200
    $checkExitCode = $LASTEXITCODE
    $checkReport
    if ($checkExitCode -ne 0 -or -not ($checkReport -match '^Verified release PCK:')) {
        throw "The exported pack did not pass verification."
    }

    # Mount the exported resources and run the test script externally.
    $raidReport = & $engine --headless --main-pack $pack --script $raidSmokeScript --fixed-fps 60 --quit-after 32000 2>&1
    $raidExitCode = $LASTEXITCODE
    $raidReport
    if ($raidExitCode -ne 0 -or -not ($raidReport -match '^Generated raids passed:') -or
            ($raidReport -match '^\s*(SCRIPT )?ERROR:')) {
        throw "The exported pack did not pass the generated raid smoke test."
    }
} finally {
    $env:APPDATA = $playerAppData
    Pop-Location
}

# Exercise the real release executable before exposing the final package.
& (Join-Path $PSScriptRoot 'test-windows-launch.ps1') -PackageDirectory $staging

$stagePath = (Resolve-Path -LiteralPath $staging).ProviderPath
if ((Split-Path -Parent $stagePath) -ne $parent -or (Test-Path -LiteralPath $output)) {
    throw "The verified staging folder cannot be moved to $output."
}
[IO.Directory]::Move($stagePath, $output)
foreach ($name in $artifactNames) {
    Get-Item -LiteralPath (Join-Path $output $name)
}