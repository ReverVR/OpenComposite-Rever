# OpenComposite - Rever VR builds (GPL-3.0)

**English** · [Español](#español)

OpenComposite (<https://gitlab.com/znixian/OpenOVR>, branch `openxr`) runs OpenVR games on OpenXR. Rever VR
Central ships five builds of it with Rever's changes. OpenComposite is **GPL-3.0** (`LICENSE`; `LICENSE_INIH.txt`
and `LICENSE_OPENVR.txt` cover the bundled inih and OpenVR headers). This folder is the Corresponding Source of the
five binaries Rever VR Central **0.73** ships (GPL-3.0 section 6). Releases `0.71` and `0.72` covered the earlier
versions; this release adds the two 0.73 builds: Max Payne 1's (x86) and Max Payne 2's (x86). The three builds of 0.72
ship unchanged.

## Contents

| Path | What |
| --- | --- |
| `BASE_COMMIT` | Upstream commit every build starts from: `cff07db75c4823afe93ed7027b03d5f7bc86f164`. |
| `source/OpenOVR-cff07db-with-submodules.tar.gz` | That commit's tree with its submodules at the pinned commits: `libs/glm` `bf71a834` (MIT / Happy Bunny), `libs/openxr-sdk` `91a8a8d9` (Apache-2.0). The same file as releases `0.71` and `0.72`. |
| `source/OpenOVR-cff07db-rever-mp1defer-20261203-x86.tar.gz` | The exact tree the 0.73 Max Payne 1 `vrclient.dll` was built from (build outputs, the Vulkan SDK's files and the generated 32-bit `vulkan-1.lib` left out). |
| `source/OpenOVR-cff07db-rever-mp2-20261207b-x86.tar.gz` | The exact tree the 0.73 Max Payne 2 `vrclient.dll` was built from (same exclusions). |
| `patches/` | Rever's changes, applied in the order below. |
| `build-helpers/` | `atlbase.h` (lets the build work without Visual Studio's ATL component); `vulkan32/`, `vulkan32_fnv/`: the 32-bit `vulkan-1.lib` import-library stubs (the Vulkan SDK has no 32-bit one); `build_opencomposite_mp1.cmd` / `build_opencomposite_mp2.cmd`: the scripts that built the two 0.73 DLLs (written for Rever's own folder layout; the steps are explained in `REVER_README_MP1.md` / `REVER_README_MP2.md`). Rever's own files, released under GPL-3.0 with the rest. |
| `REVER_README_*.md` | Rever's detailed notes for each build. |

## The shipped binaries and how each is built

| Shipped file (app 0.73) | SHA-256 | Arch | Patches, in order | Build helper |
| --- | --- | --- | --- | --- |
| `tools/opencomposite/vrclient_x64.dll` | `bdb2e5c5...` | x64 | `rever_opencomposite.patch`, `rever_opencomposite_gaze.patch`, `rever_opencomposite_alyx_depth.patch`, `rever_opencomposite_gestures.patch` (unchanged since 0.72) | `atlbase.h` |
| `tools/opencomposite/vrclient.dll` | `6a187250...` | x86 | `rever_opencomposite.patch`, `rever_opencomposite_x86_alien.patch` (unchanged since 0.71) | `atlbase.h`, `vulkan32/` |
| `tools/opencomposite_fnv/vrclient.dll` | `c75c6b30...` | x86 | `rever_opencomposite.patch`, `rever_opencomposite_x86_alien.patch`, `rever_opencomposite_fnv.patch`, `rever_opencomposite_fnv_laser.patch`, `rever_opencomposite_fnv_keyboard.patch` (unchanged since 0.71.2) | `atlbase.h`, `vulkan32_fnv/` |
| `tools/opencomposite_mp1/vrclient.dll` | `5602e45b...` | x86 | New Vegas' tree (the row above), then `rever_opencomposite_mp1.patch`, `rever_opencomposite_mp1_defer.patch` | `atlbase.h`, `vulkan32_fnv/`, `build_opencomposite_mp1.cmd` |
| `tools/opencomposite_mp2/vrclient.dll` | `2c2a1fe0...` | x86 | Max Payne 1's tree, then `rever_opencomposite_mp2.patch` | `atlbase.h`, `vulkan32_fnv/`, `build_opencomposite_mp2.cmd` |

Full SHA-256 of the two new ones: Max Payne 1 `5602e45beace38f3496972ad673279ddd8e0914de5fee444c8354b50dc31905c`
(revision `cff07db-rever-mp1defer-20261203`), Max Payne 2
`2c2a1fe06966d448790a119bb2b7bf6d872c2031ffd59ebe0241d811dbdba952` (revision `cff07db-rever-mp2-20261207b`). The revision
is the `-DOC_VERSION` given to CMake; OpenComposite writes it at the start of `opencomposite.log`.

`tools/opencomposite/steamvr_standin/vrmonitor.exe` is a separate Rever program (not OpenComposite, not linked to it)
and is not part of this source.

The x86 builds of 0.73 (Visual Studio 2022 with C++ x86 tools, CMake, Python), from an exact tree:

```bat
tar xzf source\OpenOVR-cff07db-rever-mp2-20261207b-x86.tar.gz
cd OpenOVR
rem the 32-bit Vulkan import library (build-helpers\vulkan32_fnv, from an "x64_x86" Visual Studio prompt):
rem   cl -nologo -c -O1 -GS- stub.c
rem   link -nologo -dll -noentry -nodefaultlib -machine:x86 -def:vulkan-1.def -out:vulkan-1.dll stub.obj
rem then copy vulkan-1.lib to libs\vulkan\Lib32\ and the Vulkan SDK's Include to libs\vulkan\Include
set CL=/I"%CD%\..\build-helpers"
cmake -S . -B build32 -G "Visual Studio 17 2022" -A Win32 -DOC_VERSION=cff07db-rever-mp2-20261207b
msbuild build32\OCOVR.vcxproj -t:Rebuild -p:Configuration=Release -p:Platform=Win32 -p:PlatformToolset=v143
rem -> build32\bin\Release\vrclient.dll
```

(Max Payne 1: the `mp1defer` archive and `-DOC_VERSION=cff07db-rever-mp1defer-20261203`.) Checked on 2026-12-08:
- each archive is the build's own work tree, whose `build32\bin\Release\vrclient.dll` is byte for byte the shipped DLL
  (Rever's working tree of New Vegas' build, copied, with the x64 gaze hunk of `OpenOVR/Reimpl/BaseSystem.cpp` taken out
  as at build time, then the Max Payne patches);
- re-applying the patches to that working tree gives the archive's files byte for byte, and Max Payne 2's archive
  differs from Max Payne 1's only in the three files of `rever_opencomposite_mp2.patch`;
- the patch route from the base (`OpenOVR-cff07db-with-submodules.tar.gz`, New Vegas' five patches with GNU patch, then
  the Max Payne patches with `git apply`) gives Max Payne 1's archive except line endings, one blank line in
  `OpenOVR/Reimpl/CVRInput.cpp` and the full `libs/openxr-sdk` checkout the archive also has.

The x64 build and the other x86 builds: as in release `0.72` (the x64 exact tree is
`OpenOVR-cff07db-rever-alyx-gestures-20261120-x64.tar.gz` there), or from the base and the patches: `tar xzf
source\OpenOVR-cff07db-with-submodules.tar.gz`, `cd OpenOVR`, `git init -q`, then apply each patch in the table's
order. The upstream tree has CRLF line endings and the x86 and New Vegas patches were written with LF, so apply those
with GNU patch: `patch -p1 --fuzz=3 < ..\patches\<name>.patch`. The Max Payne patches were applied with
`git -c core.autocrlf=true apply --whitespace=nowarn` (the build scripts' step 4).

What each new patch does (details in `REVER_README_MP1.md` / `REVER_README_MP2.md`):
- `rever_opencomposite_mp1.patch` (0.73): every DXGI factory OpenComposite makes for a D3D11 game comes from one place
  that tries `CreateDXGIFactory1`, then `CreateDXGIFactory`, then `CreateDXGIFactory2`, logs each result and lets the game
  go on instead of crashing when they fail (Max Payne 1 VR).
- `rever_opencomposite_mp1_defer.patch` (0.73): when the game calls `VR_Init` inside a `DllMain` (under the loader lock,
  where DXGI refuses factories and devices), the temporary graphics and the first session wait for the first OpenVR
  call outside it. `REVER_MP1_OC_DEFER=0` in the game's environment turns it off.
- `rever_opencomposite_mp2.patch` (0.73): `VR_GetVRInitErrorAsSymbol` answers the error's symbol (OpenVR 2.15.6's table)
  and `VR_GetStringForHmdError` the description, instead of aborting; `IVROverlay::ComputeOverlayIntersection` (the
  menu's controller ray) and `GetOverlayTextureSize` are implemented; while Max Payne 2 VR submits 4x4 placeholder eyes
  (menus, loading screens), no projection layer is sent and the overlays show alone (`REVER_MP2_OC_TINY_EYES=0`: as
  before).

## How it relates to Rever VR Central

The app (closed source) never links OpenComposite. It copies `vrclient*.dll` into an OpenVR runtime folder and lists
that folder in `%LOCALAPPDATA%\openvr\openvrpaths.vrpath`; the game loads it. The Max Payne builds are copied over that
folder's `vrclient.dll` only for that game's session; the next game puts the shared one back. Rever's OpenXR layers and
runtime are reached by OpenComposite only through the standard OpenXR loader, plus documented hand-overs that appear
in these patches: a `rever_session_env.json` file read at start (environment variables), in the x64 gaze build the
optional `rever_streamer_gaze_dirs` export of Rever's runtime when that runtime is present, and in the x64 build the
depth channel `srinputs` (release `0.72`).

---

## Español

OpenComposite (GPL-3.0) traduce OpenVR a OpenXR. Rever VR Central 0.73 lleva cinco builds con cambios de Rever; esta
carpeta es su código fuente correspondiente (sección 6 de la GPL-3.0). Las releases `0.71` y `0.72` cubrían las
versiones anteriores; esta añade las dos builds nuevas de la 0.73: la de Max Payne 1 y la de Max Payne 2 (las dos x86).
Las tres builds de la 0.72 van sin cambios.

- `source/`: el commit de upstream `cff07db` con sus submódulos (glm, OpenXR-SDK) y los árboles exactos de los que salen
  los `vrclient.dll` de Max Payne 1 y Max Payne 2.
- `patches/`: los cambios de Rever, en el orden de la tabla de arriba según el binario.
- `build-helpers/`: `atlbase.h`, los stubs de `vulkan-1.lib` de 32 bits y los dos scripts con los que se compilaron las
  DLL de Max Payne (archivos propios de Rever, también GPL-3.0).
- `REVER_README_*.md`: las notas de cada build.

| Binario de la app 0.73 | Parches, en orden |
| --- | --- |
| `tools/opencomposite/vrclient_x64.dll` (x64, `bdb2e5c5`) | `rever_opencomposite.patch`, `rever_opencomposite_gaze.patch`, `rever_opencomposite_alyx_depth.patch`, `rever_opencomposite_gestures.patch` |
| `tools/opencomposite/vrclient.dll` (x86, `6a187250`) | `rever_opencomposite.patch`, `rever_opencomposite_x86_alien.patch` |
| `tools/opencomposite_fnv/vrclient.dll` (x86, `c75c6b30`) | los dos anteriores + `rever_opencomposite_fnv.patch` + `rever_opencomposite_fnv_laser.patch` + `rever_opencomposite_fnv_keyboard.patch` |
| `tools/opencomposite_mp1/vrclient.dll` (x86, `5602e45b`) | el árbol de New Vegas (sin el trozo de la mirada de `BaseSystem.cpp`) + `rever_opencomposite_mp1.patch` + `rever_opencomposite_mp1_defer.patch` |
| `tools/opencomposite_mp2/vrclient.dll` (x86, `2c2a1fe0`) | el de Max Payne 1 + `rever_opencomposite_mp2.patch` |

La app (código cerrado) no enlaza OpenComposite: copia la DLL a una carpeta de runtime OpenVR y el juego la carga. Las
capas y el runtime de Rever solo se alcanzan por el cargador estándar de OpenXR y por los traspasos documentados de
arriba.
