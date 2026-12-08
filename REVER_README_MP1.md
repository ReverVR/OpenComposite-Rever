# Rever's OpenComposite (GPL-3.0) - Max Payne 1 (Max Payne 1 VR by evilSheep, 2026-12-03)

`rever_opencomposite_mp1.patch`, then `rever_opencomposite_mp1_defer.patch` (below: VR_Init inside a DllMain), on top
of New Vegas' build (README_FNV.md) ->
`rever_vr_mod_installer/tools/opencomposite_mp1/vrclient.dll`, copied over the runtime's `vrclient.dll` only for Max
Payne's session (`max_payne_1_vr_options.use_mp1_opencomposite`, right after `opencomposite_bridge.activate()`, as
New Vegas' `use_fnv_opencomposite`); the next game's `activate()` puts the shared one back. The frozen
`tools/opencomposite/vrclient.dll` (Alien Isolation) and New Vegas' `tools/opencomposite_fnv/vrclient.dll` are never
rebuilt from it. KB: `game.max_payne_1`, MP1-006 and MP1-007.

## Why

First headset run (2026-12-03 19:45): the game showed a "DirectX 8 error"; the mod's startup log had
`EXCEPTION escaping Direct3DCreate8 code=0xC0000005 ... vrclient.dll offset=0xBB868` (the mod calls OpenVR inside
`Direct3DCreate8`). In the shared build that offset is `TemporaryD3D11::TemporaryD3D11()` with `d3d_get_adapter`
inlined: `xrGetD3D11GraphicsRequirementsKHR` (`0x3B9B337A`) answers, `CreateDXGIFactory1` is called without looking at
its result and `EnumAdapters1` (vtable +0x30) is called on the null factory. That is the temporary D3D11 device
OpenComposite makes for the session before the game's first frame (Rever's runtime offers `XR_KHR_D3D11_enable` only).
`BaseSystem::GetDXGIOutputInfo` has the same weakness (`VALIDATE`: a message box and `exit(-1)`). The same code works in
Alien: Isolation and Fallout: New Vegas: something in `maxpayne.exe` makes DXGI refuse the factory.

## What the patch changes

- `OpenOVR/Misc/rever_dxgi_factory.h` (new): `rever_dxgi::CreateFactory(caller)` tries `CreateDXGIFactory1`, then
  `CreateDXGIFactory`, then `CreateDXGIFactory2` (looked up with `GetProcAddress`: the imports stay New Vegas') and logs
  each HRESULT. The first time, it logs what could make DXGI fail in this process (below).
- `DrvOpenXR/tmp_gfx/TemporaryD3D11.cpp`: the adapter search uses it, walking the adapters with DXGI 1.0's
  `EnumAdapters` (every factory has it). With no factory: `D3D11CreateDevice` on the default adapter (null adapter,
  hardware driver type), its HRESULT logged. If even that fails there is no device and no session: OpenComposite's own
  "OpenComposite DirectX error - see log for details", as before, but with the log saying why.
- `OpenOVR/Reimpl/BaseSystem.cpp`, `GetDXGIOutputInfo`: the same factory; with none, `*adapterIndex = 0` (the default
  adapter), logged, instead of `VALIDATE`'s message box and exit. The adapter index it answers is logged.
- Nothing else: the same OpenVR interfaces as New Vegas' build. Upstream's LUID compare in `d3d_get_adapter`
  (`sizeof(&adapter_luid)`, 4 bytes on x86) is kept as it is. The D3D11 compositor works on the game's own device: it
  makes no factory and no device. These two places are all of OpenComposite's DXGI factories and D3D11 devices.

## The log

`%LOCALAPPDATA%\OpenComposite\logs\opencomposite.log` (rewritten at each game start); the build's revision is in its
"Initializing OpenComposite" line: `cff07db-rever-mp1-20261203` (MP1-006 only, the 21:17 run) or
`cff07db-rever-mp1defer-20261203` (with the deferral below). The lines start with `Rever DXGI:`:

```
[TemporaryD3D11] the process: __COMPAT_LAYER=..., thread N, loader lock held by this thread: no | YES (...)
Windows version told to this process (GetVersionEx) a.b.c, real (RtlGetVersion) x.y.z: <verdict>
Windows' compatibility shim DLLs in this process: apphelp.dll LOADED|no, AcLayers.dll ..., AcGenral.dll ..., AcSpecfc.dll ..., AcXtrnal.dll ...
dxgi.dll = <path>          d3d11.dll = <path>
CreateDXGIFactory1 as this DLL calls it: vrclient.dll+0x... -> dxgi.dll+0x...
CreateDXGIFactory as this DLL calls it: ...
CreateDXGIFactory1 / CreateDXGIFactory / CreateDXGIFactory2 exported by dxgi.dll: dxgi.dll+0x... [-> <module>+0x...]
[TemporaryD3D11] CreateDXGIFactory1 -> 0x........ NAME (system text), factory ...
[TemporaryD3D11] CreateDXGIFactory -> ...      [TemporaryD3D11] CreateDXGIFactory2 -> ...
[TemporaryD3D11] no DXGI factory: D3D11CreateDevice on the default adapter -> ...
[GetDXGIOutputInfo] adapter index N (OpenXR's LUID)   |   no DXGI factory: adapter index 0 (the default adapter)
```

How to read them:
- **loader lock YES**: the call comes from inside a `DllMain`. Microsoft's DXGI overview ("DXGI Responses from DLLMain"):
  a factory created from `DllMain` gets an error code. Then the cause is the timing (`Direct3DCreate8` called while a
  DLL loads) and the fix is to make the temporary device later, not another factory.
- **GetVersionEx 5.x / 4.x**: a version-lie compatibility shim. 6.2.9200 is Windows' normal answer to an exe without a
  Windows 10 manifest (a 2001 exe), not a shim.
- **shim DLLs**: `AcLayers.dll` / `AcGenral.dll` loaded = Windows' compatibility engine applies fixes to this exe.
- **a hop outside dxgi.dll** in "as this DLL calls it": a shim patched our imports; in "exported by dxgi.dll": a hook
  (MinHook writes a jump at a function's start; the mod uses MinHook).
- **dxgi.dll / d3d11.dll outside `SysWOW64`**: a wrapper DLL in the game's folder.

## VR_Init inside a DllMain: the deferral (`rever_opencomposite_mp1_defer.patch`, KB MP1-007)

The headset run of 2026-12-03 21:17 with this build answered the question above: `loader lock held by this thread:
YES`; `CreateDXGIFactory1`, `CreateDXGIFactory` and `CreateDXGIFactory2` -> `0x887A0001 DXGI_ERROR_INVALID_CALL`;
`D3D11CreateDevice` on the default adapter -> `0x887A0001`; then `OOVR_FAILED_DX_ABORT failed on: createDeviceRes` (the
error box). `e2driver\e2_d3d8_driver_mfc.dll` (an MFC DLL) calls `Direct3DCreate8` while it loads; the mod's `d3d8.dll`
calls `MPVR_Initialize`, which starts OpenVR there (`maxpaynevr-dx9-startup.log`: `Direct3DCreate8 ENTER`, then
`MPVR_Initialize ENTER`, same thread 36256 as OpenComposite's line). SteamVR's `VR_Init` makes no graphics device.

What the mod calls under that lock (static read of `maxpaynevr.asi` v1.0.2, its VR start at va `0x10132670`, nothing
run): `VR_InitInternal2(Scene)`; the interfaces `IVRSystem_026`, `IVRCompositor_029`, `IVROverlay_028`,
`IVRInput_011` (`GetActionSetHandle`, `GetActionHandle` x2), `IVRRenderModels_006`, `IVRApplications_008`;
`SetTrackingSpace(Standing)`; `GetFloatTrackedDeviceProperty(HMD, DisplayFrequency)` and three string properties;
`GetEyeToHeadTransform` for both eyes; then its layout (va `0x1012D180`, called only from there):
`GetProjectionRaw` for both eyes and `GetRecommendedRenderTargetSize`. It builds its eye layout (symmetric tangents,
bounds per eye) **once**, from those answers. Then it starts a thread (`CreateThread`, which runs only after the lock is
released) and makes its own D3D11 device later (`GetDXGIOutputInfo`).

OpenComposite's init path (the `x` marks what needs a graphics device or a session):
- `VR_InitInternal2` (`OCOVR/openvr_api.cpp`) -> `DrvOpenXR::CreateOpenXRBackend` (`DrvOpenXR/DrvOpenXR.cpp`): the
  session environment, `xrEnumerate*`, `xrCreateInstance` (worked under the lock tonight, it waited 3 s for the
  headset), `XrExt`, `xrGetSystem`, `xrEnumerateViewConfigurationViews` (the recommended sizes, no session) ->
- `new XrBackend(...)`: **x** `TemporaryVk` or **x** `TemporaryD3D11` (`xrGetD3D11GraphicsRequirementsKHR`, a DXGI
  factory, `D3D11CreateDevice`: the abort) and the device indexes ->
- **x** `DrvOpenXR::SetupSession`: `xrCreateSession` on `XrBackend::GetCurrentGraphicsBinding()` (the temporary
  binding), `XrSessionGlobals` (three reference spaces, `xrGetSystemProperties`), `BaseInput::BindInputsForSession`,
  `XrBackend::OnSessionCreated` (pumps events, waits for the first state) -> `handleStartupInfo` ->
  `BackendManager::Create`.
- At the first texture, `XrBackend::CheckOrInitCompositors` destroys that session and makes the real one on the game's
  device ("Real graphics binding should be setup now - get rid of temporary graphics").

What assumes the session (`xr_session`, `xr_gbl`) or the temporary graphics before the first frame, and its answer while
the session is deferred (only under the loader lock: outside it the session is made first):

| function | uses | deferred, under the loader lock |
| --- | --- | --- |
| `XrHMD::GetProjectionRaw`, `GetProjectionMatrix` | `xr_gbl` views | the pinned field of view (below) |
| `XrHMD::GetEyeToHeadTransform` | waits for `xr_gbl` (never ends under the lock) | the pinned eye pose |
| `XrHMD::GetIPD` (`Prop_UserIpdMeters_Float`) | `xr_gbl` views | from the pinned eyes |
| `XrHMD::GetPose` (WaitGetPoses, GetDeviceToAbsoluteTrackingPose, GetLastPoses, GetFrameTiming) | waits for `xr_gbl` | the headset connected, pose not valid, `TrackingResult_Uninitialized` |
| `XrHMD::GetHiddenAreaMesh` | `xr_session` | no mesh, as without the extension |
| `XrBackend::PumpEvents` (SubmitFrames, overlay-only frames) | events of the session | no events |
| `BaseCompositor::Submit` -> `StoreEyeTexture` | the session lock, the compositors | the frame dropped (`VRCompositorError_None`) |
| `XrBackend::SetSkyboxOverride`, `OnOverlayTexture` | `CheckOrInitCompositors` | nothing shown; the overlay keeps its texture |
| `XrBackend::GetPlayAreaPoints`, `BaseChaperoneSetup::GetLiveCollisionBoundsInfo` | `xr_session` | no play area |
| `XrBackend::MaybeRestartForInputs`, `BaseInput::BindInputsForSession` | `SetupSession`, `xr_session` | skipped: `SetupSession` binds the loaded actions when it makes the session |
| `BaseInput::UpdateActionState`, `GetDigital/Analog/PoseActionData`, `TriggerHapticVibrationAction`, `GetLegacyControllerState` | `xr_session` | nothing synced, actions not active, no vibration |
| `BaseSystem::GetSeatedZeroPoseToStandingAbsoluteTrackingPose` | `xr_gbl` spaces | identity |
| `XrBackend::VkGetPhysicalDevice` (`GetOutputDevice`) | the temporary graphics | no device |

Untouched, already safe without a session: `GetRecommendedRenderTargetSize` (instance views), `GetDXGIOutputInfo`
(instance; MP1-006's factory), `PollNextEvent` (OpenComposite's own queue: empty), `IsTrackedDeviceConnected` and the
properties (the devices exist), `VR_IsHmdPresent` (true while running), `WaitForTrackingData` (no active session: no
frame), `ResetSeatedZeroPose` and `SetOverlayTexture` (wait for the game's graphics), controllers and generic trackers
(they exist only with a session), the compositors (made at the first texture).

The design:
- `rever_mp1::DeferAtInit` (in `CreateOpenXRBackend`, just before the backend): the loader lock held (the PEB check of
  MP1-006, `rever_dxgi::LoaderLockHeld`) -> no temporary graphics in `XrBackend`'s constructor and no `SetupSession`.
  Logged `Rever MP1: deferred: ...`. Without the lock, or with `REVER_MP1_OC_DEFER=0` in the game's environment, nothing
  changes (one log line).
- The session is made at the **first OpenVR call outside the loader lock**: every generated interface stub
  (`scripts/stubs/codegen.py`, all interfaces but `IVRClientCore`) calls `rever_mp1::OnOpenVRCall`, and the functions of
  the table call `rever_mp1::SessionReady` (so the few hand-written stubs of old interface versions in `CVR*.cpp`, which
  Max Payne 1 VR does not use, still get the session from them). Outside the lock, once, under a mutex: the same
  `XrBackend::ReverMp1CreateTemporaryGraphics` (the constructor's code moved into a method) and `DrvOpenXR::SetupSession`
  that VR_Init runs when it is not under the lock; logged `Rever MP1: session created at <call> in N ms`. The game's first `Submit` then moves
  the session to its own device on the path OpenComposite always takes. Under the lock the call is answered as in the
  table, never waiting (a wait there would never end), logged once per call.
- **The views**: the mod reads its fields of view and eye offsets under the lock and keeps them. They are pinned for the
  whole process at that first read: from `%LOCALAPPDATA%\OpenComposite\rever_mp1_views.txt` (the real views of the last
  session, when its key - the runtime's system name and the eyes' recommended sizes - is this one's) or the defaults
  (+-0.96 rad on every side, 64 mm between the eyes). Every later `GetProjectionRaw` / `GetEyeToHeadTransform` gives the
  same. In the frame loop each eye is submitted with the field of view it was drawn with (Rever's runtime crops or
  extends a view drawn with another field of view to the stream's: `fov_bounds` in its `runtime.rs`, proven with Diablo
  II's symmetric one) and, when the pinned eye pose differs, the eye's pose is the real head plus the pinned eye pose.
  The first valid views are logged against the pinned ones and saved to that file: from the second start on, the
  pinned views are the headset's own.

Why not a temporary Vulkan device (New Vegas' `initUsingVulkan` + `rever_xr_vkbridge32`): the bridge below takes only
D3D11, and `rever_xr_vkbridge32`'s `xrCreateSession` (`native/rever_xr_vkbridge32/src/layer.cpp`, `InitSession`) makes
a DXGI factory (`CreateDXGIFactory1`) and a `D3D11CreateDevice` on the same thread: refused under the loader lock
exactly like tonight. On top of it, `vkCreateInstance` / `vkCreateDevice` under the lock load the Vulkan ICD (driver
threads that cannot start until the lock is released), the runtime offers no `XR_KHR_vulkan_enable` (only
`XR_KHR_D3D11_enable`, tonight's log) and the app's wiring would change. The deferral makes no graphics call under the
lock at all.

Log lines of the next run (`opencomposite.log`, revision `cff07db-rever-mp1defer-20261203`):
```
Rever MP1: deferred: VR_Init runs under the loader lock (thread N, ...) ... (views key <system>|WxH|WxH)
Rever MP1: vr::IVRSystem_026::GetEyeToHeadTransform: called under the loader lock, no session yet      (one per call)
Rever MP1: <saved views path> ...: the defaults        (first start only)
Rever MP1: XrHMD::GetEyeToHeadTransform: the game reads its views before the session exists: from <...>, pinned ...
Rever MP1: the pinned views: fov L[...] R[...] rad (left right up down), eyes in the head L[...] R[...] m
Rever MP1: the deferred session is made now, at <call> (thread M, outside the loader lock, T ms after VR_Init)
Started OpenXR session on runtime '...'
Rever MP1: session created at <call> in N ms (on the temporary graphics; ...)
Recreating OpenXR session for application graphics API
Rever MP1: the session's real views: ...
Rever MP1: the views the game got before the session (...) differ from the real ones by up to ...: <verdict>
Rever MP1: the real views saved to ...\rever_mp1_views.txt for the next start
```
The `Rever DXGI: [TemporaryD3D11]` lines now come with the deferred session, outside the lock: `loader lock held by this
thread: no` and `CreateDXGIFactory1 -> 0x00000000 S_OK`. If the session is never made (no `session created` line), the
game made no OpenVR call outside the lock: look at the mod's `maxpaynevr.log`.

## Build (`build_opencomposite_mp1.cmd`, nothing compiled until it is run)

Never in `native/opencomposite_src`: its working tree, the source New Vegas' DLL was built from, is checked by the
sha256 of its `git diff HEAD` (`e9c90a69...`, the tree of 2026-11-14), then copied with robocopy (no `.git`, no build
folders) to a work folder outside the repo (default `<APPVR>\_rever_build\opencomposite_mp1`). In the copy, README_FNV.md's
recipe:
1. hunk-out: the Alyx gaze hunk of `BaseSystem.cpp` reversed (`git apply -R --include=OpenOVR/Reimpl/BaseSystem.cpp
   rever_opencomposite_gaze.patch`);
2. `git apply rever_opencomposite_mp1.patch`, then `git apply rever_opencomposite_mp1_defer.patch` (with
   `core.autocrlf=true`: the tree is CRLF, the patches LF; the defer patch's text before its first `diff --git` is a
   description git skips);
3. the 32-bit Vulkan import library from `vulkan32_fnv/` (`cl` + `link` with the x86 tools) into `libs/vulkan/Lib32`;
4. `cmake -G "Visual Studio 17 2022" -A Win32 -DOC_VERSION=cff07db-rever-mp1defer-20261203` into `build32` (VS 2026's
   instance is not usable by CMake on this PC; the build without the deferral was `cff07db-rever-mp1-20261203`);
5. `CL=/I"<this folder>"` (atlbase.h) and Visual Studio 2022's MSBuild:
   `build32/OCOVR.vcxproj -t:Rebuild -p:Configuration=Release -p:Platform=Win32 -p:PlatformToolset=v143` (it runs the
   patched `scripts/stubs.py` itself: `build32/generated/stubs.gen.cpp`);
6. checks: x86, `vulkan-1.dll` imported with undecorated names, `rever_mp1::OnOpenVRCall(` in the generated stubs and
   `Rever MP1: deferred` in the DLL;
7. hunk-back in the copy (the gaze hunk goes back over the mp1 and defer state: all coexist);
8. the DLL to `rever_vr_mod_installer/tools/opencomposite_mp1/` and its sha256.

Why a copy of the working tree and not the patches on a clean `BASE_COMMIT`: the stored x86 / New Vegas patches do not
apply one after another to a clean tree (`rever_opencomposite_fnv.patch` fails at `CVRInput.cpp:25`): they were written
from that working tree, which stays the source of truth for New Vegas' build (README_FNV.md: "Built in the working
tree"). A clean x64 tree is README_GAZE.md's `git worktree`.

## In the app

`max_payne_1_vr_options.prepare_launch` (OpenXR Rever): `activate()`, then `use_mp1_opencomposite()`. Switch
`REVER_MP1_OPENCOMPOSITE_VARIANT=0` (environment or the runtime's tuning file): the shared one, as before. Not built
yet, or the copy fails: the shared one, with a line in the log; never a failure of the launch. Bundled as
`tools/opencomposite_mp1` (ReverVRModInstaller.spec). GPL-3.0: publish both patches (`rever_opencomposite_mp1.patch`
and `rever_opencomposite_mp1_defer.patch`) with the OpenComposite-Rever sources of the release that ships the DLL.
Inside the DLL, `REVER_MP1_OC_DEFER=0` in the game's environment turns the deferral off (VR_Init makes the temporary
device in place, as the 21:17 run: only for a diagnosis).
