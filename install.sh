#!/bin/bash
set -e
DOTS="$(cd "$(dirname "$0")" && pwd)"
PROJECTS="${PROJECTS:-$HOME/Projects}"
SYSTEM="$PROJECTS/system"

if [ "$(id -u)" -eq 0 ]; then
    echo "run this as your normal user, it asks for sudo by itself"
    exit 1
fi

link() {
    if [ -e "$2" ] && [ ! -L "$2" ]; then
        mv "$2" "$2.bak.$(date +%s)"
    fi
    ln -sfn "$1" "$2"
}

sudo -v
while true; do sudo -n true; sleep 50; kill -0 "$$" 2>/dev/null || exit; done 2>/dev/null &
keepalive=$!
trap 'kill "$keepalive" 2>/dev/null' EXIT

pkgs() { grep -vE '^\s*(#|$)' "$1" | sed 's/[[:space:]]*#.*//'; }
say() { echo; echo "==> $*"; }

say "installing packages: this is a good time to make tea"
sudo pacman -S --needed --noconfirm $(pkgs "$DOTS/packages/pacman.txt")

mkdir -p ~/.config/pacman
link "$DOTS/pacman/makepkg.conf" ~/.config/pacman/makepkg.conf

if ! command -v yay >/dev/null 2>&1; then
    say "no yay, so building the thing that builds things"
    sudo pacman -S --needed --noconfirm git base-devel
    tmp=$(mktemp -d)
    git clone https://aur.archlinux.org/yay-bin.git "$tmp/yay-bin"
    (cd "$tmp/yay-bin" && makepkg -si --noconfirm)
    rm -rf "$tmp"
fi

say "now the AUR, where strangers write the packages and we install them anyway"
curl -fsS https://download.spotify.com/debian/pubkey_5384CE82BA52C83A.gpg | gpg --import - \
    || echo "could not fetch the Spotify signing key: the spotify package may refuse to build"
yay -S --needed --noconfirm --answerclean None --answerdiff None --answeredit None --answerupgrade None $(pkgs "$DOTS/packages/aur.txt") \
    || echo "some AUR packages did not install: the rest of the setup goes on, run yay -S --needed again for them later"

say "teaching the system its manners: iwd for Wi-Fi, a power button that waits for Apollo, services, the docker group"
sudo mkdir -p /etc/NetworkManager/conf.d /etc/systemd/logind.conf.d
printf '[device]\nwifi.backend=iwd\n' | sudo tee /etc/NetworkManager/conf.d/wifi_backend.conf >/dev/null
printf '[Login]\nHandlePowerKey=ignore\n' | sudo tee /etc/systemd/logind.conf.d/10-ignore-power-button.conf >/dev/null
sudo systemctl enable NetworkManager.service bluetooth.service cups.socket docker.socket ufw.service paccache.timer ly@tty1.service
sudo usermod -aG docker "$USER"
systemctl --user enable --now ssh-agent.socket \
    || echo "could not enable the ssh agent: run systemctl --user enable --now ssh-agent.socket after logging in"

say "snapshots: a photo of the system before and after every update, for the day one goes wrong"
{ [ -f /etc/snapper/configs/root ] || sudo snapper -c root create-config /; } \
    && sudo snapper -c root set-config TIMELINE_CREATE=no NUMBER_LIMIT=20 NUMBER_LIMIT_IMPORTANT=10 \
    && sudo systemctl enable snapper-cleanup.timer \
    || echo "snapper did not set up: run sudo snapper -c root create-config / by hand"

say "firewall: nothing in, everything out, and a door for LocalSend"
sudo ufw default deny incoming && sudo ufw default allow outgoing && sudo ufw allow 53317 comment LocalSend && sudo ufw --force enable \
    || echo "ufw rules did not apply (a kernel update during the install can cause this): reboot, then run the four ufw lines from install.sh by hand"

say "symlinking everything, so deleting this folder later will be a dramatic act"
mkdir -p ~/.config ~/.local
for d in hypr theme foot nvim zed gtk-3.0 gtk-4.0 fastfetch imv; do
    link "$DOTS/$d" ~/.config/$d
done

[ -L ~/.local/bin ] && rm ~/.local/bin
mkdir -p ~/.local/bin
for f in "$DOTS"/bin/*; do
    [ -f "$f" ] || continue
    ln -sfn "$f" ~/.local/bin/"$(basename "$f")"
done

link "$DOTS/uwsm" ~/.config/uwsm

link "$DOTS/shell/bashrc" ~/.bashrc

mkdir -p ~/.config/mise
link "$DOTS/mise/config.toml" ~/.config/mise/config.toml

mkdir -p ~/.config/herdr
link "$DOTS/herdr/config.toml" ~/.config/herdr/config.toml

if [ ! -d ~/.local/share/icons/Banana ]; then
    say "fetching a banana cursor. yes, a banana. it was a choice"
    mkdir -p ~/.local/share/icons
    curl -fsSL https://github.com/dreamsofautonomy/banana-cursor/releases/download/v2.2.0/Banana.tar.xz | tar -xJ -C ~/.local/share/icons
fi

link "$DOTS/spotify/spotify-flags.conf" ~/.config/spotify-flags.conf

link "$DOTS/starship/starship.toml" ~/.config/starship.toml

mkdir -p ~/.config/cava
link "$DOTS/cava/config" ~/.config/cava/config

mkdir -p ~/.config/vesktop/settings
link "$DOTS/vesktop/themes" ~/.config/vesktop/themes
link "$DOTS/vesktop/quickCss.css" ~/.config/vesktop/settings/quickCss.css

say "cloning Apollo, the part of this that actually does the work"
clone() {
    [ -d "$2" ] && return
    mkdir -p "$(dirname "$2")"
    git clone https://github.com/Glory42/"$1".git "$2" && git -C "$2" remote set-url --push origin git@github.com:Glory42/"$1".git
}

clone apollo-qml "$SYSTEM/apollo-qml"
link "$SYSTEM/apollo-qml" ~/.config/quickshell
mkdir -p ~/.config/systemd/user
link "$DOTS/systemd/apollo.service" ~/.config/systemd/user/apollo.service
systemctl --user daemon-reload 2>/dev/null || true
systemctl --user enable apollo.service hyprpolkitagent.service hyprsunset.service 2>/dev/null \
    || echo "could not enable the session services: run systemctl --user enable apollo hyprpolkitagent hyprsunset after logging in"

say "fetching the wallpapers, the heaviest part of a config with no code"
clone wallpapers "$SYSTEM/wallpapers" \
    || echo "could not clone the wallpapers repo: themes will have no pictures until $SYSTEM/wallpapers exists"
for t in "$DOTS"/theme/themes/*/; do
    name=$(basename "$t")
    [ -d "$SYSTEM/wallpapers/$name" ] && link "$SYSTEM/wallpapers/$name" "$t/wallpapers"
done

echo 'foot.desktop' > ~/.config/xdg-terminals.list
xdg-mime default imv.desktop image/png image/jpeg image/webp image/gif image/bmp image/svg+xml image/avif image/heif image/tiff
xdg-mime default org.gnome.Evince.desktop application/pdf
xdg-mime default libreoffice-writer.desktop application/vnd.oasis.opendocument.text application/vnd.openxmlformats-officedocument.wordprocessingml.document application/msword application/rtf
xdg-mime default libreoffice-calc.desktop application/vnd.oasis.opendocument.spreadsheet application/vnd.openxmlformats-officedocument.spreadsheetml.sheet application/vnd.ms-excel text/csv text/tab-separated-values
xdg-mime default libreoffice-impress.desktop application/vnd.oasis.opendocument.presentation application/vnd.openxmlformats-officedocument.presentationml.presentation application/vnd.ms-powerpoint
xdg-mime default mpv.desktop video/mp4 video/x-matroska video/webm video/quicktime video/x-msvideo video/mpeg video/ogg
xdg-mime default mpv.desktop audio/mpeg audio/flac audio/ogg audio/x-wav audio/mp4 audio/aac audio/opus

say "installing the toolchains, node and friends, this is the other tea moment"
mise install || echo "mise could not install everything: run mise install again later"

say "teaching every agent the same two rules: no attribution, no deleted .env files"
"$DOTS/agent/install.sh"

say "painting everything in one colour, as is tradition"
"$DOTS/bin/set-theme" Abyss || echo "set-theme did not finish cleanly: run set-theme Abyss again after logging in"
"$DOTS/bin/apply-appearance" || echo "apply-appearance did not finish cleanly: run it again after logging in"
"$DOTS/bin/libreoffice-config" || echo "LibreOffice settings did not apply: close LibreOffice and run libreoffice-config again"

say "done: log out and back in, then pretend it always looked this good"
