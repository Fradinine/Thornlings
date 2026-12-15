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
$output = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($OutputDirectory)

if (Test-Path -LiteralPath $output) {
    throw "Choose a new output folder so files from a previous build cannot enter this package."
}
[IO.Directory]::CreateDirectory($output) | Out-Null

$executable = Join-Path $output 'Thornlings.exe'
$notices = Join-Path $output 'GODOT_NOTICES.txt'

& $engine --headless --path $project --editor --import --quit
if ($LASTEXITCODE -ne 0) {
    throw "Godot import failed with exit code $LASTEXITCODE."
}

& $engine --headless --path $project --export-release 'Windows x86_64' $executable
if ($LASTEXITCODE -ne 0) {
    throw "Windows release export failed with exit code $LASTEXITCODE."
}

& $engine --headless --path $project --script $noticesScript -- $notices
if ($LASTEXITCODE -ne 0) {
    throw "Writing the Godot notices failed with exit code $LASTEXITCODE."
}

foreach ($name in 'Thornlings.exe', 'Thornlings.pck', 'GODOT_NOTICES.txt') {
    $artifact = Get-Item -LiteralPath (Join-Path $output $name)
    if ($artifact.Length -le 0) {
        throw "The package contains an empty $name."
    }
    $artifact
}