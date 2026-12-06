[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [ValidateSet('Install', 'Rollback')]
    [string] $Action,

    [Parameter(Mandatory = $true)]
    [string] $AddOnsPath,

    [Parameter(Mandatory = $true, ParameterSetName = 'Install')]
    [string] $ZipPath,

    [Parameter(Mandatory = $true, ParameterSetName = 'Rollback')]
    [string] $RollbackFrom,

    [string] $ExpectedSha256,

    [switch] $Apply
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Get-FullPath([string] $Path) {
    return [IO.Path]::GetFullPath((Resolve-Path -LiteralPath $Path).Path)
}

function Test-ChildPath([string] $Parent, [string] $Child) {
    $parentFull = [IO.Path]::GetFullPath($Parent).TrimEnd([IO.Path]::DirectorySeparatorChar) + [IO.Path]::DirectorySeparatorChar
    $childFull = [IO.Path]::GetFullPath($Child)
    return $childFull.StartsWith($parentFull, [StringComparison]::OrdinalIgnoreCase)
}

$addonsFull = Get-FullPath $AddOnsPath
$target = Join-Path $addonsFull 'KeepersWarCommand'
if (-not (Test-Path -LiteralPath $addonsFull -PathType Container)) {
    throw "AddOns path is not a directory: $addonsFull"
}

$timestamp = [DateTime]::UtcNow.ToString('yyyyMMdd-HHmmss')
$stage = Join-Path $addonsFull ('.kwc-visual-stage-' + [Guid]::NewGuid().ToString('N'))
$backup = Join-Path $addonsFull ("KeepersWarCommand.backup-$timestamp-$([Guid]::NewGuid().ToString('N').Substring(0, 8))")

if ($Action -eq 'Install') {
    $zipFull = Get-FullPath $ZipPath
    $hash = (Get-FileHash -LiteralPath $zipFull -Algorithm SHA256).Hash.ToLowerInvariant()
    if ($ExpectedSha256 -and $hash -ne $ExpectedSha256.Trim().ToLowerInvariant()) {
        throw "ZIP SHA-256 mismatch. Expected $ExpectedSha256; got $hash"
    }

    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $zip = [IO.Compression.ZipFile]::OpenRead($zipFull)
    try {
        $files = @($zip.Entries | Where-Object { -not [string]::IsNullOrEmpty($_.Name) })
        if ($files.Count -eq 0) { throw 'ZIP contains no files.' }
        foreach ($entry in $zip.Entries) {
            $normalized = $entry.FullName.Replace('\', '/')
            if ($normalized.StartsWith('/') -or $normalized -match '^[A-Za-z]:' -or $normalized.Contains(':') -or $normalized.Split('/') -contains '..') {
                throw "Unsafe ZIP path: $($entry.FullName)"
            }
        }
        $tops = @($zip.Entries | ForEach-Object { $_.FullName.Replace('\', '/').Split('/')[0] } | Sort-Object -Unique)
        if ($tops.Count -ne 1 -or $tops[0] -ne 'KeepersWarCommand') {
            throw "Expected exactly one ZIP root folder named KeepersWarCommand; found: $($tops -join ', ')"
        }
        if (-not ($zip.Entries | Where-Object { $_.FullName.Replace('\', '/') -eq 'KeepersWarCommand/KeepersWarCommand.toc' })) {
            throw 'ZIP is missing KeepersWarCommand/KeepersWarCommand.toc.'
        }
    } finally {
        $zip.Dispose()
    }

    Write-Output "Action: Install"
    Write-Output "ZIP: $zipFull"
    Write-Output "SHA-256: $hash"
    Write-Output "AddOns: $addonsFull"
    Write-Output "Target: $target"
    if (Test-Path -LiteralPath $target) { Write-Output "Existing addon backup: $backup" }
    Write-Output 'SavedVariables and the game executable are not accessed.'
    if (-not $Apply) { Write-Output 'DRY RUN: no files changed. Re-run with -Apply to install.'; exit 0 }

    $movedExisting = $false
    try {
        New-Item -ItemType Directory -Path $stage | Out-Null
        [IO.Compression.ZipFile]::ExtractToDirectory($zipFull, $stage)
        $stagedAddon = Join-Path $stage 'KeepersWarCommand'
        if (-not (Test-Path -LiteralPath (Join-Path $stagedAddon 'KeepersWarCommand.toc') -PathType Leaf)) {
            throw 'Staged addon is missing its TOC file.'
        }
        if (Test-Path -LiteralPath $target) {
            Move-Item -LiteralPath $target -Destination $backup
            $movedExisting = $true
        }
        Move-Item -LiteralPath $stagedAddon -Destination $target
        Write-Output "Installed: $target"
        if ($movedExisting) { Write-Output "Rollback copy: $backup" }
    } catch {
        if ($movedExisting -and -not (Test-Path -LiteralPath $target) -and (Test-Path -LiteralPath $backup)) {
            Move-Item -LiteralPath $backup -Destination $target
            Write-Output 'Install failed; previous addon folder restored.'
        }
        throw
    } finally {
        if (Test-Path -LiteralPath $stage) { Remove-Item -LiteralPath $stage -Recurse -Force }
    }
    exit 0
}

$rollbackFull = Get-FullPath $RollbackFrom
if (-not (Test-ChildPath $addonsFull $rollbackFull) -or
    (Split-Path -Parent $rollbackFull) -ne $addonsFull -or
    (Split-Path -Leaf $rollbackFull) -notmatch '^KeepersWarCommand\.backup-[A-Za-z0-9-]+$') {
    throw 'RollbackFrom must be a KeepersWarCommand.backup-* sibling folder directly inside the selected AddOns directory.'
}
if (-not (Test-Path -LiteralPath (Join-Path $rollbackFull 'KeepersWarCommand.toc') -PathType Leaf)) {
    throw "Rollback folder is missing KeepersWarCommand.toc: $rollbackFull"
}
Write-Output 'Action: Rollback'
Write-Output "Rollback source: $rollbackFull"
Write-Output "AddOns: $addonsFull"
Write-Output "Target: $target"
if (Test-Path -LiteralPath $target) { Write-Output "Current addon preserved as: $backup" }
Write-Output 'SavedVariables and the game executable are not accessed.'
if (-not $Apply) { Write-Output 'DRY RUN: no files changed. Re-run with -Apply to restore.'; exit 0 }

$movedCurrent = $false
try {
    New-Item -ItemType Directory -Path $stage | Out-Null
    $stagedAddon = Join-Path $stage 'KeepersWarCommand'
    New-Item -ItemType Directory -Path $stagedAddon | Out-Null
    Get-ChildItem -LiteralPath $rollbackFull -Force | Copy-Item -Destination $stagedAddon -Recurse -Force
    if (-not (Test-Path -LiteralPath (Join-Path $stagedAddon 'KeepersWarCommand.toc') -PathType Leaf)) {
        throw 'Rollback copy staging failed TOC verification.'
    }
    if (Test-Path -LiteralPath $target) {
        Move-Item -LiteralPath $target -Destination $backup
        $movedCurrent = $true
    }
    Move-Item -LiteralPath $stagedAddon -Destination $target
    Write-Output "Restored: $target"
    Write-Output "Original rollback source retained: $rollbackFull"
    if ($movedCurrent) { Write-Output "Replaced addon preserved as: $backup" }
} catch {
    if ($movedCurrent -and -not (Test-Path -LiteralPath $target) -and (Test-Path -LiteralPath $backup)) {
        Move-Item -LiteralPath $backup -Destination $target
        Write-Output 'Rollback failed; previously active addon folder restored.'
    }
    throw
} finally {
    if (Test-Path -LiteralPath $stage) { Remove-Item -LiteralPath $stage -Recurse -Force }
}
