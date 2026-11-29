$ErrorActionPreference = 'Stop'

function Find-Application([string]$Name) {
    Get-Command $Name -CommandType Application -ErrorAction SilentlyContinue |
        Select-Object -First 1 -ExpandProperty Source
}

function Install-WinGetPackage([string]$PackageId) {
    $winget = Find-Application winget.exe
    if (-not $winget) {
        throw 'WinGet is required to install missing tools. Install or update App Installer from the Microsoft Store, then run this script again.'
    }

    Write-Host "Installing $PackageId..."
    & $winget install --id $PackageId --exact --source winget --scope user `
        --architecture x64 --silent --accept-package-agreements --accept-source-agreements
    if ($LASTEXITCODE -ne 0) {
        throw "WinGet could not install $PackageId (exit code $LASTEXITCODE)."
    }
}

function Add-ToolPath([string]$Directory) {
    $userPath = [Environment]::GetEnvironmentVariable('Path', 'User')
    if (($userPath -split ';') -notcontains $Directory) {
        $entries = @($Directory) + @($userPath -split ';' | Where-Object { $_ })
        [Environment]::SetEnvironmentVariable('Path', ($entries -join ';'), 'User')
    }
    $env:Path = "$Directory;$env:Path"
}

function Test-Python([string]$Executable) {
    if (-not $Executable -or $Executable -like '*\Microsoft\WindowsApps\python.exe') {
        return $false
    }

    & $Executable -c 'import hashlib, sys; hashlib.shake_256(); sys.exit(sys.version_info < (3, 14))' 2>$null
    return $LASTEXITCODE -eq 0
}

function Test-Gcc([string]$Executable) {
    if (-not $Executable) {
        return $false
    }

    $target = & $Executable -dumpmachine 2>$null
    return $LASTEXITCODE -eq 0 -and $target -like '*mingw*'
}

function Find-WinLibsGcc {
    $packages = Join-Path $env:LOCALAPPDATA 'Microsoft\WinGet\Packages'
    if (Test-Path -LiteralPath $packages -PathType Container) {
        Get-ChildItem -LiteralPath $packages -Directory -Filter "${gccPackage}_*" |
            ForEach-Object { Join-Path $_.FullName 'mingw64\bin\gcc.exe' } |
            Where-Object { Test-Path -LiteralPath $_ -PathType Leaf } |
            Select-Object -First 1
    }
}

$python = Find-Application python.exe
if (-not (Test-Python $python)) {
    $python = Join-Path $env:LOCALAPPDATA 'Programs\Python\Python314\python.exe'
    if (-not (Test-Path -LiteralPath $python -PathType Leaf)) {
        Install-WinGetPackage 'Python.Python.3.14'
    }
    if (-not (Test-Path -LiteralPath $python -PathType Leaf) -or -not (Test-Python $python)) {
        throw 'Python 3.14 could not be verified in its default per-user installation folder.'
    }
    Add-ToolPath (Split-Path -Parent $python)
}

$gccPackage = 'BrechtSanders.WinLibs.POSIX.UCRT'
$gcc = Find-Application gcc.exe
if (-not (Test-Gcc $gcc)) {
    $gcc = Find-WinLibsGcc
    if (-not $gcc) {
        Install-WinGetPackage $gccPackage
        $gcc = Find-WinLibsGcc
    }
    if (-not (Test-Gcc $gcc)) {
        throw 'The WinLibs GCC installation could not be verified.'
    }
    Add-ToolPath (Split-Path -Parent $gcc)
}

& $python --version
& $gcc --version | Select-Object -First 1
Write-Host 'Python and GCC are ready. Open a new PowerShell window before running the project.'
