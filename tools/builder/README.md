# BugsLifeBuilder

WinForms builder/launcher for local builds of *A Bug's Life* on Windows x64. Linux users can use the prebuilt `BugsLifeRecomp-0.5.2-alpha-linux-x86_64.tar.gz` archive from the release or build from source with `python3 tools/build_linux.py --disc <cue> --bios <bin>`; see the main `README.md`.

- `BugsLifeBuilder.cs` is a UI wrapper compiled with the built-in .NET Framework 4.x C# compiler. It links no game runtime, emulator or third-party binary.
- It contains no game code, lifted C, overlay shards, disc data or BIOS bytes. It guides you through selecting your own disc (`.cue` or `.chd`) and matching retail BIOS (`.bin`), then invokes the local `tools/build.ps1` / `psxrecomp` pipeline and launches the staged game.
- Disc revision detection (SLUS-01538 USA Rerelease, SCES-01489 Europe PAL, SCUS-94288 USA Original), CHD reader setup and official toolchain download/install are handled by `tools/revision_tool.py` using the repository's `psxrecomp` Python tools.
- If the portable `cmake-clang-v1` toolchain is missing, the builder offers to download the official `RetroPortingToolKit/RetroPorting-Toolchains` release pack and links to its releases page for a manual download. The builder installs into the shared toolchain cache (`%LOCALAPPDATA%\retcomm\toolchains` or `~/.local/share/retcomm/toolchains`); `tools\build.ps1` passes that location to `tools\stage_dist.ps1`, which copies `libc++.dll`, `libunwind.dll` and `libwinpthread-1.dll` into the staged folder.
- On startup the builder checks that the `psxrecomp` and `recomp-ui` submodule files are present. GitHub's **Code > Download ZIP** for `main` omits submodules, so a tree extracted that way is reported as incomplete, with instructions to use the release source archive (`bugslife-recomp-v<version>-src.zip`) or `git clone --recurse-submodules`.

## Build

```powershell
powershell -ExecutionPolicy Bypass -File tools\build_builder.ps1
```

Output is staged in the ignored `dist_builder\` folder:

```text
dist_builder\BugsLifeBuilder.exe
```

Run `dist_builder\BugsLifeBuilder.exe`, select your disc and BIOS, and click **Build & Launch**. The staged game is written to `dist\`, `dist_eur\` or `dist_usa_orig\` depending on the detected revision.

The builder is Windows-only; it calls `tools\build.ps1` and the same `tools/revision_tool.py` helpers. Linux builds use `tools/build_linux.py`, `tools/package_linux.py` and `tools/verify_linux.sh`.

Headless verification helpers (no window is opened):

```powershell
BugsLifeBuilder.exe --self-test
BugsLifeBuilder.exe --check-source
BugsLifeBuilder.exe --detect --disc C:\path\to\game.cue --bios C:\path\to\scph5501.bin
```

`--check-source` prints `source=ok` (exit 0) or `source=incomplete` with the recovery message (exit 4). `--self-test` also prints the `source=` line.
