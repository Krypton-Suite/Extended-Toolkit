# Checks out the pinned Standard-Toolkit submodule at the repository root.
# Dev and main solutions ProjectReference that tree. The superproject gitlink is the pin.
# alpha, canary, master, gold, and V105-LTS each store a SHA from the Standard Toolkit branch of the same name.
# This script checks out that SHA. It does not select a branch.
$ErrorActionPreference = 'Stop'

$repoRoot = if ($env:GITHUB_WORKSPACE) {
    $env:GITHUB_WORKSPACE
} else {
    Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
}

Set-Location -LiteralPath $repoRoot

if (-not (Test-Path -LiteralPath (Join-Path $repoRoot '.gitmodules'))) {
    Write-Error 'Missing .gitmodules. Standard-Toolkit must be a submodule of this repository.'
}

Write-Host 'Checking out pinned Standard-Toolkit submodule'
git submodule update --init --depth 1 -- Standard-Toolkit
if ($LASTEXITCODE -ne 0) {
    Write-Error 'Failed to check out the Standard-Toolkit submodule.'
}

# The Extended-Toolkit branch determines the matching Standard-Toolkit branch.
# Keep the superproject's gitlink SHA as the build input, but verify that it is
# part of the expected counterpart branch before allowing the build to proceed.
$expectedBranch = $env:STANDARD_TOOLKIT_BRANCH
if (-not [string]::IsNullOrWhiteSpace($expectedBranch)) {
    $allowedBranches = @('master', 'alpha', 'canary', 'gold', 'V105-LTS')
    if ($expectedBranch -notin $allowedBranches) {
        Write-Error "Unsupported Standard-Toolkit counterpart '$expectedBranch'."
    }

    $pinnedSha = (git -C Standard-Toolkit rev-parse HEAD).Trim()
    if ($LASTEXITCODE -ne 0 -or [string]::IsNullOrWhiteSpace($pinnedSha)) {
        Write-Error 'Unable to determine the pinned Standard-Toolkit commit.'
    }

    Write-Host "Validating Standard-Toolkit pin $pinnedSha against origin/$expectedBranch"
    git -C Standard-Toolkit fetch --no-tags --unshallow origin "refs/heads/$expectedBranch"
    if ($LASTEXITCODE -ne 0) {
        # The submodule may already have complete history; in that case a normal
        # branch fetch is sufficient.
        git -C Standard-Toolkit fetch --no-tags origin "refs/heads/$expectedBranch:refs/remotes/origin/$expectedBranch"
        if ($LASTEXITCODE -ne 0) {
            Write-Error "Unable to fetch Standard-Toolkit counterpart branch '$expectedBranch'."
        }
    } else {
        git -C Standard-Toolkit fetch --no-tags origin "refs/heads/$expectedBranch:refs/remotes/origin/$expectedBranch"
        if ($LASTEXITCODE -ne 0) {
            Write-Error "Unable to update Standard-Toolkit counterpart branch '$expectedBranch'."
        }
    }

    git -C Standard-Toolkit merge-base --is-ancestor $pinnedSha "refs/remotes/origin/$expectedBranch"
    if ($LASTEXITCODE -ne 0) {
        Write-Error "Pinned Standard-Toolkit commit $pinnedSha is not contained in the expected '$expectedBranch' branch. Update the Extended-Toolkit submodule gitlink on this branch; do not silently substitute another commit."
    }

    Write-Host "Standard-Toolkit counterpart validated: $expectedBranch ($pinnedSha)"
}
