# Plan: kit.vulkan

Status (2026-12-21): planned; four questions for Jesse below, then Sprint 1.

## Vision

Jesse, 2026-12-21, saying yes to kit.termux as a module:

> yes. and add a kit.vulcan

Drafted from that and his rules, **for Jesse to confirm**: a Vulkan kit
beside kit.opengl, for template.android.cpp, that brings Vulkan up on the
phone (instance, device, swapchain on the app's window, a frame begun and
presented) in a few lines, handles what Android makes hard (the window
going away when the app is paused, rotation), and leaves drawing to the
app. A module, `vulkan`, in squared's layout, with errors as values and
no exceptions, built by clang alone. Spelled kit.vulkan, as the API is.

## Research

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

**Could**
- sq.graphics' Vulkan backend, so sprites, text and the GUI draw through
  Vulkan with no Vulkan code in the app (its own plan, in squared).
- Linux desktop surface (for CI and sqgame's tools), through the same
  kit.

**Extension options**
- A project adds pipelines, buffers and descriptors in its own code on
  the kit's device; the kit owns only bring-up and the frame.

Priorities: RAM, a device and a swapchain of two or three images, nothing
cached beyond them; speed, pre-rotation and frames in flight; ergonomics,
one call to bring it up; extensibility, raw Vulkan handles exposed.

## Questions for Jesse

1. **What it is.** A bring-up kit like kit.opengl (the app draws with
   Vulkan itself), a sq.graphics backend (squared draws, the app writes no
   Vulkan), or the kit now and the backend later. I suggest the kit now
   and the backend later.
2. **Headers.** Take Khronos's Vulkan headers from AOSP into sqterm's
   sysroot, at the tag it already uses, as it takes EGL's and GLES's? I
   suggest yes.
3. **Shaders.** Build sqterm's clang with the SPIR-V target too, so
   shaders are HLSL compiled by clang on the phone; or ship only the
   kit's own shaders as SPIR-V made on CI. I suggest clang, after a check
   that it compiles the starter's shaders.
4. **Version floor.** Vulkan 1.1 (every API 28 phone, matching the
   sysroot) or 1.3 (less code: dynamic rendering, no render passes; newer
   phones only). I suggest 1.1, with 1.3's path used when present.

## Sprints

### Sprint 1: Vulkan on the phone (sqterm)

Delivers: an Android app builds against Vulkan with sqterm's toolchain.
Waits on: questions 2 and 3. Done when: a C++ file that includes
`vulkan/vulkan.h` and links `-lvulkan` builds with the sysroot, and
(question 3) clang turns a shader into SPIR-V.

- [ ] sysroot: Vulkan headers and a `libvulkan.so` stub at API 28.
- [ ] llvm: the SPIR-V target, with its size cost in the PR.

### Sprint 2: the kit (squared)

Delivers: `import vulkan;` brings Vulkan up and runs frames. Waits on:
question 1, Sprint 1. Done when: template.android.cpp with kit.vulkan
clears the screen on the phone, survives pause, resume and rotation, and
CI builds it.

- [ ] `kits/kit.vulkan`: `sq_kit/vulkan/vulkan.cppm`, manifest
      (`render.backend`, conflicts with kit.opengl), build file.
- [ ] Context, swapchain with pre-rotation, frames in flight, errors.
- [ ] template.android.cpp's entry point picks the kit that is present.
- [ ] A build check in `tools/test_templates.lua` and squared-pg's smoke
      test (generated and built, not run: CI has no phone).

### Sprint 3: the starter and the docs

- [ ] A triangle with its shaders; docs pages for kit.vulkan (programmer
      and developer).

### Tasks

- [ ] sqterm's recipe and squared-pg's pin follow the release.
