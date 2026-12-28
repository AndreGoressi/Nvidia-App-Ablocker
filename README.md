# NVIDIA App AdBlocker
<img width="333" height="333" alt="NvAdBlock" src="https://github.com/user-attachments/assets/c33d55d3-a283-466d-b4f5-378bfac2c85c" />
<img width="411" height="333" alt="Screenshot 2026-12-28 220112" src="https://github.com/user-attachments/assets/e8847d87-382a-4513-9b2c-4c5e4ee9af76" />

A standalone PowerShell 7 WPF GUI tool for Windows that applies modular, marker-based CSS and JavaScript tweaks to the local NVIDIA App web assets (`styles*.css` and `main*.js`) to hide promotions, account/sign-in UI, or the sidebar Redeem tab independently—without leaving behind conflicting patches.


## Usage
1. Download both `NvidiaAppAdBlocker.cmd` and `NvidiaAppAdBlocker.ps1` and place them together in the **same folder** (any location works, e.g., `Downloads` or `Desktop`).

2. Run `NvidiaAppAdBlocker.cmd` (it verifies that `NvidiaAppAdBlocker.ps1` is next to it and launches PowerShell 7).

3. Select the options you want in the GUI and click **Apply Selection** (or use **Clean All UI Markers**, **Restore Backup**, or **Inspect Status**).



## Features
- **Independent UI Toggles**

  - **Hide Promotions (`/* NVTR-UI-PROMO */`):** Hides `nv-hig-marquee` banners while preserving a fallback banner layout inside `nv-app-driver` and keeping Redeem cards intact.

  - **Hide Sign In (`/* NVTR-UI-SIGNIN */`):** Hides `nv-app-bar .user-info`.

  - **Hide Redeem Tab (`/* NVTR-UI-REDEEM */`):** Targets the sidebar Redeem item via icon/SVG selectors (`#rewards` / `data-mat-icon-name="rewards"`) instead of fragile `:nth-child` indices.

  - **Round Decimals (`/* NVTR-ROUND */`):** Injects a `MutationObserver` snippet into `main*.js` to round long decimal numbers to 3 decimal places.

- **Modular Block Management:** Adds, replaces, or removes individual marker blocks cleanly (`Apply Selection`, `Clean All UI Markers`) and cleans up legacy `/* NVTR-UI */` blocks.

- **Automatic Backups & Restore:** Saves initial `.bak` copies under `%LocalAppData%\NvidiaAppAdBlocker\backups` before modifying files, with one-click `Restore Backup` and live `Inspect Status` logging.

- **Auto-Elevation:** Relaunches with administrator privileges (`runas`) when needed so it can write to `C:\Program Files\NVIDIA Corporation\NVIDIA App\www`.



## Requirements
- Windows with **PowerShell 7 (`pwsh`)** and WPF assemblies (`PresentationFramework`, `PresentationCore`, `WindowsBase`).

- Administrator rights (prompted via UAC if not already elevated).

- NVIDIA App installed at `C:\Program Files\NVIDIA Corporation\NVIDIA App\www`.



## Notes & Caveats
- Close running NVIDIA App / container processes before patching or testing for clean results.

- Modifying files under `Program Files` can be overwritten by NVIDIA App updates; re-run `Inspect Status` and reapply if hashes change.

- Store-packaged `pwsh.exe` builds may still display a console window alongside the WPF GUI during elevation.
