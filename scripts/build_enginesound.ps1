# Builds the EngineSound GDExtension (D-932) into native/bin/enginesound.windows.x86_64.dll
# and runs its own checks. Needs the VS 2022 Build Tools (C++). Uses the same
# pinned godot-cpp as scripts/build_leiasr.ps1. The built DLL is committed (Git
# LFS), so only rebuild after changing native/enginesound/. "Cannot open file"
# at the link step: close any running PinGames.
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$cpp = Join-Path $root 'native\third_party\godot-cpp'
$pin = '27d9dd23c83871e0619fca5dc2cddfbfd69e926a'   # godot-cpp 4.5 branch
if (-not (Test-Path $cpp)) {
    git clone --filter=blob:none https://github.com/godotengine/godot-cpp.git $cpp
}
git -C $cpp checkout -q $pin
$ErrorActionPreference = 'Continue'   # CMake writes notes to stderr
$vs = 'C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools'
$cmake = Join-Path $vs 'Common7\IDE\CommonExtensions\Microsoft\CMake\CMake\bin\cmake.exe'
$build = Join-Path $root 'native\build\enginesound'
& $cmake -S (Join-Path $root 'native\enginesound') -B $build -G 'Visual Studio 17 2022' -A x64
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
& $cmake --build $build --config Release --target enginesound enginesound_test -- /m /v:minimal
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
& (Join-Path $build 'Release\enginesound_test.exe')
exit $LASTEXITCODE
