# Changelog

## v0.5.2-alpha (2026-12-31)

Fixes the build failing during CMake configure on machines without Git installed (issue #4), such as when building from the source zip.

### Fixed

- `psxrecomp/tools/title_build_data.py` ran `git rev-parse --short=12 HEAD` without handling a missing `git` executable, so configure stopped with `FileNotFoundError: [WinError 2]`. The `psxrecomp` submodule now points at the `nekiklokan/psxrecomp` fork, branch `bugslife-no-git-build` (commit `7ce1243be4c71a6d12253916cc8e39a42ce078c5`, one change on top of upstream `62a57fd4`): the lookup catches the missing executable and uses the revision string `nogit`, the same value a source-zip extract produced when Git was installed but `.git` was absent.

### Verified

- Windows 11 fresh extract of `bugslife-recomp-v0.5.2-alpha-src.zip` with Git removed from `PATH` and no repo-local toolchain: `tools\build.ps1` built and staged `dist\` for USA Rerelease (`SLUS-01538`) and USA Original (`SCUS-94288`); the staged USA Rerelease ran the 13,000-frame capture route with exit 0, 13,001 VBlank rows, 5,173,593,999 native instructions (99.977%) and 24/24 frames plus `audio.wav` byte-identical to the v0.4.0 baseline.
- Linux archive rebuilt at v0.5.2-alpha and re-run for all three revisions from a clean extract under Xvfb + Mesa llvmpipe (same instruction counts as v0.5.1-alpha).
- `BugsLifeBuilder.exe` rebuilt; `--self-test`, `--check-source` and `--detect` pass.

### Changed

- `VERSION` is now `0.5.2-alpha`; `.recomp.json` release link and notes updated.
- `psxrecomp` submodule moved from upstream `62a57fd4c899` to `7ce1243be4c7` (fork branch `bugslife-no-git-build`); `recomp-ui` pin unchanged.

## v0.5.1-alpha (2026-12-29)

Fixes the v0.5.0-alpha source archive and Windows build/staging problems reported in issues #2 and #3. No game code, runtime or overlay changes.

### Fixed

- Source archive: `bugslife-recomp-v0.5.1-alpha-src.zip` is built by `tools/package_source.py` from every tracked file of the repository and all submodules, including the files the v0.5.0-alpha archive left out (`psxrecomp/assets`, `psxrecomp/bios`, `psxrecomp/recompiler/seeds/phase2_ghidra_seeds_SCPH*.json`, `recomp-ui/assets`). A fresh extract needs nothing else to build.
- Staging: `tools\build.ps1` passes the resolved toolchain `bin` directory to `tools\stage_dist.ps1`, and `stage_dist.ps1` looks for `libc++.dll`, `libunwind.dll` and `libwinpthread-1.dll` beside the build, in the referenced toolchain, in `PSXRECOMP_TOOLCHAIN_DIR` / `RETCOMM_TOOLCHAIN_DIR`, and in the shared toolchain cache where `BugsLifeBuilder.exe` installs it (`%LOCALAPPDATA%\retcomm\toolchains\...` or `~/.local/share/retcomm/toolchains/...`).
- Builder and `tools/revision_tool.py`: a tree without the `psxrecomp`/`recomp-ui` submodule files (for example GitHub's **Code > Download ZIP** for `main`, which omits submodules) is now reported as incomplete with the release source archive and `git clone --recurse-submodules` as the fix, instead of failing later with `No module named 'toolchain_pack'`. `revision_tool.py check-source`, `BugsLifeBuilder.exe --check-source` and the builder status label report the source state.
- `tools\build.ps1` prints the `revision_tool.py` error when toolchain resolution fails.

### Verified

- Windows fresh extract: from the new source archive with no repo-local toolchain, `python tools\revision_tool.py ensure-toolchain` downloaded and installed cmake-clang-v1 into the shared cache, `tools\build.ps1` built and staged `dist\` for USA Rerelease (`SLUS-01538`) with the MinGW DLLs, and the staged game ran the 13,000-frame capture route to title, level select and Training Level gameplay: exit 0, 13,001 VBlank rows, 5,173,593,999 native instructions (99.977%), 24 frames byte-identical to the v0.4.0 baseline.
- Linux archive rebuilt at v0.5.1-alpha and re-run for all three revisions in scripted capture mode (same instruction counts as v0.5.0-alpha).
- `BugsLifeBuilder.exe` rebuilt; `--self-test`, `--check-source` and `--detect` pass, and a GitHub `main` ZIP reports `source=incomplete` with the submodule message.

### Changed

- `VERSION` is now `0.5.1-alpha`.
- `.recomp.json`: release link and notes point at v0.5.1-alpha.

## v0.5.0-alpha (2026-12-22)

Adds native Linux x86_64 support and prebuilt Linux executables for all three disc revisions. The Windows scripts (`tools\build.ps1`, `tools\stage_dist.ps1`, `tools\build_builder.ps1`) and `BugsLifeBuilder.exe` are unchanged in behaviour.

### Added

- Linux x86_64 build and verification for USA Rerelease (`SLUS-01538`), Europe PAL (`SCES-01489`) and USA Original (`SCUS-94288`).
- `tools/build_linux.py`: detects the revision from `SYSTEM.CNF`, verifies the BIOS SHA-256, prepares the disc, builds the release executable with system GCC/CMake/Ninja through `psxrecomp/tools/title.py` and stages `dist/`, `dist_eur/` or `dist_usa_orig/` with the same layout as the Windows wrapper (`BugsLifeRecomp`, `game.toml`, `settings.toml`, `bios/`, `mods/`, `saves/`, `input.ini`, `keybinds.ini`, `README.txt`). Creates the ignored `revisions/<rev>/psxrecomp` symlink automatically. When the system Clang is older than 16 (Debian 12 ships Clang 14, which cannot compile psxrecomp's C++20 emitters) it runs the build with GCC instead.
- `tools/package_linux.py`: builds all three revisions and writes `BugsLifeRecomp-<version>-linux-x86_64.tar.gz` with `usa-rerelease/`, `eur-pal/` and `usa-original/` folders, each containing the ELF executable, `run.sh`, configs, `mods/`, empty `saves/`, bundled OpenBIOS files and `README.txt`, plus top-level `START_HERE.txt`, `README.md` and `LICENSE`. No retail BIOS, disc image or generated C is packed.
- `tools/verify_linux.sh` and `tools/linux/input/`: scripted capture route (title -> Flik's Journey level select -> Training Level gameplay with D-pad movement) used to verify the Linux builds under Xvfb + Mesa llvmpipe software OpenGL.
- Release archive ships prebuilt Linux executables. Windows releases still ship `BugsLifeBuilder.exe` (builds from your own disc and BIOS) and the source zip; the repository still contains no compiled binaries, game data or BIOS files.

### Verified in this release

- Linux: all three revisions built from source on Debian 12 (GCC 12.2.0, CMake 3.25.1, Ninja 1.11.1, static SDL 3.4.10, glibc 2.36) boot to the title screen, play the FMVs, reach "Flik's Journey" level select and Training Level gameplay with D-pad movement and non-silent audio in scripted capture mode under Xvfb + Mesa llvmpipe: 5,173,593,999 / 6,222,002,697 / 5,166,692,675 native instructions (99.977% / 99.982% / 99.977%) for USA Rerelease / Europe PAL / USA Original, 13,001 VBlank rows each, exit code 0. Title-to-gameplay frames match the Windows capture baselines within rasterization rounding (max mean absolute difference 0.088/255); USA Rerelease audio is byte-identical to Windows. Hardware GPU rendering, interactive play, Level 1 and Memory Card save/load were not exercised on Linux.
- Windows: `BugsLifeBuilder.exe` rebuilt and self-tested (detects all three revisions); `tools\build.ps1` clean-built the USA Rerelease release executable (30,460,416 B, SHA-256 `5519a378d4b10243be7b2957b0e72aa77360c370e4207ed7d6143f10838d4aed`); a 13,000-frame capture run from the staged `dist\` produced 24 frames identical to the v0.4.0 baseline frames and a byte-identical audio WAV.

### Changed

- `VERSION` is now `0.5.0-alpha`.
- `README.md` documents Windows and Linux, the prebuilt Linux archive, Linux source builds, requirements, verified scope and caveats; the previous statement that releases contain no compiled binaries is replaced by the exact release contents.
- `tools/runtime-README.txt` and `revisions/*/runtime-README.txt` describe both platforms and the per-revision verified scope.
- `.recomp.json`: `targets` is `["Windows", "Linux"]`, tag `linux`, release link and notes updated.
