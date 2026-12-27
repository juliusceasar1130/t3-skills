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
    if (-not (Test-Path -LiteralPath $source)) {
        throw "Skill source not found: $source"
    }

    foreach ($client in $clientRoots.GetEnumerator()) {
        $target = Join-Path $client.Value $name

        if (Test-Path -LiteralPath $target) {
            $item = Get-Item -LiteralPath $target -Force
            if ($item.LinkType -in @('Junction', 'SymbolicLink')) {
                Remove-Link -Path $target
            }
            else {
                throw "Refusing to replace real directory: $target"
            }
        }

        New-Item -ItemType Directory -Path $client.Value -Force | Out-Null
        New-Item -ItemType Junction -Path $target -Target $source | Out-Null
        Write-Host "[OK] $($client.Key): $target -> $source"
    }
}