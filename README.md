# Laptop Customization (ASUS TUF Gaming A15 FA506NCG)

Personal Omarchy Linux customizations and hardware-tuned configurations.

## Changelog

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
