# Package the Flutter release with the x64 Visual C++ runtimes it imports.
[CmdletBinding()]
param([string]$CrtDirectory)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$release = Join-Path $root 'build/windows/x64/runner/Release'
$manifest = Get-Content -LiteralPath (Join-Path $root 'pubspec.yaml') -Raw
if ($manifest -notmatch '(?m)^version:\s*(\d+\.\d+\.\d+)\+(\d+)\s*$') {
    throw 'Expected a semantic version and build number in pubspec.yaml.'
}
$version = $Matches[1]
$build = $Matches[2]
$exe = Get-Item -LiteralPath (Join-Path $release 'waymark.exe')
if ($exe.VersionInfo.ProductVersion -ne "$version+$build") {
    throw 'Build the current version with flutter build windows --release first.'
}

if (-not $CrtDirectory) {
    $locator = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio/Installer/vswhere.exe'
    $vs = & $locator -latest -products '*' -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
    if (-not $vs) { throw 'Visual Studio C++ tools were not found.' }
    $crt = Get-ChildItem -Path (Join-Path $vs 'VC/Redist/MSVC/*/x64/Microsoft.VC*.CRT') -Directory |
        Sort-Object { [version]$_.Parent.Parent.Name } -Descending | Select-Object -First 1
    if (-not $crt) { throw 'Specify -CrtDirectory for the x64 Microsoft.VC*.CRT folder.' }
    $CrtDirectory = $crt.FullName
}

# Keep staging separate from the build. Do not copy previous packages or debug symbols.
$stage = Join-Path $root ("build/package-" + [guid]::NewGuid().ToString('N') + '/Waymark')
$dist = Join-Path $root 'dist'
$null = New-Item -ItemType Directory -Path $stage, $dist -Force
foreach ($file in 'waymark.exe', 'flutter_windows.dll', 'dartjni.dll', 'url_launcher_windows_plugin.dll', 'native_assets.json', 'data') {
    Copy-Item -LiteralPath (Join-Path $release $file) -Destination $stage -Recurse
}
foreach ($dll in 'msvcp140.dll', 'vcruntime140.dll', 'vcruntime140_1.dll') {
    Copy-Item -LiteralPath (Join-Path $CrtDirectory $dll) -Destination $stage
}
$zip = Join-Path $dist "Waymark-$version-Windows-x64.zip"
Compress-Archive -LiteralPath $stage -DestinationPath $zip -Force
Get-FileHash -LiteralPath $zip -Algorithm SHA256
