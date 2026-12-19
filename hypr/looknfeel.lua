-- Glass UI (iOS 26 Liquid Glass aesthetic) look and feel configuration

local active_glass_border = { colors = { "rgba(ffffff55)", "rgba(ffffff15)" }, angle = 45 }
local inactive_glass_border = "rgba(ffffff12)"

hl.config({
  general = {
    gaps_in = 8,
    gaps_out = 16,
    border_size = 1,

    col = {
      active_border = active_glass_border,
      inactive_border = inactive_glass_border,
    },

    resize_on_border = true,
    layout = "dwindle",
  },

  decoration = {
    -- Deep, smooth iOS squircle rounded corners
    rounding = 16,
    rounding_power = 2,

    -- Window opacities for enhanced wallpaper visibility
    active_opacity = 1.00,
    inactive_opacity = 1.00,
    fullscreen_opacity = 1.0,

    -- Subtle focus dimming
    dim_inactive = true,
    dim_strength = 0.08,

    -- Large soft diffused drop shadows for depth separation
    shadow = {
      enabled = true,
      range = 35,
      render_power = 3,
      color = "rgba(00000055)",
      color_inactive = "rgba(00000025)",
    },

    -- High-contrast frosted liquid glass blur (matches backdrop-filter: blur + saturate(180%))
    blur = {
      enabled = true,
      size = 9,
      passes = 3,
      ignore_opacity = true,
      new_optimizations = true,
      xray = false,
      noise = 0.010,
      contrast = 1.18,
      brightness = 0.98,
      vibrancy = 0.38,
      vibrancy_darkness = 0.22,
      special = true,
      popups = true,
      popups_ignorealpha = 0.15,
    },
  },

  cursor = {
    no_hardware_cursors = 0,
    inactive_timeout = 3.5,
    hide_on_key_press = true,
    warp_on_change_workspace = 1,
    enable_hyprcursor = true,
  },
})

-- Aesthetic cursor theme configuration
hl.env("XCURSOR_THEME", "Bibata-Modern-Classic")
hl.env("XCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_THEME", "Bibata-Modern-Classic")
hl.env("HYPRCURSOR_SIZE", "24")

-- Keep terminals using native background alpha so text stays 100% solid & readable
o.window({ tag = "terminal" }, { opacity = "1.0 0.85" })

-- System Monitor (btop) floating window sizing for dual GPU + CPU + RAM + Net + Proc
o.window("org.omarchy.btop", { tag = "-floating-window" })
o.window("org.omarchy.btop", { float = true })
o.window("org.omarchy.btop", { center = true })
o.window("org.omarchy.btop", { size = { 1560, 1000 } })
o.window("btop", { float = true })
o.window("btop", { center = true })
o.window("btop", { size = { 1560, 1000 } })

-- General window opacity: enhanced wallpaper visibility
o.window(".*", { opacity = "1.00 1.00" })
o.window({ tag = "default-opacity" }, { opacity = "1.00 1.00" })
o.window({ tag = "chromium-based-browser" }, { opacity = "1.00 1.00" })
o.window({ tag = "firefox-based-browser" }, { opacity = "1.00 1.00" })

-- ============================================================================
-- BEST-IN-CLASS FLUID & SPRING PHYSICS ANIMATIONS
-- ============================================================================
hl.curve("ultimateBounce", { type = "bezier", points = { { 0.175, 0.885 }, { 0.32, 1.25 } } })
hl.curve("snappySpring", { type = "bezier", points = { { 0.05, 0.9 }, { 0.1, 1.12 } } })
hl.curve("iosSpring", { type = "bezier", points = { { 0.15, 1.15 }, { 0.35, 1.0 } } })
hl.curve("iosPopIn", { type = "bezier", points = { { 0.05, 0.95 }, { 0.15, 1.08 } } })
hl.curve("glassClose", { type = "bezier", points = { { 0.22, 1.0 }, { 0.36, 1.0 } } })
hl.curve("iosFluid", { type = "bezier", points = { { 0.16, 1.0 }, { 0.3, 1.0 } } })
hl.curve("iosFluidMove", { type = "bezier", points = { { 0.18, 1.0 }, { 0.32, 1.0 } } })
hl.curve("workspaceSpring", { type = "spring", mass = 1, stiffness = 320, dampening = 29 })

-- Global & Window Animations
hl.animation({ leaf = "global", enabled = true, speed = 5, bezier = "iosFluid" })
hl.animation({ leaf = "windows", enabled = true, speed = 4.8, bezier = "iosSpring" })
hl.animation({ leaf = "windowsIn", enabled = true, speed = 4.2, bezier = "iosPopIn", style = "popin 72%" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 3.6, bezier = "glassClose", style = "popin 25%" })
hl.animation({ leaf = "windowsMove", enabled = true, speed = 4.8, bezier = "iosFluidMove" })
hl.animation({ leaf = "fadeIn", enabled = true, speed = 3.0, bezier = "iosFluid" })
hl.animation({ leaf = "fadeOut", enabled = true, speed = 3.6, bezier = "glassClose" })
hl.animation({ leaf = "fade", enabled = true, speed = 3.5, bezier = "iosFluid" })

-- ============================================================================
-- MINIMAL & FLUID WORKSPACE TRANSITION: REAL SPRING PHYSICS + SLIDE
-- ============================================================================
hl.animation({ leaf = "workspaces", enabled = true, speed = 4.5, spring = "workspaceSpring", style = "slide" })
hl.animation({ leaf = "workspacesIn", enabled = true, speed = 4.5, spring = "workspaceSpring", style = "slide" })
hl.animation({ leaf = "workspacesOut", enabled = true, speed = 4.5, spring = "workspaceSpring", style = "slide" })

-- Smooth vertical slide sheet for minimized windows / scratchpad stack
hl.animation({ leaf = "specialWorkspace", enabled = true, speed = 4.8, bezier = "iosSpring", style = "slidevert" })

-- Layer Shells and Overlays
hl.animation({ leaf = "layers", enabled = true, speed = 4.0, bezier = "iosFluid" })
hl.animation({ leaf = "layersIn", enabled = true, speed = 3.8, bezier = "iosSpring", style = "popin 80%" })
hl.animation({ leaf = "layersOut", enabled = true, speed = 2.8, bezier = "iosFluid", style = "fade" })

-- Blurring shell layers and popups for glassmorphism (exclude omarchy-osd using valid RE2 regex)
hl.layer_rule({
  match = { namespace = "^(omarchy-bar|omarchy-menu|omarchy-notifications|omarchy-polkit|omarchy-reminders|omarchy-clipboard|omarchy-emojis|omarchy-image-selector|omarchy-keyboard-panel|omarchy-network-qr|omarchy-dock)$" },
  blur = true,
  ignore_alpha = 0.20,
})
hl.layer_rule({ match = { namespace = "gtk-layer-shell" }, blur = true, ignore_alpha = 0.20 })
hl.layer_rule({ match = { namespace = "quickshell" }, blur = true, ignore_alpha = 0.20 })
hl.layer_rule({ match = { namespace = "rofi" }, blur = true, ignore_alpha = 0.20 })
hl.layer_rule({ match = { namespace = "omarchy-osd" }, no_anim = true, animation = "none" })
