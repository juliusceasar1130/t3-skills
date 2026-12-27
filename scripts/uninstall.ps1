[CmdletBinding()]
param(
    [string[]]$Skill = @('all')
)

$ErrorActionPreference = 'Stop'

$allSkills = @('t3-impl-dual-review', 't3-dev-pipeline-pro')
if ($Skill -contains 'all' -or $Skill.Count -eq 0) {
    $selectedSkills = $allSkills
}
else {
    $selectedSkills = $Skill
}

foreach ($name in $selectedSkills) {
    if ($name -notin $allSkills) {
        throw "Unknown skill: $name. Available: $($allSkills -join ', ')"
    }
}

$repoRoot = Split-Path -Parent $PSScriptRoot
$clientRoots = [ordered]@{
    Antigravity = Join-Path $env:USERPROFILE '.gemini\antigravity-cli\skills'
    Claude      = Join-Path $env:USERPROFILE '.claude\skills'
    Codex       = Join-Path $env:USERPROFILE '.codex\skills'
    Pi          = Join-Path $env:USERPROFILE '.pi\agent\skills'
}

function Remove-Link {
    param([string]$Path)
    & $env:ComSpec /c "rmdir `"$Path`""
    if ($LASTEXITCODE -ne 0) {
        throw "Failed to remove existing link: $Path"
    }
}

foreach ($name in $selectedSkills) {
    $source = Join-Path $repoRoot "skills\$name"

    foreach ($client in $clientRoots.GetEnumerator()) {
        $target = Join-Path $client.Value $name
        if (-not (Test-Path -LiteralPath $target)) {
            Write-Host "[SKIP] $($client.Key): $target (not found)"
            continue
        }

        $item = Get-Item -LiteralPath $target -Force
        if ($item.LinkType -notin @('Junction', 'SymbolicLink')) {
            Write-Host "[SKIP] $($client.Key): $target (not a link)"
            continue
        }

        $resolvedTarget = @($item.Target) -join ';'
        if ($resolvedTarget -ne $source) {
            Write-Host "[SKIP] $($client.Key): $target (points to $resolvedTarget, not this repo)"
            continue
        }

        Remove-Link -Path $target
        Write-Host "[OK] Removed $($client.Key): $target"
    }
}