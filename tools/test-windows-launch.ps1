[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [string]$PackageDirectory
)

$ErrorActionPreference = 'Stop'

$package = (Resolve-Path -LiteralPath $PackageDirectory).ProviderPath
$requiredFiles = 'Thornlings.exe', 'Thornlings.pck', 'GODOT_NOTICES.txt'
foreach ($name in $requiredFiles) {
    $file = Get-Item -LiteralPath (Join-Path $package $name)
    if ($file.PSIsContainer -or $file.Length -le 0) {
        throw "The Windows package is missing a usable $name."
    }
}

$runId = [guid]::NewGuid().ToString('N')
$testDirectory = Join-Path ([IO.Path]::GetTempPath()) "Thornlings launch test $runId"
$profile = "ThornlingsLaunchTest-$runId"
[IO.Directory]::CreateDirectory($testDirectory) | Out-Null
foreach ($name in $requiredFiles) {
    Copy-Item -LiteralPath (Join-Path $package $name) -Destination (Join-Path $testDirectory $name)
}

$overridePath = Join-Path $testDirectory 'override.cfg'
@"
[application]
config/use_custom_user_dir=true
config/custom_user_dir_name="$profile"
"@ | Set-Content -LiteralPath $overridePath -Encoding Ascii

$logPath = Join-Path $testDirectory 'launch.log'
Write-Host "Checking the standalone Thornlings executable. Log: $logPath"

$executable = Join-Path $testDirectory 'Thornlings.exe'
$arguments = @(
    '--quit-after', '120', '--max-fps', '60', '--verbose',
    '--audio-driver', 'Dummy', '--log-file', 'launch.log'
)
$process = Start-Process -FilePath $executable -ArgumentList $arguments -WorkingDirectory $testDirectory -WindowStyle Hidden -PassThru
try {
    if (-not $process.WaitForExit(20000)) {
        $process.Kill()
        throw "The standalone game did not exit before the timeout. Inspect $testDirectory."
    }
    if ($process.ExitCode -ne 0 -or -not (Test-Path -LiteralPath $logPath -PathType Leaf)) {
        throw "The standalone game did not finish a clean launch. Inspect $testDirectory."
    }
    if ((Select-String -LiteralPath $logPath -Pattern '^\s*(SCRIPT )?ERROR:' -Quiet) -or
            -not (Select-String -LiteralPath $logPath -Pattern "^Completed load for: 'res://cottage_raid[.]tscn'" -Quiet)) {
        throw "The standalone game did not load the cottage raid cleanly. Inspect $logPath."
    }
} finally {
    $process.Dispose()
}

foreach ($name in $requiredFiles + 'override.cfg') {
    Remove-Item -LiteralPath (Join-Path $testDirectory $name)
}
Write-Output "Verified standalone Windows launch. Log: $logPath"
