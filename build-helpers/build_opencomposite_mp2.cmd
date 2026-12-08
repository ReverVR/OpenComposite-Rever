@echo off
rem build_opencomposite_mp2.cmd - Rever's 32-bit OpenComposite for Max Payne 2 only (KB MP2-003, README_MP2.md): Max Payne 1's
rem build (build_opencomposite_mp1.cmd, KB MP1-006 / MP1-007, never changed) + rever_opencomposite_mp2.patch (the init
rem error's symbol, ComputeOverlayIntersection and GetOverlayTextureSize instead of aborting stubs). Max Payne 1's recipe:
rem
rem = the source New Vegas' OpenComposite was built from (README_FNV.md: the working tree of native\opencomposite_src
rem   with the Alyx gaze hunk of BaseSystem.cpp taken out) + rever_opencomposite_mp1.patch (a DXGI factory that survives
rem   a failure and logs why) + rever_opencomposite_mp1_defer.patch (VR_Init under the loader lock: the temporary
rem   graphics and the first session wait for the first OpenVR call outside it). README_FNV.md's recipe: Visual Studio
rem   2022's MSBuild with -p:PlatformToolset=v143
rem   -t:Rebuild (VS 2026's MSBuild does not start on this PC), build32, the 32-bit Vulkan import library built from
rem   vulkan32_fnv, the gaze hunk out for the build and back after.
rem
rem It never changes native\opencomposite_src. That working tree is checked against its known state (New Vegas' build,
rem 2026-11-14), COPIED with robocopy (no .git, no old build folders) to a work folder outside the repo, and every patch
rem goes into the copy. No git stash, no git worktree, nothing registered or installed.
rem   REVER_OC_MP2_WORK         the work folder (default: the APPVR folder's _rever_build\opencomposite_mp2)
rem   REVER_OC_MP2_ALLOW_DRIFT  1 = build even when native\opencomposite_src changed since New Vegas' build
rem   REVER_OC_CMAKE_GENERATOR  CMake's generator (default "Visual Studio 17 2022")
rem Result: rever_vr_mod_installer\tools\opencomposite_mp2\vrclient.dll and its sha256 (the one it replaces is kept in
rem the work folder as previous_vrclient.dll). Needs Visual Studio 2022 with C++ (x86 tools), CMake, Python, Git.
setlocal EnableExtensions DisableDelayedExpansion

for %%I in ("%~dp0.") do set "OCREVER=%%~fI"
for %%I in ("%OCREVER%\..\..") do set "ROOT=%%~fI"
for %%I in ("%ROOT%\..") do set "APPVR=%%~fI"
set "SRC=%ROOT%\native\opencomposite_src\OpenOVR"
set "WORK=%REVER_OC_MP2_WORK%"
if not defined WORK set "WORK=%APPVR%\_rever_build\opencomposite_mp2"
for %%I in ("%WORK%") do set "WORK=%%~fI"
set "TREE=%WORK%\OpenOVR"
set "VKSTUB=%WORK%\vulkan32_fnv"
set "TARGET=%ROOT%\rever_vr_mod_installer\tools\opencomposite_mp2"
set "GEN=%REVER_OC_CMAKE_GENERATOR%"
if not defined GEN set "GEN=Visual Studio 17 2022"
rem the revision OpenComposite writes in its log ("Initializing OpenComposite - revision ..."); the build without the
rem deferral (KB MP1-006 only) was cff07db-rever-mp1-20261203
rem KB MP2-006 (2026-12-07): b = the 4x4 placeholder eyes send no projection (the build before: cff07db-rever-mp2-20261207)
set "OCVER=cff07db-rever-mp2-20261207b"
rem sha256 of "git diff HEAD" (the options below) of native\opencomposite_src on 2026-12-03 = New Vegas' build's tree
set "STATE_SHA=e9c90a69d6ed67a94b993add0ae5449e667a6b1da82eb31060f33ba746c03db3"
set "WHY="

rem ------------------------------------------------------------------------------------------------ what it needs
if not exist "%SRC%\CMakeLists.txt" (set "WHY=no OpenComposite source at %SRC%" & goto :fail)
if not exist "%OCREVER%\rever_opencomposite_mp1.patch" (set "WHY=rever_opencomposite_mp1.patch is missing" & goto :fail)
if not exist "%OCREVER%\rever_opencomposite_mp1_defer.patch" (set "WHY=rever_opencomposite_mp1_defer.patch is missing" & goto :fail)
if not exist "%OCREVER%\rever_opencomposite_mp2.patch" (set "WHY=rever_opencomposite_mp2.patch is missing" & goto :fail)
if not exist "%OCREVER%\rever_opencomposite_gaze.patch" (set "WHY=rever_opencomposite_gaze.patch is missing" & goto :fail)
if not exist "%OCREVER%\vulkan32_fnv\stub.c" (set "WHY=vulkan32_fnv\stub.c is missing" & goto :fail)
if not exist "%OCREVER%\vulkan32_fnv\vulkan-1.def" (set "WHY=vulkan32_fnv\vulkan-1.def is missing" & goto :fail)
if not exist "%OCREVER%\atlbase.h" (set "WHY=atlbase.h is missing" & goto :fail)
powershell -NoProfile -Command "$w = [IO.Path]::GetFullPath($env:WORK).TrimEnd('\') + '\'; $r = [IO.Path]::GetFullPath($env:ROOT).TrimEnd('\') + '\'; if ($w.StartsWith($r, [StringComparison]::OrdinalIgnoreCase) -or $r.StartsWith($w, [StringComparison]::OrdinalIgnoreCase)) { exit 1 }"
if errorlevel 1 (set "WHY=the work folder must be outside the ReverVR repo: %WORK%" & goto :fail)
set "VS2022="
for %%E in (Enterprise Professional Community BuildTools) do if not defined VS2022 if exist "%ProgramFiles%\Microsoft Visual Studio\2022\%%E\MSBuild\Current\Bin\MSBuild.exe" set "VS2022=%ProgramFiles%\Microsoft Visual Studio\2022\%%E"
if not defined VS2022 (set "WHY=Visual Studio 2022 with MSBuild was not found" & goto :fail)
set "MSBUILD=%VS2022%\MSBuild\Current\Bin\MSBuild.exe"
set "VCVARS=%VS2022%\VC\Auxiliary\Build\vcvarsall.bat"
if not exist "%VCVARS%" (set "WHY=vcvarsall.bat of Visual Studio 2022 was not found" & goto :fail)
set "CMAKE=%ProgramFiles%\CMake\bin\cmake.exe"
if not exist "%CMAKE%" set "CMAKE=cmake"
where git >nul 2>nul
if errorlevel 1 (set "WHY=git is not on PATH" & goto :fail)
where python >nul 2>nul
if errorlevel 1 (set "WHY=python is not on PATH (OpenComposite's generators need it)" & goto :fail)
echo Visual Studio 2022: %VS2022%
echo work folder: %WORK%
if not exist "%WORK%" mkdir "%WORK%"
if errorlevel 1 (set "WHY=could not create %WORK%" & goto :fail)

rem ------------------------------------------------------------------------------------------------ 1. the source
echo.
echo [1/8] native\opencomposite_src: still the tree New Vegas' OpenComposite was built from?
git --no-optional-locks -C "%SRC%" -c core.autocrlf=false -c core.quotepath=false -c diff.autoRefreshIndex=false -c color.ui=never diff --no-ext-diff --no-textconv --no-color --no-renames --binary --diff-algorithm=myers --src-prefix=a/ --dst-prefix=b/ HEAD > "%WORK%\source_state.diff"
if errorlevel 1 (set "WHY=git diff of %SRC% failed" & goto :fail)
set "STATE="
for /f %%H in ('powershell -NoProfile -Command "(Get-FileHash -Algorithm SHA256 -LiteralPath (Join-Path $env:WORK source_state.diff)).Hash.ToLower()"') do set "STATE=%%H"
if /i "%STATE%"=="%STATE_SHA%" goto :state_ok
echo native\opencomposite_src changed since New Vegas' build: its diff against cff07db hashes %STATE%, expected %STATE_SHA%.
git --no-optional-locks -C "%SRC%" status --short
if not "%REVER_OC_MP2_ALLOW_DRIFT%"=="1" (set "WHY=the source drifted: check it, or set REVER_OC_MP2_ALLOW_DRIFT=1 to build from it anyway" & goto :fail)
echo REVER_OC_MP2_ALLOW_DRIFT=1: building from it anyway.
:state_ok
echo the same tree (sha256 %STATE%)

rem ------------------------------------------------------------------------------------------------ 2. the copy
echo.
echo [2/8] copying it to %TREE% (no .git, no build folders)
if exist "%TREE%" rmdir /s /q "%TREE%"
if exist "%TREE%" (set "WHY=could not empty %TREE%" & goto :fail)
robocopy "%SRC%" "%TREE%" /E /XD .git build build32 __pycache__ /XF .git /R:1 /W:1 /NFL /NDL /NJH /NJS /NP >nul
if errorlevel 8 (set "WHY=robocopy could not copy %SRC%" & goto :fail)
rem git only ever looks at the copy: never at a repository above it
set "GIT_CEILING_DIRECTORIES=%WORK%"

rem ------------------------------------------------------------------------------------------------ 3. hunk-out
echo.
echo [3/8] hunk-out: the Alyx gaze hunk of BaseSystem.cpp out (it is the x64 build's, README_GAZE.md)
pushd "%TREE%"
git -c core.autocrlf=true apply -R --verbose --include=OpenOVR/Reimpl/BaseSystem.cpp "%OCREVER%\rever_opencomposite_gaze.patch"
if errorlevel 1 (popd & set "WHY=the gaze hunk did not come out of the copy's BaseSystem.cpp" & goto :fail)

rem ------------------------------------------------------------------------------------------------ 4. the patches
echo.
echo [4/8] rever_opencomposite_mp1.patch, rever_opencomposite_mp1_defer.patch (KB MP1-007), then rever_opencomposite_mp2.patch (KB MP2-003)
git -c core.autocrlf=true apply --verbose --whitespace=nowarn "%OCREVER%\rever_opencomposite_mp1.patch"
if errorlevel 1 (popd & set "WHY=rever_opencomposite_mp1.patch did not apply to the copy" & goto :fail)
git -c core.autocrlf=true apply --verbose --whitespace=nowarn "%OCREVER%\rever_opencomposite_mp1_defer.patch"
if errorlevel 1 (popd & set "WHY=rever_opencomposite_mp1_defer.patch did not apply to the copy" & goto :fail)
git -c core.autocrlf=true apply --verbose --whitespace=nowarn "%OCREVER%\rever_opencomposite_mp2.patch"
if errorlevel 1 (popd & set "WHY=rever_opencomposite_mp2.patch did not apply to the copy" & goto :fail)
popd

rem ------------------------------------------------------------------------------------------------ 5. Vulkan x86
echo.
echo [5/8] the 32-bit Vulkan import library from vulkan32_fnv (as vulkan32 says; x86 tools)
if exist "%VKSTUB%" rmdir /s /q "%VKSTUB%"
mkdir "%VKSTUB%"
copy /y "%OCREVER%\vulkan32_fnv\stub.c" "%VKSTUB%\stub.c" >nul
copy /y "%OCREVER%\vulkan32_fnv\vulkan-1.def" "%VKSTUB%\vulkan-1.def" >nul
setlocal
call "%VCVARS%" x64_x86 >nul
if errorlevel 1 (endlocal & set "WHY=vcvarsall.bat x64_x86 failed" & goto :fail)
pushd "%VKSTUB%"
cl -nologo -c -O1 -GS- stub.c
if errorlevel 1 (popd & endlocal & set "WHY=cl could not compile vulkan32_fnv\stub.c" & goto :fail)
link -nologo -dll -noentry -nodefaultlib -machine:x86 -def:vulkan-1.def -out:vulkan-1.dll stub.obj
if errorlevel 1 (popd & endlocal & set "WHY=link could not make vulkan-1.dll / vulkan-1.lib" & goto :fail)
popd
endlocal
if not exist "%TREE%\libs\vulkan\Lib32" mkdir "%TREE%\libs\vulkan\Lib32"
copy /y "%VKSTUB%\vulkan-1.lib" "%TREE%\libs\vulkan\Lib32\vulkan-1.lib" >nul
if errorlevel 1 (set "WHY=vulkan-1.lib was not copied into the copy's libs\vulkan\Lib32" & goto :fail)

rem ------------------------------------------------------------------------------------------------ 6. build32
echo.
echo [6/8] CMake: %GEN%, Win32, into build32 (revision %OCVER%)
"%CMAKE%" -S "%TREE%" -B "%TREE%\build32" -G "%GEN%" -A Win32 -DOC_VERSION=%OCVER%
if errorlevel 1 (set "WHY=CMake could not configure build32" & goto :fail)

rem ------------------------------------------------------------------------------------------------ 7. MSBuild
echo.
echo [7/8] Visual Studio 2022's MSBuild: build32\OCOVR.vcxproj -t:Rebuild, Release, Win32, v143
set "CL=/I"%OCREVER%""
"%MSBUILD%" "%TREE%\build32\OCOVR.vcxproj" -t:Rebuild -p:Configuration=Release -p:Platform=Win32 -p:PlatformToolset=v143 -nologo -v:minimal "-flp:LogFile=%WORK%\msbuild.log;Verbosity=normal"
if errorlevel 1 (set "WHY=MSBuild failed (the whole log: %WORK%\msbuild.log)" & goto :fail)
set "CL="
set "OUT=%TREE%\build32\bin\Release\vrclient.dll"
if not exist "%OUT%" (set "WHY=MSBuild made no %OUT%" & goto :fail)
setlocal
call "%VCVARS%" x64_x86 >nul
dumpbin -nologo -headers "%OUT%" > "%WORK%\vrclient_headers.txt"
dumpbin -nologo -imports "%OUT%" > "%WORK%\vrclient_imports.txt"
endlocal
findstr /c:"machine (x86)" "%WORK%\vrclient_headers.txt" >nul
if errorlevel 1 (set "WHY=the DLL is not x86 (see %WORK%\vrclient_headers.txt)" & goto :fail)
findstr /i /c:"vulkan-1.dll" "%WORK%\vrclient_imports.txt" >nul
if errorlevel 1 (set "WHY=the DLL does not import vulkan-1.dll (see %WORK%\vrclient_imports.txt)" & goto :fail)
findstr /r /c:"vk[A-Za-z0-9]*@[0-9]" "%WORK%\vrclient_imports.txt" >nul
if not errorlevel 1 (set "WHY=decorated Vulkan names in the imports: the DLL would not load (see vulkan32 in README.md)" & goto :fail)
rem the deferral (KB MP1-007) is in: every generated OpenVR stub calls rever_mp1::OnOpenVRCall, and the DLL carries its log
findstr /c:"rever_mp1::OnOpenVRCall(" "%TREE%\build32\generated\stubs.gen.cpp" >nul
if errorlevel 1 (set "WHY=the generated stubs do not call rever_mp1::OnOpenVRCall (scripts\stubs\codegen.py of rever_opencomposite_mp1_defer.patch)" & goto :fail)
powershell -NoProfile -Command "if ([IO.File]::ReadAllText($env:OUT, [Text.Encoding]::ASCII).Contains('Rever MP1: deferred')) { exit 0 } else { exit 1 }"
if errorlevel 1 (set "WHY=the DLL does not carry the deferral (no 'Rever MP1: deferred' in it)" & goto :fail)
rem Max Payne 2's part (KB MP2-003) is in: the overlay intersection's log line and the init error's symbol table
powershell -NoProfile -Command "$t = [IO.File]::ReadAllText($env:OUT, [Text.Encoding]::ASCII); if ($t.Contains('Rever MP2: ComputeOverlayIntersection') -and $t.Contains('VRInitError_Init_HmdNotFound')) { exit 0 } else { exit 1 }"
if errorlevel 1 (set "WHY=the DLL does not carry Max Payne 2's part (no 'Rever MP2: ComputeOverlayIntersection' or no init error symbols)" & goto :fail)
powershell -NoProfile -Command "if ([IO.File]::ReadAllText($env:OUT, [Text.Encoding]::ASCII).Contains('placeholders: no projection layer')) { exit 0 } else { exit 1 }"
if errorlevel 1 (set "WHY=the DLL does not carry KB MP2-006 (no 'placeholders: no projection layer' in it)" & goto :fail)
echo imported DLLs:
findstr /r /i /c:"^ *[a-z0-9_-]*\.dll$" "%WORK%\vrclient_imports.txt"

rem ------------------------------------------------------------------------------------------------ 8. hunk-back
echo.
echo [8/8] hunk-back in the copy (the gaze hunk back over the mp1 / mp2 state; native\opencomposite_src was never touched)
pushd "%TREE%"
git -c core.autocrlf=true apply --verbose --include=OpenOVR/Reimpl/BaseSystem.cpp "%OCREVER%\rever_opencomposite_gaze.patch"
if errorlevel 1 echo WARNING: the gaze hunk did not go back into the copy; the DLL is already built and does not change.
popd

if not exist "%TARGET%" mkdir "%TARGET%"
if exist "%TARGET%\vrclient.dll" copy /y "%TARGET%\vrclient.dll" "%WORK%\previous_vrclient.dll" >nul
copy /y "%OUT%" "%TARGET%\vrclient.dll" >nul
if errorlevel 1 (set "WHY=could not copy the DLL to %TARGET%" & goto :fail)
set "SHA="
for /f %%H in ('powershell -NoProfile -Command "(Get-FileHash -Algorithm SHA256 -LiteralPath (Join-Path $env:TARGET vrclient.dll)).Hash.ToLower()"') do set "SHA=%%H"
echo.
echo OK: %TARGET%\vrclient.dll
echo sha256 %SHA%
echo revision %OCVER% - OpenComposite's log says it at the game's start: %%LOCALAPPDATA%%\OpenComposite\logs\opencomposite.log
echo Its lines "Rever MP1:" say whether VR_Init was deferred and where the session was made (KB MP1-007); "Rever MP2:" the overlay ray.
echo The app puts it over the session runtime's vrclient.dll at Max Payne 2's JUGAR; REVER_MP2_OPENCOMPOSITE_VARIANT=0 = the shared one.
exit /b 0

:fail
echo.
echo FAIL: %WHY%
echo native\opencomposite_src is never changed by this script; the work copy stays in %WORK% to look at.
exit /b 1
