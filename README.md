# NvAppTweaker
<img width="100" height="100" alt="89e0bdf0-4962-4d14-b92d-0d32b40a09ec" src="https://github.com/user-attachments/assets/aa3d7081-5ddc-4c2f-b1a9-a484568d3235" />

<img width="411" height="363" alt="Screenshot 2026-12-29 030953" src="https://github.com/user-attachments/assets/4ea6547e-094b-4e24-9259-bc823bd47e41" />

A standalone Windows tool (currently packaged as an `.exe` built from a PowerShell 7 WPF GUI script) that applies modular, marker-based CSS and JavaScript tweaks to local NVIDIA App web assets (`styles*.css` and `main*.js`)—covering UI cleanup as well as display and telemetry fixes.

## Releases & Usage
### Option A: Standalone `.exe` (Releases)
1. Download the latest `NvAppTweaker.exe` from the **Releases** page (currently a `.ps1`-to-`.exe` build with an embedded icon).
2. Run `NvAppTweaker.exe` (confirm UAC if prompted).
3. Select the options you want and click **Apply Selection** (or use **Clean All UI Markers**, **Restore Backup**, or **Inspect Status**).

### Option B: Script Mode (Source)
1. Place `NvAppTweaker.ps1` (and your launcher if used) in a folder with PowerShell 7 (`pwsh`) available.
2. Run the script and apply your desired tweaks in the GUI.

## Features
- **Independent UI & Fix Toggles**
  - **Hide Promotions (`/* NVTR-UI-PROMO */`):** Hides `nv-hig-marquee` banners while preserving a fallback banner layout inside `nv-app-driver` and keeping Redeem cards intact.
  - **Hide Sign In (`/* NVTR-UI-SIGNIN */`):** Hides `nv-app-bar .user-info`.
  - **Hide Redeem Tab (`/* NVTR-UI-REDEEM */`):** Targets the sidebar Redeem item via icon/SVG selectors (`#rewards` / `data-mat-icon-name="rewards"`) instead of fragile `:nth-child` indices.
  - **Fix: GPU Power Wattage Decimals (`/* NVTR-ROUND */`):** Injects a `MutationObserver` snippet into `main*.js` to round long decimal numbers (e.g., under *System → Performance*) to 3 decimal places.
  - **Fix: Show G-SYNC Watermark (`/* NVTR-GSYNC */`):** Injects a cosmetic SVG badge under *System → Display* whenever G-SYNC is active (including HDMI) and removes legacy `gsync-deko.js` remnants.
- **Modular Block Management:** Adds, replaces, or removes individual marker blocks cleanly (`Apply Selection`, `Clean All UI Markers`) and cleans up legacy `/* NVTR-UI */` blocks.
- **Automatic Backups & Restore:** Saves initial `.bak` copies under `%LocalAppData%\NvidiaAppAdBlocker\backups` before modifying files, with one-click `Restore Backup` and live `Inspect Status` logging.
- **Auto-Elevation:** Relaunches with administrator privileges (`runas`) when needed so it can write to `C:\Program Files\NVIDIA Corporation\NVIDIA App\www`.

## Requirements
- Windows with WPF assemblies (`PresentationFramework`, `PresentationCore`, `WindowsBase`)—and **PowerShell 7 (`pwsh`)** if running from source.
- Administrator rights (prompted via UAC if not already elevated).
- NVIDIA App installed at `C:\Program Files\NVIDIA Corporation\NVIDIA App\www`.

## Notes & Caveats
- The G-SYNC badge is purely cosmetic and does not represent an official NVIDIA certification or change G-SYNC behavior.
- Close running NVIDIA App / container processes before patching or testing for clean results.
- Modifying files under `Program Files` can be overwritten by NVIDIA App updates; re-run **Inspect Status** and reapply if hashes change.
- Store-packaged `pwsh.exe` builds may still display a console window alongside the WPF GUI during elevation.
