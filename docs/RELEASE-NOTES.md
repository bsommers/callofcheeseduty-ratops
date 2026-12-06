# KÄSEKRIEG: RAT OPS 0.2.0 release notes (2026-12-03)

Photoreal third-person rat-versus-rat shooter (Godot 4.7, Forward+). Unsigned, unnotarised builds.

## What's new in 0.2.0
- **Look-dev pass 2**: rebalanced per-level lighting (`e1m1`–`e1m6`), hero tabby fur and `HeroRimLight` readability, ceiling-height transition fascias (sealing floating ceiling voids in `e1m3`/`e1m6`), metallic door jambs and PBR `Things` remapping, GLB models for all 16 pickup types plus new props (`alarm_light`, `puddle_milk`, `fish_bones`, `plant`), molten fondue shader (`fondue_molten`), wet stone puddle fix, and 24-view look-dev shot harness (`tools/look_shots.mjs`).
- **Portable launcher**: `./play.sh` with automatic cold-clone asset import.
- **Gameplay & packaging fixes**: fixed export filter so all model PNG textures ship in exported PCKs; fixed `e1m3`/`e1m6` QA bot stalls, unified animation loop flags, and art polish leftovers (`e1m6` glow, paws/knees, panzer arm, sewer fur).
- **Verification**: 90/90 headless logic/integration tests passing (`tools/run_tests.sh`), 6/6 levels cleared in headless QA (`tools/qa.sh all --god`), Linux tarball headless launch, macOS Metal launch (`bill@bigmac.local`, Apple M4 Pro), and Windows 11 live GUI (install, menu, `e1m1` on D3D12, uninstall) verified.

## What is in the game
- 6 levels (e1m1 to e1m6), 4 difficulty skills (0 Kitten to 3), keys and locked doors, secrets (pushwalls), treasure, exit switch.
- Hero cat (Major Marmalade) with over-the-shoulder camera (shoulder swap), 5 weapon slots plus claws, reload, aim, sprint, crouch, jump.
- Enemy rats with patrol, cover and perception AI, boss with stun; techno-metal music layers, character voices, HUD, menus, minimap/map.

## Controls (defaults)
| Action | Keyboard / mouse | Pad |
|---|---|---|
| Move | WASD or arrows | left stick |
| Look | mouse | right stick |
| Fire / Aim | LMB / RMB | triggers |
| Reload / Use | R / E | face buttons |
| Jump / Crouch / Sprint | Space / C or Ctrl / Shift | buttons |
| Weapons | 1-5, mouse wheel | bumpers |
| Swap shoulder | Q | stick click |
| Map | M or Tab | |
| Pause | Esc or P | Start |

## Requirements
- Linux x86_64: Vulkan 1.2 GPU and driver (Mesa RADV/ANV or NVIDIA), glibc 2.31+, about 1 GB disk, 4 GB RAM.
- Windows 10/11 x64: Vulkan or D3D12 capable GPU, about 1 GB disk, 4 GB RAM.
- macOS 12+ (universal; tested on Apple M4 Pro, Metal 4.0): about 1 GB disk, 8 GB RAM recommended.

## Install and open (unsigned)
- Linux: `tar xzf kasekrieg-ratops-0.2.0-linux-x86_64.tar.gz` and run the launcher inside; or `sudo dpkg -i kasekrieg-ratops_0.2.0_amd64.deb`; or `sh kasekrieg-ratops-0.2.0-linux-x86_64-install.sh`.
- Windows: unzip `KasekriegRatOps-windows-x64-setup.zip`, run `install.cmd` (per user, no admin; `install.ps1 -AllUsers` for Program Files). SmartScreen warns: More info > Run anyway. Uninstall via Apps & Features or `uninstall.ps1`; saves in %APPDATA%\Godot are kept.
- macOS: open the dmg and copy the app to Applications (do not run from the dmg). Then either `xattr -dr com.apple.quarantine "/Applications/KÄSEKRIEG- RAT OPS.app"`, or right-click > Open > Open, or on macOS 15+ open once, then System Settings > Privacy & Security > Open Anyway.
- Verify downloads with `sha256sum -c SHA256SUMS` (`shasum -a 256 -c` on macOS).

## Known issues
- Windows: live GUI verified on a Windows 11 VM via D3D12 WARP fallback (no audio device in VM -> dummy driver); the exe still uses the default Godot icon, and `uninstall.ps1` leaves its folder if the launching session ends within 3 s (delete the folder by hand).
- macOS: Metal 4.0 boot and `main.tscn` load verified on Apple M4 Pro, without a GUI screenshot (`ssh` has no display grant). `codesign --verify --deep --strict` reports a sealed-resource problem (non-ASCII app name, large PCK in Resources); the app still launches.
- Balance: higher skill tiers remain challenging; the headless QA bot clears all 6 levels in god mode (`tools/qa.sh all --god`), while higher difficulty tuning is ongoing.
- Textures are trimmed/compressed to cut package size (about 209–252 MB per OS); expect lower texture fidelity than the source assets.
