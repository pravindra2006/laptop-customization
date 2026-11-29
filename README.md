# Laptop Customization (ASUS TUF Gaming A15 FA506NCG)

Personal Omarchy Linux customizations and hardware-tuned configurations.

## Changelog

### 2026-11-29 — Apple Liquid Glass UI & Bar Reorganization
- **Liquid Glass Component Kit (`omarchy/plugins/pravindra.liquid-glass/`):**
  - `GlassSurface.qml`, `GlassButton.qml`, `GlassSlider.qml`, and `LiquidGlassWidget.qml` recreating `dashersw/liquid-glass-js` & `@glass-ui/button` natively in GPU-accelerated Qt Quick (`135deg` specular rims, inner top gloss, chromatic edge glint, shimmer/glow/ripple/lift/scale effects, `1.04 x 0.96` spring squash & stretch).
- **Applied Everywhere Smoothly (Zero Heavy Shader Overhead):**
  - `omarchy/plugins/pravindra.audio/` — Liquid Glass sliders on Master Output, Mic Input, and Per-App streams
  - `omarchy/plugins/pravindra.monitor/` — Liquid Glass Brightness & Text Size sliders + `GlassButton` scale pills
  - `omarchy/plugins/pravindra.osd/` — Liquid Glass Volume/Brightness/Media OSD capsule & progress bar
  - `omarchy/plugins/pravindra.power/` & `omarchy/plugins/pravindra.workspaces/` — Liquid Glass profile buttons & workspace pills
- **Bar & Hardware Controls Cleanup:**
  - `omarchy/plugins/pravindra.resources/` — Moved CPU % & RAM % (` CPU %`, `󰘚 RAM %`) to top-left bar
  - `omarchy/plugins/pravindra.extra-tools/` — Reorganized & cleaned up right-side Fan & Hardware popup (kept Fan RPM, Max Fan 120s, Fan Profiles, Eco/dGPU, 144Hz/60Hz, Kbd brightness)
- **System-Wide Styling & Blur:**
  - `omarchy/shell.toml`, `omarchy/shell.json` (`glassy` bar), and `hypr/looknfeel.lua` (blur vibrancy & `ignore_alpha` layer rules)

### 2026-11-28 — Unified Safe Max-Loudness Speaker Setup
- **Removed split/unused audio modes:**
  - Deleted Zebronics headphone profile (`zeb_jupiter_sink` / `98-zeb-jupiter.conf` / `zeb-sound`)
  - Deleted separate DTS profile (`dts_sink` / `99-dts-sound.conf` / `dts-sound`)
  - Stopped, disabled, and removed `headphone-autoswitch.service` (which was forcing `zeb_jupiter_sink` at reduced volume on speakers)
- **Merged into a single safe high-loudness speaker profile (`omarchy_speaker_tuning`):**
  - `pipewire/omarchy-speaker-tuning.conf` — Dedicated PipeWire filter-chain host config
  - `pipewire/omarchy-speaker-tuning.conf.d/90-tuning.conf` — Realtek ALC256 speaker DSP:
    - 140 Hz 24 dB/oct Butterworth high-pass filter (`hpf_safety_1`, `hpf_safety_2`) to prevent cone excursion distortion & voice-coil overheating
    - Warm mid-bass boost (`220 Hz`, `+2.5 dB`)
    - Anti-chassis resonance cut (`620 Hz`, `-2.5 dB`)
    - Vocal & loudness presence (`2800 Hz`, `+3.0 dB`) + treble air (`8000 Hz`, `+2.0 dB`)
    - Clean loudness gain (`+2.0 dB`, `Mult = 1.26`) + `-0.45 dBFS` DAC clipping guard (`safety_clamp`)
  - `systemd/user/omarchy-speaker-tuning.service` — User service keeping the tuning active across logins
