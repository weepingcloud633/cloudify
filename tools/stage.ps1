# Build the release exe, deploy Qt next to it and drop everything the app never loads.
$ErrorActionPreference = "Stop"
Set-Location (Split-Path $PSScriptRoot)
$env:QMAKE = "D:\Qt\6.10.3\msvc2022_64\bin\qmake.exe"
$env:Path = "D:\Qt\6.10.3\msvc2022_64\bin;$env:Path"
# the exe must not carry the paths, and so the user name, of the PC that built it
$cargoHome = if ($env:CARGO_HOME) { $env:CARGO_HOME } else { "$env:USERPROFILE\.cargo" }
$env:CARGO_ENCODED_RUSTFLAGS = "--remap-path-prefix=$cargoHome=cargo", "--remap-path-prefix=$PWD=cloudify" -join [char]0x1f
cargo build --release
if ($LASTEXITCODE) { throw "The build failed" }
if (Test-Path stage) { Remove-Item stage -Recurse -Force }
New-Item -ItemType Directory stage | Out-Null
# CARGO_TARGET_DIR can move the output
$target = (cargo metadata --no-deps --format-version 1 | ConvertFrom-Json).target_directory
Copy-Item "$target\release\cloudify.exe" stage\
$text = [Text.Encoding]::GetEncoding(28591).GetString([IO.File]::ReadAllBytes("$PWD\stage\cloudify.exe"))
if ($text.IndexOf($env:USERPROFILE, [StringComparison]::OrdinalIgnoreCase) -ge 0) { throw "The exe holds paths of this PC" }
windeployqt6 --release --qmldir qml --no-translations --no-system-d3d-compiler --no-opengl-sw --skip-plugin-types iconengines,generic,networkinformation stage\cloudify.exe | Out-Null
# the app uses only the Basic Quick Controls style; the other styles are never loaded
foreach ($s in "FluentWinUI3", "Fusion", "Imagine", "Material", "Universal", "Windows") {
    Remove-Item "stage\qml\QtQuick\Controls\$s" -Recurse -Force -ErrorAction SilentlyContinue
    Get-ChildItem stage -Filter "Qt6QuickControls2${s}*.dll" | Remove-Item -Force
}
Remove-Item stage\qmltooling -Recurse -Force -ErrorAction SilentlyContinue
"stage: {0} files, {1} MB" -f (Get-ChildItem stage -Recurse -File).Count, [math]::Round((Get-ChildItem stage -Recurse -File | Measure-Object Length -Sum).Sum / 1MB)
