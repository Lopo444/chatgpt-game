param(
    [string]$GamePath = "",
    [string]$GodotPath = ""
)

$ErrorActionPreference = "Stop"

. (Join-Path $PSScriptRoot "project_environment.ps1")

$projectRoot = Get-ProjectRoot `
    -ExplicitPath $GamePath

$reportDir = Join-Path `
    $projectRoot `
    "tools\reports"

New-Item `
    -ItemType Directory `
    -Force `
    -Path $reportDir |
    Out-Null

$timestamp = Get-Date -Format "yyyyMMdd_HHmmss"

$report = Join-Path `
    $reportDir `
    "validation_$timestamp.txt"

$issues = New-Object `
    System.Collections.Generic.List[string]

function Add-Issue {
    param(
        [string]$Message
    )

    $issues.Add($Message)
}

"Validation UTC: $([DateTime]::UtcNow.ToString('o'))" |
    Set-Content `
        -LiteralPath $report `
        -Encoding UTF8

"Project: $projectRoot" |
    Add-Content `
        -LiteralPath $report `
        -Encoding UTF8

#
# ------------------------------------------------------------
# Basic project structure
# ------------------------------------------------------------
#

$projectFile = Join-Path `
    $projectRoot `
    "project.godot"

if (-not (Test-Path -LiteralPath $projectFile)) {
    Add-Issue "project.godot missing."
}

#
# ------------------------------------------------------------
# GDScript structural checks
# ------------------------------------------------------------
#

$gdScripts = @(
    Get-ChildItem `
        -LiteralPath $projectRoot `
        -Recurse `
        -File `
        -Filter "*.gd" |
    Where-Object {
        $_.FullName -notlike "*\.godot\*"
    }
)

foreach ($script in $gdScripts) {
    $content = [System.IO.File]::ReadAllText(
        $script.FullName
    )

    #
    # Mixed indentation.
    #
    $containsTabs = $content.Contains("`t")

    $containsSpaceIndent = (
        $content -match '(?m)^ +\S'
    )

    if ($containsTabs -and $containsSpaceIndent) {
        Add-Issue (
            "Mixed indentation: " +
            $script.FullName
        )
    }

    #
    # Common corruption from accidental text patches.
    #
    if (
        $content -match 'move_and_slide\(\).*\bvar\b'
    ) {
        Add-Issue (
            "Merged movement statement: " +
            $script.FullName
        )
    }
}

#
# ------------------------------------------------------------
# Legacy tactical architecture references
# ------------------------------------------------------------
#

$legacyReferences = @(
    Get-ChildItem `
        -LiteralPath $projectRoot `
        -Recurse `
        -File |
    Where-Object {
        $_.Extension -in @(
            ".gd",
            ".tscn",
            ".tres"
        ) -and
        $_.FullName -notlike "*\.godot\*"
    } |
    Select-String `
        -Pattern `
            "mega_unit\.gd",
            "mega_navigation\.gd",
            "mega_rts_demo" `
        -ErrorAction SilentlyContinue
)

foreach ($legacy in $legacyReferences) {
    Add-Issue (
        "Legacy reference: " +
        $legacy.Path +
        ":" +
        $legacy.LineNumber
    )
}

#
# ------------------------------------------------------------
# JSON syntax
# ------------------------------------------------------------
#

$jsonFiles = @(
    Get-ChildItem `
        -LiteralPath $projectRoot `
        -Recurse `
        -File `
        -Filter "*.json" |
    Where-Object {
        $_.FullName -notlike "*\.godot\*"
    }
)

foreach ($jsonFile in $jsonFiles) {
    try {
        Get-Content `
            -LiteralPath $jsonFile.FullName `
            -Raw |
            ConvertFrom-Json |
            Out-Null
    }
    catch {
        Add-Issue (
            "Invalid JSON: " +
            $jsonFile.FullName +
            " :: " +
            $_.Exception.Message
        )
    }
}

#
# ------------------------------------------------------------
# Locate Godot portably.
# ------------------------------------------------------------
#

try {
    $godot = Get-GodotExecutable `
        -ExplicitPath $GodotPath

    "Godot: $godot" |
        Add-Content `
            -LiteralPath $report `
            -Encoding UTF8

    #
    # ------------------------------------------------------------
    # Godot headless parser validation
    # ------------------------------------------------------------
    #

    $godotOutput = & $godot `
        --headless `
        --editor `
        --path $projectRoot `
        --quit `
        2>&1

    if ($LASTEXITCODE -ne 0) { Add-Issue "Editor exited $LASTEXITCODE" }
    $godotOutput |
        Add-Content `
            -LiteralPath $report `
            -Encoding UTF8

    $godotErrors = @(
        $godotOutput |
        Select-String `
            -Pattern `
                "ERROR:", "Parse Error",
                "SCRIPT ERROR",
                "Failed to load script"
    )

    foreach ($godotError in $godotErrors) {
        Add-Issue (
            "Godot: " +
            $godotError.Line
        )
    }
}
catch {
    Add-Issue (
        "Godot validation unavailable: " +
        $_.Exception.Message
    )
}

#
# ------------------------------------------------------------
# Final report
# ------------------------------------------------------------
#

"" |
    Add-Content `
        -LiteralPath $report

"Issues: $($issues.Count)" |
    Add-Content `
        -LiteralPath $report

foreach ($issue in $issues) {
    $issue |
        Add-Content `
            -LiteralPath $report
}

Write-Host ""
Write-Host "Validation report:" `
    -ForegroundColor Cyan

Write-Host $report

if ($issues.Count -gt 0) {
    Write-Host ""

    foreach ($issue in $issues) {
        Write-Host $issue `
            -ForegroundColor Yellow
    }

    exit 1
}

Write-Host ""
Write-Host "PASS: no validation issues found." `
    -ForegroundColor Green

exit 0
