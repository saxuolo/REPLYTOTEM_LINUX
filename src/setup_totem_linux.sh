#!/usr/bin/env bash
# =============================================================================
#  setup_totem_linux.sh  —  Reply Totem Linux (Debian live-build)
# -----------------------------------------------------------------------------
#  Genera un albero live-build completo per una ISO live XFCE nero/verde,
#  ispirata al team esport italiano Reply Totem, con peso < 1,8 GB.
#
#  Uso:
#     sudo ./setup_totem_linux.sh [opzioni]
#
#  Opzioni:
#     --dist trixie|bookworm   Release Debian Stable di base   (default: trixie)
#     --dir  PERCORSO          Cartella di lavoro               (default: ./reply-totem-linux)
#     --logo FILE              Logo PNG trasparente con bordo per sfondi scuri
#                              (default: reply-totem-logo-outline.png accanto allo script)
#     --wallpapers DIR         Sfondi extra selezionabili (JPG/PNG), es. quelli del
#                              media kit ufficiale (default: ./wallpapers accanto allo script)
#     --wallpaper FILE         Sfondo predefinito del desktop/login (PNG o WebP)
#                              (default: reply-totem-wallpaper.webp accanto allo script)
#     --build                  Lancia subito "lb build" al termine
#     --force                  Rigenera da zero una cartella già configurata
#     --generate-only          Scrive solo i file (no root, no lb config): utile per revisione
#     -h, --help               Mostra questo aiuto
#
#  Requisiti host: Debian bookworm/trixie (o derivata con il live-build Debian),
#  ~15 GB liberi, connessione Internet. Le dipendenze mancanti vengono installate.
# =============================================================================
set -Eeuo pipefail

DIST="trixie"
WORKDIR="$PWD/reply-totem-linux"
DO_BUILD=0
FORCE=0
GEN_ONLY=0
TOTEM_VERSION="1.0"
ISO_LIMIT_BYTES=1800000000          # 1,8 GB (decimali, come le chiavette "2 GB")

log()  { printf '\e[1;32m[totem]\e[0m %s\n' "$*"; }
warn() { printf '\e[1;35m[avviso]\e[0m %s\n' "$*" >&2; }
die()  { printf '\e[1;31m[errore]\e[0m %s\n' "$*" >&2; exit 1; }
usage() { sed -n '3,27p' "$0" | sed 's/^# \{0,1\}//'; }
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
WALLPAPER="$SCRIPT_DIR/reply-totem-wallpaper.webp"
LOGO="$SCRIPT_DIR/reply-totem-logo-outline.png"
WALLDIR="$SCRIPT_DIR/wallpapers"

while [[ $# -gt 0 ]]; do
    case "$1" in
        --dist)          DIST="${2:?--dist richiede un valore}"; shift 2 ;;
        --dir)           WORKDIR="${2:?--dir richiede un valore}"; shift 2 ;;
        --logo)          LOGO="${2:?--logo richiede un file}"; shift 2 ;;
        --wallpapers)    WALLDIR="${2:?--wallpapers richiede una cartella}"; shift 2 ;;
        --wallpaper)     WALLPAPER="${2:?--wallpaper richiede un file}"; shift 2 ;;
        --build)         DO_BUILD=1; shift ;;
        --force)         FORCE=1; shift ;;
        --generate-only) GEN_ONLY=1; shift ;;
        -h|--help)       usage; exit 0 ;;
        *)               die "Opzione sconosciuta: $1 (usa --help)" ;;
    esac
done

case "$DIST" in bookworm|trixie) ;; *) die "--dist deve essere 'bookworm' o 'trixie'" ;; esac
(( GEN_ONLY && DO_BUILD )) && die "--build e --generate-only non sono compatibili"
WORKDIR="$(realpath -m "$WORKDIR")"
[[ -f $WALLPAPER ]] && WALLPAPER="$(realpath "$WALLPAPER")"
[[ -f $LOGO ]] || die "Logo non trovato: $LOGO (mettilo accanto allo script o usa --logo)"
LOGO="$(realpath "$LOGO")"

# Scrive stdin in un file creando le cartelle; wx = file eseguibile
w()  { mkdir -p "$(dirname "$1")"; cat > "$1"; }
wx() { w "$1"; chmod 0755 "$1"; }

# -----------------------------------------------------------------------------
# 0. Controlli preliminari e dipendenze dell'host
# -----------------------------------------------------------------------------
if (( ! GEN_ONLY )); then
    [[ $EUID -eq 0 ]] || die "Esegui lo script come root: sudo $0"
    command -v apt-get >/dev/null 2>&1 || die "Serve un host Debian (bookworm/trixie) con apt."
    missing=()
    command -v lb           >/dev/null 2>&1 || missing+=(live-build)
    command -v debootstrap  >/dev/null 2>&1 || missing+=(debootstrap)
    command -v mksquashfs   >/dev/null 2>&1 || missing+=(squashfs-tools)
    command -v xorriso      >/dev/null 2>&1 || missing+=(xorriso)
    command -v rsvg-convert >/dev/null 2>&1 || missing+=(librsvg2-bin)
    command -v dwebp        >/dev/null 2>&1 || missing+=(webp)
    [[ -d /usr/share/fonts/truetype/dejavu ]] || missing+=(fonts-dejavu-core)
    if (( ${#missing[@]} )); then
        log "Installo le dipendenze dell'host: ${missing[*]}"
        apt-get update
        DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends "${missing[@]}"
    fi
fi

if [[ -e "$WORKDIR/config" || -e "$WORKDIR/auto" ]]; then
    (( FORCE )) || die "$WORKDIR contiene già una configurazione. Usa --force per rigenerarla."
    log "Pulizia della configurazione esistente in $WORKDIR"
    if (( ! GEN_ONLY )) && command -v lb >/dev/null 2>&1; then
        (cd "$WORKDIR" && lb clean --purge) || true
    fi
    rm -rf "$WORKDIR/config" "$WORKDIR/auto" "$WORKDIR/assets"
fi

mkdir -p "$WORKDIR"
cd "$WORKDIR"
log "Cartella di lavoro: $WORKDIR  (Debian $DIST)"

INC=config/includes.chroot
SKEL=$INC/etc/skel
XFCONF=$SKEL/.config/xfce4/xfconf/xfce-perchannel-xml
HOOKS=config/hooks/normal

# -----------------------------------------------------------------------------
# 1. auto/config  →  lb config con tutti i flag di ottimizzazione
# -----------------------------------------------------------------------------
wx auto/config <<EOF
#!/bin/sh
# Reply Totem Linux — configurazione live-build (generata da setup_totem_linux.sh)
set -e

lb config noauto \\
    --mode debian \\
    --system live \\
    --distribution ${DIST} \\
    --architecture amd64 \\
    --archive-areas "main contrib non-free non-free-firmware" \\
    --mirror-bootstrap "http://deb.debian.org/debian/" \\
    --mirror-chroot "http://deb.debian.org/debian/" \\
    --mirror-binary "http://deb.debian.org/debian/" \\
    --mirror-chroot-security "http://security.debian.org/debian-security/" \\
    --mirror-binary-security "http://security.debian.org/debian-security/" \\
    --security true \\
    --updates true \\
    --debootstrap-options "--variant=minbase" \\
    --initsystem systemd \\
    --linux-flavours amd64 \\
    --apt-recommends false \\
    --apt-indices false \\
    --apt-source-archives false \\
    --firmware-binary false \\
    --firmware-chroot false \\
    --debian-installer none \\
    --memtest none \\
    --binary-image iso-hybrid \\
    --bootloaders "syslinux,grub-efi" \\
    --chroot-squashfs-compression-type xz \\
    --checksums sha256 \\
    --zsync false \\
    --image-name "reply-totem-linux" \\
    --iso-volume "REPLY_TOTEM_LINUX" \\
    --iso-application "Reply Totem Linux ${TOTEM_VERSION}" \\
    --iso-publisher "Reply Totem Linux community build" \\
    --bootappend-live "boot=live components quiet splash hostname=reply-totem username=totem user-fullname=Totem locales=it_IT.UTF-8 keyboard-layouts=it timezone=Europe/Rome" \\
    "\${@}"
EOF

wx auto/build <<'EOF'
#!/bin/bash
# Reply Totem Linux — build con log e controllo dimensione ISO
set -eo pipefail

# Blocchi SquashFS da 1 MiB: compressione xz più efficiente (default 128 KiB)
export MKSQUASHFS_OPTIONS="${MKSQUASHFS_OPTIONS:--b 1M}"

lb build noauto "${@}" 2>&1 | tee build.log

ISO="$(ls -1 ./*.iso 2>/dev/null | head -n 1 || true)"
[ -n "$ISO" ] || { echo "Nessuna ISO prodotta: controlla build.log" >&2; exit 1; }

LIMIT=__LIMIT__
SIZE=$(stat -c %s "$ISO")
printf '\n\e[1;32m== Reply Totem Linux ==\e[0m\nISO        : %s\nDimensione : %s byte (%s)\nLimite     : %s byte (1,8 GB)\n' \
    "$ISO" "$SIZE" "$(numfmt --to=si --suffix=B "$SIZE")" "$LIMIT"
if [ "$SIZE" -lt "$LIMIT" ]; then
    echo -e "\e[1;32mOK: la ISO entra nella chiavetta da 2 GB.\e[0m"
else
    echo -e "\e[1;31mATTENZIONE: la ISO supera 1,8 GB!\e[0m" >&2
    exit 1
fi
EOF
sed -i "s/__LIMIT__/${ISO_LIMIT_BYTES}/" auto/build

wx auto/clean <<'EOF'
#!/bin/sh
set -e
lb clean noauto "${@}"
rm -f config/binary config/bootstrap config/chroot config/common config/source
rm -f build.log
EOF

if (( ! GEN_ONLY )); then
    log "Eseguo lb config"
    lb config
else
    mkdir -p config/package-lists "$HOOKS" "$INC"
fi

# -----------------------------------------------------------------------------
# 2. Lista pacchetti (niente Recommends: ogni pacchetto è voluto)
# -----------------------------------------------------------------------------
w config/package-lists/totem.list.chroot <<'EOF'
# ============================================================================
#  Reply Totem Linux — pacchetti (apt-recommends=false)
# ============================================================================

# --- Sistema live e base ----------------------------------------------------
live-boot
live-config
live-config-systemd
systemd-sysv
systemd-timesyncd
udev
kmod
dbus
dbus-user-session
dbus-x11
sudo
user-setup
locales
tzdata
keyboard-configuration
console-setup
bash-completion
nano
less
procps
psmisc
iproute2
iputils-ping
libcap2-bin
netbase
ca-certificates
curl
htop
pciutils
usbutils
zstd
xz-utils
unzip
ntfs-3g
exfatprogs
dosfstools

# --- Firmware essenziale (Wi-Fi, GPU AMD, audio laptop, microcode) ---------
firmware-linux-free
firmware-iwlwifi
firmware-realtek
firmware-atheros
firmware-brcm80211
firmware-amd-graphics
firmware-sof-signed
intel-microcode
amd64-microcode

# --- Server grafico ---------------------------------------------------------
xserver-xorg-core
xserver-xorg-input-all
xserver-xorg-video-all
libgl1-mesa-dri
x11-xserver-utils
xauth

# --- Login e schermata di avvio --------------------------------------------
lightdm
lightdm-gtk-greeter
lightdm-gtk-greeter-settings
plymouth

# --- Desktop XFCE -----------------------------------------------------------
xfce4
xfce4-session
xfwm4
xfdesktop4
xfce4-panel
xfce4-settings
xfconf
xfce4-appfinder
xfce4-whiskermenu-plugin
xfce4-pulseaudio-plugin
xfce4-notifyd
xfce4-power-manager
xfce4-power-manager-plugins
xfce4-terminal
xfce4-screenshooter
xfce4-taskmanager
thunar
thunar-volman
thunar-archive-plugin
tumbler
gvfs
gvfs-fuse
udisks2
upower
xdg-user-dirs
xdg-user-dirs-gtk
xdg-utils
desktop-file-utils
shared-mime-info
dconf-gsettings-backend
gsettings-desktop-schemas
at-spi2-core
polkitd
pkexec
librsvg2-common
librsvg2-bin
libgtk-3-bin

# --- Tema, icone e font -----------------------------------------------------
papirus-icon-theme
adwaita-icon-theme
fonts-inter
fonts-dejavu-core
fonts-liberation2
fonts-noto-color-emoji

# --- Rete -------------------------------------------------------------------
network-manager
network-manager-gnome
wpasupplicant

# --- Audio (PipeWire) e Bluetooth ------------------------------------------
pipewire
pipewire-pulse
pipewire-alsa
wireplumber
libspa-0.2-bluetooth
rtkit
alsa-utils
pavucontrol
bluez
blueman

# --- Applicazioni -----------------------------------------------------------
firefox-esr
firefox-esr-l10n-it
mousepad
ristretto
xarchiver
galculator
parole
gstreamer1.0-plugins-good
gstreamer1.0-pulseaudio
gstreamer1.0-libav
gparted

# --- Installazione su disco (Calamares) -------------------------------------
calamares
qml6-module-qtquick
qml6-module-qtquick-window
qml6-module-qtqml-workerscript
rsync
os-prober
grub2-common
grub-pc-bin
grub-efi-amd64-bin
efibootmgr
dosfstools
fdisk
e2fsprogs
# unsquashfs: Calamares (unpackfs) estrae il sistema live sul disco
squashfs-tools
# gio: marca come "attendibile" l'icona dell'installer sulla scrivania
libglib2.0-bin
EOF

# Esclusioni dpkg attive PRIMA dell'installazione dei pacchetti:
# niente man, info, documentazione e traduzioni diverse da it/en.
w config/includes.chroot_before_packages/etc/dpkg/dpkg.cfg.d/90-reply-totem-slim <<'EOF'
# Reply Totem Linux — immagine snella
path-exclude=/usr/share/doc/*
path-include=/usr/share/doc/*/copyright
path-exclude=/usr/share/man/*
path-exclude=/usr/share/info/*
path-exclude=/usr/share/groff/*
path-exclude=/usr/share/lintian/*
path-exclude=/usr/share/linda/*
path-exclude=/usr/share/locale/*
path-include=/usr/share/locale/it/*
path-include=/usr/share/locale/en/*
path-include=/usr/share/locale/en_GB/*
path-include=/usr/share/locale/locale.alias
path-exclude=/usr/share/help/*
path-include=/usr/share/help/C/*
path-include=/usr/share/help/it/*
EOF

# -----------------------------------------------------------------------------
# 3. Grafica: logo ufficiale Reply Totem, sfondo, splash (palette nero/verde)
# -----------------------------------------------------------------------------
GREEN_DEFS='<linearGradient id="tg" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#3DDC74"/><stop offset="0.45" stop-color="#00B140"/><stop offset="1" stop-color="#008F33"/></linearGradient>'
LOGO_B64="$(base64 -w0 "$LOGO")"
logo_img() {   # x y lato → <image> con il logo incorporato
    printf '<image x="%s" y="%s" width="%s" height="%s" href="data:image/png;base64,%s"/>' "$1" "$2" "$3" "$3" "$LOGO_B64"
}
FONT="Inter, &apos;DejaVu Sans&apos;, sans-serif"

mkdir -p $INC/usr/share/reply-totem
cp "$LOGO" $INC/usr/share/reply-totem/logo.png
chmod 0644 $INC/usr/share/reply-totem/logo.png
log "Logo: $LOGO"

# Sfondo vettoriale di riserva (usato solo se manca --wallpaper)
w $INC/usr/share/reply-totem/wallpaper.svg <<EOF
<svg xmlns="http://www.w3.org/2000/svg" width="1920" height="1080" viewBox="0 0 1920 1080">
  <defs>
    ${GREEN_DEFS}
    <radialGradient id="bg" cx="50%" cy="42%" r="78%">
      <stop offset="0" stop-color="#1C1C1C"/>
      <stop offset="0.55" stop-color="#121212"/>
      <stop offset="1" stop-color="#0A0A0A"/>
    </radialGradient>
  </defs>
  <rect width="1920" height="1080" fill="url(#bg)"/>
  $(logo_img 800 200 320)
  <text x="960" y="660" text-anchor="middle" font-family="${FONT}" font-weight="800" font-size="92" letter-spacing="14" fill="url(#tg)">REPLY TOTEM</text>
  <text x="960" y="748" text-anchor="middle" font-family="${FONT}" font-weight="300" font-size="34" letter-spacing="22" fill="#EDEDED">LINUX</text>
</svg>
EOF

# Sfondo fornito dall'utente → wallpaper.png (se assente si usa wallpaper.svg)
if [[ -f $WALLPAPER ]]; then
    case "${WALLPAPER,,}" in
        *.webp)
            if command -v dwebp >/dev/null 2>&1; then
                dwebp -quiet "$WALLPAPER" -o $INC/usr/share/reply-totem/wallpaper.png
            else
                warn "dwebp non disponibile: sfondo $WALLPAPER non convertito"
            fi ;;
        *.png) cp "$WALLPAPER" $INC/usr/share/reply-totem/wallpaper.png ;;
        *)     die "Lo sfondo deve essere PNG o WebP: $WALLPAPER" ;;
    esac
    [[ -f $INC/usr/share/reply-totem/wallpaper.png ]] && log "Sfondo: $WALLPAPER"
else
    warn "Sfondo $WALLPAPER non trovato: uso lo sfondo vettoriale predefinito"
fi

# Unica cartella proposta dal selettore sfondi: predefinito + sfondi del media kit
BG=$INC/usr/share/backgrounds/reply-totem
mkdir -p "$BG"
ln -sfn ../../reply-totem/wallpaper.png "$BG/reply-totem-default.png" 2>/dev/null \
    || warn "Impossibile creare il collegamento allo sfondo predefinito (filesystem senza symlink?)"
if [[ -d $WALLDIR ]]; then
    n=0
    for f in "$WALLDIR"/*.jpg "$WALLDIR"/*.jpeg "$WALLDIR"/*.png; do
        [[ -f $f ]] || continue
        install -m 0644 "$f" "$BG/"; n=$((n + 1))
    done
    log "Sfondi selezionabili aggiunti da $WALLDIR: $n"
else
    warn "Cartella sfondi $WALLDIR non trovata: sarà disponibile solo lo sfondo predefinito"
fi

w $INC/usr/share/reply-totem/plymouth.svg <<EOF
<svg xmlns="http://www.w3.org/2000/svg" width="480" height="400" viewBox="0 0 480 400">
  <defs>${GREEN_DEFS}</defs>
  $(logo_img 125 0 230)
  <text x="240" y="318" text-anchor="middle" font-family="${FONT}" font-weight="800" font-size="44" letter-spacing="6" fill="url(#tg)">REPLY TOTEM</text>
  <text x="240" y="362" text-anchor="middle" font-family="${FONT}" font-weight="300" font-size="20" letter-spacing="12" fill="#EDEDED">LINUX</text>
</svg>
EOF

# Splash per GRUB/ISOLINUX (640x480: logo in alto, menu al centro)
mkdir -p assets
w assets/bootsplash.svg <<EOF
<svg xmlns="http://www.w3.org/2000/svg" width="640" height="480" viewBox="0 0 640 480">
  <defs>${GREEN_DEFS}</defs>
  <rect width="640" height="480" fill="#0A0A0A"/>
  $(logo_img 265 12 110)
  <rect x="120" y="150" width="400" height="2" fill="#00B140" opacity="0.6"/>
</svg>
EOF

# -----------------------------------------------------------------------------
# 4. Tema GTK3 "ReplyTotem" (Adwaita dark + accenti verdi)
# -----------------------------------------------------------------------------
w $INC/usr/share/themes/ReplyTotem/index.theme <<'EOF'
[Desktop Entry]
Type=X-GNOME-Metatheme
Name=ReplyTotem
Comment=Reply Totem Linux — nero intenso e verde
Encoding=UTF-8

[X-GNOME-Metatheme]
GtkTheme=ReplyTotem
MetacityTheme=ReplyTotem
IconTheme=Papirus-Dark
CursorTheme=Adwaita
ButtonLayout=menu:minimize,maximize,close
EOF

w $INC/usr/share/themes/ReplyTotem/gtk-3.0/gtk.css <<'EOF'
/* ==========================================================================
   Reply Totem — tema GTK3 nero/verde (base: Adwaita dark integrato in GTK)
   Nero #0A0A0A / #121212  ·  Verde #00B140 / #008F33
   ========================================================================== */
@import url("resource:///org/gtk/libgtk/theme/Adwaita/gtk-contained-dark.css");

@define-color theme_bg_color #121212;
@define-color theme_fg_color #EDEDED;
@define-color theme_base_color #0A0A0A;
@define-color theme_text_color #F2F2F2;
@define-color theme_selected_bg_color #00B140;
@define-color theme_selected_fg_color #0A0A0A;
@define-color theme_unfocused_bg_color #121212;
@define-color theme_unfocused_fg_color #CFCFCF;
@define-color theme_unfocused_base_color #0A0A0A;
@define-color theme_unfocused_text_color #E0E0E0;
@define-color theme_unfocused_selected_bg_color #008F33;
@define-color theme_unfocused_selected_fg_color #0A0A0A;
@define-color insensitive_bg_color #161616;
@define-color insensitive_fg_color #6B6B6B;
@define-color insensitive_base_color #101010;
@define-color borders #2A2A2A;
@define-color unfocused_borders #222222;
@define-color warning_color #008F33;
@define-color error_color #E5484D;
@define-color success_color #46A758;
@define-color wm_title #00B140;
@define-color wm_unfocused_title #8A8A8A;
@define-color wm_bg #121212;
@define-color wm_unfocused_bg #0A0A0A;

/* --- Superfici --------------------------------------------------------- */
window, .background, dialog, messagedialog, assistant {
  background-color: #121212;
  color: #EDEDED;
}
.view, iconview, textview text, treeview.view, list, listbox,
.sidebar, placessidebar list, scrolledwindow viewport {
  background-color: #0A0A0A;
  color: #F2F2F2;
}
headerbar, .titlebar, menubar, toolbar, .toolbar, .primary-toolbar,
.inline-toolbar, searchbar, actionbar {
  background-image: none;
  background-color: #121212;
  border-color: #2A2A2A;
  box-shadow: none;
  color: #EDEDED;
}
headerbar .title { color: #00B140; font-weight: bold; }
headerbar .subtitle { color: #BDBDBD; }

/* --- Selezione verde ----------------------------------------------------- */
*:selected, *:selected:focus, .view:selected, treeview.view:selected,
row:selected, iconview:selected, flowboxchild:selected,
textview text selection, entry selection, label selection,
calendar:selected {
  background-color: #00B140;
  color: #0A0A0A;
}
row:hover:not(:selected), treeview.view:hover:not(:selected) {
  background-color: rgba(0, 177, 64, 0.10);
}

/* --- Pulsanti ---------------------------------------------------------- */
button {
  background-image: none;
  background-color: #1C1C1C;
  border-color: #2E2E2E;
  color: #EDEDED;
  box-shadow: none;
  text-shadow: none;
  -gtk-icon-shadow: none;
}
button:hover { background-color: #262626; border-color: #008F33; }
button:active, button:checked {
  background-color: #008F33;
  border-color: #008F33;
  color: #0A0A0A;
}
button:disabled { background-color: #161616; color: #6B6B6B; border-color: #222222; }
button.flat { background-color: transparent; border-color: transparent; }
button.flat:hover { background-color: rgba(0, 177, 64, 0.12); }
button.suggested-action, button.default {
  background-color: #00B140;
  border-color: #008F33;
  color: #0A0A0A;
}
button.suggested-action:hover { background-color: #19C95A; }
button.destructive-action { background-color: #C62828; border-color: #B71C1C; color: #FFFFFF; }

/* --- Campi di testo ---------------------------------------------------- */
entry, spinbutton:not(.vertical) {
  background-image: none;
  background-color: #0A0A0A;
  border-color: #2E2E2E;
  color: #F2F2F2;
  box-shadow: none;
}
entry:focus, spinbutton:focus {
  border-color: #00B140;
  box-shadow: inset 0 0 0 1px #00B140;
}
entry image { color: #BDBDBD; }

/* --- Check, radio, switch, barre --------------------------------------- */
check:checked, radio:checked, check:indeterminate, radio:indeterminate {
  background-image: none;
  background-color: #00B140;
  border-color: #008F33;
  color: #0A0A0A;
}
switch:checked { background-image: none; background-color: #00B140; border-color: #008F33; }
switch slider { background-image: none; background-color: #EDEDED; border-color: #2A2A2A; }
progressbar progress, levelbar block.filled, scale highlight, scale trough highlight {
  background-image: none;
  background-color: #00B140;
  border-color: #008F33;
}
scale slider { background-image: none; background-color: #EDEDED; border-color: #008F33; }
scrollbar slider { background-color: #3A3A3A; }
scrollbar slider:hover, scrollbar slider:active { background-color: #008F33; }

/* --- Schede, menu, popover, tooltip ------------------------------------ */
notebook > header > tabs > tab:checked { color: #00B140; box-shadow: inset 0 -3px #00B140; }
notebook > header > tabs > tab:hover:not(:checked) { box-shadow: inset 0 -3px rgba(0, 177, 64, 0.35); }
stackswitcher button:checked { background-color: #00B140; color: #0A0A0A; }

menu, .menu, .context-menu, popover.background, popover.menu {
  background-color: #121212;
  border: 1px solid #2A2A2A;
  color: #EDEDED;
}
menu menuitem:hover, .menu menuitem:hover, .context-menu menuitem:hover,
menubar > menuitem:hover, popover modelbutton:hover {
  background-color: #00B140;
  color: #0A0A0A;
}
tooltip, tooltip.background {
  background-color: rgba(10, 10, 10, 0.96);
  border: 1px solid #008F33;
  color: #00B140;
}
tooltip * { color: #00B140; }

*:link, link, button.link > label { color: #00B140; }
*:visited { color: #008F33; }

/* --- Pannello XFCE e Whisker Menu -------------------------------------- */
.xfce4-panel, .xfce4-panel.background { background-color: #0A0A0A; color: #EDEDED; }
.xfce4-panel button { border-radius: 6px; }
.xfce4-panel button:hover { background-color: rgba(0, 177, 64, 0.15); border-color: transparent; }
.xfce4-panel button:checked, .xfce4-panel button:active {
  background-color: rgba(0, 177, 64, 0.22);
  box-shadow: inset 0 -3px #00B140;
  color: #FFFFFF;
}
#whiskermenu-window, #whiskermenu-window .view { background-color: #0F0F0F; }
#whiskermenu-window entry { border-color: #008F33; }
#whiskermenu-window button:checked, #whiskermenu-window radiobutton:checked,
#whiskermenu-window togglebutton:checked {
  background-image: none;
  background-color: rgba(0, 177, 64, 0.18);
  border-color: #008F33;
  color: #00B140;
}
#whiskermenu-window button:checked label, #whiskermenu-window radiobutton:checked label,
#whiskermenu-window togglebutton:checked label { color: #00B140; }

/* --- Thunar ------------------------------------------------------------ */
.thunar placessidebar, .thunar .sidebar { background-color: #0F0F0F; }

/* --- Icone della scrivania: testo bianco con ombra, leggibile su ogni sfondo */
XfdesktopIconView.view, XfdesktopIconView.label, XfdesktopIconView .label,
.xfdesktop-icon-view.view, .xfdesktop-icon-view .label {
  color: #FFFFFF;
  text-shadow: 0 1px 2px rgba(0, 0, 0, 0.95), 0 0 4px rgba(0, 0, 0, 0.8);
}
XfdesktopIconView.view:selected, .xfdesktop-icon-view.view:selected {
  color: #FFFFFF;
  background-color: rgba(0, 177, 64, 0.55);
}
EOF
cp $INC/usr/share/themes/ReplyTotem/gtk-3.0/gtk.css $INC/usr/share/themes/ReplyTotem/gtk-3.0/gtk-dark.css

# -----------------------------------------------------------------------------
# 5. Configurazione XFCE preimpostata (in /etc/skel)
# -----------------------------------------------------------------------------
w $XFCONF/xsettings.xml <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<channel name="xsettings" version="1.0">
  <property name="Net" type="empty">
    <property name="ThemeName" type="string" value="ReplyTotem"/>
    <property name="IconThemeName" type="string" value="Papirus-Dark"/>
    <property name="EnableEventSounds" type="bool" value="false"/>
    <property name="EnableInputFeedbackSounds" type="bool" value="false"/>
  </property>
  <property name="Xft" type="empty">
    <property name="Antialias" type="int" value="1"/>
    <property name="Hinting" type="int" value="1"/>
    <property name="HintStyle" type="string" value="hintslight"/>
    <property name="RGBA" type="string" value="rgb"/>
  </property>
  <property name="Gtk" type="empty">
    <property name="FontName" type="string" value="Inter 10"/>
    <property name="MonospaceFontName" type="string" value="DejaVu Sans Mono 10"/>
    <property name="CursorThemeName" type="string" value="Adwaita"/>
    <property name="CursorThemeSize" type="int" value="24"/>
    <property name="ButtonImages" type="bool" value="true"/>
    <property name="MenuImages" type="bool" value="true"/>
    <property name="DecorationLayout" type="string" value="menu:minimize,maximize,close"/>
    <property name="DialogsUseHeader" type="bool" value="false"/>
  </property>
</channel>
EOF

w $XFCONF/xfwm4.xml <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<channel name="xfwm4" version="1.0">
  <property name="general" type="empty">
    <property name="theme" type="string" value="ReplyTotem"/>
    <property name="title_font" type="string" value="Inter Bold 10"/>
    <property name="title_alignment" type="string" value="center"/>
    <property name="button_layout" type="string" value="O|HMC"/>
    <property name="use_compositing" type="bool" value="true"/>
    <property name="show_frame_shadow" type="bool" value="true"/>
    <property name="show_popup_shadow" type="bool" value="true"/>
    <property name="workspace_count" type="int" value="1"/>
    <property name="placement_mode" type="string" value="center"/>
    <property name="snap_to_border" type="bool" value="true"/>
    <property name="tile_on_move" type="bool" value="true"/>
    <property name="cycle_preview" type="bool" value="true"/>
    <property name="wrap_windows" type="bool" value="false"/>
  </property>
</channel>
EOF

w $XFCONF/xfce4-session.xml <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<channel name="xfce4-session" version="1.0">
  <property name="general" type="empty">
    <property name="SaveOnExit" type="bool" value="false"/>
  </property>
</channel>
EOF

# Pannello unico in basso, stile taskbar:
# [Menu] | Totem Browser Thunar Terminale | finestre aperte ...... tray Volume Batteria Notifiche | Ora | Desktop
w $XFCONF/xfce4-panel.xml <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<channel name="xfce4-panel" version="1.0">
  <property name="configver" type="int" value="2"/>
  <property name="panels" type="array">
    <value type="int" value="1"/>
    <property name="dark-mode" type="bool" value="true"/>
    <property name="panel-1" type="empty">
      <property name="position" type="string" value="p=10;x=0;y=0"/>
      <property name="length" type="uint" value="100"/>
      <property name="position-locked" type="bool" value="true"/>
      <property name="mode" type="uint" value="0"/>
      <property name="size" type="uint" value="44"/>
      <property name="icon-size" type="uint" value="24"/>
      <property name="enter-opacity" type="uint" value="100"/>
      <property name="leave-opacity" type="uint" value="100"/>
      <property name="background-style" type="uint" value="1"/>
      <property name="background-rgba" type="array">
        <value type="double" value="0.039216"/>
        <value type="double" value="0.039216"/>
        <value type="double" value="0.039216"/>
        <value type="double" value="0.970000"/>
      </property>
      <property name="plugin-ids" type="array">
        <value type="int" value="1"/>
        <value type="int" value="2"/>
        <value type="int" value="3"/>
        <value type="int" value="4"/>
        <value type="int" value="5"/>
        <value type="int" value="6"/>
        <value type="int" value="7"/>
        <value type="int" value="8"/>
        <value type="int" value="9"/>
        <value type="int" value="10"/>
        <value type="int" value="11"/>
        <value type="int" value="12"/>
        <value type="int" value="13"/>
        <value type="int" value="14"/>
        <value type="int" value="15"/>
      </property>
    </property>
  </property>
  <property name="plugins" type="empty">
    <property name="plugin-1" type="string" value="whiskermenu"/>
    <property name="plugin-2" type="string" value="separator">
      <property name="style" type="uint" value="0"/>
      <property name="expand" type="bool" value="false"/>
    </property>
    <property name="plugin-3" type="string" value="launcher">
      <property name="items" type="array">
        <value type="string" value="totem-browser.desktop"/>
      </property>
    </property>
    <property name="plugin-4" type="string" value="launcher">
      <property name="items" type="array">
        <value type="string" value="thunar.desktop"/>
      </property>
    </property>
    <property name="plugin-5" type="string" value="launcher">
      <property name="items" type="array">
        <value type="string" value="xfce4-terminal.desktop"/>
      </property>
    </property>
    <property name="plugin-6" type="string" value="separator">
      <property name="style" type="uint" value="1"/>
      <property name="expand" type="bool" value="false"/>
    </property>
    <property name="plugin-7" type="string" value="tasklist">
      <property name="show-labels" type="bool" value="true"/>
      <property name="flat-buttons" type="bool" value="true"/>
      <property name="show-handle" type="bool" value="false"/>
      <property name="grouping" type="uint" value="0"/>
      <property name="middle-click" type="uint" value="1"/>
    </property>
    <property name="plugin-8" type="string" value="separator">
      <property name="style" type="uint" value="0"/>
      <property name="expand" type="bool" value="true"/>
    </property>
    <property name="plugin-9" type="string" value="systray">
      <property name="square-icons" type="bool" value="true"/>
    </property>
    <property name="plugin-10" type="string" value="pulseaudio">
      <property name="enable-keyboard-shortcuts" type="bool" value="true"/>
      <property name="mixer-command" type="string" value="pavucontrol"/>
    </property>
    <property name="plugin-11" type="string" value="power-manager-plugin"/>
    <property name="plugin-12" type="string" value="notification-plugin"/>
    <property name="plugin-13" type="string" value="separator">
      <property name="style" type="uint" value="0"/>
      <property name="expand" type="bool" value="false"/>
    </property>
    <property name="plugin-14" type="string" value="clock">
      <property name="mode" type="uint" value="2"/>
      <property name="digital-layout" type="uint" value="1"/>
      <property name="digital-time-format" type="string" value="%H:%M"/>
      <property name="digital-date-format" type="string" value="%d/%m/%Y"/>
      <property name="digital-format" type="string" value="%H:%M"/>
      <property name="tooltip-format" type="string" value="%A %d %B %Y"/>
    </property>
    <property name="plugin-15" type="string" value="showdesktop"/>
  </property>
</channel>
EOF

# Desktop: sfondo Reply Totem (monitor più comuni; gli altri li imposta
# totem-session-setup al login) + icone Home/Cestino/dispositivi rimovibili
{
    echo '<?xml version="1.0" encoding="UTF-8"?>'
    echo '<channel name="xfce4-desktop" version="1.0">'
    echo '  <property name="backdrop" type="empty">'
    echo '    <property name="single-workspace-mode" type="bool" value="true"/>'
    echo '    <property name="single-workspace-number" type="int" value="0"/>'
    echo '    <property name="screen0" type="empty">'
    for mon in 0 Virtual-1 Virtual1 eDP-1 eDP1 eDP-1-1 HDMI-1 HDMI-A-1 HDMI-A-0 DP-1 DP-2 VGA-1 LVDS-1 Default; do
        echo "      <property name=\"monitor${mon}\" type=\"empty\">"
        echo '        <property name="workspace0" type="empty">'
        echo '          <property name="color-style" type="int" value="0"/>'
        echo '          <property name="image-style" type="int" value="5"/>'
        echo '          <property name="last-image" type="string" value="/usr/share/backgrounds/reply-totem/reply-totem-default.png"/>'
        echo '          <property name="rgba1" type="array">'
        echo '            <value type="double" value="0.039216"/><value type="double" value="0.039216"/>'
        echo '            <value type="double" value="0.039216"/><value type="double" value="1.000000"/>'
        echo '          </property>'
        echo '        </property>'
        echo '      </property>'
    done
    echo '    </property>'
    echo '  </property>'
    echo '  <property name="desktop-icons" type="empty">'
    echo '    <property name="style" type="int" value="2"/>'
    echo '    <property name="icon-size" type="uint" value="48"/>'
    echo '    <property name="file-icons" type="empty">'
    echo '      <property name="show-home" type="bool" value="true"/>'
    echo '      <property name="show-filesystem" type="bool" value="false"/>'
    echo '      <property name="show-removable" type="bool" value="true"/>'
    echo '      <property name="show-trash" type="bool" value="true"/>'
    echo '    </property>'
    echo '  </property>'
    echo '</channel>'
} | w $XFCONF/xfce4-desktop.xml

w $SKEL/.config/xfce4/panel/whiskermenu-1.rc <<'EOF'
favorites=totem-install.desktop,totem-browser.desktop,totem-social.desktop,thunar.desktop,xfce4-terminal.desktop,org.xfce.mousepad.desktop,gparted.desktop,xfce-settings-manager.desktop
recent=
button-title=Reply Totem
button-icon=/usr/share/reply-totem/logo.png
button-single-row=false
show-button-title=true
show-button-icon=true
launcher-show-name=true
launcher-show-description=true
launcher-show-tooltip=true
item-icon-size=2
hover-switch-category=false
category-show-name=true
category-icon-size=1
view-mode=1
default-category=0
recent-items-max=10
favorites-in-recent=true
position-search-alternate=true
position-commands-alternate=false
position-categories-alternate=true
stay-on-focus-out=false
confirm-session-command=true
menu-width=560
menu-height=580
menu-opacity=100
command-settings=xfce4-settings-manager
show-command-settings=true
command-lockscreen=xflock4
show-command-lockscreen=false
command-switchuser=dm-tool switch-to-greeter
show-command-switchuser=false
command-logoutuser=xfce4-session-logout --logout --fast
show-command-logoutuser=false
command-restart=xfce4-session-logout --reboot --fast
show-command-restart=true
command-shutdown=xfce4-session-logout --halt --fast
show-command-shutdown=true
command-suspend=xfce4-session-logout --suspend
show-command-suspend=false
command-hibernate=xfce4-session-logout --hibernate
show-command-hibernate=false
command-logout=xfce4-session-logout
show-command-logout=true
command-menueditor=menulibre
show-command-menueditor=false
command-profile=mugshot
show-command-profile=false
search-actions=0
EOF

# Terminale nero/verde (xfce4-terminal ≥1.1 migra automaticamente terminalrc in xfconf)
w $SKEL/.config/xfce4/terminal/terminalrc <<'EOF'
[Configuration]
FontName=DejaVu Sans Mono 10
MiscDefaultGeometry=130x46
MiscMenubarDefault=FALSE
MiscToolbarDefault=FALSE
MiscCursorShape=TERMINAL_CURSOR_SHAPE_IBEAM
MiscCursorBlinks=TRUE
MiscConfirmClose=TRUE
ScrollingBar=TERMINAL_SCROLLBAR_RIGHT
ScrollingLines=10000
TitleMode=TERMINAL_TITLE_REPLACE
BackgroundMode=TERMINAL_BACKGROUND_SOLID
ColorForeground=#EDEDED
ColorBackground=#0A0A0A
ColorCursor=#00B140
ColorCursorUseDefault=FALSE
ColorBold=#00B140
ColorBoldUseDefault=FALSE
ColorBoldIsBright=TRUE
ColorSelection=#0A0A0A
ColorSelectionBackground=#00B140
ColorSelectionUseDefault=FALSE
ColorPalette=#121212;#E5484D;#00B140;#E5C07B;#3E8EF7;#B68BFF;#2EC4B6;#D8D8D8;#4A4A4A;#FF6B6E;#3DDC74;#FFD54F;#6AA9FF;#CDB4FF;#5EE1D4;#FFFFFF
TabActivityColor=#00B140
EOF

w $SKEL/.config/gtk-3.0/settings.ini <<'EOF'
[Settings]
gtk-theme-name=ReplyTotem
gtk-icon-theme-name=Papirus-Dark
gtk-font-name=Inter 10
gtk-cursor-theme-name=Adwaita
gtk-application-prefer-dark-theme=true
EOF

w $SKEL/.config/mimeapps.list <<'EOF'
[Default Applications]
text/html=totem-browser.desktop
x-scheme-handler/http=totem-browser.desktop
x-scheme-handler/https=totem-browser.desktop
application/pdf=totem-browser.desktop
inode/directory=thunar.desktop
text/plain=org.xfce.mousepad.desktop
image/png=org.xfce.ristretto.desktop
image/jpeg=org.xfce.ristretto.desktop
image/gif=org.xfce.ristretto.desktop
image/webp=org.xfce.ristretto.desktop
video/mp4=org.xfce.Parole.desktop
video/x-matroska=org.xfce.Parole.desktop
audio/mpeg=org.xfce.Parole.desktop
application/zip=xarchiver.desktop
EOF

# Script eseguito a ogni login XFCE: sfondo su TUTTI i monitor collegati,
# tasto Windows/Super → menu, cartelle utente.
wx $INC/usr/local/bin/totem-session-setup <<'EOF'
#!/bin/bash
# Reply Totem Linux — impostazioni di sessione (avviato da /etc/xdg/autostart)
command -v xfconf-query >/dev/null 2>&1 || exit 0
sleep 2

SYS_BG=/usr/share/backgrounds/reply-totem
MARK="$HOME/.config/reply-totem/session-initialized"
FIRST=0; [ -e "$MARK" ] || FIRST=1

# Cartelle utente (Immagini, Scrivania...) e cartella sfondi personale:
# gli sfondi Reply Totem sono collegati qui e l'utente può aggiungerne di suoi
command -v xdg-user-dirs-update >/dev/null 2>&1 && xdg-user-dirs-update
PIC=$(xdg-user-dir PICTURES 2>/dev/null); { [ -n "$PIC" ] && [ "$PIC" != "$HOME" ]; } || PIC="$HOME/Immagini"
SF="$PIC/Sfondi"
mkdir -p "$SF"
for f in "$SYS_BG"/*; do
    [ -e "$f" ] || continue
    [ -e "$SF/$(basename "$f")" ] || ln -s "$f" "$SF/$(basename "$f")"
done
[ -e "$SF/LEGGIMI.txt" ] || cat > "$SF/LEGGIMI.txt" <<'TXT'
Sfondi di Reply Totem Linux

Copia in questa cartella le tue immagini (JPG o PNG): compariranno subito in
Impostazioni → Scrivania, insieme agli sfondi ufficiali Reply Totem.
In alternativa: tasto destro su un'immagine in Thunar → "Imposta come sfondo".
TXT
WALL="$SF/reply-totem-default.png"; [ -r "$WALL" ] || WALL="$SYS_BG/reply-totem-default.png"

if command -v xrandr >/dev/null 2>&1 && [ -r "$WALL" ]; then
    for mon in $(xrandr --query 2>/dev/null | awk '/ connected/{print $1}'); do
        base="/backdrop/screen0/monitor${mon}/workspace0"
        # alla prima sessione punta alla cartella personale; poi rispetta la scelta dell'utente
        if [ "$FIRST" = 0 ] && xfconf-query -c xfce4-desktop -p "$base/last-image" >/dev/null 2>&1; then
            continue
        fi
        xfconf-query -c xfce4-desktop -p "$base/last-image"  -n -t string -s "$WALL"
        xfconf-query -c xfce4-desktop -p "$base/image-style" -n -t int    -s 5
        xfconf-query -c xfce4-desktop -p "$base/color-style" -n -t int    -s 0
    done
fi

if [ "$FIRST" = 1 ]; then
    xfconf-query -c xfce4-keyboard-shortcuts -p "/commands/custom/Super_L" -n -t string -s "xfce4-popup-whiskermenu"
    xfconf-query -c xfce4-keyboard-shortcuts -p "/commands/custom/<Super>e" -n -t string -s "thunar"
    mkdir -p "$(dirname "$MARK")" && touch "$MARK"
fi

# Solo nel sistema live: icona "Installa Reply Totem Linux" sulla scrivania
if grep -qw 'boot=live' /proc/cmdline 2>/dev/null && [ -f /usr/share/applications/totem-install.desktop ]; then
    DESK=$(xdg-user-dir DESKTOP 2>/dev/null); [ -n "$DESK" ] && [ "$DESK" != "$HOME" ] || DESK="$HOME/Scrivania"
    mkdir -p "$DESK"
    IC="$DESK/totem-install.desktop"
    if [ ! -e "$IC" ]; then
        cp /usr/share/applications/totem-install.desktop "$IC"
        chmod 0755 "$IC"
        command -v gio >/dev/null 2>&1 && \
            gio set "$IC" metadata::xfce-exe-checksum "$(sha256sum "$IC" | cut -d' ' -f1)" 2>/dev/null || true
    fi
fi
exit 0
EOF

w $INC/etc/xdg/autostart/totem-session-setup.desktop <<'EOF'
[Desktop Entry]
Type=Application
Name=Reply Totem Session Setup
Comment=Applica sfondo e scorciatoie Reply Totem
Exec=/usr/local/bin/totem-session-setup
OnlyShowIn=XFCE;
NoDisplay=true
X-GNOME-Autostart-enabled=true
EOF

# Firefox: niente telemetria/prima esecuzione, contenuti in modalità scura
w $INC/etc/firefox-esr/policies/policies.json <<'EOF'
{
  "policies": {
    "DisableTelemetry": true,
    "DisableFirefoxStudies": true,
    "DontCheckDefaultBrowser": true,
    "NoDefaultBookmarks": true,
    "DisplayBookmarksToolbar": "always",
    "Homepage": { "URL": "https://www.replytotem.com/", "StartPage": "homepage" },
    "Bookmarks": [
      { "Title": "Reply Totem",  "URL": "https://www.replytotem.com/",            "Placement": "toolbar" },
      { "Title": "News",         "URL": "https://www.replytotem.com/news/",       "Placement": "toolbar" },
      { "Title": "Gaming House", "URL": "https://www.replytotem.com/gaming-house/", "Placement": "toolbar" },
      { "Title": "Media Kit",    "URL": "https://www.replytotem.com/media-kit/",  "Placement": "toolbar" },
      { "Title": "Store",        "URL": "https://store.replytotem.com/",          "Placement": "toolbar" },
      { "Title": "Brawl Stars",  "URL": "https://supercell.com/en/games/brawlstars/", "Placement": "toolbar" }
    ],
    "OverrideFirstRunPage": "",
    "OverridePostUpdatePage": "",
    "Preferences": {
      "browser.theme.content-theme": { "Value": 0, "Status": "default" },
      "browser.theme.toolbar-theme": { "Value": 0, "Status": "default" },
      "layout.css.prefers-color-scheme.content-override": { "Value": 0, "Status": "default" }
    }
  }
}
EOF
mkdir -p $INC/etc/firefox/policies
cp $INC/etc/firefox-esr/policies/policies.json $INC/etc/firefox/policies/policies.json

# --- Totem Browser: Firefox ESR con nome, icona e colori Reply Totem ----------
wx $INC/usr/local/bin/totem-browser <<'EOF'
#!/bin/sh
# Totem Browser — motore Firefox ESR, identità Reply Totem
exec /usr/bin/firefox-esr --class TotemBrowser "$@"
EOF

w $INC/usr/share/icons/hicolor/scalable/apps/totem-browser.svg <<EOF
<svg xmlns="http://www.w3.org/2000/svg" width="256" height="256" viewBox="0 0 256 256">
  <circle cx="128" cy="128" r="118" fill="#0A0A0A" stroke="#00B140" stroke-width="10"/>
  <g fill="none" stroke="#00B140" stroke-opacity="0.35" stroke-width="4">
    <ellipse cx="128" cy="128" rx="56" ry="113"/>
    <path d="M15 128H241M32 70H224M32 186H224"/>
  </g>
  $(logo_img 50 50 156)
</svg>
EOF
mkdir -p $INC/usr/share/pixmaps
cp $INC/usr/share/icons/hicolor/scalable/apps/totem-browser.svg $INC/usr/share/pixmaps/totem-browser.svg

w $INC/usr/share/applications/totem-browser.desktop <<'EOF'
[Desktop Entry]
Version=1.0
Type=Application
Name=Totem Browser
GenericName=Browser web
Comment=Naviga sul web con il browser di Reply Totem
Exec=/usr/local/bin/totem-browser %u
Icon=totem-browser
Terminal=false
StartupNotify=true
StartupWMClass=TotemBrowser
Categories=Network;WebBrowser;
Keywords=internet;web;browser;firefox;totem;
MimeType=text/html;text/xml;application/xhtml+xml;application/pdf;x-scheme-handler/http;x-scheme-handler/https;
Actions=new-window;private-window;

[Desktop Action new-window]
Name=Nuova finestra
Exec=/usr/local/bin/totem-browser --new-window

[Desktop Action private-window]
Name=Nuova finestra anonima
Exec=/usr/local/bin/totem-browser --private-window
EOF

# Browser predefinito per "Applicazioni preferite" di XFCE (exo-open)
w $INC/usr/share/xfce4/helpers/totem-browser.desktop <<'EOF'
[Desktop Entry]
Version=1.0
Type=X-XFCE-Helper
Name=Totem Browser
Icon=totem-browser
X-XFCE-Category=WebBrowser
X-XFCE-Binaries=totem-browser;
X-XFCE-Commands=/usr/local/bin/totem-browser;
X-XFCE-CommandsWithParameter=/usr/local/bin/totem-browser "%s";
EOF
w $SKEL/.config/xfce4/helpers.rc <<'EOF'
WebBrowser=totem-browser
EOF

# --- Totem Social: tutti i canali ufficiali Reply Totem ----------------------
w $INC/usr/share/reply-totem/social/index.html <<'EOF'
<!DOCTYPE html>
<html lang="it">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Totem Social</title>
<style>
  :root { --g:#00B140; --g2:#3DDC74; --bg:#0A0A0A; --card:#141414; --line:#262626; --fg:#E8E8E8; --dim:#9A9A9A; }
  * { box-sizing: border-box; }
  body { margin:0; min-height:100vh; background:radial-gradient(ellipse at top,#0f2417 0%,var(--bg) 60%);
         color:var(--fg); font-family:Inter,"DejaVu Sans",sans-serif; }
  header { text-align:center; padding:40px 20px 18px; }
  header img { width:120px; height:120px; }
  h1 { margin:14px 0 4px; font-size:32px; letter-spacing:4px; font-weight:800;
       background:linear-gradient(#3DDC74,#00B140 45%,#008F33); -webkit-background-clip:text; background-clip:text; color:transparent; }
  header p { margin:0; color:var(--dim); letter-spacing:2px; font-size:14px; }
  main { max-width:980px; margin:0 auto; padding:18px 20px 40px;
         display:grid; grid-template-columns:repeat(auto-fill,minmax(280px,1fr)); gap:14px; }
  a.card { display:flex; align-items:center; gap:16px; padding:16px 18px; border-radius:14px; text-decoration:none;
           background:var(--card); border:1px solid var(--line); color:var(--fg); transition:.15s; }
  a.card:hover { border-color:var(--g); transform:translateY(-2px); box-shadow:0 6px 22px rgba(0,177,64,.18); }
  .badge { flex:none; width:48px; height:48px; border-radius:12px; display:grid; place-items:center;
           font-weight:800; font-size:18px; color:#fff; }
  .name { font-weight:700; font-size:17px; }
  .handle { color:var(--dim); font-size:13px; margin-top:2px; }
  .arrow { margin-left:auto; color:var(--g); font-size:20px; }
  h2 { grid-column:1/-1; margin:14px 0 0; font-size:13px; letter-spacing:3px; color:var(--g2); text-transform:uppercase; }
  footer { text-align:center; color:#5a5a5a; font-size:12px; padding-bottom:28px; }
</style>
</head>
<body>
<header>
  <img src="../logo.png" alt="Reply Totem">
  <h1>REPLY TOTEM</h1>
  <p>TUTTI I CANALI UFFICIALI</p>
</header>
<main>
  <h2>Social</h2>
  <a class="card" href="https://www.instagram.com/reply_totem/"><span class="badge" style="background:linear-gradient(45deg,#F58529,#DD2A7B,#8134AF)">IG</span><span><div class="name">Instagram</div><div class="handle">@reply_totem</div></span><span class="arrow">›</span></a>
  <a class="card" href="https://tiktok.com/@reply_totem"><span class="badge" style="background:#111;border:2px solid #25F4EE;color:#FE2C55">TT</span><span><div class="name">TikTok</div><div class="handle">@reply_totem</div></span><span class="arrow">›</span></a>
  <a class="card" href="https://youtube.com/@replytotem"><span class="badge" style="background:#FF0000">▶</span><span><div class="name">YouTube</div><div class="handle">@replytotem</div></span><span class="arrow">›</span></a>
  <a class="card" href="https://www.twitch.tv/reply_totem"><span class="badge" style="background:#9146FF">TW</span><span><div class="name">Twitch</div><div class="handle">reply_totem</div></span><span class="arrow">›</span></a>
  <a class="card" href="https://x.com/reply_totem"><span class="badge" style="background:#000;border:2px solid #444">X</span><span><div class="name">X</div><div class="handle">@reply_totem</div></span><span class="arrow">›</span></a>
  <a class="card" href="https://discord.gg/replytotem"><span class="badge" style="background:#5865F2">DC</span><span><div class="name">Discord</div><div class="handle">discord.gg/replytotem</div></span><span class="arrow">›</span></a>
  <a class="card" href="https://www.facebook.com/ReplyTotem/"><span class="badge" style="background:#1877F2">f</span><span><div class="name">Facebook</div><div class="handle">ReplyTotem</div></span><span class="arrow">›</span></a>
  <a class="card" href="https://www.linkedin.com/company/reply-totem/"><span class="badge" style="background:#0A66C2">in</span><span><div class="name">LinkedIn</div><div class="handle">Reply Totem</div></span><span class="arrow">›</span></a>
  <h2>Reply Totem</h2>
  <a class="card" href="https://www.replytotem.com/"><span class="badge" style="background:#00B140">RT</span><span><div class="name">Sito ufficiale</div><div class="handle">replytotem.com</div></span><span class="arrow">›</span></a>
  <a class="card" href="https://store.replytotem.com/"><span class="badge" style="background:#008F33">🛒</span><span><div class="name">Store</div><div class="handle">store.replytotem.com</div></span><span class="arrow">›</span></a>
  <a class="card" href="https://www.replytotem.com/news/"><span class="badge" style="background:#1E1E1E;border:2px solid #00B140;color:#3DDC74">N</span><span><div class="name">News</div><div class="handle">replytotem.com/news</div></span><span class="arrow">›</span></a>
  <a class="card" href="https://www.replytotem.com/gaming-house/"><span class="badge" style="background:#1E1E1E;border:2px solid #00B140;color:#3DDC74">GH</span><span><div class="name">Gaming House</div><div class="handle">replytotem.com/gaming-house</div></span><span class="arrow">›</span></a>
</main>
<footer>Reply Totem Linux · link presi da replytotem.com</footer>
</body>
</html>
EOF

w $INC/usr/share/icons/hicolor/scalable/apps/totem-social.svg <<EOF
<svg xmlns="http://www.w3.org/2000/svg" width="256" height="256" viewBox="0 0 256 256">
  <rect x="8" y="8" width="240" height="240" rx="56" fill="#0A0A0A" stroke="#00B140" stroke-width="10"/>
  <g stroke="#00B140" stroke-width="12" stroke-linecap="round">
    <line x1="84" y1="128" x2="172" y2="76"/><line x1="84" y1="128" x2="172" y2="180"/>
  </g>
  <circle cx="84" cy="128" r="30" fill="#3DDC74"/>
  <circle cx="172" cy="76" r="30" fill="#00B140"/>
  <circle cx="172" cy="180" r="30" fill="#008F33"/>
  $(logo_img 160 160 76)
</svg>
EOF

w $INC/usr/share/applications/totem-social.desktop <<'EOF'
[Desktop Entry]
Version=1.0
Type=Application
Name=Totem Social
GenericName=Social di Reply Totem
Comment=Instagram, TikTok, YouTube, Twitch, X, Discord e tutti i canali ufficiali Reply Totem
Exec=/usr/local/bin/totem-browser --new-window file:///usr/share/reply-totem/social/index.html
Icon=totem-social
Terminal=false
StartupNotify=true
Categories=Network;
Keywords=reply;totem;social;instagram;tiktok;youtube;twitch;discord;
EOF

# --- Installer su disco: Calamares con grafica Reply Totem --------------------
w $INC/usr/share/icons/hicolor/scalable/apps/totem-install.svg <<EOF
<svg xmlns="http://www.w3.org/2000/svg" width="256" height="256" viewBox="0 0 256 256">
  <rect x="8" y="8" width="240" height="240" rx="56" fill="#0A0A0A" stroke="#00B140" stroke-width="10"/>
  $(logo_img 28 22 150)
  <circle cx="186" cy="186" r="50" fill="#00B140"/>
  <path d="M186 156v50M164 186l22 22 22-22" fill="none" stroke="#0A0A0A" stroke-width="12" stroke-linecap="round" stroke-linejoin="round"/>
</svg>
EOF

wx $INC/usr/local/bin/totem-install <<'EOF'
#!/bin/sh
# Avvia l'installer Calamares di Reply Totem Linux (solo dal sistema live)
if ! grep -qw 'boot=live' /proc/cmdline; then
    notify-send -i totem-install "Reply Totem Linux" "Il sistema è già installato su questo computer." 2>/dev/null
    exit 1
fi
# Il fstab del sistema live confonderebbe il partizionamento
[ -e /etc/fstab ] && sudo -n mv /etc/fstab /etc/fstab.orig.calamares 2>/dev/null
xhost +si:localuser:root >/dev/null 2>&1
if sudo -n true 2>/dev/null; then
    sudo -E HOME=/root QT_AUTO_SCREEN_SCALE_FACTOR=1 calamares "$@"
else
    pkexec env DISPLAY="$DISPLAY" XAUTHORITY="$XAUTHORITY" QT_AUTO_SCREEN_SCALE_FACTOR=1 calamares "$@"
fi
xhost -si:localuser:root >/dev/null 2>&1
[ -e /etc/fstab.orig.calamares ] && sudo -n mv /etc/fstab.orig.calamares /etc/fstab 2>/dev/null
exit 0
EOF

w $INC/usr/share/applications/totem-install.desktop <<'EOF'
[Desktop Entry]
Version=1.0
Type=Application
Name=Installa Reply Totem Linux
GenericName=Installazione del sistema
Comment=Installa Reply Totem Linux sul disco di questo computer
Exec=/usr/local/bin/totem-install
Icon=totem-install
Terminal=false
StartupNotify=true
Categories=System;
Keywords=installa;installer;calamares;disco;
EOF

CAL=$INC/etc/calamares
w $CAL/settings.conf <<'EOF'
---
modules-search: [ local, /usr/lib/calamares/modules ]
instances:
- id: cleanup
  module: shellprocess
  config: shellprocess-cleanup.conf
sequence:
- show:
  - welcome
  - locale
  - keyboard
  - partition
  - users
  - summary
- exec:
  - partition
  - mount
  - unpackfs
  - machineid
  - fstab
  - locale
  - keyboard
  - localecfg
  - users
  - displaymanager
  - networkcfg
  - hwclock
  - shellprocess@cleanup
  - grubcfg
  - bootloader
  - plymouthcfg
  - initramfscfg
  - initramfs
  - umount
- show:
  - finished
branding: reply-totem
prompt-install: true
dont-chroot: false
oem-setup: false
disable-cancel: false
disable-cancel-during-exec: false
quit-at-end: false
EOF

w $CAL/modules/welcome.conf <<'EOF'
---
showSupportUrl:      false
showKnownIssuesUrl:  false
showReleaseNotesUrl: false
showDonateUrl:       false
requirements:
    requiredStorage: 8
    requiredRam:     1.0
    check:    [ storage, ram, power, root ]
    required: [ storage, ram, root ]
EOF

w $CAL/modules/locale.conf <<'EOF'
---
region: "Europe"
zone: "Rome"
localeGenPath: "/etc/locale.gen"
EOF

w $CAL/modules/partition.conf <<'EOF'
---
efi:
    mountPoint: "/boot/efi"
    recommendedSize: 512MiB
    minimumSize: 300MiB
    label: "EFI"
userSwapChoices: [ none, small, suspend, file ]
initialSwapChoice: file
drawNestedPartitions: false
alwaysShowPartitionLabels: true
initialPartitioningChoice: none
defaultFileSystemType: "ext4"
availableFileSystemTypes: [ "ext4" ]
enableLuksAutomatedPartitioning: false
EOF

w $CAL/modules/mount.conf <<'EOF'
---
extraMounts:
    - device: proc
      fs: proc
      mountPoint: /proc
    - device: sys
      fs: sysfs
      mountPoint: /sys
    - device: /dev
      mountPoint: /dev
      options: [ bind ]
    - device: tmpfs
      fs: tmpfs
      mountPoint: /run
    - device: /run/udev
      mountPoint: /run/udev
      options: [ bind ]
    - device: efivarfs
      fs: efivarfs
      mountPoint: /sys/firmware/efi/efivars
      efi: true
    - device: /dev/pts
      mountPoint: /dev/pts
      options: [ bind ]
EOF

w $CAL/modules/unpackfs.conf <<'EOF'
---
unpack:
    -   source: "/run/live/medium/live/filesystem.squashfs"
        sourcefs: "squashfs"
        destination: ""
EOF

w $CAL/modules/fstab.conf <<'EOF'
---
mountOptions:
    default: defaults,noatime
    efi: defaults,umask=0077
ssdExtraMountOptions:
    ext4: discard
    swap: discard
crypttabOptions: luks,discard
EOF

w $CAL/modules/machineid.conf <<'EOF'
---
systemd: true
dbus: true
dbus-symlink: true
entropy-copy: true
entropy-files:
    - /var/lib/systemd/random-seed
EOF

w $CAL/modules/users.conf <<'EOF'
---
userGroup: users
defaultGroups:
    - cdrom
    - floppy
    - sudo
    - audio
    - dip
    - video
    - plugdev
    - netdev
    - bluetooth
autologinGroup: autologin
doAutologin: false
sudoersGroup: sudo
setRootPassword: false
doReusePassword: true
passwordRequirements:
    nonempty: true
    minLength: -1
    maxLength: -1
allowWeakPasswords: true
allowWeakPasswordsDefault: true
user:
    shell: /bin/bash
    forbidden_names: [ root, totem-live ]
hostname:
    location: EtcFile
    writeHostsFile: true
    template: "reply-totem"
EOF

w $CAL/modules/displaymanager.conf <<'EOF'
---
displaymanagers:
  - lightdm
basicSetup: false
sysconfigSetup: false
EOF

w $CAL/modules/shellprocess-cleanup.conf <<'EOF'
---
dontChroot: false
timeout: 1200
script:
    - "-rm -f /usr/share/applications/totem-install.desktop /usr/local/bin/totem-install"
    - "-rm -f /usr/share/icons/hicolor/scalable/apps/totem-install.svg"
    - "-rm -f /etc/sudoers.d/live /etc/fstab.orig.calamares"
    # Pacchetti che servono solo al sistema live: un'unica rimozione
    # (molto più veloce del modulo "packages", che lancia autoremove a ogni pacchetto)
    - command: "-env DEBIAN_FRONTEND=noninteractive apt-get purge -y -q live-boot live-boot-initramfs-tools live-config live-config-systemd calamares"
      timeout: 1200
    - command: "-env DEBIAN_FRONTEND=noninteractive apt-get autoremove --purge -y -q"
      timeout: 1200
    - "-rm -rf /etc/calamares"
EOF

w $CAL/modules/grubcfg.conf <<'EOF'
---
overwrite: false
keepDistributor: false
prefer_grub_d: false
defaults:
    GRUB_TIMEOUT: 5
    GRUB_DEFAULT: "saved"
    GRUB_DISABLE_SUBMENU: true
    GRUB_TERMINAL_OUTPUT: "gfxterm"
    GRUB_DISABLE_RECOVERY: true
    GRUB_DISABLE_OS_PROBER: false
always_use_defaults: false
EOF

w $CAL/modules/bootloader.conf <<'EOF'
---
efiBootLoader: "grub"
kernelSearchPath: "/boot"
kernelName: "vmlinuz"
timeout: "5"
grubInstall: "grub-install"
grubMkconfig: "grub-mkconfig"
grubCfg: "/boot/grub/grub.cfg"
grubProbe: "grub-probe"
efiBootMgr: "efibootmgr"
installEFIFallback: true
EOF

w $CAL/modules/plymouthcfg.conf <<'EOF'
---
plymouth_theme: reply-totem
EOF

w $CAL/modules/finished.conf <<'EOF'
---
restartNowMode: user-checked
restartNowCommand: "systemctl -i reboot"
notifyOnFinished: false
EOF

CB=$CAL/branding/reply-totem
w $CB/branding.desc <<'EOF'
---
componentName: reply-totem
welcomeStyleCalamares: false
welcomeExpandingLogo: true
windowExpanding: normal
windowSize: 900px,620px
windowPlacement: center
sidebar: widget
navigation: widget
strings:
    productName:         Reply Totem Linux
    shortProductName:    Reply Totem
    version:             1.0
    shortVersion:        1.0
    versionedName:       Reply Totem Linux 1.0
    shortVersionedName:  Reply Totem 1.0
    bootloaderEntryName: ReplyTotem
    productUrl:          https://www.replytotem.com/
    supportUrl:          https://www.replytotem.com/
images:
    productLogo:    "logo.png"
    productIcon:    "logo.png"
    productWelcome: "welcome.png"
slideshow: "show.qml"
slideshowAPI: 2
style:
    SidebarBackground:        "#0A0A0A"
    SidebarText:              "#E8E8E8"
    SidebarTextCurrent:       "#0A0A0A"
    SidebarBackgroundCurrent: "#00B140"
EOF

w $CB/stylesheet.qss <<'EOF'
/* Calamares — palette nero/verde Reply Totem */
QWidget { background-color: #121212; color: #E8E8E8; font-size: 11pt; }
QPushButton { background-color: #1E1E1E; border: 1px solid #2E2E2E; border-radius: 6px; padding: 6px 16px; }
QPushButton:hover { border-color: #00B140; }
QPushButton:pressed, QPushButton:checked { background-color: #00B140; color: #0A0A0A; }
QPushButton:disabled { color: #5A5A5A; }
QLineEdit, QComboBox, QListView, QTreeView, QTableView, QPlainTextEdit, QTextBrowser {
  background-color: #0A0A0A; border: 1px solid #2E2E2E; border-radius: 4px;
  selection-background-color: #00B140; selection-color: #0A0A0A; }
QLineEdit:focus, QComboBox:focus { border-color: #00B140; }
QRadioButton::indicator:checked, QCheckBox::indicator:checked { background-color: #00B140; border: 1px solid #00B140; }
QProgressBar { background-color: #1E1E1E; border: none; border-radius: 4px; text-align: center; }
QProgressBar::chunk { background-color: #00B140; border-radius: 4px; }
#sidebarApp, #sidebarMenuApp { background-color: #0A0A0A; }
EOF

w $CB/show.qml <<'EOF'
import QtQuick 2.0
import calamares.slideshow 1.0

Presentation {
    id: presentation

    function nextSlide() { presentation.goToNextSlide(); }

    Timer {
        id: advanceTimer
        interval: 7000
        running: presentation.activatedInCalamares
        repeat: true
        onTriggered: nextSlide()
    }

    Slide {
        Rectangle { anchors.fill: parent; color: "#0A0A0A" }
        Image {
            source: "logo.png"; width: 180; height: 180; fillMode: Image.PreserveAspectFit
            anchors.horizontalCenter: parent.horizontalCenter; y: parent.height * 0.12
        }
        Text {
            text: "Benvenuto in Reply Totem Linux"
            color: "#00B140"; font.pixelSize: 26; font.bold: true
            anchors.horizontalCenter: parent.horizontalCenter; y: parent.height * 0.62
        }
        Text {
            text: "Uniti come un totem, inarrestabili come un team."
            color: "#E8E8E8"; font.pixelSize: 16
            anchors.horizontalCenter: parent.horizontalCenter; y: parent.height * 0.74
        }
    }
    Slide {
        Rectangle { anchors.fill: parent; color: "#0A0A0A" }
        Text {
            anchors.centerIn: parent; width: parent.width * 0.8; horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap; color: "#E8E8E8"; font.pixelSize: 18; lineHeight: 1.3
            text: "<b><font color='#00B140'>Tutto pronto all'avvio</font></b><br><br>Totem Browser, Totem Social, il comando <b>ttm</b> nel terminale e gli sfondi ufficiali del media kit Reply Totem."
        }
    }
    Slide {
        Rectangle { anchors.fill: parent; color: "#0A0A0A" }
        Text {
            anchors.centerIn: parent; width: parent.width * 0.8; horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap; color: "#E8E8E8"; font.pixelSize: 18; lineHeight: 1.3
            text: "<b><font color='#00B140'>Quasi fatto</font></b><br><br>Al termine riavvia il computer e togli la chiavetta USB: Reply Totem Linux partirà dal disco."
        }
    }

    function onActivate() { presentation.currentSlide = 0; }
    function onLeave() { }
}
EOF

# GRUB del sistema installato: nome, colori e sfondo Reply Totem
w $INC/usr/share/reply-totem/grub.svg <<EOF
<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="768" viewBox="0 0 1024 768">
  <rect width="1024" height="768" fill="#0A0A0A"/>
  <rect y="764" width="1024" height="4" fill="#00B140"/>
  $(logo_img 840 584 160)
</svg>
EOF
w $INC/etc/default/grub <<'EOF'
# Reply Totem Linux — configurazione GRUB (usata dal sistema installato)
GRUB_DEFAULT=0
GRUB_TIMEOUT=5
GRUB_DISTRIBUTOR="Reply Totem Linux"
GRUB_CMDLINE_LINUX_DEFAULT="quiet splash"
GRUB_CMDLINE_LINUX=""
GRUB_TERMINAL_OUTPUT=gfxterm
GRUB_BACKGROUND=/usr/share/reply-totem/grub.png
GRUB_COLOR_NORMAL="light-gray/black"
GRUB_COLOR_HIGHLIGHT="green/black"
GRUB_DISABLE_OS_PROBER=false
EOF

# Profilo pronto in skel: barra nero/verde tramite userChrome.css
w $SKEL/.mozilla/firefox/profiles.ini <<'EOF'
[Profile0]
Name=totem
IsRelative=1
Path=totem.default
Default=1

[General]
StartWithLastProfile=1
Version=2

# 3B6073811A6ABF12 = hash del percorso di installazione /usr/lib/firefox-esr:
# senza questa sezione Firefox creerebbe un profilo nuovo ignorando totem.default
[Install3B6073811A6ABF12]
Default=totem.default
Locked=1
EOF
w $SKEL/.mozilla/firefox/installs.ini <<'EOF'
[3B6073811A6ABF12]
Default=totem.default
Locked=1
EOF
w $SKEL/.mozilla/firefox/totem.default/user.js <<'EOF'
user_pref("toolkit.legacyUserProfileCustomizations.stylesheets", true);
user_pref("browser.tabs.inTitlebar", 1);
EOF
w $SKEL/.mozilla/firefox/totem.default/chrome/userChrome.css <<'EOF'
/* Totem Browser — palette nero/verde Reply Totem */
:root {
  --toolbar-bgcolor: #141414 !important;
  --toolbar-color: #E8E8E8 !important;
  --toolbar-field-background-color: #0A0A0A !important;
  --toolbar-field-focus-background-color: #0A0A0A !important;
  --toolbar-field-color: #E8E8E8 !important;
  --toolbar-field-focus-border-color: #00B140 !important;
  --focus-outline-color: #00B140 !important;
  --tab-selected-bgcolor: #1E1E1E !important;
  --tab-loading-fill: #00B140 !important;
  --lwt-tab-line-color: #00B140 !important;
  --toolbarbutton-icon-fill-attention: #00B140 !important;
}
#navigator-toolbox { background: #0A0A0A !important; border-bottom: 2px solid #00B140 !important; }
#TabsToolbar { background: #0A0A0A !important; }
#nav-bar, #PersonalToolbar { background: #141414 !important; color: #E8E8E8 !important; }
.tab-background:is([selected], [multiselected]) { background: #1E1E1E !important; box-shadow: inset 0 2px 0 #00B140 !important; }
.tab-label[selected] { color: #3DDC74 !important; }
#urlbar[focused] > #urlbar-background { border: 1px solid #00B140 !important; outline: 1px solid #00B140 !important; }
#PersonalToolbar .bookmark-item { color: #E8E8E8 !important; }
#PersonalToolbar .bookmark-item:hover { color: #3DDC74 !important; }
EOF

# -----------------------------------------------------------------------------
# 6. LightDM nero/verde, Plymouth, identità host
# -----------------------------------------------------------------------------
w $INC/etc/lightdm/lightdm-gtk-greeter.conf <<'EOF'
[greeter]
background=/usr/share/reply-totem/login.png
user-background=false
theme-name=ReplyTotem
icon-theme-name=Papirus-Dark
cursor-theme-name=Adwaita
font-name=Inter 11
xft-antialias=true
xft-hintstyle=hintslight
xft-rgba=rgb
default-user-image=/usr/share/reply-totem/avatar.png
round-user-image=true
highlight-logged-user=true
hide-user-image=false
panel-position=bottom
position=50%,center 55%,center
indicators=~host;~spacer;~clock;~spacer;~layout;~session;~a11y;~power
clock-format=%H:%M   ·   %d/%m/%Y
EOF

w $INC/usr/share/plymouth/themes/reply-totem/reply-totem.plymouth <<'EOF'
[Plymouth Theme]
Name=Reply Totem
Description=Reply Totem Linux — avvio nero/verde
ModuleName=script

[script]
ImageDir=/usr/share/plymouth/themes/reply-totem
ScriptFile=/usr/share/plymouth/themes/reply-totem/reply-totem.script
EOF

w $INC/usr/share/plymouth/themes/reply-totem/reply-totem.script <<'EOF'
# Reply Totem Linux — tema Plymouth (script)
Window.SetBackgroundTopColor(0.039, 0.039, 0.039);
Window.SetBackgroundBottomColor(0.071, 0.071, 0.071);

logo.image = Image("logo.png");
scale = Math.Min(Window.GetWidth() * 0.40 / logo.image.GetWidth(), 1);
logo.image = logo.image.Scale(logo.image.GetWidth() * scale, logo.image.GetHeight() * scale);
logo.sprite = Sprite(logo.image);
logo.x = Window.GetX() + Window.GetWidth() / 2 - logo.image.GetWidth() / 2;
logo.y = Window.GetY() + Window.GetHeight() / 2 - logo.image.GetHeight() / 2 - 30;
logo.sprite.SetPosition(logo.x, logo.y, 10);

bar.w = Math.Int(Window.GetWidth() * 0.22);
bar.h = 4;
bar.x = Window.GetX() + Window.GetWidth() / 2 - bar.w / 2;
bar.y = logo.y + logo.image.GetHeight() + 36;
bar.bg = Sprite(Image("bar-bg.png").Scale(bar.w, bar.h));
bar.bg.SetPosition(bar.x, bar.y, 10);
bar.fg_image = Image("bar-fg.png");
bar.fg = Sprite();
bar.fg.SetPosition(bar.x, bar.y, 11);

fun progress_cb(duration, progress) {
    width = Math.Int(bar.w * progress);
    if (width < 1) width = 1;
    bar.fg.SetImage(bar.fg_image.Scale(width, bar.h));
}
Plymouth.SetBootProgressFunction(progress_cb);

tick = 0;
fun refresh_cb() {
    tick++;
    logo.sprite.SetOpacity(0.80 + 0.20 * Math.Sin(tick / 18));
}
Plymouth.SetRefreshFunction(refresh_cb);

fun quit_cb() {
    logo.sprite.SetOpacity(1);
}
Plymouth.SetQuitFunction(quit_cb);
EOF

# ping senza privilegi (socket ICMP per tutti gli utenti)
w $INC/etc/sysctl.d/50-reply-totem-ping.conf <<'EOF'
net.ipv4.ping_group_range = 0 2147483647
EOF

echo "reply-totem" | w $INC/etc/hostname
w $INC/etc/hosts <<'EOF'
127.0.0.1   localhost
127.0.1.1   reply-totem
::1         localhost ip6-localhost ip6-loopback
ff02::1     ip6-allnodes
ff02::2     ip6-allrouters
EOF

# -----------------------------------------------------------------------------
# 7. Comando globale "ttm"
# -----------------------------------------------------------------------------
wx $INC/usr/local/bin/ttm <<'TTM_EOF'
#!/usr/bin/env bash
# =============================================================================
#  ttm — Reply Totem Linux terminal splash
#  Logo ASCII verde/bianco + motto + informazioni di sistema
# =============================================================================
TTM_VERSION="1.0"
MOTTO="${TTM_MOTTO:-Uniti come un totem, inarrestabili come un team.}"

clear_screen=1
compact=0
for arg in "$@"; do
    case "$arg" in
        -n|--no-clear) clear_screen=0 ;;
        -c|--compact)  compact=1 ;;
        -v|--version)  echo "ttm $TTM_VERSION — Reply Totem Linux"; exit 0 ;;
        -h|--help)
            cat <<'USAGE'
ttm — splash di Reply Totem Linux

Uso: ttm [opzioni]
  -n, --no-clear   non pulisce lo schermo prima di stampare
  -c, --compact    versione compatta (senza logo grande)
  -v, --version    mostra la versione
  -h, --help       mostra questo aiuto

Variabili:
  TTM_MOTTO="..."  personalizza il motto
  TTM_DISABLE=1    (in ~/.bashrc) non mostra ttm all'apertura del terminale
  NO_COLOR=1       output senza colori
USAGE
            exit 0 ;;
        *) echo "ttm: opzione sconosciuta: $arg (usa --help)" >&2; exit 2 ;;
    esac
done

# --- Colori -------------------------------------------------------------------
if [[ -t 1 && -z ${NO_COLOR:-} ]]; then
    Y=$'\e[1;32m'      # verde Reply Totem
    W=$'\e[1;37m'      # bianco brillante
    L=$'\e[0;37m'      # bianco normale
    R=$'\e[0m'
    IT=$'\e[3m'
    ncolors=$(tput colors 2>/dev/null || echo 8)
    if [[ ${COLORTERM:-} == truecolor || ${COLORTERM:-} == 24bit ]]; then
        # colori esatti del logo: verde #00B140, nero
        Y=$'\e[1;38;2;0;177;64m'
        G1=$'\e[1;38;2;61;220;116m'; G2=$'\e[1;38;2;0;177;64m'; G3=$'\e[38;2;0;143;51m'
        GR=$'\e[38;2;90;90;90m'; DK=$'\e[38;2;74;74;74m'
    elif [[ ${ncolors:-8} =~ ^[0-9]+$ ]] && (( ncolors >= 256 )); then
        G1=$'\e[1;38;5;41m'; G2=$'\e[1;38;5;35m'; G3=$'\e[38;5;29m'; GR=$'\e[38;5;240m'; DK=$'\e[38;5;239m'
    else
        G1=$Y; G2=$Y; G3=$'\e[0;32m'; GR=$'\e[0;37m'; DK=$'\e[1;30m'
    fi
else
    Y= W= L= R= IT= G1= G2= G3= GR= DK=
fi

# --- Informazioni di sistema ----------------------------------------------------
os_name() {
    local n=""
    [[ -r /etc/os-release ]] && n=$(. /etc/os-release && printf '%s' "${PRETTY_NAME:-$NAME}")
    printf '%s' "${n:-$(uname -s)}"
}
up_time() {
    local s d h m out=""
    read -r s _ < /proc/uptime 2>/dev/null || { printf 'n/d'; return; }
    s=${s%.*}; d=$((s / 86400)); h=$((s % 86400 / 3600)); m=$((s % 3600 / 60))
    (( d )) && out+="${d}g "
    (( h )) && out+="${h}h "
    out+="${m}m"
    printf '%s' "$out"
}
ram() {
    awk '/^MemTotal:/{t=$2} /^MemAvailable:/{a=$2}
         END{ if (t>0) { u=t-a; printf "%d MiB / %d MiB (%d%%)", u/1024, t/1024, u*100/t } else printf "n/d" }' \
        /proc/meminfo 2>/dev/null
}
cpu() {
    local m
    m=$(awk -F: '/^(model name|Hardware|cpu model)/{sub(/^[ \t]+/,"",$2); print $2; exit}' /proc/cpuinfo 2>/dev/null)
    m=$(printf '%s' "$m" | sed -E 's/\((R|r|TM|tm)\)//g; s/ CPU / /; s/ +/ /g; s/ @ / @ /')
    printf '%s (%s core)' "${m:-sconosciuta}" "$(nproc 2>/dev/null || echo '?')"
}
shell_name() {
    local s=${SHELL##*/}
    if [[ $s == bash ]]; then printf 'bash %s' "${BASH_VERSION%%(*}"; else printf '%s' "${s:-sh}"; fi
}
pkgs() { command -v dpkg-query >/dev/null 2>&1 && dpkg-query -f '.\n' -W 2>/dev/null | wc -l || echo n/d; }

# --- Logo ASCII Reply Totem (":" = verde #00B140, "@" = nero/grafite) -------------------------------
ART=()
while IFS= read -r l; do ART+=("$l"); done <<'ART_EOF'
                 /@@_                                _@@\
              _@@@@@@@@_                          _@@@@@@@@_
          _@@@@@@@@@@@@@@@__                  __@@@@@@@@@@@@@@@_
       _@@@@@@@@@::::@@@@@@@@\              /@@@@@@@@@@@@@@@@@@@@@
    _@@@@@@@@@::::::::::@@@@@@@@__      __@@@@@@@@@@@@@@@@@@@@@@@@@@@_
 _@@@@@@@@:::::::::::::::::@@@@@@@@@__@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@_
@@@@@@@::::::::::::@::::::::::@@@@@@@@@@@@@@@@@@@@:::::::::@@@@@@@@@@@@@@@
@@@@@:::::::::@@@@:::@@@@::::::::@@@@@@@@@@@@@@@:::@@@@@@@:::@@@@@@@@@@@@@
@@@@::::::::@@@@@:::::@@@@@::::::::::@@@@@@@@@::@@:::@@@:::@@::@@@@@@@@@@@
@@@@:::::::@@@@@@:::::@@@@@@:::::::::@@@@@@@@::@@:::::@:::::@@::@@@@@@@@@@
@@@@:::::::@@:::::::::::::@@:::::::::@@@@@@@@:@@@::::@@@::::@@::@@@@@@@@@@
@@@@:::::::@:::::::@:::::::@:::::::::@@@@@@@::@@@@::@@@@@::@@@::@@@@@@@@@@
@@@@:::::::@@@@@@:::::@@@@@@:::::::::@@@@@@@@::@@:::::@:::::@@::@@@@@@@@@@
@@@@::::::::@@@@@:::::@@@@@::::::::::@@@@@@@@::@@:::::@:::::@::@@@@@@@@@@@
@@@@:::::::::@@@@:::::@@@@:::::::::::@@@@@@@@@:::@@:@@@@@:@@::@@@@@@@@@@@@
@@@@@@::::::::::@@@@@@@::::::@@@@::::@@@@@@@@@@@:::::@@@::::@@@@@@@@@@@@@@
"@@@@@@@@::::::::::::::::::::::::::::@@@@@@@@@@@@@@@:::::@@@@@@@@@@@@@@@@"
   "@@@@@@@@:::::::::::::::::::::::::@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@"
      "@@@@@@@@@:::::::::::::::::::::@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@"
          "@@@@@:::::::::::::::::::::@@@@@@@@@@@@@@@@@@@@@@@@@@"
           |@@@@:::::::::::::::::::::@@@@@@@@@@@@@@@@@@@@@@@@@|
           |@@@@:::::::::::::::::::::@@@@@@@@@@@@@@@@@@@@@@@@@|
           |@@@@:::::::::::::::::::::@@@@@@@@@@@@@@@@@@@@@@@@@|
           |@@@@:::::::::::::::::::::@@@@@@@@@@@@@@@@@@@@@@@@@|
           |@@@@@@@@:::::::::::::::::@@@@@@@@@@@@@@@@@@@@@@@@@|
             "@@@@@@@@@::::::::::::::@@@@@@@@@@@@@@@@@@@@@@@"
                @@@@@@@@@@::::::@::::@@@@@@@@@@@@@@@@@@@@@
            _@@@@@@@@@@@@@@@@@@@@@@@:@@@@@@@@@@@@@@@@@@@@@@@@_
           |@@@@@@:::::::@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@|
           |@@@@::::::::::::@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@|
           |@@@@:::::::::::::::@@@@::::@@@@@@@@@@@@@@@@@@@@@@@|
           |@@@@:::::::::::::::::::::::::@@@@@@@@@@@@@@@@@@@@@|
           |@@@@:::::::::::::::::::::::::@@@@@@@@@@@@@@@@@@@@@|
           |@@@@@@:::::::::::::::::::::::@@@@@@@@@@@@@@@@@@@@@|
            "@@@@@@@@::::::::::::::::::::@@@@@@@@@@@@@@@@@@@@"
               "@@@@@@@@@::::::::::::::::@@@@@@@@@@@@@@@@@"
                  "@@@@@@@@@:::::::@@@@::@@@@@@@@@@@@@@"
                     "@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@"
                        ""@@@@@@@@@@@@@@@@@@@@@@""
                            "@@@""      ""@@@"
ART_EOF
AW=0
for l in "${ART[@]}"; do (( ${#l} > AW )) && AW=${#l}; done

color_art() {   # riga → parti ":" verdi (come il volto del logo), "@" grafite
    local l=$1
    [[ -z $Y ]] && { printf '%s' "$l"; return; }
    l=${l//:/$G2:$DK}
    printf '%s%s%s' "$DK" "$l" "$R"
}

# --- Blocco informazioni ----------------------------------------------------------
cols=$(tput cols 2>/dev/null || echo 80)
[[ $cols =~ ^[0-9]+$ ]] || cols=80
GAP=4
if (( compact )); then mode=compact
elif (( cols >= AW + GAP + 44 )); then mode=side
elif (( cols >= AW + 2 )); then mode=stack
else mode=compact; fi

if [[ $mode == side ]]; then infow=$(( cols - AW - GAP - 1 )); else infow=$(( cols - 4 )); fi
(( infow > 70 )) && infow=70
maxv=$(( infow - 13 ))

INFO=(); INFOLEN=()
add() { INFO+=("$1"); INFOLEN+=("$2"); }
row() {
    local k=$1 v=$2
    if (( maxv > 8 && ${#v} > maxv )); then v="${v:0:maxv-1}…"; fi
    add "$(printf '%s%-10s%s%s│%s %s%s%s' "$Y" "$k" "$R" "$GR" "$R" "$L" "$v" "$R")" $(( 12 + ${#v} ))
}
title="R E P L Y   T O T E M"
add "${Y}${title}${R}  ${W}L I N U X${R}" $(( ${#title} + 11 ))
rule=$(printf '%*s' $(( ${#title} + 11 )) ''); rule=${rule// /━}
add "${G3}${rule}${R}" ${#rule}
# motto: va a capo sulle parole se non entra nella colonna
m="« ${MOTTO} »"; line=""   # spazi non separabili: le virgolette restano attaccate
for word in $m; do
    if [[ -n $line && $(( ${#line} + 1 + ${#word} )) -gt $infow ]]; then
        add "${IT}${W}${line}${R}" ${#line}; line=$word
    else
        line=${line:+$line }$word
    fi
done
[[ -n $line ]] && add "${IT}${W}${line}${R}" ${#line}
add "" 0
row "Utente"    "${USER:-$(id -un)}@$(hostname 2>/dev/null || cat /etc/hostname)"
row "OS"        "$(os_name)"
row "Kernel"    "$(uname -r)"
row "Uptime"    "$(up_time)"
row "RAM"       "$(ram)"
row "CPU"       "$(cpu)"
row "Shell"     "$(shell_name)"
row "Desktop"   "${XDG_CURRENT_DESKTOP:-TTY}"
row "Pacchetti" "$(pkgs) (dpkg)"
if [[ -n $Y ]]; then
    add "" 0
    if [[ $G1 != "$Y" ]]; then
        sw=""; for c in 232 234 236 22 28 34 41 255; do sw+=$'\e[48;5;'"${c}m   "$'\e[0m'; done
        add "$sw" 24
    else
        add $'\e[40m   \e[42m   \e[102m   \e[47m   \e[0m' 12
    fi
fi

# --- Output -----------------------------------------------------------------------
if (( clear_screen )) && [[ -t 1 ]]; then printf '\e[H\e[2J\e[3J'; fi
echo
case $mode in
    side)
        total=$(( cols < AW + GAP + infow ? cols : AW + GAP + infow ))
        lp=$(( (cols - total) / 2 )); (( lp < 0 )) && lp=0
        off=$(( (${#ART[@]} - ${#INFO[@]}) / 2 )); (( off < 0 )) && off=0
        n=${#ART[@]}; (( off + ${#INFO[@]} > n )) && n=$(( off + ${#INFO[@]} ))
        for ((i = 0; i < n; i++)); do
            a=${ART[$i]:-}
            printf '%*s%s%*s' "$lp" '' "$(color_art "$a")" $(( AW - ${#a} + GAP )) ''
            j=$(( i - off ))
            if (( j >= 0 && j < ${#INFO[@]} )); then printf '%s' "${INFO[$j]}"; fi
            printf '\n'
        done ;;
    stack)
        lp=$(( (cols - AW) / 2 ))
        for a in "${ART[@]}"; do printf '%*s%s\n' "$lp" '' "$(color_art "$a")"; done
        echo
        ip=$(( (cols - 58) / 2 )); (( ip < 2 )) && ip=2
        for ((j = 0; j < ${#INFO[@]}; j++)); do printf '%*s%s\n' "$ip" '' "${INFO[$j]}"; done ;;
    compact)
        printf ' %s▲ %sREPLY %sTOTEM %s▲%s\n\n' "$Y" "$W" "$Y" "$Y" "$R"
        for ((j = 0; j < ${#INFO[@]}; j++)); do printf ' %s\n' "${INFO[$j]}"; done ;;
esac
echo
TTM_EOF

# Blocco aggiunto a ~/.bashrc (via hook su /etc/skel/.bashrc e /root/.bashrc)
w $INC/usr/share/reply-totem/bashrc-snippet <<'EOF'

# >>> Reply Totem Linux >>>
# Prompt verde/bianco e splash "ttm" a ogni nuovo terminale interattivo.
if [[ $- == *i* ]]; then
    __tt_g='\[\e[1;32m\]'; __tt_w='\[\e[1;37m\]'; __tt_l='\[\e[0;37m\]'; __tt_r='\[\e[0m\]'
    if [[ ${EUID} -eq 0 ]]; then __tt_u='\[\e[1;31m\]\u'; else __tt_u="${__tt_w}\u"; fi
    PS1="${__tt_g}┌─[${__tt_u}${__tt_g}@${__tt_w}\h${__tt_g}]─[${__tt_l}\w${__tt_g}]\n${__tt_g}└─▶${__tt_r} "
    unset __tt_g __tt_w __tt_l __tt_r __tt_u

    alias ls='ls --color=auto'
    alias ll='ls -lh --color=auto'
    alias la='ls -lAh --color=auto'
    alias grep='grep --color=auto'

    if [[ -z ${TTM_DISABLE:-} && -z ${TTM_SHOWN:-} ]] && command -v ttm >/dev/null 2>&1; then
        export TTM_SHOWN=1
        ttm
    fi
fi
# <<< Reply Totem Linux <<<
EOF

# -----------------------------------------------------------------------------
# 8. Hook chroot
# -----------------------------------------------------------------------------
wx $HOOKS/0100-reply-totem-identity.hook.chroot <<'EOF'
#!/bin/sh
# Identità di sistema: os-release, issue, hostname, locale
set -e
echo "I: [Reply Totem] identità di sistema"

cat > /usr/lib/os-release <<'OSR'
PRETTY_NAME="Reply Totem Linux __VER__ (Green)"
NAME="Reply Totem Linux"
VERSION_ID="__VER__"
VERSION="__VER__ (Green)"
VERSION_CODENAME=__DIST__
ID=replytotem
ID_LIKE=debian
ANSI_COLOR="1;32"
LOGO=reply-totem
OSR
ln -sf ../usr/lib/os-release /etc/os-release

printf 'Reply Totem Linux __VER__ \\n \\l\n\n' > /etc/issue
printf 'Reply Totem Linux __VER__\n' > /etc/issue.net
: > /etc/motd

echo "reply-totem" > /etc/hostname

if [ -f /etc/locale.gen ]; then
    sed -i -E 's/^# *(it_IT\.UTF-8 UTF-8)/\1/; s/^# *(en_US\.UTF-8 UTF-8)/\1/' /etc/locale.gen
    locale-gen
fi
echo 'LANG=it_IT.UTF-8' > /etc/default/locale
EOF
sed -i "s/__VER__/${TOTEM_VERSION}/g; s/__DIST__/${DIST}/g" $HOOKS/0100-reply-totem-identity.hook.chroot

wx $HOOKS/0200-reply-totem-assets.hook.chroot <<'EOF'
#!/bin/bash
# Grafica: PNG da SVG, sfondi, avatar, icone Papirus con cartelle verdi, Plymouth
set -e
echo "I: [Reply Totem] grafica e tema di avvio"
A=/usr/share/reply-totem
PT=/usr/share/plymouth/themes/reply-totem

[ -f "$A/wallpaper.png" ] || rsvg-convert -w 1920 -h 1080 "$A/wallpaper.svg" -o "$A/wallpaper.png"
cp "$A/wallpaper.png" "$A/login.png"
cp "$A/logo.png" "$A/avatar.png"
rsvg-convert -w 480 "$A/plymouth.svg" -o "$PT/logo.png"
printf '<svg xmlns="http://www.w3.org/2000/svg" width="8" height="8"><rect width="8" height="8" fill="#2A2A2A"/></svg>' \
    | rsvg-convert -o "$PT/bar-bg.png"
printf '<svg xmlns="http://www.w3.org/2000/svg" width="8" height="8"><rect width="8" height="8" fill="#00B140"/></svg>' \
    | rsvg-convert -o "$PT/bar-fg.png"

install -d /usr/share/pixmaps
cp "$A/logo.png" /usr/share/pixmaps/reply-totem.png

# Installer (Calamares) e GRUB del sistema installato
CB=/etc/calamares/branding/reply-totem
if [ -d "$CB" ]; then
    cp "$A/logo.png" "$CB/logo.png"
    rsvg-convert -w 480 "$A/plymouth.svg" -o "$CB/welcome.png"
fi
rsvg-convert -w 1024 -h 768 "$A/grub.svg" -o "$A/grub.png"
# niente icona Debian di Calamares nel menu: si usa "Installa Reply Totem Linux"
if [ -f /usr/share/applications/calamares.desktop ]; then
    sed -i '/^NoDisplay=/d; s/^\[Desktop Entry\]$/[Desktop Entry]\nNoDisplay=true/' /usr/share/applications/calamares.desktop
fi
cp "$A/avatar.png" /etc/skel/.face

# Via gli sfondi XFCE/Debian: restano solo quelli Reply Totem
find /usr/share/backgrounds -mindepth 1 -maxdepth 1 ! -name reply-totem -exec rm -rf {} +
ln -sfn reply-totem /usr/share/backgrounds/xfce
rm -rf /usr/share/images/desktop-base /usr/share/wallpapers

# Papirus: cartelle verdi (equivalente di "papirus-folders -C green")
for d in /usr/share/icons/Papirus/*/places; do
    [ -d "$d" ] || continue
    find "$d" -maxdepth 1 -type l -print0 | while IFS= read -r -d '' l; do
        t=$(readlink "$l")
        case "$t" in *-blue*) ;; *) continue ;; esac
        nt=${t//-blue/-green}
        [ -e "$d/$nt" ] && ln -sfn "$nt" "$l"
    done
done
for t in Papirus Papirus-Dark hicolor; do
    [ -d "/usr/share/icons/$t" ] && gtk-update-icon-cache -q -f "/usr/share/icons/$t" || true
done

# Plymouth
plymouth-set-default-theme reply-totem
update-initramfs -u -k all
EOF

wx $HOOKS/0300-reply-totem-xfwm4-theme.hook.chroot <<'EOF'
#!/bin/bash
# Genera il tema xfwm4 "ReplyTotem": barra del titolo nera, filo verde, pulsanti verdi al passaggio
set -e
echo "I: [Reply Totem] tema finestre xfwm4"
T=/usr/share/themes/ReplyTotem/xfwm4
mkdir -p "$T"

H=30        # altezza barra titolo
B=4         # bordo
A_BG="#121212"; A_UL="#00B140"; A_FR="#1E1E1E"
I_BG="#0D0D0D"; I_UL="#2A2A2A"; I_FR="#161616"

rep() { local s; printf -v s '%*s' "$2" ''; printf '%s' "${s// /$1}"; }

write_xpm() {   # file w h colori... (righe in ROWS)
    local f=$1 w=$2 h=$3 n i; shift 3
    n=$(basename "$f" .xpm | tr -c 'a-zA-Z0-9\n' '_')
    {
        echo '/* XPM */'
        echo "static char * ${n}_xpm[] = {"
        echo "\"$w $h $# 1\","
        for c in "$@"; do echo "\"$c\","; done
        for ((i = 0; i < h; i++)); do
            if (( i < h - 1 )); then echo "\"${ROWS[$i]}\","; else echo "\"${ROWS[$i]}\"};"; fi
        done
    } > "$f"
}

title_rows() {  # w → barra con filo inferiore di 2px
    local r; ROWS=()
    for ((r = 0; r < H; r++)); do
        if (( r >= H - 2 )); then ROWS+=("$(rep + "$1")"); else ROWS+=("$(rep . "$1")"); fi
    done
}
solid_rows() {  # w h
    local r; ROWS=()
    for ((r = 0; r < $2; r++)); do ROWS+=("$(rep . "$1")"); done
}

for st in active inactive; do
    if [ $st = active ]; then bg=$A_BG; ul=$A_UL; fr=$A_FR; else bg=$I_BG; ul=$I_UL; fr=$I_FR; fi
    title_rows "$B"
    write_xpm "$T/top-left-$st.xpm"  "$B" "$H" ". c $bg" "+ c $ul"
    write_xpm "$T/top-right-$st.xpm" "$B" "$H" ". c $bg" "+ c $ul"
    title_rows 8
    for k in 1 2 3 4 5; do write_xpm "$T/title-$k-$st.xpm" 8 "$H" ". c $bg" "+ c $ul"; done
    solid_rows "$B" 8
    write_xpm "$T/left-$st.xpm"  "$B" 8 ". c $fr"
    write_xpm "$T/right-$st.xpm" "$B" 8 ". c $fr"
    solid_rows 8 "$B"
    write_xpm "$T/bottom-$st.xpm" 8 "$B" ". c $fr"
    solid_rows "$B" "$B"
    write_xpm "$T/bottom-left-$st.xpm"  "$B" "$B" ". c $fr"
    write_xpm "$T/bottom-right-$st.xpm" "$B" "$B" ". c $fr"
done

# Glifi 10x10
G_CLOSE=("##......##" "###....###" ".###..###." "..######.." "...####..." "...####..." "..######.." ".###..###." "###....###" "##......##")
G_HIDE=(".........." ".........." ".........." ".........." ".........." ".........." ".........." ".........." "##########" "##########")
G_MAX=("##########" "##########" "#........#" "#........#" "#........#" "#........#" "#........#" "#........#" "#........#" "##########")
G_RESTORE=("..########" "..########" "..#......#" "########.#" "########.#" "#......#.#" "#......###" "#......#.." "#......#.." "########..")
G_MENU=(".........." ".........." "...####..." "..######.." "..######.." "..######.." "..######.." "...####..." ".........." "..........")
G_SHADE=("##########" "##########" ".........." ".........." ".........." ".........." ".........." ".........." ".........." "..........")
G_STICK=(".........." "....##...." "....##...." "..######.." "..######.." "....##...." "....##...." ".........." ".........." "..........")

build_button() {   # nome array_glifo stato
    local name=$1 state=$3 r c ch line gr gc
    local -n G=$2
    local bg ul fg hc box=0
    case $state in
        active)   bg=$A_BG; ul=$A_UL; fg="#EDEDED"; hc=$A_BG ;;
        inactive) bg=$I_BG; ul=$I_UL; fg="#5A5A5A"; hc=$I_BG ;;
        prelight) bg=$A_BG; ul=$A_UL; fg="#0A0A0A"; hc="#00B140"; box=1 ;;
        pressed)  bg=$A_BG; ul=$A_UL; fg="#0A0A0A"; hc="#008F33"; box=1 ;;
    esac
    ROWS=()
    for ((r = 0; r < H; r++)); do
        if (( r >= H - 2 )); then ROWS+=("$(rep + "$H")"); continue; fi
        line=""
        for ((c = 0; c < H; c++)); do
            ch=.
            if (( box && r >= 3 && r <= 24 && c >= 4 && c <= 25 )); then ch=h; fi
            gr=$((r - 9)); gc=$((c - 10))
            if (( gr >= 0 && gr < 10 && gc >= 0 && gc < 10 )) && [[ ${G[$gr]:$gc:1} == "#" ]]; then ch=g; fi
            line+=$ch
        done
        ROWS+=("$line")
    done
    write_xpm "$T/$name-$state.xpm" "$H" "$H" ". c $bg" "+ c $ul" "g c $fg" "h c $hc"
}

for st in active inactive prelight pressed; do
    build_button close             G_CLOSE   $st
    build_button hide              G_HIDE    $st
    build_button maximize          G_MAX     $st
    build_button maximize-toggled  G_RESTORE $st
    build_button menu              G_MENU    $st
    build_button shade             G_SHADE   $st
    build_button shade-toggled     G_SHADE   $st
    build_button stick             G_STICK   $st
    build_button stick-toggled     G_STICK   $st
done

cat > "$T/themerc" <<'RC'
# Reply Totem — tema xfwm4 nero/verde
full_width_title=true
title_alignment=center
title_horizontal_offset=6
title_vertical_offset_active=-1
title_vertical_offset_inactive=-1
title_shadow_active=false
title_shadow_inactive=false
active_text_color=#00B140
inactive_text_color=#7A7A7A
button_offset=2
button_spacing=0
maximized_offset=0
RC
EOF

wx $HOOKS/0400-reply-totem-skel.hook.chroot <<'EOF'
#!/bin/sh
# ttm eseguibile, .bashrc con prompt verde/bianco + ttm, lanciatori del pannello
set -e
echo "I: [Reply Totem] ttm, bashrc e pannello"

chmod 0755 /usr/local/bin/ttm /usr/local/bin/totem-session-setup

# ping utilizzabile anche senza la regola sysctl
if command -v setcap >/dev/null 2>&1 && [ -x /usr/bin/ping ]; then
    setcap cap_net_raw+p /usr/bin/ping || true
fi

for rc in /etc/skel/.bashrc /root/.bashrc; do
    [ -f "$rc" ] || cp /etc/skel/.bashrc "$rc" 2>/dev/null || touch "$rc"
    grep -q '>>> Reply Totem Linux >>>' "$rc" || cat /usr/share/reply-totem/bashrc-snippet >> "$rc"
done

# I lanciatori del pannello usano una copia del .desktop in launcher-N/
copy_launcher() {
    dir=/etc/skel/.config/xfce4/panel/launcher-$1
    mkdir -p "$dir"
    if [ -f "/usr/share/applications/$2" ]; then
        cp "/usr/share/applications/$2" "$dir/$2"
    else
        echo "W: [Reply Totem] $2 non trovato: lanciatore $1 vuoto"
    fi
}
copy_launcher 3 totem-browser.desktop
copy_launcher 4 thunar.desktop
copy_launcher 5 xfce4-terminal.desktop

# Totem Browser al posto di Firefox: nasconde la voce originale e usa l'icona
# Reply Totem anche per la finestra (che Firefox prende dai propri PNG)
if [ -f /usr/share/applications/firefox-esr.desktop ]; then
    sed -i '/^NoDisplay=/d; s/^\[Desktop Entry\]$/[Desktop Entry]\nNoDisplay=true/' /usr/share/applications/firefox-esr.desktop
fi
SVG=/usr/share/icons/hicolor/scalable/apps/totem-browser.svg
if command -v rsvg-convert >/dev/null 2>&1 && [ -f "$SVG" ]; then
    # tutte le icone "firefox*" di ogni tema (hicolor, Papirus...) diventano Totem Browser
    find /usr/share/icons /usr/share/pixmaps /usr/lib/firefox-esr/browser/chrome/icons \
         \( -name 'firefox*.png' -o -name 'firefox*.svg' \) 2>/dev/null |
    while read -r f; do
        real=$(readlink -f "$f") || continue
        [ -f "$real" ] || continue
        case $real in
            *.svg) cp "$SVG" "$real" ;;
            *.png) sz=$(echo "$real" | grep -o '/[0-9]\+x[0-9]\+/' | head -1 | tr -dc '0-9x' | cut -dx -f1)
                   [ -n "$sz" ] || sz=$(echo "$real" | grep -o '[0-9]\+' | tail -1)
                   [ -n "$sz" ] || sz=128
                   rsvg-convert -w "$sz" -h "$sz" "$SVG" -o "$real" ;;
        esac
    done
fi
if command -v gtk-update-icon-cache >/dev/null 2>&1; then
    for t in /usr/share/icons/*/; do
        [ -f "$t/index.theme" ] && gtk-update-icon-cache -f -q "$t" || true
    done
fi
EOF

wx $HOOKS/9900-reply-totem-cleanup.hook.chroot <<'EOF'
#!/bin/sh
# Pulizia aggressiva prima della creazione dello SquashFS
set -e
echo "I: [Reply Totem] pulizia finale"

apt-get -y autoremove --purge || true
apt-get clean
rm -rf /var/lib/apt/lists/* /var/cache/apt/*.bin /var/cache/apt/archives/*.deb
rm -f  /var/cache/debconf/*-old /var/lib/dpkg/*-old

# Documentazione, manuali, info (resta solo il copyright)
find /usr/share/doc -mindepth 1 ! -name copyright ! -type d -delete 2>/dev/null || true
find /usr/share/doc -mindepth 1 -type d -empty -delete 2>/dev/null || true
rm -rf /usr/share/man/* /usr/share/info/* /usr/share/groff/* /usr/share/lintian/* /usr/share/linda/* /var/cache/man/*

# Traduzioni: solo italiano e inglese
find /usr/share/locale -mindepth 1 -maxdepth 1 ! -name 'it' ! -name 'it_*' ! -name 'en' ! -name 'en_*' \
    ! -name 'locale.alias' -exec rm -rf {} + 2>/dev/null || true
if [ -d /usr/share/help ]; then
    find /usr/share/help -mindepth 1 -maxdepth 1 ! -name C ! -name it -exec rm -rf {} + 2>/dev/null || true
fi

# Varianti di icone non usate
rm -rf /usr/share/icons/Papirus-Light /usr/share/icons/ePapirus /usr/share/icons/ePapirus-Dark

# Cache Python, temporanei, log, cronologia
find /usr/lib/python3* -type d -name __pycache__ -prune -exec rm -rf {} + 2>/dev/null || true
rm -rf /tmp/* /var/tmp/* /root/.cache /root/.bash_history /var/log/journal/*
find /var/log -type f -exec truncate -s 0 {} + 2>/dev/null || true
EOF

# -----------------------------------------------------------------------------
# 9. Bootloader GRUB / ISOLINUX nero/verde
# -----------------------------------------------------------------------------
materialize() { # trasforma un symlink in file reale prima di modificarlo
    if [[ -L $1 ]]; then
        local t; t=$(readlink -f "$1" || true)
        rm -f "$1"
        [[ -n $t && -f $t ]] && cp "$t" "$1"
    fi
    return 0
}

if command -v rsvg-convert >/dev/null 2>&1; then
    rsvg-convert -w 640 -h 480 assets/bootsplash.svg -o assets/bootsplash.png
else
    warn "rsvg-convert non disponibile: splash di avvio non generato"
fi

LB_BOOT=/usr/share/live/build/bootloaders
if [[ -d $LB_BOOT ]]; then
    log "Personalizzo i template di GRUB e ISOLINUX"
    mkdir -p config/bootloaders
    for d in isolinux syslinux_common grub-pc; do
        if [[ -d $LB_BOOT/$d ]]; then
            rm -rf "config/bootloaders/$d"
            cp -a "$LB_BOOT/$d" config/bootloaders/
        fi
    done

    if [[ -f assets/bootsplash.png ]]; then
        while IFS= read -r -d '' f; do rm -f "$f"; cp assets/bootsplash.png "$f"; done \
            < <(find config/bootloaders -iname 'splash*.png' -print0)
        while IFS= read -r -d '' f; do rm -f "$f"; cp assets/bootsplash.svg "$f"; done \
            < <(find config/bootloaders \( -iname 'splash*.svg' -o -iname 'splash*.svg.in' \) -print0)
        cp assets/bootsplash.svg config/bootloaders/splash.svg   # usato da live-build ≥ 2024
        [[ -d config/bootloaders/grub-pc ]] && cp assets/bootsplash.png config/bootloaders/grub-pc/splash.png
        [[ -d config/bootloaders/isolinux ]] && cp assets/bootsplash.png config/bootloaders/isolinux/splash.png
    fi

    # ISOLINUX (BIOS): colori menu nero/verde
    while IFS= read -r -d '' f; do
        materialize "$f"
        sed -i -E 's/^(menu title).*/\1 Reply Totem Linux/' "$f"
    done < <(find config/bootloaders -name '*.cfg' -print0)
    while IFS= read -r -d '' f; do
        materialize "$f"
        cat >> "$f" <<'EOF'

# --- Reply Totem: nero/verde ---
menu color screen       37;40   #00000000 #00000000 none
menu color border       30;40   #00000000 #00000000 none
menu color title        1;32;40 #FF00B140 #00000000 none
menu color unsel        37;40   #FFEDEDED #00000000 none
menu color sel          7;37;40 #FF0A0A0A #FF00B140 none
menu color hotkey       1;32;40 #FF00B140 #00000000 none
menu color hotsel       1;7;32  #FF0A0A0A #FF008F33 none
menu color tabmsg       32;40   #FF008F33 #00000000 none
menu color timeout_msg  32;40   #FF008F33 #00000000 none
menu color timeout      1;37;40 #FFFFFFFF #00000000 none
menu color help         37;40   #FFEDEDED #00000000 none
EOF
    done < <(find config/bootloaders -name 'stdmenu.cfg' -print0)

    # GRUB (UEFI): colori e tema
    if [[ -d config/bootloaders/grub-pc ]]; then
        f=config/bootloaders/grub-pc/config.cfg
        materialize "$f"
        cat >> "$f" <<'EOF'

# --- Reply Totem: nero/verde ---
set color_normal=white/black
set color_highlight=black/green
set menu_color_normal=white/black
set menu_color_highlight=black/green
EOF
        while IFS= read -r -d '' f; do
            materialize "$f"
            sed -i -E \
                -e 's/^([[:space:]]*title-text[[:space:]]*:).*/\1 ""/' \
                -e 's/^([[:space:]]*title-color[[:space:]]*:).*/\1 "#00B140"/' \
                -e 's/^([[:space:]]*desktop-color[[:space:]]*:).*/\1 "#0A0A0A"/' \
                -e 's/^([[:space:]]*message-color[[:space:]]*:).*/\1 "#008F33"/' \
                -e 's/^([[:space:]]*item_color[[:space:]]*=).*/\1 "#EDEDED"/' \
                -e 's/^([[:space:]]*selected_item_color[[:space:]]*=).*/\1 "#00B140"/' \
                -e 's/^([[:space:]]*fg_color[[:space:]]*=).*/\1 "#00B140"/' \
                -e 's/^([[:space:]]*bg_color[[:space:]]*=).*/\1 "#2A2A2A"/' \
                -e 's/^([[:space:]]*border_color[[:space:]]*=).*/\1 "#008F33"/' \
                -e 's/^([[:space:]]*text_color[[:space:]]*=).*/\1 "#0A0A0A"/' \
                "$f"
        done < <(find config/bootloaders/grub-pc -name 'theme.txt' -print0)
    fi
else
    warn "$LB_BOOT non trovato: GRUB/ISOLINUX useranno il tema predefinito di live-build"
fi

chmod 0755 "$HOOKS"/*.hook.chroot $INC/usr/local/bin/*

# -----------------------------------------------------------------------------
# 10. Riepilogo e (opzionale) build
# -----------------------------------------------------------------------------
cat <<EOF

$(printf '\e[1;32m')════════════════════════════════════════════════════════════════
  Reply Totem Linux — configurazione pronta
════════════════════════════════════════════════════════════════$(printf '\e[0m')
  Cartella : $WORKDIR
  Base     : Debian $DIST amd64 · XFCE · SquashFS xz · niente installer

  1) Build (30-90 minuti, ~15 GB liberi):
       cd "$WORKDIR" && sudo lb build

  2) Verifica dimensione (deve essere < $ISO_LIMIT_BYTES byte):
       ls -lh *.iso
       stat -c '%s byte' reply-totem-linux-amd64.hybrid.iso

  3) Scrittura su chiavetta (ATTENZIONE: /dev/sdX viene cancellato):
       lsblk
       sudo dd if=reply-totem-linux-amd64.hybrid.iso of=/dev/sdX bs=4M status=progress conv=fsync

  Utente live: totem  ·  password: live  ·  hostname: reply-totem
  Ricompilare da zero:  sudo lb clean --purge && sudo lb config && sudo lb build
EOF

if (( DO_BUILD )); then
    log "Avvio lb build"
    lb build
fi
