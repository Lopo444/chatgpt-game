function Get-ProjectRoot {
    param(
        [string]$ExplicitPath = ""
    )

    if (-not [string]::IsNullOrWhiteSpace($ExplicitPath)) {
        $resolved = Resolve-Path `
            -LiteralPath $ExplicitPath `
            -ErrorAction Stop

        $projectFile = Join-Path `
            $resolved.Path `
            "project.godot"

        if (-not (Test-Path -LiteralPath $projectFile)) {
            throw "GamePath does not contain project.godot."
        }

        return $resolved.Path
    }

    # tools/ lives directly inside the repository.
    $candidate = Split-Path `
        -Parent `
        $PSScriptRoot

    if (
        Test-Path -LiteralPath (
            Join-Path $candidate "project.godot"
        )
    ) {
        return $candidate
    }

    throw "Could not automatically determine the repository root."
}


function Get-GodotExecutable {
    param(
        [string]$ExplicitPath = ""
    )

    # 1. Explicit argument.
    if (
        -not [string]::IsNullOrWhiteSpace($ExplicitPath) -and
        (Test-Path -LiteralPath $ExplicitPath)
    ) {
        return (
            Resolve-Path -LiteralPath $ExplicitPath
        ).Path
    }

    if (-not [string]::IsNullOrWhiteSpace($ExplicitPath)) {
        throw "Explicit Godot executable does not exist: $ExplicitPath"
    }

    # 2. GODOT_PATH environment variable.
    if (
        -not [string]::IsNullOrWhiteSpace($env:GODOT_PATH) -and
        (Test-Path -LiteralPath $env:GODOT_PATH)
    ) {
        return (
            Resolve-Path -LiteralPath $env:GODOT_PATH
        ).Path
    }

    # 3. Executable available on PATH.
    foreach ($name in @(
        "godot.exe",
        "godot4.exe",
        "godot"
    )) {
        $command = Get-Command `
            $name `
            -ErrorAction SilentlyContinue

        if ($command) {
            return $command.Source
        }
    }

    # 4. Currently running Godot editor.
    $running = Get-Process `
        -ErrorAction SilentlyContinue |
        Where-Object {
            $_.ProcessName -like "Godot*" -and
            $_.Path -and
            (Test-Path -LiteralPath $_.Path)
        } |
        Select-Object -First 1

    if ($running) {
        return $running.Path
    }

    throw @"
Godot could not be located.

Configure the development PC using one of these:

1. Supply -GodotPath.
2. Set the GODOT_PATH environment variable.
3. Add Godot to PATH.

The repository itself must remain machine-independent.
"@
}
