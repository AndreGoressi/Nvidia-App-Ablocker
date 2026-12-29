#Requires -Version 7.0
[CmdletBinding()]
param()

$ErrorActionPreference = "Stop"

# --- Auto-Elevation to Administrator ---
$currentPrincipal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $currentPrincipal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = (Get-Process -Id $PID).Path
    $psi.Arguments = "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`""
    $psi.Verb = "runas"
    $psi.UseShellExecute = $true
    [System.Diagnostics.Process]::Start($psi) | Out-Null
    exit
}

Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase

# --- Constants & Markers ---
$AppWwwDir   = "C:\Program Files\NVIDIA Corporation\NVIDIA App\www"
$BackupRoot  = Join-Path $env:LOCALAPPDATA "NvAppTweaker\backups"
New-Item -ItemType Directory -Path $BackupRoot -Force | Out-Null

$PromoMarker      = "/* NVTR-UI-PROMO */"
$SignInMarker     = "/* NVTR-UI-SIGNIN */"
$RedeemMarker     = "/* NVTR-UI-REDEEM */"
$RedeemLiteMarker = "/* NVTR-UI-REDEEM-LITE */"
$RoundMarker      = "/* NVTR-ROUND */"
$GsyncMarker      = "/* NVTR-GSYNC */"

$PromoRules = @'
nv-hig-marquee { display: none !important; }
nv-app-driver nv-hig-marquee {
  display: block !important; position: relative !important; overflow: hidden !important;
}
nv-app-driver nv-hig-marquee::after {
  content: ""; position: absolute; top: 0; bottom: 0; right: 0; left: 34.6%; z-index: 10;
  background: #000 url("assets/img/grd_marquee_fallback.webp") center / contain no-repeat;
}
'@

$SignInRules = @'
nv-app-bar .user-info { display: none !important; }
'@

# Without :nth-child(5); uses Angular/HIG symbol hooks (if present)
$RedeemRules = @'
nv-hig-sidebar .page-nav-layout > .hig-sidebar-item:has(mat-icon[data-mat-icon-name="rewards"]),
nv-hig-sidebar .page-nav-layout > .hig-sidebar-item:has(svg use[href="#rewards"]),
nv-hig-sidebar .page-nav-layout > .hig-sidebar-item:has(svg use[*|href="#rewards"]) {
  display: none !important;
}
'@

# Lite mode: keeps the Redeem sidebar item and coupon input, hides available reward/promo cards
$RedeemLiteRules = @'
nv-app-redeem .rewards-grid,
nv-app-redeem .reward-cards,
nv-app-redeem .available-rewards,
nv-app-redeem nv-hig-card,
nv-app-rewards .rewards-grid,
nv-app-rewards nv-hig-card {
  display: none !important;
}
'@

$RoundScript = @'
;(() => {
  const re = /\d+\.\d{5,}/g;
  const fix = n => {
    if (n.nodeName === 'SCRIPT' || n.nodeName === 'STYLE') return;
    if (n.nodeType !== 3) return n.childNodes.forEach(fix);
    const neu = n.nodeValue.replace(re, m => String(+Number(m).toFixed(3)));
    if (neu !== n.nodeValue) n.nodeValue = neu;
  };
  new MutationObserver(list => list.forEach(m =>
    m.type === 'characterData' ? fix(m.target) : m.addedNodes.forEach(fix)
  )).observe(document.documentElement, { subtree: true, childList: true, characterData: true });
  fix(document.documentElement);
})();
'@

# Cosmetic only: not an NVIDIA certification, G-SYNC itself is unchanged.
# Renders badge_G-Sync.svg as a viewport-positioned overlay tracked via getBoundingClientRect()
# with translate3d() so Angular/HIG SVG rebuilds during maximize/resize never remove or mis-scale it.
$GsyncScript = @'
;(() => {
  let an = false, rafId = 0, svgMarkup = null, loadingSvg = false;
  let observedTarget = null, resizeObserver = null;

  const parseRgb = str => {
    const m = str && str.match(/rgba?\(([^)]+)\)/i);
    if (!m) return null;
    const p = m[1].split(',').map(v => parseFloat(v.trim()));
    if (p.length < 3 || p.some(Number.isNaN)) return null;
    const a = p.length >= 4 && !Number.isNaN(p[3]) ? p[3] : 1;
    return { r: p[0], g: p[1], b: p[2], a };
  };

  const istDunkel = el => {
    for (let cur = el; cur; cur = cur.parentElement) {
      const c = parseRgb(getComputedStyle(cur).backgroundColor);
      if (c && c.a > 0.2) {
        const lum = 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b;
        return lum < 128;
      }
    }
    const themeAttr = (document.documentElement.getAttribute('data-theme') || document.body?.getAttribute('data-theme') || '').toLowerCase();
    if (themeAttr.includes('light')) return false;
    if (themeAttr.includes('dark')) return true;
    return !(window.matchMedia && window.matchMedia('(prefers-color-scheme: light)').matches);
  };

  const ensureSvg = () => {
    if (svgMarkup || loadingSvg) return;
    loadingSvg = true;
    fetch('assets/img/badge_G-Sync.svg')
      .then(r => r.ok ? r.text() : Promise.reject())
      .then(txt => {
        const doc = new DOMParser().parseFromString(txt, 'image/svg+xml');
        const svg = doc.querySelector('svg');
        const paths = [...doc.querySelectorAll('path')];
        if (!svg || !paths.length) return;
        const vb = (svg.getAttribute('viewBox') || '0 0 50 19').split(/[\s,]+/).map(Number);
        svgMarkup = {
          w: vb[2] || 50,
          h: vb[3] || 19,
          items: paths.map((p, i) => ({
            d: p.getAttribute('d') || '',
            fixedFill: i === 0 ? (p.getAttribute('fill') || '#76B900') : null
          }))
        };
        planen();
      })
      .catch(() => {})
      .finally(() => { loadingSvg = false; });
  };

  const getOverlay = () => {
    let el = document.getElementById('gsync-deko-overlay');
    if (!el) {
      el = document.createElement('div');
      el.id = 'gsync-deko-overlay';
      el.style.cssText = 'position:fixed;left:0;top:0;pointer-events:none;z-index:50;display:none;line-height:0;will-change:transform;';
      document.body.appendChild(el);
    }
    return el;
  };

  const hideOverlay = () => {
    const el = document.getElementById('gsync-deko-overlay');
    if (el) el.style.display = 'none';
  };

  const findAnchor = () => {
    const canvas = document.querySelector('.display-canvas');
    if (!canvas) return null;
    const target = canvas.querySelector('.display-group') || canvas.querySelector('svg') || canvas;
    return { canvas, target };
  };

  const getScrollClipRect = el => {
    let left = 0, top = 0, right = window.innerWidth, bottom = window.innerHeight;
    for (let cur = el?.parentElement; cur && cur !== document.body; cur = cur.parentElement) {
      const cs = getComputedStyle(cur);
      const clipsY = cs.overflowY === 'auto' || cs.overflowY === 'scroll' || cs.overflowY === 'clip';
      const clipsX = cs.overflowX === 'auto' || cs.overflowX === 'scroll' || cs.overflowX === 'clip';
      if (clipsX || clipsY) {
        const r = cur.getBoundingClientRect();
        if (clipsX) { left = Math.max(left, r.left); right = Math.min(right, r.right); }
        if (clipsY) { top = Math.max(top, r.top); bottom = Math.min(bottom, r.bottom); }
      }
    }
    return { left, top, right, bottom };
  };

  const bindResizeObserver = el => {
    if (el === observedTarget) return;
    observedTarget = el;
    if (resizeObserver) resizeObserver.disconnect();
    if (window.ResizeObserver && el) {
      resizeObserver = new ResizeObserver(planen);
      resizeObserver.observe(el);
    }
  };

  const malen = () => {
    rafId = 0;
    const found = findAnchor();
    if (!found) {
      hideOverlay();
      return;
    }

    const { canvas, target } = found;
    bindResizeObserver(canvas);

    const page = canvas.closest('nv-app-displays-page') || document.body;
    const text = (page && page.textContent) || '';
    if (/G-SYNC:\s*(Ein|On)/i.test(text)) an = true;
    if (/G-SYNC:\s*(Aus|Off)/i.test(text)) an = false;

    if (!an || canvas.querySelector('image[href*="badge_G-Sync"]')) {
      hideOverlay();
      return;
    }

    const rect = target.getBoundingClientRect();
    const clip = getScrollClipRect(canvas);
    if (
      rect.width < 10 || rect.height < 10 ||
      rect.bottom <= clip.top || rect.top >= clip.bottom ||
      rect.right <= clip.left || rect.left >= clip.right
    ) {
      hideOverlay();
      return;
    }

    ensureSvg();
    if (!svgMarkup) return;

    const dark = istDunkel(canvas);
    const textColor = dark ? '#EAEAEA' : '#141414';
    const overlay = getOverlay();

    let svg = overlay.querySelector('svg');
    if (!svg) {
      svg = document.createElementNS('http://www.w3.org/2000/svg', 'svg');
      svg.setAttribute('viewBox', `0 0 ${svgMarkup.w} ${svgMarkup.h}`);
      svg.setAttribute('preserveAspectRatio', 'xMinYMin meet');
      svg.style.display = 'block';
      svg.style.width = '100%';
      svg.style.height = '100%';
      svgMarkup.items.forEach(item => {
        const path = document.createElementNS('http://www.w3.org/2000/svg', 'path');
        path.setAttribute('d', item.d);
        path.setAttribute('fill', item.fixedFill || textColor);
        svg.appendChild(path);
      });
      overlay.appendChild(svg);
    } else {
      [...svg.querySelectorAll('path')].forEach((path, idx) => {
        const meta = svgMarkup.items[idx];
        path.setAttribute('fill', meta?.fixedFill || textColor);
      });
    }

    const basis = (rect.width + rect.height) * 0.5;
    const targetH = Math.round(basis * 0.11);
    const targetW = Math.round(targetH * (svgMarkup.w / svgMarkup.h));
    const padX = Math.round(rect.width * 0.035);
    const padY = Math.round(rect.height * 0.055);

    overlay.style.width = `${targetW}px`;
    overlay.style.height = `${targetH}px`;
    overlay.style.transform = `translate3d(${Math.round(rect.left + padX)}px, ${Math.round(rect.top + padY)}px, 0)`;
    overlay.style.display = 'block';
  };

  const planen = () => {
    if (rafId) return;
    rafId = requestAnimationFrame(malen);
  };

  new MutationObserver(planen).observe(document.documentElement,
    { subtree: true, childList: true, characterData: true, attributes: true, attributeFilter: ['class', 'data-theme', 'style'] });
  window.matchMedia?.('(prefers-color-scheme: light)').addEventListener?.('change', planen);
  window.addEventListener('resize', planen, { passive: true });
  document.addEventListener('scroll', planen, { capture: true, passive: true });
  planen();
})();
'@

# Removes the earlier hand-installed version (gsync-deko.js + script tag in index.html)
function Remove-OldGsyncDeko {
    $index = Join-Path $AppWwwDir "index.html"
    $old = Join-Path $AppWwwDir "gsync-deko.js"
    if (Test-Path -LiteralPath $index) {
        $html = [System.IO.File]::ReadAllText($index)
        $tag = '<script src="gsync-deko.js"></script>'
        if ($html.Contains($tag)) { Write-Utf8NoBom -Path $index -Content $html.Replace($tag, '') }
    }
    if (Test-Path -LiteralPath $old) { Remove-Item -LiteralPath $old -Force }
}

# --- Helper Functions ---
function Get-LatestCssFile {
    if (-not (Test-Path -LiteralPath $AppWwwDir)) {
        throw "NVIDIA App www folder not found: $AppWwwDir"
    }
    $file = Get-ChildItem -LiteralPath $AppWwwDir -Filter "styles*.css" |
        Sort-Object LastWriteTime -Descending |
        Select-Object -First 1
    if (-not $file) { throw "No styles*.css found." }
    return $file
}

function Get-LatestMainJsFile {
    if (-not (Test-Path -LiteralPath $AppWwwDir)) { return $null }
    return Get-ChildItem -LiteralPath $AppWwwDir -Filter "main*.js" |
        Sort-Object LastWriteTime -Descending |
        Select-Object -First 1
}

function Ensure-Backup([System.IO.FileInfo]$File) {
    $bak = Join-Path $BackupRoot ("{0}.bak" -f $File.Name)
    if (-not (Test-Path -LiteralPath $bak)) {
        Copy-Item -LiteralPath $File.FullName -Destination $bak -Force
    }
    return $bak
}

function Remove-MarkedBlock([string]$Text, [string]$Marker) {
    $esc = [regex]::Escape($Marker)
    $pattern = "(?ms)\r?\n?$esc\r?\n.*?(?=(?:\r?\n/\* NVTR-|\z))"
    $out = [regex]::Replace($Text, $pattern, '')
    $out = [regex]::Replace($out, '(?s)\r?\n?/\* NVTR-UI \*/.*$', '')
    return $out
}

function Set-MarkedBlock([string]$Text, [string]$Marker, [string]$Body, [bool]$Enabled) {
    $clean = Remove-MarkedBlock -Text $Text -Marker $Marker
    if (-not $Enabled) { return $clean }
    $clean = $clean.TrimEnd("`r", "`n")
    return "$clean`n$Marker`n$Body`n"
}

function Get-RunningAppStatus {
    $procs = Get-Process -ErrorAction SilentlyContinue | Where-Object {
        $_.ProcessName -match 'NVIDIA App|nvcontainer'
    }
    return [bool]($procs -and $procs.Count -gt 0)
}

function Write-Utf8NoBom([string]$Path, [string]$Content) {
    $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
    [System.IO.File]::WriteAllText($Path, $Content, $utf8NoBom)
}

# --- XAML GUI ---
[xml]$xaml = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="NvAppTweaker" Width="560" Height="530"
        WindowStartupLocation="CenterScreen" Background="#141414" Foreground="#EAEAEA"
        ResizeMode="CanResizeWithGrip">
    <Window.Resources>
        <Style TargetType="CheckBox">
            <Setter Property="Foreground" Value="#EAEAEA"/>
            <Setter Property="FontSize" Value="14"/>
            <Setter Property="Margin" Value="0,6,0,6"/>
        </Style>
        <Style TargetType="Button">
            <Setter Property="Background" Value="#262626"/>
            <Setter Property="Foreground" Value="#FFFFFF"/>
            <Setter Property="BorderBrush" Value="#444444"/>
            <Setter Property="BorderThickness" Value="1"/>
            <Setter Property="Padding" Value="12,7"/>
            <Setter Property="Margin" Value="0,0,8,0"/>
            <Setter Property="Cursor" Value="Hand"/>
        </Style>
    </Window.Resources>
    <Grid Margin="16">
        <Grid.RowDefinitions>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="*"/>
            <RowDefinition Height="Auto"/>
        </Grid.RowDefinitions>

        <StackPanel Grid.Row="0" Margin="0,0,0,10">
            <TextBlock Text="NvAppTweaker" FontSize="20" FontWeight="Bold" Foreground="#76B900"/>
            <TextBlock x:Name="TxtFileInfo" FontSize="12" Foreground="#A0A0A0" Margin="0,2,0,0"/>
        </StackPanel>

        <Border Grid.Row="1" Background="#1E1E1E" BorderBrush="#333333" BorderThickness="1" CornerRadius="6" Padding="12" Margin="0,0,0,10">
            <StackPanel>
                <CheckBox x:Name="ChkPromo" Content="Hide Promotions (Banner &amp; Marquee, keeps Redeem Tab)"/>
                <CheckBox x:Name="ChkSignIn" Content="Hide Sign In (Account / User area at top right)"/>
                <CheckBox x:Name="ChkRedeem" Content="Hide Redeem Tab (Redeem entry in sidebar)"/>
                <CheckBox x:Name="ChkRedeemLite" Content="Hide Redeem Lite (Keep tab &amp; coupon input, hide promo cards)"/>
                <CheckBox x:Name="ChkRound" Content="Fix: GPU Power Wattage Decimals (System → Performance)"/>
                <CheckBox x:Name="ChkGsync" Content="Fix: Show G-SYNC Watermark (System → Display)&#10;Appears whenever G-SYNC is on, also with HDMI"/>
            </StackPanel>
        </Border>

        <WrapPanel Grid.Row="2" Margin="0,0,0,10">
            <Button x:Name="BtnApply" Content="Apply Selection" Background="#2E5A14" BorderBrush="#76B900"/>
            <Button x:Name="BtnCleanUi" Content="Clean All UI Markers"/>
            <Button x:Name="BtnRestore" Content="Restore Backup"/>
            <Button x:Name="BtnRefresh" Content="Inspect Status"/>
        </WrapPanel>

        <TextBox Grid.Row="3" x:Name="TxtLog" IsReadOnly="True" TextWrapping="Wrap"
                 VerticalScrollBarVisibility="Auto" Background="#0D0D0D" Foreground="#C8E6C9"
                 BorderBrush="#333333" FontFamily="Consolas" FontSize="12" Padding="8"/>

        <TextBlock Grid.Row="4" x:Name="TxtWarn" Foreground="#FFB74D" FontSize="12" Margin="0,8,0,0" TextWrapping="Wrap"/>
    </Grid>
</Window>
"@

$reader = New-Object System.Xml.XmlNodeReader $xaml
$window = [Windows.Markup.XamlReader]::Load($reader)

$txtFileInfo   = $window.FindName("TxtFileInfo")
$chkPromo      = $window.FindName("ChkPromo")
$chkSignIn     = $window.FindName("ChkSignIn")
$chkRedeem     = $window.FindName("ChkRedeem")
$chkRedeemLite = $window.FindName("ChkRedeemLite")
$chkRound      = $window.FindName("ChkRound")
$chkGsync      = $window.FindName("ChkGsync")
$btnApply      = $window.FindName("BtnApply")
$btnCleanUi    = $window.FindName("BtnCleanUi")
$btnRestore    = $window.FindName("BtnRestore")
$btnRefresh    = $window.FindName("BtnRefresh")
$txtLog        = $window.FindName("TxtLog")
$txtWarn       = $window.FindName("TxtWarn")

function Append-Log([string]$Msg) {
    $ts = (Get-Date).ToString("HH:mm:ss")
    $txtLog.AppendText("[$ts] $Msg`r`n")
    $txtLog.ScrollToEnd()
}

function Refresh-Status {
    try {
        $css = Get-LatestCssFile
        $cssText = [System.IO.File]::ReadAllText($css.FullName, [System.Text.Encoding]::UTF8)

        $chkPromo.IsChecked      = $cssText.Contains($PromoMarker)
        $chkSignIn.IsChecked     = $cssText.Contains($SignInMarker)
        $chkRedeem.IsChecked     = $cssText.Contains($RedeemMarker)
        $chkRedeemLite.IsChecked = $cssText.Contains($RedeemLiteMarker)

        $js = Get-LatestMainJsFile
        if ($js) {
            $jsText = [System.IO.File]::ReadAllText($js.FullName, [System.Text.Encoding]::UTF8)
            $chkRound.IsChecked = $jsText.Contains($RoundMarker)
            $chkGsync.IsChecked = $jsText.Contains($GsyncMarker)
            $txtFileInfo.Text = "CSS: $($css.Name) | JS: $($js.Name)"
        } else {
            $chkRound.IsChecked = $false
            $chkGsync.IsChecked = $false
            $txtFileInfo.Text = "CSS: $($css.Name) | JS: not found"
        }

        if (Get-RunningAppStatus) {
            $txtWarn.Text = "Note: NVIDIA App / container is still running. For clean tests, close and restart it first."
        } else {
            $txtWarn.Text = ""
        }

        $legacyCount = ([regex]::Matches($cssText, '/\* NVTR-UI \*/')).Count
        Append-Log "Status read: PROMO=$($chkPromo.IsChecked), SIGNIN=$($chkSignIn.IsChecked), REDEEM=$($chkRedeem.IsChecked), REDEEM_LITE=$($chkRedeemLite.IsChecked), ROUND=$($chkRound.IsChecked), GSYNC=$($chkGsync.IsChecked), LEGACY_NVTR_UI=$legacyCount"
    } catch {
        Append-Log "ERROR: $($_.Exception.Message)"
    }
}

$btnRefresh.Add_Click({ Refresh-Status })

$btnApply.Add_Click({
    try {
        $css = Get-LatestCssFile
        $bakCss = Ensure-Backup $css
        $cssText = [System.IO.File]::ReadAllText($css.FullName, [System.Text.Encoding]::UTF8)

        $wantPromo      = [bool]$chkPromo.IsChecked
        $wantSignIn     = [bool]$chkSignIn.IsChecked
        $wantRedeem     = [bool]$chkRedeem.IsChecked
        $wantRedeemLite = [bool]$chkRedeemLite.IsChecked
        $wantRound      = [bool]$chkRound.IsChecked
        $wantGsync      = [bool]$chkGsync.IsChecked

        $cssText = Set-MarkedBlock -Text $cssText -Marker $PromoMarker      -Body $PromoRules      -Enabled $wantPromo
        $cssText = Set-MarkedBlock -Text $cssText -Marker $SignInMarker     -Body $SignInRules     -Enabled $wantSignIn
        $cssText = Set-MarkedBlock -Text $cssText -Marker $RedeemMarker     -Body $RedeemRules     -Enabled $wantRedeem
        $cssText = Set-MarkedBlock -Text $cssText -Marker $RedeemLiteMarker -Body $RedeemLiteRules -Enabled $wantRedeemLite

        Write-Utf8NoBom -Path $css.FullName -Content $cssText
        Append-Log "CSS updated ($($css.Name)) | Backup: $bakCss"

        $js = Get-LatestMainJsFile
        if ($js) {
            $bakJs = Ensure-Backup $js
            $jsText = [System.IO.File]::ReadAllText($js.FullName, [System.Text.Encoding]::UTF8)
            $jsText = Set-MarkedBlock -Text $jsText -Marker $RoundMarker -Body $RoundScript -Enabled $wantRound
            $jsText = Set-MarkedBlock -Text $jsText -Marker $GsyncMarker -Body $GsyncScript -Enabled $wantGsync
            Write-Utf8NoBom -Path $js.FullName -Content $jsText
            Remove-OldGsyncDeko
            Append-Log "JS updated ($($js.Name)) | Backup: $bakJs"
        }

        Refresh-Status
    } catch {
        Append-Log "ERROR while applying: $($_.Exception.Message)"
    }
})

$btnCleanUi.Add_Click({
    try {
        $css = Get-LatestCssFile
        Ensure-Backup $css | Out-Null
        $cssText = [System.IO.File]::ReadAllText($css.FullName, [System.Text.Encoding]::UTF8)
        $cssText = Remove-MarkedBlock -Text $cssText -Marker $PromoMarker
        $cssText = Remove-MarkedBlock -Text $cssText -Marker $SignInMarker
        $cssText = Remove-MarkedBlock -Text $cssText -Marker $RedeemMarker
        $cssText = Remove-MarkedBlock -Text $cssText -Marker $RedeemLiteMarker
        Write-Utf8NoBom -Path $css.FullName -Content $cssText
        $js = Get-LatestMainJsFile
        if ($js) {
            Ensure-Backup $js | Out-Null
            $jsText = [System.IO.File]::ReadAllText($js.FullName, [System.Text.Encoding]::UTF8)
            $jsText = Remove-MarkedBlock -Text $jsText -Marker $GsyncMarker
            Write-Utf8NoBom -Path $js.FullName -Content $jsText
        }
        Remove-OldGsyncDeko
        Append-Log "Removed all NVTR-UI* markers from $($css.Name) and the G-SYNC badge."
        Refresh-Status
    } catch {
        Append-Log "ERROR while cleaning: $($_.Exception.Message)"
    }
})

$btnRestore.Add_Click({
    try {
        $css = Get-LatestCssFile
        $bakCss = Join-Path $BackupRoot ("{0}.bak" -f $css.Name)
        if (Test-Path -LiteralPath $bakCss) {
            Copy-Item -LiteralPath $bakCss -Destination $css.FullName -Force
            Append-Log "CSS backup restored: $($css.Name)"
        } else {
            Append-Log "No CSS backup found for $($css.Name)."
        }

        $js = Get-LatestMainJsFile
        if ($js) {
            $bakJs = Join-Path $BackupRoot ("{0}.bak" -f $js.Name)
            if (Test-Path -LiteralPath $bakJs) {
                Copy-Item -LiteralPath $bakJs -Destination $js.FullName -Force
                Append-Log "JS backup restored: $($js.Name)"
            }
        }

        Refresh-Status
    } catch {
        Append-Log "ERROR while restoring: $($_.Exception.Message)"
    }
})

$window.Add_Loaded({ Refresh-Status })
[void]$window.ShowDialog()