# SFM-RTX

Path-traced image sequence export for the 32-bit version of Source Filmmaker. This project combines [SourcePT](https://github.com/sambow23/SourcePT) with [OpenRemix](https://github.com/OpenRenderCollective/OpenRemix).

The SFM proxy sends the scene to an out-of-process 64-bit renderer, waits for path tracing and accumulation, then copies the rendered image back into SFM's export surface. The export excludes the runtime UI. The stadium map uses the engine world by default as a workaround for an unresolved BSP crash.

## Install a built package

1. Close SFM.
2. Extract the package into a folder and run `install.cmd`.
3. If Steam detection fails, run `./install.ps1 -Game "X:\SteamLibrary\steamapps\common\SourceFilmmaker\game"` from PowerShell.
4. The installer backs up replaced files under `game\bin\sfm-export-backups` and prints the rollback command. Keep the backup folder.

To restore a backup, close SFM and run `./install.ps1 -Game "X:\path\to\game" -Rollback "X:\path\to\backup"` from the extracted package. The installer refuses to overwrite files changed since installation.

This source repository contains no prebuilt DLLs, game assets or vendor SDK binaries. Build and assemble a local package using the instructions below. A distributable binary release requires a separate review of all bundled dependencies and corresponding source obligations.

## Export settings

The default export waits for 32 frames of accumulation. Set `OPENREMIX_PROXY_SFM_EXPORT_FRAMES` before launching SFM to change the target (1–1024). Actual samples per pixel depend on the runtime's samples per frame. Keep SFM visible during export; a minimized window cannot produce a fresh snapshot.

For the stadium map, BSP import is disabled by default. `OPENREMIX_PROXY_BSP_WORLD=0` disables it globally. The map-specific crash remains unresolved.

Diagnostics are written to `game\bin\shaderapi_proxy_diag.log`, `game\bin\openremix_bridge.log` and `game\bin\openremix\openremix_bridge_host.log`. Search for `SFM export` to inspect backend readiness and capture hashes.

## Build from source

Install Git, Meson, Ninja, CMake, Python, the Vulkan SDK, shader tools including glslangValidator, MSYS2 MinGW x86/x64 toolchains, and Visual Studio C++ tools with clang-cl. Follow the upstream OpenRemix build instructions for the pinned revision and its dependencies. Review the terms of any optional vendor SDK before obtaining or using it.

From PowerShell in this repository, prepare the pinned upstream checkouts.

```powershell
./tools/prepare.ps1
```

This checks out SourcePT at `307c5d0` and OpenRemix at `3e4d704f`, then applies the patches. Existing checkouts must be at those exact commits. OpenRemix documents its required submodules in its README and AGENTS.md. Initialize the dependencies needed for your selected build, including OpenXR headers for the bridge host. The pinned OpenRemix Windows build also uses FidelityFX and XeSS; the tested configuration enabled sky and DLSS. Read their licenses before use.

Build the 64-bit runtime in a Visual Studio developer PowerShell with clang-cl available. The commands below show the configuration used for the local build. OpenRemix may require additional tool paths from your installation.

```powershell
$root = (Get-Location).Path
$s = Join-Path $root 'work\SourcePT'
$o = Join-Path $root 'work\OpenRemix'
$env:CC = 'clang-cl'
$env:CXX = 'clang-cl'
meson setup "$o\_work\build\sfm-native" "$o" -Dbuildtype=release -Duse_system_sdl=false -Dsky=enabled -Ddlss=true -Dshader_optimize=true -Dshader_jobs=4
meson compile -C "$o\_work\build\sfm-native"
Remove-Item Env:CC
Remove-Item Env:CXX
```

Build the x86 proxy and bridge client and the x64 bridge host with the corresponding MinGW tools on PATH. The x86 build also needs glslangValidator. Run the commands with Meson and the compiler tools available in the current environment.

```powershell
$r = "$o\public\include"
$sdl = "$o\subprojects\SDL3-3.4.14\include"
meson setup "$s\_build\sfm-mingw" "$s" --cross-file "$root\cross\x86.txt" -Dgame=sfm "-Dopenremix_include=$r" "-Dsdl_include=$sdl"
meson compile -C "$s\_build\sfm-mingw"
meson setup "$s\bridge\_build\x86" "$s\bridge" --cross-file "$root\cross\x86.txt" "-Dopenremix_include=$r" "-Dsdl_include=$sdl"
meson compile -C "$s\bridge\_build\x86"
meson setup "$s\bridge\_build\x64" "$s\bridge" --cross-file "$root\cross\x64.txt" "-Dopenremix_include=$r" "-Dsdl_include=$sdl"
meson compile -C "$s\bridge\_build\x64"
./tools/assemble.ps1 -SourcePT $s -OpenRemix $o
```

The local package is written to `dist/SFM-RTX`. It contains the installer and the five integration files. Additional vendor runtime libraries may be needed depending on the chosen OpenRemix configuration. Follow upstream packaging instructions for those dependencies. Do not publish the local package without reviewing their terms and the GPL corresponding-source requirements.

## Verification

Run `./tools/test-install.ps1` to test installation and rollback against temporary files. This checks installer behavior only. For an end-to-end test, export five moving frames in SFM and inspect the images and logs. The integration was tested locally with SFM; results depend on the GPU, driver and scene.

## Credits and licenses

SourcePT by [sambow23 and contributors](https://github.com/sambow23/SourcePT) is GPL version 2. OpenRemix and its applicable contributions are Apache 2.0. See [LICENSE.md](LICENSE.md) and the license files in `licenses`. Third-party components retain their respective terms. SFM and Source engine assets are not included. This project is independent of Valve.

