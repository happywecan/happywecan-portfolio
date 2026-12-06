<#
.SYNOPSIS
    Validates and installs a manually prepared, git-ignored .env.production.local
    to /opt/portfolio/.env on the target GCP VM over IAP.
#>
[CmdletBinding()]
param(
    [string]$Project = 'angelo-portfolio-2026-1206',
    [string]$Zone = 'us-central1-a',
    [string]$Instance = 'angelo-portfolio-vm',
    [string]$EnvFileName = '.env.production.local',
    [string]$RemoteDestination = '/opt/portfolio/.env',
    [switch]$ValidateOnly
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
if (Get-Variable -Name PSNativeCommandUseErrorActionPreference -ErrorAction SilentlyContinue) {
    $PSNativeCommandUseErrorActionPreference = $false
}

function Assert-CommandAvailable {
    param([Parameter(Mandatory = $true)][string]$Name)

    if (-not (Get-Command -Name $Name -ErrorAction SilentlyContinue)) {
        throw "Required command '$Name' was not found in PATH."
    }
}

function Invoke-CheckedCommand {
    param(
        [Parameter(Mandatory = $true)][string]$Executable,
        [Parameter(Mandatory = $true)][string[]]$Arguments,
        [Parameter(Mandatory = $true)][string]$FailureMessage
    )

    & $Executable @Arguments
    if ($LASTEXITCODE -ne 0) {
        throw "$FailureMessage (exit code $LASTEXITCODE)."
    }
}

function Get-RepoRoot {
    $root = (& git -C $PSScriptRoot rev-parse --show-toplevel 2>$null)
    if ($LASTEXITCODE -ne 0 -or [string]::IsNullOrWhiteSpace($root)) {
        throw "Failed to locate git repository root from '$PSScriptRoot'."
    }
    return $root.Trim()
}

function Assert-GitIgnoredLocalFile {
    param(
        [Parameter(Mandatory = $true)][string]$RepoRoot,
        [Parameter(Mandatory = $true)][string]$FileName
    )

    if ($FileName -notmatch '^[^\\/:*?"<>|]+$') {
        throw "EnvFileName must be a plain file name in the repository root."
    }

    $fullPath = Join-Path -Path $RepoRoot -ChildPath $FileName
    if (-not (Test-Path -LiteralPath $fullPath -PathType Leaf)) {
        throw "Missing environment file at '$fullPath'."
    }

    $trackedFiles = & git -C $RepoRoot ls-files -- $FileName
    if ($LASTEXITCODE -ne 0) {
        throw "Failed to verify git tracking status for '$FileName' (exit code $LASTEXITCODE)."
    }
    if ($trackedFiles) {
        throw "Refusing to upload '$FileName': file is tracked by git."
    }

    & git -C $RepoRoot check-ignore -q -- $FileName *> $null
    if ($LASTEXITCODE -ne 0) {
        throw "Refusing to upload '$FileName': file is not git-ignored."
    }

    return $fullPath
}

function Unwrap-EnvValue {
    param([Parameter(Mandatory = $true)][string]$RawValue)

    $trimmed = $RawValue.Trim()
    if ($trimmed.Length -ge 2) {
        $first = $trimmed[0]
        $last = $trimmed[$trimmed.Length - 1]
        if (($first -eq '"' -and $last -eq '"') -or ($first -eq "'" -and $last -eq "'")) {
            return $trimmed.Substring(1, $trimmed.Length - 2)
        }
    }
    return $trimmed
}

function Assert-ValidProductionEnv {
    param([Parameter(Mandatory = $true)][string]$FilePath)

    $requiredKeys = @('MONGODB_URI', 'SECRET_KEY', 'ADMIN_USER', 'ADMIN_PASSWORD')
    $envValues = @{}

    $lines = [System.IO.File]::ReadAllLines($FilePath, [System.Text.Encoding]::UTF8)
    foreach ($line in $lines) {
        if ($line -match '^\s*(?:#.*)?$') {
            continue
        }
        if ($line -match '^\s*(?:export\s+)?([A-Za-z_][A-Za-z0-9_]*)\s*=(.*)$') {
            $key = $Matches[1]
            if ($requiredKeys -contains $key) {
                if ($envValues.ContainsKey($key)) {
                    throw "Duplicate definition found for required key '$key'."
                }
                $envValues[$key] = Unwrap-EnvValue -RawValue $Matches[2]
            }
        }
    }

    foreach ($key in $requiredKeys) {
        if (-not $envValues.ContainsKey($key) -or [string]::IsNullOrWhiteSpace($envValues[$key])) {
            throw "Required key '$key' is missing or empty."
        }
    }

    if ([System.Text.Encoding]::UTF8.GetByteCount($envValues['SECRET_KEY']) -lt 32) {
        throw 'SECRET_KEY must contain at least 32 UTF-8 bytes.'
    }

    $mongoUri = $envValues['MONGODB_URI']
    if ($mongoUri -notmatch '^mongodb(?:\+srv)?://') {
        throw "MONGODB_URI must use the mongodb:// or mongodb+srv:// scheme."
    }

    if ($mongoUri -match '100\.120\.13\.3') {
        throw "Refusing MONGODB_URI: test host 100.120.13.3 is not allowed."
    }

    if ($mongoUri -match '(?i)^mongodb(?:\+srv)?://[^/]+/app_test(?:[/?#]|$)' -or
        $mongoUri -match '(?i)[?&]authSource=app_test(?:&|#|$)') {
        throw "Refusing MONGODB_URI: test database app_test is not allowed."
    }

    if ($mongoUri -notmatch '^mongodb(?:\+srv)?://[^/?#]+/([^/?#]+)') {
        throw 'MONGODB_URI must explicitly name the production database.'
    }

    if ($mongoUri -notmatch '^mongodb(?:\+srv)?://(?:[^/?#]+@)?([^/?#]+)') {
        throw "MONGODB_URI does not contain a valid host authority."
    }

    $authority = $Matches[1]
    $hosts = $authority -split ','
    foreach ($hostEntry in $hosts) {
        $hostName = ($hostEntry -replace ':\d+$', '').Trim()
        if ($hostName -notmatch '(?i)(?:^|\.)mongodb\.net$') {
            throw "Refusing MONGODB_URI: all MongoDB hosts must be MongoDB Atlas (*.mongodb.net)."
        }
    }
}

Assert-CommandAvailable -Name 'git'
Assert-CommandAvailable -Name 'gcloud'

if ($RemoteDestination -notmatch '^/[A-Za-z0-9._/-]+$' -or $RemoteDestination -match '\.\.') {
    throw "RemoteDestination must be a safe absolute POSIX path."
}

$remoteDir = $RemoteDestination -replace '/[^/]+$', ''
if ([string]::IsNullOrWhiteSpace($remoteDir)) {
    $remoteDir = '/'
}

$repoRoot = Get-RepoRoot
$localEnvPath = Assert-GitIgnoredLocalFile -RepoRoot $repoRoot -FileName $EnvFileName
Assert-ValidProductionEnv -FilePath $localEnvPath

if ($ValidateOnly) {
    Write-Host "Validated '$EnvFileName' locally (required keys present; secrets not displayed). No upload performed."
    return
}

$tmpDirName = "portfolio-env-$([Guid]::NewGuid().ToString('N'))"
$remoteTmpDir = "/tmp/$tmpDirName"
$remoteTmpFile = "$remoteTmpDir/.env"

Write-Host "Validated '$EnvFileName' (required keys present; secrets not displayed)."

$remoteDirCreated = $false
try {
    # Single-quoted POSIX paths only so Windows PowerShell -> gcloud.cmd argument passing stays safe.
    $createTmpDirCommand = "set -eu; umask 077; mkdir -m 0700 -- '$remoteTmpDir'"
    Write-Host "Creating private temporary directory '$remoteTmpDir' (0700) on '$Instance' ($Project / $Zone)..."
    Invoke-CheckedCommand -Executable 'gcloud' -Arguments @(
        'compute', 'ssh', '--tunnel-through-iap',
        "--project=$Project",
        "--zone=$Zone",
        '--quiet',
        $Instance,
        '--command', $createTmpDirCommand
    ) -FailureMessage "Failed to create temporary directory '$remoteTmpDir' on '$Instance'"
    $remoteDirCreated = $true

    Write-Host "Uploading '$EnvFileName' into private directory '$remoteTmpDir' on '$Instance'..."
    Invoke-CheckedCommand -Executable 'gcloud' -Arguments @(
        'compute', 'scp', '--tunnel-through-iap',
        "--project=$Project",
        "--zone=$Zone",
        '--quiet',
        $localEnvPath,
        "${Instance}:${remoteTmpFile}"
    ) -FailureMessage "Failed to upload '$EnvFileName' to '$remoteTmpFile' on '$Instance'"

    $installCommand = (
        "set -eu; " +
        "umask 077; " +
        "if [ ! -d '$remoteDir' ]; then sudo install -d -o root -g root -m 0755 '$remoteDir'; fi; " +
        "sudo install -o root -g root -m 0600 '$remoteTmpFile' '$RemoteDestination'; " +
        "rm -f -- '$remoteTmpFile'; " +
        "rmdir -- '$remoteTmpDir'"
    )

    Write-Host "Installing '$RemoteDestination' (root:root, 0600) and removing temporary directory..."
    Invoke-CheckedCommand -Executable 'gcloud' -Arguments @(
        'compute', 'ssh', '--tunnel-through-iap',
        "--project=$Project",
        "--zone=$Zone",
        '--quiet',
        $Instance,
        '--command', $installCommand
    ) -FailureMessage "Failed to install '$RemoteDestination' on '$Instance'"
    $remoteDirCreated = $false
}
finally {
    if ($remoteDirCreated) {
        Write-Warning -Message "Attempting best-effort cleanup of remote temporary directory '$remoteTmpDir'..." -WarningAction Continue
        try {
            $cleanupCommand = "rm -f -- '$remoteTmpFile'; rmdir -- '$remoteTmpDir'"
            & gcloud compute ssh --tunnel-through-iap `
                "--project=$Project" `
                "--zone=$Zone" `
                '--quiet' `
                $Instance `
                '--command' $cleanupCommand *> $null
            if ($LASTEXITCODE -ne 0) {
                Write-Warning -Message "Best-effort cleanup of '$remoteTmpDir' exited with code $LASTEXITCODE." -WarningAction Continue
            }
        }
        catch {
            Write-Warning -Message "Best-effort cleanup of '$remoteTmpDir' failed: $($_.Exception.Message)" -WarningAction Continue
        }
    }
}

Write-Host "Successfully installed '$RemoteDestination' on '$Instance' and removed '$remoteTmpDir'."
