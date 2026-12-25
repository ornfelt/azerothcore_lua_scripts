# Puts the local fixes back after run_all.ps1 / run_all.sh has re-cloned the repos.
# There is one patch per repo, patches/<section>/<repo>.patch. A patch that is already
# applied is skipped, and one that no longer fits changes nothing and is reported.
#
# Usage: apply_patches.ps1 [-DryRun] [-Reverse] [-ShowCmd] [REPO...]
#
#   REPO            only the patches with this in their name (case insensitive)
#   -DryRun, -n     only show what would happen
#   -Reverse, -r    take the fixes out again
#   -ShowCmd        print the git commands instead of running them
#   -Help, -h       show this help
#
# Usage examples:
# all patches:
#   .\patches\apply_patches.ps1
#
# only check if they still fit:
#   .\patches\apply_patches.ps1 -n
#
# a single repo:
#   .\patches\apply_patches.ps1 lua-battlepass
#
# undo a single repo:
#   .\patches\apply_patches.ps1 -Reverse socketeer
#
# print the git commands:
#   .\patches\apply_patches.ps1 -ShowCmd

param(
    [Parameter(Position = 0, ValueFromRemainingArguments = $true)]
    [string[]]$Repo = @(),
    [Alias('n')]
    [switch]$DryRun,
    [Alias('r')]
    [switch]$Reverse,
    [switch]$ShowCmd,
    [Alias('h')]
    [switch]$Help
)

function Write-Ok   ([string]$m) { Write-Host $m -ForegroundColor Green }
function Write-Err  ([string]$m) { Write-Host $m -ForegroundColor Red }
function Write-Warn ([string]$m) { Write-Host $m -ForegroundColor DarkYellow }
function Write-Info ([string]$m) { Write-Host $m -ForegroundColor Cyan }
function Write-Dim  ([string]$m) { Write-Host $m -ForegroundColor DarkGray }

$ExitFailed = 1
$ExitUsage = 2

function Show-Usage {
    foreach ($line in Get-Content -LiteralPath $PSCommandPath) {
        if (-not $line.StartsWith('#')) { break }
        Write-Host ($line -replace '^# ?', '')
    }
}

if ($Help) {
    Show-Usage
    exit 0
}
$unknown = @($Repo | Where-Object { $_ -like '-*' })
if ($unknown.Count -gt 0) {
    Write-Err "Unknown option: $($unknown -join ' ')"
    Show-Usage
    exit $ExitUsage
}

$patchesDir = $PSScriptRoot
$repoRoot = Split-Path -Parent $patchesDir
$patchesName = Split-Path -Leaf $patchesDir

# --whitespace=nowarn: the patched repos have trailing spaces and CRLF files of their own
$forward = @('apply', '--whitespace=nowarn')
$backward = $forward + '-R'
$doneWord = 'applied'
if ($Reverse) {
    $forward, $backward = $backward, $forward
    $doneWord = 'reversed'
}

# Runs git and returns its output as text, $LASTEXITCODE tells if it worked
function Invoke-GitText ([string[]]$GitArgs) {
    (& git @GitArgs 2>&1 | ForEach-Object { "$_" }) -join "`n"
}

function Test-RepoFilter ([string]$Name) {
    if ($Repo.Count -eq 0) { return $true }
    foreach ($filter in $Repo) {
        if ($Name.ToLowerInvariant().Contains($filter.ToLowerInvariant())) { return $true }
    }
    return $false
}

$changed = 0
$skipped = 0
$failed = 0
Push-Location -LiteralPath $repoRoot
try {
    if ($ShowCmd) {
        $given = @('-ShowCmd')
        if ($DryRun) { $given += '-DryRun' }
        if ($Reverse) { $given += '-Reverse' }
        Write-Output "# $patchesName/$(Split-Path -Leaf $PSCommandPath) $(($given + $Repo) -join ' ')"
        Write-Output "Set-Location -LiteralPath '$($repoRoot -replace "'", "''")'"
    }
    $files = Get-ChildItem -LiteralPath $patchesDir -Recurse -Filter '*.patch' | Sort-Object FullName
    foreach ($file in $files) {
        $name = $file.FullName.Substring($patchesDir.Length + 1).Replace('\', '/') -replace '\.patch$', ''
        if (-not (Test-RepoFilter $name)) { continue }
        $patch = "$patchesName/$name.patch"

        $errors = Invoke-GitText ($forward + '--check' + $patch)
        if ($LASTEXITCODE -eq 0) {
            if ($ShowCmd) {
                Write-Output "git $($forward -join ' ') '$($patch -replace "'", "''")'"
            } elseif ($DryRun) {
                Write-Info "would be ${doneWord}: $name"
            } else {
                $errors = Invoke-GitText ($forward + $patch)
                if ($LASTEXITCODE -ne 0) {
                    Write-Err "failed: $name"
                    Write-Host $errors
                    $failed++
                    continue
                }
                Write-Ok "${doneWord}: $name"
            }
            $changed++
            continue
        }
        Invoke-GitText ($backward + '--check' + $patch) | Out-Null
        if ($LASTEXITCODE -eq 0) {
            if (-not $ShowCmd) { Write-Dim "already ${doneWord}: $name" }
            $skipped++
        } else {
            Write-Err "does not fit: $name"
            Write-Host $errors
            $failed++
        }
    }
} finally {
    Pop-Location
}

if ($changed + $skipped + $failed -eq 0) {
    Write-Err "No patch matches: $($Repo -join ' ')"
    exit $ExitUsage
}
if (-not $ShowCmd) {
    if ($DryRun) { $doneWord = "would be $doneWord" }
    Write-Info "$changed $doneWord, $skipped skipped, $failed failed"
}
if ($failed -gt 0) {
    Write-Warn "Upstream changed the files above, so their patches need an update (see $patchesName/README.md)."
    exit $ExitFailed
}
exit 0
