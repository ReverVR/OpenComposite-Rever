# Rever's OpenComposite (GPL-3.0) - Max Payne 2 (Max Payne 2 VR by evilSheep, 2026-12-07)

Max Payne 1's build (README_MP1.md: New Vegas' working tree + `rever_opencomposite_mp1.patch` +
`rever_opencomposite_mp1_defer.patch`) + `rever_opencomposite_mp2.patch` ->
`rever_vr_mod_installer/tools/opencomposite_mp2/vrclient.dll`, revision `cff07db-rever-mp2-20261207`, copied over the
runtime's `vrclient.dll` only for Max Payne 2's session (`max_payne_2_setup_v1.use_opencomposite`, right after
`opencomposite_bridge.activate()`); the next game's `activate()` puts the shared one back. Max Payne 1's DLL, script and
patches (sealed with its ficha), the shared `tools/opencomposite` builds (Alien Isolation, Half-Life: Alyx) and New
Vegas' are never rebuilt from it. KB: `game.max_payne_2`, MP2-002 and MP2-003.

## Why

Headset run of 2026-12-07 01:11 through MP2-002's route (the battery, Rever's OpenComposite first in OpenVR, Max Payne
1's build): "OpenComposite Error - info in log: Stub". `opencomposite.log`: `Rever MP1: deferred: VR_Init runs under the
loader lock` (Max Payne 2's `VR_Init` is inside a DllMain too: `mp2vr-dx9-startup.log`, `Direct3DCreate8 ENTER`, then
`MP2VR_Initialize ENTER`, same thread), then `VR_GetVRInitErrorAsSymbol:224 - Stub` and the abort. The mod (its
`VR_STARTUP_DIAG` lines) logs every start step's result with `VR_GetVRInitErrorAsSymbol` and
`VR_GetVRInitErrorAsEnglishDescription`, even when it worked; Max Payne 1's mod asks only the description.

What else of OpenComposite's stubs the mod reaches (static reading of `maxpayne2vr.asi` v1.0.3 + menu hotfix with
`dumpbin /disasm`, nothing run): its exports from `openvr_api.dll` are `VR_InitInternal2`, `VR_GetGenericInterface`,
`VR_ShutdownInternal`, `VR_GetVRInitErrorAsSymbol` and `VR_GetVRInitErrorAsEnglishDescription`; it asks five interfaces
(`IVRSystem_026`, `IVRCompositor_029`, `IVROverlay_028`, `IVRRenderModels_006`, `IVRInput_011`) and keeps them in one
object (+08h, +10h, +0Ch, +5Ch, +0BDCh). The calls traced from those members to their vtable slots hit two more stubs,
both in `IVROverlay`:
- `ComputeOverlayIntersection` (slot 0xD4, at `1018D7C1`): the world menu's controller ray. Its UVs are read right after
  (u, v within 0..1 or the mouse scale 640 x 480; y = 480 - v: v from the bottom edge, SteamVR's mouse convention);
  its log line "Right-controller menu ray acquired the world plane through SteamVR overlay intersection" is in three of
  the four SteamVR sessions of `maxpayne2vr.log` (29-30 September).
- `GetOverlayTextureSize` (slot 0x108, at `10189E37`), after `ShowOverlay`; an error code is handled by the mod.
Every other traced call is implemented (overlay: Find / Create / Destroy, flags, alpha, sort order, width, texture
bounds, absolute and tracked-device transforms, Show / Hide / IsVisible, input method, mouse scale, texture, raw image,
IsDashboardVisible; system: render size, projection, vsync, poses, controller roles and state, string properties,
haptic pulse, IsInputAvailable, ShouldApplicationPause; compositor: WaitGetPoses, Submit, PostPresentHandoff,
GetTrackingSpace; render models: LoadRenderModel_Async, FreeRenderModel, GetComponentCount, GetComponentState; input:
GetActionSetHandle, GetActionHandle, UpdateActionState, digital / analog data, TriggerHapticVibrationAction,
GetActionBindingInfo). The other hits on stub slots are Direct3D (COM calls, `this` pushed on the stack).

## What the patch changes

- `OCOVR/openvr_api.cpp`: `VR_GetVRInitErrorAsSymbol` answers EVRInitError's symbol from OpenVR 2.15.6's table (222
  values, static strings: it is asked right after `VR_Init`, inside the DllMain; an unknown value gives
  `VRInitError_Unknown_Value`); `VR_GetVRInitErrorAsEnglishDescription(VRInitError_None)` says `No Error (0)` as SteamVR
  (it said `None`); `VR_GetStringForHmdError` (OpenVR 0.9's name) answers the description instead of aborting.
- `OpenOVR/Reimpl/BaseOverlay.cpp`:
  - `ComputeOverlayIntersection`: the ray against the overlay's quad as `_BuildLayers` draws it (its transform; for an
    overlay on the headset, the headset's pose now times the offset; its width, the image's aspect - the raw image's,
    the compositor's region, else the mouse scale's -, the texel aspect), in the space the game's poses come in (as the
    absolute transforms are taken). UVs 0..1, u from the left edge, v from the bottom edge; no hit outside the quad or
    behind the ray. Its first call is logged: `Rever MP2: ComputeOverlayIntersection on overlay '<key>'`.
  - `GetOverlayTextureSize`: the raw image's size or the compositor's region; `VROverlayError_InvalidTexture` (0 x 0)
    before an image.
- `DrvOpenXR/XrBackend.cpp` (KB MP2-006, 2026-12-07): while its menu, loading screens and cutscenes show on its world
  overlay, the mod submits 4x4 eye textures (`opencomposite.log`: `Rever VR: eye 0 bounds u 0..1 v 0..1 -> rect 0,0
  4x4`). SteamVR draws an overlay at the display's resolution; Rever's runtime draws it into the projection's own image,
  so the menu came out a few pixels wide and stretched over the whole eye: "se ve la imagen muy amplificada" on the Quest
  3 (the Steam Frame's gaze render scaled the 4x4 eyes up first and hid it). Both eyes 16 x 16 or smaller: no projection
  layer, the overlays alone (the runtime's own black eyes behind them), as the "no scene" eyes of Alien's patch. Logged:
  `Rever MP2: eyes of 16x16 or less ...` once and `Rever MP2: the game's eyes are 4x4 / 4x4 placeholders: no projection
  layer, the overlays alone` (the first 20). `REVER_MP2_OC_TINY_EYES=0` in Rever's session environment
  (`max_payne_2_setup_v1.session_environment` puts it there from the app's switch): the projection as before.
- Nothing else. Texture bounds other than 0..1 are not applied to the UVs (the mod sets 0, 0, 1, 1).

## Build (`build_opencomposite_mp2.cmd`, CRLF)

`build_opencomposite_mp1.cmd`'s recipe exactly (the source tree checked by its `git diff HEAD` sha256 `e9c90a69...`,
copied outside the repo, the gaze hunk out, the patches, the 32-bit Vulkan import library, CMake + Visual Studio 2022's
MSBuild for Win32 / v143, the checks, the gaze hunk back), with `rever_opencomposite_mp2.patch` after the defer patch,
its own work folder (`<APPVR>\_rever_build\opencomposite_mp2`, `REVER_OC_MP2_WORK`), its target and revision, and one
more check: `Rever MP2: ComputeOverlayIntersection` and the init error symbols in the DLL (since KB MP2-006 also
`placeholders: no projection layer`, revision `cff07db-rever-mp2-20261207b`; built 2026-12-07 22:41, `vrclient.dll` sha256
`2c2a1fe06966d448790a119bb2b7bf6d872c2031ffd59ebe0241d811dbdba952`, confirmed on the Quest 3 on 2026-12-08 01:03: the
log's `Rever MP2: the game's eyes are 4x4 / 4x4 placeholders`, the user's "Max Payne 2 también arreglado en Quest"). From cmd, without
administrator: `native\opencomposite_rever\build_opencomposite_mp2.cmd` (in this package: `build-helpers\build_opencomposite_mp2.cmd`).

Built 2026-12-07 01:27: `vrclient.dll` sha256 `24c7aff999533447b6fd0f808f00d00d67d949ce4153ebaac3cc30565bf87a9a`,
x86, the same imports as Max Payne 1's (vulkan-1.dll undecorated). Checked by calling its exports from an x86 test
program (`_rever_build\opencomposite_mp2_test`): `VR_GetVRInitErrorAsSymbol(0 / 108 / 424242)` ->
`VRInitError_None` / `VRInitError_Init_HmdNotFound` / `VRInitError_Unknown_Value`, the description of 0 `No Error (0)`.

## In the app

`max_payne_2_setup_v1.prepare_launch`: `activate()`, then `use_opencomposite()`: this DLL; missing or its copy failing,
Max Payne 1's (which still aborts at the symbol); `REVER_MP2_OPENCOMPOSITE_VARIANT=0` (environment or the runtime's
tuning file): the shared one. Bundled as `tools/opencomposite_mp2` (`ReverVRModInstaller.spec`, `SOURCE.txt`, the GPL).
GPL-3.0: publish `rever_opencomposite_mp2.patch` with Max Payne 1's two patches in OpenComposite-Rever for the release
that ships the DLL.
