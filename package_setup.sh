#!/usr/bin/env bash
# jekbox — post-install setup for ThinkPad Yoga 11e 5th Gen.
# Run once, on the freshly-installed system, after `sudo pacman -Syu`.
# Idempotent: safe to re-run. Does NOT touch dotfiles — that's a separate step.
set -euo pipefail

say() { printf '\n\033[1;34m::\033[0m %s\n' "$*"; }

# --------------------------------------------------------------- packages
say "Installing packages"
sudo pacman -S --needed --noconfirm \
  mesa vulkan-intel intel-media-driver libva-utils \
  sof-firmware alsa-ucm-conf alsa-utils \
  pipewire pipewire-alsa pipewire-pulse wireplumber \
  power-profiles-daemon thermald zram-generator pacman-contrib fwupd \
  iio-sensor-proxy libinput \
  hyprland hyprpaper hypridle hyprlock hyprpolkitagent \
  xdg-desktop-portal-hyprland xdg-desktop-portal-gtk qt5-wayland qt6-wayland \
  waybar foot fuzzel mako grim slurp wl-clipboard brightnessctl playerctl \
  greetd greetd-tuigreet ufw openssh \
  noto-fonts noto-fonts-emoji ttf-jetbrains-mono-nerd \
  firefox zathura zathura-pdf-mupdf yazi imv \
  man-db man-pages

# --------------------------------------------------------------- zram (8GB)
say "Configuring zram (half of RAM, zstd)"
sudo tee /etc/systemd/zram-generator.conf >/dev/null <<'EOF'
[zram0]
zram-size = ram / 2
compression-algorithm = zstd
swap-priority = 100
fs-type = swap
EOF

sudo tee /etc/sysctl.d/99-swap.conf >/dev/null <<'EOF'
# zram is fast in-RAM swap, so swap eagerly rather than reluctantly.
vm.swappiness = 180
vm.watermark_boost_factor = 0
vm.watermark_scale_factor = 125
vm.page-cluster = 0
EOF

# --------------------------------------------------------------- greetd
say "Configuring greetd -> tuigreet -> Hyprland"
sudo tee /etc/greetd/config.toml >/dev/null <<'EOF'
[terminal]
vt = 1

[default_session]
command = "tuigreet --time --remember --cmd Hyprland"
user = "greeter"
EOF

# --------------------------------------------------------------- firewall
say "Configuring ufw (deny inbound, allow outbound)"
sudo ufw default deny incoming
sudo ufw default allow outgoing
sudo ufw --force enable

# --------------------------------------------------------------- services
say "Enabling services"
sudo systemctl enable --now thermald
sudo systemctl enable --now power-profiles-daemon
sudo systemctl enable --now fwupd
sudo systemctl enable --now iio-sensor-proxy
sudo systemctl enable --now ufw
sudo systemctl enable --now fstrim.timer
sudo systemctl enable --now paccache.timer
sudo systemctl enable greetd            # takes effect on next reboot
systemctl --user enable --now pipewire pipewire-pulse wireplumber

# NetworkManager and bluetooth were set up by archinstall; enable if not already.
sudo systemctl enable --now NetworkManager 2>/dev/null || true
sudo systemctl enable --now bluetooth 2>/dev/null || true

# --------------------------------------------------------------- checks
say "Sanity checks"
printf '  audio card    : %s\n' "$(aplay -l 2>/dev/null | grep -c '^card' || echo 0) found"
printf '  suspend modes : %s\n' "$(cat /sys/power/mem_sleep 2>/dev/null || echo unknown)"
printf '  memory        : %s\n' "$(free -h | awk '/^Mem:/{print $2}')"
printf '  disk free     : %s\n' "$(df -h / | awk 'NR==2{print $4" of "$2}')"
printf '  microcode     : %s\n' \
  "$([ "$(journalctl -k | grep -ic microcode)" -gt 0 ] && echo loaded || echo 'NOT loaded')"
command -v vainfo >/dev/null 2>&1 && { vainfo 2>/dev/null | grep -q iHD \
  && echo '  video decode  : iHD ok' \
  || echo '  video decode  : check intel-media-driver'; }

say "Done. Reboot to land in greetd -> Hyprland."
say "After reboot, clone your dotfiles into ~/.config to get the desktop looking right."
