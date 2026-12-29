# Stages a runnable release folder from a psxrecomp build output.
# The disc image and the retail BIOS are supplied by the user and copied into
# the staged folder locally; they are ignored by Git.
#
# Defaults stage the SLUS-01538 (USA Rerelease) release from build\release into
# dist\. Pass the parameters below for another revision (see revisions\).
param(
    [Parameter(Mandatory=$true)][string]$DiscCue,
    [string]$Bios = '',
    [string]$BiosFileName = 'scph5501.bin',
    [string]$BiosStem = 'SCPH-5501',
    [string]$BuildDir = '',
    [string]$ExeSource = '',
    [string]$ExeName = 'BugsLifeRecomp.exe',
    [string]$OutDir = '',
    [string]$ToolchainBin = '',
    [string]$ReadmeSource = ''
)
$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent $PSScriptRoot
if (-not $BuildDir) { $BuildDir = Join-Path $repo 'build\release' }
if (-not $ExeSource) { $ExeSource = Join-Path $BuildDir 'BugsLifeRecomp.exe' }
if (-not $OutDir) { $OutDir = Join-Path $repo 'dist' }
if (-not $Bios) { $Bios = Join-Path $repo "bios\$BiosFileName" }
if (-not $ReadmeSource) { $ReadmeSource = Join-Path $PSScriptRoot 'runtime-README.txt' }

# The toolchain can live in the repo, at an env/parameter path, or in the
# shared retcomm cache where BugsLifeBuilder installs it. Collect every
# plausible bin directory; the DLL copy below uses the first one that has it.
function Get-ToolchainBinCandidates {
    param([string]$Explicit = '')
    $list = New-Object System.Collections.Generic.List[string]
    $add = { param($p) if ($p -and (Test-Path -LiteralPath $p -PathType Container) -and -not $list.Contains($p)) { [void]$list.Add($p) } }
    if ($Explicit) { & $add $Explicit }
    foreach ($name in 'PSXRECOMP_TOOLCHAIN_DIR', 'RETCOMM_TOOLCHAIN_DIR', 'TOOLCHAIN_DIR') {
        $root = [Environment]::GetEnvironmentVariable($name)
        if ($root) { & $add (Join-Path $root 'bin'); & $add $root }
    }
    & $add (Join-Path $repo 'toolchain\cmake-clang-v1\bin')
    & $add (Join-Path $repo 'toolchain\bin')
    $stamp = Join-Path $repo 'toolchain\.psxrecomp-bin'
    if (Test-Path -LiteralPath $stamp) {
        $stampBin = Get-Content -LiteralPath $stamp -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($stampBin) { & $add $stampBin.Trim() }
    }
    $revisionTool = Join-Path $PSScriptRoot 'revision_tool.py'
    if (Test-Path -LiteralPath $revisionTool) {
        try {
            $tcOut = & python $revisionTool resolve-toolchain --repo $repo 2>$null
            $tcLine = $tcOut | Where-Object { "$_" -match '^TOOLCHAIN_JSON=' } | Select-Object -Last 1
            if ($tcLine) {
                $json = "$tcLine" -replace '^TOOLCHAIN_JSON=', ''
                if ($json -match '"bin"\s*:\s*"((?:[^"\\]|\\.)*)"') { & $add ($Matches[1] -replace '\\\\', '\') }
            }
        } catch { }
    }
    $cacheRoots = @()
    if ($env:LOCALAPPDATA) {
        $cacheRoots += (Join-Path $env:LOCALAPPDATA 'retcomm\toolchains\cmake-clang-v1')
        $cacheRoots += (Join-Path $env:LOCALAPPDATA 'psxrecomp\toolchains\cmake-clang-v1')
    }
    if ($env:USERPROFILE) { $cacheRoots += (Join-Path $env:USERPROFILE '.local\share\retcomm\toolchains\cmake-clang-v1') }
    foreach ($cache in $cacheRoots) {
        if (-not (Test-Path -LiteralPath $cache)) { continue }
        foreach ($pattern in 'latest\bin', 'offline\bin', '*\bin', '*\*\bin') {
            Get-ChildItem -Path (Join-Path $cache $pattern) -Directory -ErrorAction SilentlyContinue | ForEach-Object { & $add $_.FullName }
        }
    }
    return $list
}

foreach ($required in @($ExeSource, $Bios, $DiscCue)) {
    if (-not (Test-Path -LiteralPath $required)) { throw "Missing required input: $required" }
}

if (Test-Path -LiteralPath $OutDir) { Remove-Item -Recurse -Force -LiteralPath $OutDir }
New-Item -ItemType Directory -Force -Path $OutDir, "$OutDir\bios", "$OutDir\saves" | Out-Null

Copy-Item -LiteralPath $ExeSource -Destination (Join-Path $OutDir $ExeName) -Force

# MinGW runtime DLLs needed beside the executable.
$toolchainBins = @(Get-ToolchainBinCandidates -Explicit $ToolchainBin)
foreach ($dll in 'libc++.dll', 'libunwind.dll', 'libwinpthread-1.dll') {
    $candidates = @((Join-Path $BuildDir $dll)) + @($toolchainBins | ForEach-Object { Join-Path $_ $dll })
    $found = $candidates | Where-Object { Test-Path -LiteralPath $_ -PathType Leaf } | Select-Object -First 1
    if (-not $found) {
        $looked = ($candidates | ForEach-Object { Split-Path -Parent $_ } | Select-Object -Unique) -join '; '
        throw "Missing $dll (looked in: $looked). Put the DLL in $BuildDir or extract cmake-clang-v1 under toolchain\cmake-clang-v1."
    }
    Copy-Item -LiteralPath $found -Destination (Join-Path $OutDir $dll) -Force
}

# Bundled MIT OpenBIOS + the user's retail BIOS dump (the retail kernel is what
# avoids the OpenBIOS free() stall in this title).
Copy-Item -LiteralPath (Join-Path $repo 'psxrecomp\bios\openbios.bin') -Destination "$OutDir\bios\openbios.bin" -Force
Copy-Item -LiteralPath (Join-Path $repo 'psxrecomp\bios\OpenBIOS.LICENSE') -Destination "$OutDir\bios\OpenBIOS.LICENSE" -Force
Copy-Item -LiteralPath $Bios -Destination (Join-Path $OutDir "bios\$BiosFileName") -Force

$disc = (Resolve-Path -LiteralPath $DiscCue).Path -replace '\\', '/'
$gameToml = Get-Content -LiteralPath (Join-Path $BuildDir 'game.toml') -Raw
$gameToml = $gameToml -replace 'disc = "[^"]*"', ('disc = "' + $disc + '"')
Set-Content -LiteralPath "$OutDir\game.toml" -Value $gameToml -Encoding UTF8 -NoNewline

@"
settings_format = 2

[video]
renderer = "opengl"
internal_resolution = "2x"
supersample = 1

[launcher]
skip_launcher = true

[disc]
path = "$disc"

[bios]
path = "bios/$BiosFileName"
"@ | Set-Content -LiteralPath "$OutDir\settings.toml" -Encoding ASCII
Set-Content -LiteralPath "$OutDir\bios.cfg" -Value "bios/$BiosFileName" -Encoding ASCII
Set-Content -LiteralPath "$OutDir\disc.cfg" -Value $disc -Encoding ASCII

foreach ($name in 'input.ini', 'keybinds.ini') {
    foreach ($source in @((Join-Path $BuildDir $name), (Join-Path $repo "config\$name"))) {
        if (Test-Path -LiteralPath $source) {
            Copy-Item -LiteralPath $source -Destination (Join-Path $OutDir $name) -Force
            break
        }
    }
}
if (Test-Path -LiteralPath (Join-Path $BuildDir 'mods')) {
    Copy-Item -LiteralPath (Join-Path $BuildDir 'mods') -Destination "$OutDir\mods" -Recurse -Force
}
if (Test-Path -LiteralPath $ReadmeSource) {
    Copy-Item -LiteralPath $ReadmeSource -Destination "$OutDir\README.txt" -Force
}
Write-Output "Staged $OutDir (BIOS $BiosStem from $Bios)"
Get-ChildItem -LiteralPath $OutDir -Force | Select-Object Mode, Name, Length | Format-Table -AutoSize
