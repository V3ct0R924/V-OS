---
name: "V-OS — Desktop Environment Design System"
description: "Dark-first glassmorphic workstation design system for V-OS (Debian 13 Stable, KDE Plasma, Vector Core)."
---

## Overview

V-OS is an independent, carefully engineered Linux desktop environment built on Debian 13 Stable, KDE Plasma, and the Rust-based Vector Core compositor. Its visual identity combines **Dark Glassmorphism**, **Professional Minimalism**, and **Modern Workstation Design**.

The interface is calm, precise, and dark-first. Deep obsidian and graphite surfaces anchor the workspace, while translucent glass panels, subtle backdrop blur, and thin understated borders separate floating windows and system overlays without visual noise. A restrained cool blue accent (`#6C9DCE`) guides focus and active states without overpowering content.

## Colors

V-OS uses a dark-first palette anchored by deep obsidian and graphite neutrals, frosted legibility, and a restrained blue accent.

- **Obsidian (`#101216`):** Deepest canvas and backdrop base.
- **Graphite (`#1B2028`):** Primary window, top panel, and dock surface base.
- **Slate (`#29313D`):** Elevated containers, active rows, and interactive hover surfaces.
- **Frost (`#DCE3EB`):** High-emphasis primary text and active icons.
- **Muted (`#8995A5`):** Secondary labels, timestamps, and inactive window text.
- **Accent Blue (`#6C9DCE`):** Active indicators, focused borders, and primary actions.

```yaml
colors:
  obsidian: "#101216"
  graphite: "#1B2028"
  slate: "#29313D"
  frost: "#DCE3EB"
  muted: "#8995A5"
  accent-blue: "#6C9DCE"
  primary: "#6C9DCE"
  on-primary: "#001D34"
  primary-container: "#094A76"
  on-primary-container: "#CFE5FF"
  surface: "#101216"
  surface-container-low: "#171C24"
  surface-container: "#1B2028"
  surface-container-high: "#29313D"
  surface-container-highest: "#37485B"
  on-surface: "#DCE3EB"
  on-surface-variant: "#8995A5"
  outline: "#5A5F68"
  outline-variant: "#2C3139"
  error: "#FF897D"
  on-error: "#410002"
  success: "#6EE7B7"
  on-success: "#022C22"
  warning: "#F4BD6A"
  on-warning: "#291800"
```

## Typography

V-OS pairs **Red Hat Text** for crisp geometric headings and window titles, **Instrument Sans** for highly legible UI labels and body copy, and **Source Code Pro** for terminal output, system metrics, paths, and tabular timestamps.

```yaml
typography:
  display-lg:
    fontFamily: "Red Hat Text"
    fontSize: 40px
    fontWeight: 600
    lineHeight: 46px
    letterSpacing: -0.5px
  display-lg-mobile:
    fontFamily: "Red Hat Text"
    fontSize: 32px
    fontWeight: 600
    lineHeight: 38px
    letterSpacing: -0.25px
  headline-lg:
    fontFamily: "Red Hat Text"
    fontSize: 24px
    fontWeight: 600
    lineHeight: 30px
    letterSpacing: -0.25px
  headline-md:
    fontFamily: "Red Hat Text"
    fontSize: 18px
    fontWeight: 600
    lineHeight: 24px
    letterSpacing: -0.15px
  title-md:
    fontFamily: "Red Hat Text"
    fontSize: 14px
    fontWeight: 500
    lineHeight: 20px
    letterSpacing: 0px
  body-md:
    fontFamily: "Instrument Sans"
    fontSize: 14px
    fontWeight: 400
    lineHeight: 20px
    letterSpacing: 0px
  body-sm:
    fontFamily: "Instrument Sans"
    fontSize: 12px
    fontWeight: 400
    lineHeight: 18px
    letterSpacing: 0.1px
  label-lg:
    fontFamily: "Instrument Sans"
    fontSize: 13px
    fontWeight: 500
    lineHeight: 18px
    letterSpacing: 0.1px
  label-sm:
    fontFamily: "Instrument Sans"
    fontSize: 11px
    fontWeight: 500
    lineHeight: 14px
    letterSpacing: 0.3px
  mono-md:
    fontFamily: "Source Code Pro"
    fontSize: 13px
    fontWeight: 400
    lineHeight: 20px
    letterSpacing: 0px
  mono-sm:
    fontFamily: "Source Code Pro"
    fontSize: 11px
    fontWeight: 500
    lineHeight: 16px
    letterSpacing: 0.1px
```

## Layout & Spacing

V-OS uses a **4px base unit** with an **8px primary rhythm** across panels, window chrome, sidebars, and application grids. The desktop shell reserves a slim top bar (`36px` height) and a floating bottom dock (`56px` height with `12px` bottom margin), leaving the central workspace open for tiled or floating windows.

```yaml
spacing:
  gutter-xs: 4px
  gutter-sm: 8px
  gutter-md: 12px
  gutter-lg: 16px
  gutter-xl: 24px
  section: 32px
  page-margin: 24px
```

## Elevation & Depth

Depth in V-OS is achieved through **translucent glassmorphism** paired with **1px hairline borders** and **soft ambient shadows**:

- **Top Panel & Floating Dock:** Translucent Graphite (`graphite/80`) with `backdrop-blur-xl` and a `1px` `outline-variant/60` border.
- **Active Window:** Translucent Graphite (`graphite/90`) with `backdrop-blur-2xl`, a crisp `1px` border (`outline/50` or subtle `accent-blue/30` focus ring), and a diffused dark ambient shadow.
- **Inactive Window:** Slightly dimmer translucent surface (`surface-container-low/80`) with `backdrop-blur-lg`, reduced text contrast (`muted`), and softer shadow so the active window reads immediately.
- **Overlays (Launcher, Quick Settings, Notifications):** High-blur glass (`graphite/85`, `backdrop-blur-2xl`) with generous inner padding and hairline dividers.

## Shapes

V-OS uses moderate, architectural corner radii—never overly pill-shaped on windows, and never harsh 0px corners. Inner elements step down cleanly from their parent container radius.

```yaml
rounded:
  sm: 6px
  DEFAULT: 8px
  md: 12px
  lg: 16px
  xl: 20px
  full: 9999px
```

## Motion & Micro-interaction

Motion in V-OS is restrained, fast, and deterministic—reflecting the responsiveness of Vector Core. Hover and focus transitions resolve in `120ms`, while window and overlay entrances decelerate smoothly in `200ms`. Nothing loops or bounces.

```yaml
motion:
  state-change:
    duration: 120ms
    delay: 0ms
    timingFunction: cubic-bezier(0.2, 0, 0, 1)
  window-enter:
    duration: 200ms
    delay: 0ms
    timingFunction: cubic-bezier(0.16, 1, 0.3, 1)
  window-exit:
    duration: 150ms
    delay: 0ms
    timingFunction: cubic-bezier(0.3, 0, 1, 1)
```

## Voice & Content Strategy

V-OS speaks like a calm, technical instrument.

- **Tone:** Direct, concise, engineering-grade. No marketing fluff, no exclamation marks, no playful filler.
- **Capitalisation:** Sentence case for all UI labels, settings, and notifications (`System settings`, `New folder`, `Vector Core compositor`). Title case only for proper product names (`V-OS`, `Vector Core`, `Debian 13`).
- **Formatting:** Use `tabular-nums` for all clocks, dates, file sizes, CPU/RAM metrics, and percentages. Use 24-hour or clean 12-hour workstation clock formatting (`14:28` or `Sun 13 Dec · 14:28`).

## Components

Component implementations live as individual HTML sticker sheet files in
`components/`. Each file contains the canonical, styled HTML components with
`<!-- COMPONENT: name -->` comment markers. Read each file before use.

- **Button** → `@components/button.html` — `button-primary`, `button-icon`, `button-with-icon`
- **Card** → `@components/card.html` — `card-elevated`, `card-action`, `card-interactive`, `card-interactive-2`
- **Input Field** → `@components/input-field.html` — `input-field-text`, `input-field-icon`
- **Toggle** → `@components/toggle.html` — `toggle-standard`, `toggle-label`, `toggle-description`
- **Typography** → `@components/typography.html` — `typography-display`, `typography-body`, `typography-label`
