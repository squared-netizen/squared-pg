# Plan: kit.vulkan

Status (2026-12-22): Sprint 0 done (squared #249, #250, #252); Sprint 1
under way (sqterm #194); Sprint 2 at its first checkpoint (squared #256:
the Context clears, presents, pauses and turns; the phone check passed
2026-12-22). Sprites, textures and the way down are planned in squared's
`docs/plans/vulkan-drawing.md`.

## Vision

Jesse, 2026-12-21, saying yes to kit.termux as a module:

> yes. and add a kit.vulcan

and, asked what the kit should be:

> The reason i want to have a kiy vulcan is two fold. one i want to audit
> squareds platform facade, opengl and vulcan should be relatively
> interchangable. two sqgame will need a highly optimized custom renderer.

and:

> If vulcan becomes unmanagable we will drop it.

So the kit serves two goals: squared's platform facade audited until
OpenGL and Vulkan can stand behind it in turn, and a way for sqgame to
drive the GPU itself, for a renderer of its own.

Drafted from that and his rules, **for Jesse to confirm**: a Vulkan kit
beside kit.opengl, for template.android.cpp, that brings Vulkan up on the
phone (instance, device, swapchain on the app's window, a frame begun and
presented) in a few lines, handles what Android makes hard (the window
going away when the app is paused, rotation), and leaves drawing to the
app. A module, `vulkan`, in squared's layout, with errors as values and
no exceptions, built by clang alone. Spelled kit.vulkan, as the API is.

## Research

**squared's platform facade today** (squared-core, read 2026-12-21):
- `sq.graphics` is the facade: `Context` (create on a native window,
  suspend and resume around Android's lost window, `set_native_window`,
  clear, present, pixel size), `SpriteBatch`, `Texture`, text. Its
  backend is chosen when the project is built, by squared's build setting
  `graphics = "gles"` or `"null"` (`squared/build/squared.lua`); Android
  defaults to gles. The backends' code is in `graphics/src/gles/` and
  `graphics/src/null/`.
- OpenGL shows through the facade in places: `buffer_age()` and
  `set_damage()` are EGL's buffer-age and damage extensions, and the
  comments speak of a context "made current", which Vulkan has no notion
  of. `sq.console` draws with its own GLES renderer
  (`console/src/gles/`), not through `sq.graphics`, and `sq.gles` is a
  public module of raw GL wrappers.
- There are two OpenGL bring-ups: `sq.graphics`' gles backend and
  kit.opengl's own `sq::gl::Context`, each with its own EGL code.
- What interchangeable needs: one bring-up per API, behind
  `sq.graphics`; the GL-only parts named or moved behind the backend; and
  a raw way down for a renderer of its own (`sq.gles` for GL, a Vulkan
  equivalent), on the same window and lifecycle.

**What kit.opengl does today** (squared `kits/kit.opengl`, a 324-line
header, `sq::gl`): EGL bring-up on an `ANativeWindow` (config, context,
surface), surface recreation on rotation and after pause, clear, swap; a
`Result` value for failures. Shaders, buffers and textures are left to the
app. Its manifest says `render.backend` (single arity), so one renderer
kit per project, and it is the only kit template.android.cpp offers.

**squared's own drawing** (`sq.graphics`, squared-core): a `Context`
whose backend is chosen at link time, a GLES 3.0 backend
(`graphics/src/gles`) and a null one; sprites, text and the GUI draw
through it. A Vulkan *backend* there is a separate, larger piece of work
from a kit.

**What makes Vulkan hard, per the people who use it.**
- Bring-up is long: instance, physical device chosen by its features,
  logical device and queues, swapchain. vk-bootstrap (LunarG) exists only
  to cut this down, with builders and a `Result` type, no exceptions
  ([getting started](https://github.com/charles-lunarg/vk-bootstrap/blob/master/docs/getting_started.md),
  [Vulkanised 2025 talk](https://www.vulkan.org/user/pages/09.events/vulkanised-2025/T20-Charles-Giessen-LunarG.pdf)).
  Take: one call that picks sensible defaults and says why it failed.
- On Android, rotation: an app that lets the compositor rotate pays
  1 to 3 ms a frame on a Pixel 4 XL; Google's guide has the swapchain's
  `preTransform` set to the surface's `currentTransform`, the swapchain
  kept at the display's natural size, `VK_SUBOPTIMAL_KHR` taken as the
  sign to recreate it (Android 10+), and the projection rotated
  ([Android pre-rotation guide](https://developer.android.com/games/optimize/vulkan-prerotation)).
  Take: the kit does all but the last, and hands the app the rotation.
- The window is destroyed when the app is paused and a new one arrives on
  resume, so the surface and swapchain are rebuilt while the device stays.
  kit.opengl already does the same for EGL.

**What the phone has today.** sqterm's sysroot carries Android's EGL and
GLES headers and stubs from AOSP, but says Vulkan is "not yet"
(`packages/sysroot/recipe.sh`). sqterm's clang is built for AArch64 only
(`packages/llvm/recipe.sh`), so it cannot make SPIR-V, the form Vulkan
takes shaders in. LLVM has a SPIR-V target and clang compiles HLSL to it
([LLVM's SPIR-V guide](https://www.llvm.org/docs/SPIRVUsage.html)); it is
under active work in 2026, so how far it gets for real shaders needs
checking before we rely on it.

**Third-party code.** The Vulkan headers are Khronos's. AOSP carries them
(as it carries EGL's and GLES's, which the sysroot already takes), and
the loader (`libvulkan.so`) is the phone's own. Counted like the platform
layer, which Jesse ruled is not third-party (Dec 20), but it is his call.

## End goal

**Must**
- `import vulkan;` gives a `sq::vk::Context`: instance, a physical device
  chosen for graphics and present, one device and queue, a swapchain on
  the app's `ANativeWindow`, kept at the display's natural size with
  pre-rotation; `begin_frame()` returns the image and command buffer to
  record into, `end_frame()` submits and presents.
- The window lost (pause) and found (resume) without losing the device;
  rotation and `VK_SUBOPTIMAL_KHR` rebuild the swapchain.
- Every failure is an `sq.errors` code with the `VkResult` kept, never an
  exception; a device with no Vulkan says so and the app can fall back.
- Validation layers on in `sqmake --debug` builds when the phone has them.
- template.android.cpp offers it as the other `render.backend`, so a
  project picks kit.opengl or kit.vulkan.

**Should**
- A clear and a triangle as the starter, with its shaders.
- Frames in flight (two), so the CPU records while the GPU draws.

- squared's facade audited: every OpenGL-only part of `sq.graphics` and
  `sq.console` named, and moved behind the backend or kept as an
  optional extension a backend may not have.
- Vulkan as `sq.graphics`' third backend (`graphics = "vulkan"`), so an
  app on `sq.graphics` runs on either API with no code changed.
- A raw way down for sqgame's own renderer: the device, queues,
  swapchain and frame of the same backend, so a custom renderer shares
  the window, pause, resume and rotation handling.

**Could**
- Linux desktop surface (for CI and sqgame's tools), through the same
  kit.

**Extension options**
- A project adds pipelines, buffers and descriptors in its own code on
  the kit's device; the kit owns only bring-up and the frame.

Priorities: RAM, a device and a swapchain of two or three images, nothing
cached beyond them; speed, pre-rotation and frames in flight; ergonomics,
one call to bring it up; extensibility, raw Vulkan handles exposed.

## The way out

Vulkan is dropped if it becomes unmanageable (Jesse). So the work comes
in an order where stopping at any point leaves squared better, never
half-moved:

- Sprint 0 (the audit) and the facade's clean-up stand on their own: they
  make the OpenGL path one bring-up behind `sq.graphics` whether or not
  Vulkan follows.
- The Vulkan backend is one folder (`graphics/src/vulkan/`), one value of
  the `graphics` setting and one kit. Dropping it removes those and
  nothing else: no `sq.graphics` interface exists only for Vulkan.
- Checkpoints where we decide whether to go on: after Sprint 1 (do the
  headers and clang's shaders work on the phone?), and after the backend
  clears the screen and survives pause and rotation (how much code did it
  take, and is it slower or larger than gles?). The numbers go in the
  pull request. 2026-12-26, widgets drawn on both backends: the Vulkan
  check app's APK is the same size as the OpenGL one's (2.3 MB) and used
  5.5 MB less PSS on Jesse's phone (46.1 against 51.6 MB, debug builds);
  the table is under Sprint 3 in squared's `docs/plans/vulkan-drawing.md`.

## Questions for Jesse

1. **Where the bring-up lives.** Each API's bring-up in squared, as a
   backend of `sq.graphics` (gles, vulkan, null), with kit.opengl and
   kit.vulkan only choosing the backend and opening the raw way down; or
   each kit with its own bring-up, as kit.opengl has today (two OpenGL
   bring-ups stay). I suggest the backends in squared: one bring-up per
   API, and swapping the kit swaps the API with the app unchanged.
   **Jesse, 2026-12-21: "Backends in squared".**
2. **Headers.** Take Khronos's Vulkan headers from AOSP into sqterm's
   sysroot, at the tag it already uses, as it takes EGL's and GLES's? I
   suggest yes.
   **Jesse, 2026-12-21: "Android's copy".**
3. **Shaders.** Build sqterm's clang with the SPIR-V target too, so
   shaders are HLSL compiled by clang on the phone; or ship only the
   kit's own shaders as SPIR-V made on CI. I suggest clang, after a check
   that it compiles the starter's shaders.
   **Jesse, 2026-12-21: "Clang on the phone".**
4. **Version floor.** Vulkan 1.1 (every API 28 phone, matching the
   sysroot) or 1.3 (less code: dynamic rendering, no render passes; newer
   phones only). I suggest 1.1, with 1.3's path used when present.
   **Jesse, 2026-12-21: "1.3 only".** So the backend uses dynamic
   rendering and synchronization2 and has no render passes. A kit.vulkan
   app builds only the vulkan backend, so a phone without Vulkan 1.3 shows
   no screen and says why in the log; older phones get a kit.opengl build.
   **Jesse, 2026-12-23: "One backend per build"** (squared's
   `docs/plans/vulkan-drawing.md`, question 3).

## Sprints

### Sprint 0: the facade audit (squared)

Delivers: a report in squared's docs of every place `sq.graphics`,
`sq.console`, `sq.gles` and the platform layer assume OpenGL, with what
each becomes. Done when: each has a home, behind the backend, an
optional extension, or the raw way down; and kit.opengl's own EGL code is
on `sq.graphics`' gles backend.

- [x] The audit: `docs/design/research/graphics-facade.md`, findings F1 to
      F10. squared #249
- [x] Words (F3, F6), and the console on `SpriteBatch` (F5): it draws on
      every backend, in a 128-sprite batch (16 KB, as before). squared #250
- [x] kit.opengl thin (F8): its build file says `graphics = "gles"`, the
      template reads kits before squared to take the backend, and two kits
      that choose differently are refused. kit.opengl 1.0.0. squared #252

### Sprint 1: Vulkan on the phone (sqterm)

Delivers: an Android app builds against Vulkan with sqterm's toolchain.
Waits on: questions 2 and 3. Done when: a C++ file that includes
`vulkan/vulkan.h` and links `-lvulkan` builds with the sysroot, and
(question 3) clang turns a shader into SPIR-V.

- [ ] sysroot: Vulkan headers and a `libvulkan.so` stub at API 28. At API
      28 the stub has 1.1's entry points; the backend reaches 1.3's
      through `vkGetDeviceProcAddr`. sqterm #194
- [ ] llvm: the SPIR-V target, with its size cost in the PR. sqterm #194
      checks that clang 23 compiles a compute shader to SPIR-V and reports
      the vertex and pixel stages.

### Sprint 2: the backend and the kit (squared)

Delivers: `graphics = "vulkan"`, and kit.vulkan choosing it, with the raw
way down for a renderer of its own. Waits on: question 1, Sprints 0 and 1. Done when: template.android.cpp with kit.vulkan
clears the screen on the phone, survives pause, resume and rotation, and
CI builds it.

- [x] The first checkpoint: `sq.graphics`' vulkan backend's Context
      (Vulkan 1.3: dynamic rendering, synchronization2), swapchain with
      pre-rotation, two frames in flight, clears, present, pause, resume
      and rotation. squared #256. The numbers from a phone go here.
- [ ] Sprites and textures on Vulkan, errors (after the checkpoint).
      Planned in squared's `docs/plans/vulkan-drawing.md` (Sprints 1 to
      3), with render targets and a texture view widget.
- [ ] The raw way down: device, queues, swapchain image and command
      buffer of the frame, for sqgame's renderer. squared's
      `docs/plans/vulkan-drawing.md`, Sprint 4.
- [x] `kits/kit.vulkan`: manifest (`render.backend`, conflicts with
      kit.opengl), build file choosing the backend. squared #256
      (kit.vulkan 0.1.0)
- [x] template.android.cpp's build takes the backend from the rendering
      kit (squared #252); its entry point names no graphics API.
- [ ] A build check in `tools/test_templates.lua` and squared-pg's smoke
      test (generated and built, not run: CI has no phone). So far: squared
      CI compiles the backend (`SQUARED_GRAPHICS=vulkan sqmake`), and the
      smoke test generates a kit.vulkan workspace and refuses it beside
      kit.opengl; an Android build waits on sqterm #194's sysroot.

### Sprint 3: the starter and the docs

- [ ] A triangle with its shaders; docs pages for kit.vulkan (programmer
      and developer).

### Tasks

- [ ] sqterm's recipe and squared-pg's pin follow the release.
