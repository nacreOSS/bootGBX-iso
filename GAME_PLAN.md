# BootGBX: Game Plan

## Product shape

Build a bootable USB drive that starts a small Linux system on a compatible x86-64 PC, opens a full-screen game library, and launches mGBA. The USB drive contains the operating system, emulator, launcher, configuration, and only game files whose redistribution terms have been checked. “Plug and play” means the host can boot from USB and has a usable screen, controls, and audio; firmware settings and hardware compatibility may still require setup.

## Scope and assumptions

- First target: a bootable USB for standard x86-64 PCs, not a USB device that emulates a GBA on any arbitrary device.
- First release: one Linux image, one tested mGBA build, a simple local launcher, controller support, and a small curated set of legally redistributable games.
- Use an existing lightweight Linux distribution and its supported kernel instead of maintaining a custom kernel. Build a reproducible image from a pinned base and record the versions.
- Do not bundle BIOS files or commercial game ROMs. Keep a path for users to add their own files where permitted by local law.

## System layout

1. **Boot image:** UEFI boot, Linux kernel, init system, graphics/audio/input drivers, and a read-only base system where practical.
2. **Runtime dependencies:** Install mGBA and its runtime dependencies from the chosen distribution or build from official source. Keep source, version, build flags, and license notices in the release materials.
3. **Launcher:** Start automatically in kiosk/full-screen mode. Scan the games directory, show title and optional cover art, allow filtering and controller navigation, and launch mGBA with the selected ROM.
4. **Writable data:** Keep saves, settings, logs, and user-added games on a persistent writable partition. Avoid writing system changes to the base image during normal play.
5. **Games:** Store each game with its source URL, author, version, license or written redistribution grant, required attribution, and a checksum in a manifest.

## Milestones

### 1. Define the target and acceptance criteria

- Pick a short list of target PCs and controllers; confirm UEFI boot, graphics, audio, USB ports, and storage size.
- Define success: boot to launcher without a keyboard, select and launch a game, controls/audio work, save data persists after reboot, and shutdown is safe.
- Decide whether the product will be distributed publicly or only built for personal use; this changes the release, license, and game-rights review work.

### 2. Prove the boot and emulator path

- Build a minimal bootable image using a maintained distribution.
- Confirm automatic login/kiosk startup and mGBA launching from a controller.
- Test suspend/reboot behavior, save persistence, audio, display scaling, and graceful shutdown on the target machines.

### 3. Implement the launcher

- Build a small launcher around mGBA’s command-line launch flow or a supported integration.
- Add library scanning, metadata, controller navigation, launch/exit handling, and a settings screen for display, audio, and controls.
- Keep launcher settings and game saves on the persistent data partition.

### 4. Curate and clear the game library

- Prefer original homebrew games with explicit open-source licenses or written permission to redistribute the compiled ROM.
- Check the license for the exact ROM artifact, not just its source code or the hosting site. Preserve required credits and notices.
- Treat “freeware,” “abandonware,” and a download being publicly available as insufficient permission by themselves.
- Maintain a per-ROM rights manifest and remove any item whose redistribution permission is unclear. Have counsel review commercial distribution and jurisdiction-specific questions.

### 5. Harden and package the image

- Pin the OS and mGBA versions; automate image creation and record the build inputs.
- Include license notices and source offers/availability required by included software licenses; review mGBA’s MPL-2.0 obligations and every bundled dependency.
- Use checksums for the image and game files. Provide a recovery/reflash process and protect save data from routine image updates.

### 6. Validate and release

- Test a clean boot and game launch on each target PC/controller combination.
- Verify saves survive shutdown, reboot, and an OS update; test unplug/recovery behavior.
- Publish the compatibility list, build instructions, software versions, license notices, game attributions, and a clear method for users to add/remove games.

## Key risks and mitigations

| Risk | Mitigation |
| --- | --- |
| Host will not boot USB or lacks working graphics/input drivers | Publish tested hardware list; provide a recovery route and compatibility notes. |
| Game ROM redistribution rights are unclear | Ship only per-title cleared artifacts and keep evidence/attribution with the release. |
| Updates damage saves or settings | Separate persistent data from the base system and test updates against retained saves. |
| Launcher exits to an unusable desktop or loses controller input | Keep a supervised kiosk session and handle emulator exit/restart cleanly. |
| “Plug and play” expectations exceed what generic PCs support | State the required host setup plainly and test the supported hardware matrix. |

## First deliverable

A bootable prototype image for one known PC and one controller, containing a maintained Linux base, mGBA, the launcher, and one or more homebrew ROMs with documented redistribution permission. Demonstrate boot, select, play, save, exit, and reboot with saves intact before expanding hardware or game coverage.

## Reference checks

- The mGBA project identifies its license as MPL-2.0 and publishes its source and downloads: [mGBA repository](https://github.com/mgba-emu/mgba), [official downloads](https://mgba.io/downloads.html).
- Homebrew catalog entries can have different rights for each game and artifact, so validate each one individually: [gbadev-org games database](https://github.com/gbadev-org/games).
