function Get-GodotExecutables {
    <#
    .SYNOPSIS
    Localiza los ejecutables GUI y Console de Godot 4.x en rutas estándar de Windows.
    #>
    [CmdletBinding()]
    param()

    $searchDirs = New-Object System.Collections.Generic.List[string]

    $userPath = [Environment]::GetEnvironmentVariable("Path", "User")
    if ($userPath) {
        foreach ($entry in ($userPath -split ';')) {
            if ($entry -and (Test-Path $entry)) {
                $searchDirs.Add($entry.Trim())
            }
        }
    }

    $wingetPkgs = Get-ChildItem "$env:LOCALAPPDATA\Microsoft\WinGet\Packages\GodotEngine.GodotEngine*" -Directory -ErrorAction SilentlyContinue
    foreach ($pkg in $wingetPkgs) {
        $searchDirs.Add($pkg.FullName)
    }

    $localGodot = "$env:LOCALAPPDATA\Programs\Godot"
    if (Test-Path $localGodot) {
        $searchDirs.Add($localGodot)
    }

    $consoleExe = $null
    $guiExe = $null

    foreach ($dir in ($searchDirs | Select-Object -Unique)) {
        if (-not $consoleExe) {
            $foundConsole = Get-ChildItem -Path $dir -Recurse -Filter "Godot_v*_console.exe" -ErrorAction SilentlyContinue |
                Sort-Object FullName -Descending |
                Select-Object -First 1
            if ($foundConsole) {
                $consoleExe = $foundConsole.FullName
            }
        }

        if (-not $guiExe) {
            $foundGui = Get-ChildItem -Path $dir -Recurse -Filter "Godot_v*.exe" -ErrorAction SilentlyContinue |
                Where-Object { $_.Name -notlike "*_console.exe" } |
                Sort-Object FullName -Descending |
                Select-Object -First 1
            if ($foundGui) {
                $guiExe = $foundGui.FullName
            }
        }

        if ($consoleExe -and $guiExe) {
            break
        }
    }

    return [PSCustomObject]@{
        Console = $consoleExe
        Gui     = $guiExe
    }
}
