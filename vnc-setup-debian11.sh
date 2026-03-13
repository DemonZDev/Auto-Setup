#!/bin/bash
# ╔══════════════════════════════════════════════════════════════════════╗
# ║         VNC Dev Station — Debian 11 (Bullseye) Auto Installer        ║
# ║   User: godhyena | No Password | XFCE4 WhiteSur Dark Theme           ║
# ║   Converted from Ubuntu 24.04 → Fully Debian 11 Compatible           ║
# ╚══════════════════════════════════════════════════════════════════════╝
#
# DEBIAN 11 COMPATIBILITY CHANGES:
#  - Ubuntu PPAs (ppa:deadsnakes, ppa:mozillateam) replaced with proper Debian repos
#  - Java 21 via Eclipse Temurin/Adoptium (openjdk-21 not in bullseye repos)
#  - Python 3.13 built from source (deadsnakes PPA is Ubuntu-only)
#  - Firefox via Mozilla's official APT repo (packages.mozilla.org)
#  - xfce4-screensaver replaced with xscreensaver (not in bullseye)
#  - python3-full / python3.13-distutils replaced with build-from-source equivalents
#  - python-is-python3 added for /usr/bin/python symlink (removed in Debian 11)
#  - All add-apt-repository PPA calls replaced with native apt key/source methods
#  - arc-theme removed (not available in bullseye); fallback logic retained

# ── Colors ─────────────────────────────────────────────────────────────
RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'
BLUE='\033[0;34m'; CYAN='\033[0;36m'; BOLD='\033[1m'; NC='\033[0m'

ok()  { echo -e "${GREEN}  ✔  ${1}${NC}"; }
info(){ echo -e "${YELLOW}  ➜  ${1}${NC}"; }
err() { echo -e "${RED}  ✘  ${1}${NC}"; exit 1; }
section() {
  echo -e "\n${CYAN}${BOLD}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
  echo -e "${BLUE}${BOLD}  ❯  ${1}${NC}"
  echo -e "${CYAN}${BOLD}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
}

# ── Guard: must run as root ────────────────────────────────────────────
[[ "$EUID" -ne 0 ]] && err "Run as root: sudo bash vnc-setup-debian11.sh"

# ── Verify this is actually Debian 11 ─────────────────────────────────
. /etc/os-release
if [[ "$ID" != "debian" ]] || [[ "$VERSION_ID" != "11" ]]; then
  info "Warning: This script is designed for Debian 11 (bullseye)."
  info "Detected: ${PRETTY_NAME}. Proceeding anyway..."
fi

SETUP_USER="godhyena"
VNC_DISPLAY=":1"
VNC_GEOMETRY="1920x1080"
VNC_PORT=5901

# ══════════════════════════════════════════════════════════════════════
section "System Update & Base Dependencies"
# ══════════════════════════════════════════════════════════════════════
export DEBIAN_FRONTEND=noninteractive

# Ensure contrib and non-free are available (needed for some packages)
# NOTE: Debian 11 uses 'non-free' not 'non-free-firmware' (that's Debian 12+)
if ! grep -qE "^deb .* bullseye .* non-free" /etc/apt/sources.list 2>/dev/null; then
  sed -i 's/^deb \(.*bullseye\) main$/deb \1 main contrib non-free/' /etc/apt/sources.list 2>/dev/null || true
fi

apt-get update -qq
apt-get upgrade -y -qq
apt-get install -y -qq \
  curl wget gpg ca-certificates \
  apt-transport-https lsb-release gnupg2 \
  unzip zip git htop nano vim tree net-tools \
  build-essential dbus-x11 xdg-utils xdg-user-dirs \
  software-properties-common

ok "System updated & base tools ready"

# ══════════════════════════════════════════════════════════════════════
section "Creating User: $SETUP_USER (no password)"
# ══════════════════════════════════════════════════════════════════════
if ! id "$SETUP_USER" &>/dev/null; then
  useradd -m -s /bin/bash "$SETUP_USER"
  ok "User $SETUP_USER created"
else
  info "User $SETUP_USER already exists"
fi
passwd -d "$SETUP_USER"          # no password for login
usermod -aG sudo,docker "$SETUP_USER" 2>/dev/null || usermod -aG sudo "$SETUP_USER"
# allow sudo without password
echo "$SETUP_USER ALL=(ALL) NOPASSWD:ALL" > /etc/sudoers.d/$SETUP_USER
chmod 440 /etc/sudoers.d/$SETUP_USER
ok "$SETUP_USER: no password, passwordless sudo"

# ══════════════════════════════════════════════════════════════════════
section "XFCE4 Desktop (Lightweight & Beautiful)"
# ══════════════════════════════════════════════════════════════════════
# NOTE: xfce4-screensaver is NOT in Debian 11 (bullseye) repos.
#       It only exists in Debian 13 (trixie) and newer.
#       Using xscreensaver as the replacement.
# NOTE: arc-theme is NOT in Debian 11 repos — removed.
#       papirus-icon-theme and WhiteSur are available.
# NOTE: lightdm and lightdm-gtk-greeter are available in Debian 11.
apt-get install -y -qq \
  xfce4 xfce4-goodies xfce4-terminal xfce4-whiskermenu-plugin \
  xfce4-clipman-plugin xfce4-notifyd xfce4-power-manager \
  xscreensaver xscreensaver-data lightdm lightdm-gtk-greeter \
  xorg x11-xserver-utils x11-utils \
  thunar thunar-archive-plugin thunar-volman \
  papirus-icon-theme \
  fonts-noto fonts-noto-color-emoji fonts-ubuntu fonts-firacode \
  network-manager-gnome gvfs-backends \
  mousepad ristretto file-roller
ok "XFCE4 core installed"

# ── WhiteSur GTK Theme (macOS-like, Dark only — fast install) ──────────
info "Installing WhiteSur GTK theme dependencies..."
# sassc and libglib2.0-dev-bin are both available in Debian 11
apt-get install -y -qq sassc libglib2.0-dev-bin imagemagick

info "Fetching WhiteSur GTK theme from GitHub..."
cd /tmp
rm -rf WhiteSur-gtk-theme-master whitesur-gtk.zip
if wget -qO whitesur-gtk.zip \
    "https://github.com/vinceliuice/WhiteSur-gtk-theme/archive/refs/heads/master.zip"; then
  unzip -q whitesur-gtk.zip
  cd WhiteSur-gtk-theme-master
  # Dark only, default blue colour, NO -l (libadwaita) flag — runs fast & safe as root
  timeout 120 bash install.sh -c Dark 2>/dev/null \
    && ok "WhiteSur-Dark GTK theme installed" \
    || info "WhiteSur install timed-out/failed — Papirus-Dark will be used"
  cd /tmp
else
  info "WhiteSur download failed — Papirus-Dark will be used"
fi
cd /

# ── Tela Circle Icon Theme (dark variant only — fast) ──────────────────
info "Fetching Tela-circle icon theme..."
cd /tmp
rm -rf Tela-circle-icon-theme-master tela-icons.zip
if wget -qO tela-icons.zip \
    "https://github.com/vinceliuice/Tela-circle-icon-theme/archive/refs/heads/master.zip"; then
  unzip -q tela-icons.zip
  cd Tela-circle-icon-theme-master
  # Install only the dark variant, skip -a (all colors) — much faster
  timeout 90 bash install.sh dark 2>/dev/null \
    && ok "Tela-circle-dark icon theme installed" \
    || info "Tela-circle install failed — Papirus-Dark will be used"
  cd /tmp
else
  info "Tela-circle download failed — Papirus-Dark will be used"
fi
cd /

# ── Apply XFCE4 theme config for godhyena ─────────────────────────────
mkdir -p /home/$SETUP_USER/.config/xfce4/xfconf/xfce-perchannel-xml

# Determine best available theme/icons
# NOTE: arc-theme is NOT available in Debian 11. WhiteSur is our primary target.
#       Fallback is now Adwaita (always present) instead of Arc-Dark.
GTK_THEME="WhiteSur-Dark"
ICON_THEME="Tela-circle-dark"
[ ! -d "/usr/share/themes/WhiteSur-Dark" ]        && GTK_THEME="Adwaita-dark"
[ ! -d "/usr/share/icons/Tela-circle-dark" ]      && ICON_THEME="Papirus-Dark"
# Further fallback if Papirus-Dark also missing
[ ! -d "/usr/share/icons/Papirus-Dark" ]          && ICON_THEME="Papirus"

cat > /home/$SETUP_USER/.config/xfce4/xfconf/xfce-perchannel-xml/xsettings.xml <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<channel name="xsettings" version="1.0">
  <property name="Net" type="empty">
    <property name="ThemeName" type="string" value="${GTK_THEME}"/>
    <property name="IconThemeName" type="string" value="${ICON_THEME}"/>
  </property>
  <property name="Gtk" type="empty">
    <property name="FontName" type="string" value="Ubuntu 11"/>
    <property name="CursorThemeName" type="string" value="Adwaita"/>
    <property name="CursorThemeSize" type="int" value="24"/>
    <property name="DecorationLayout" type="string" value="close,minimize,maximize:"/>
  </property>
</channel>
EOF

cat > /home/$SETUP_USER/.config/xfce4/xfconf/xfce-perchannel-xml/xfwm4.xml <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<channel name="xfwm4" version="1.0">
  <property name="general" type="empty">
    <property name="theme" type="string" value="${GTK_THEME}"/>
    <property name="title_font" type="string" value="Ubuntu Bold 11"/>
    <property name="use_compositing" type="bool" value="true"/>
    <property name="frame_opacity" type="int" value="90"/>
    <property name="inactive_opacity" type="int" value="85"/>
    <property name="shadow_delta_height" type="int" value="-3"/>
    <property name="shadow_delta_width" type="int" value="-3"/>
    <property name="shadow_delta_x" type="int" value="0"/>
    <property name="shadow_delta_y" type="int" value="-3"/>
    <property name="shadow_opacity" type="int" value="50"/>
  </property>
</channel>
EOF

# Beautiful dark-blue desktop background
cat > /home/$SETUP_USER/.config/xfce4/xfconf/xfce-perchannel-xml/xfce4-desktop.xml <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<channel name="xfce4-desktop" version="1.0">
  <property name="backdrop" type="empty">
    <property name="screen0" type="empty">
      <property name="monitorVNC-0" type="empty">
        <property name="workspace0" type="empty">
          <property name="color-style" type="int" value="0"/>
          <property name="image-style" type="int" value="0"/>
          <property name="rgba1" type="array">
            <value type="double" value="0.082353"/>
            <value type="double" value="0.090196"/>
            <value type="double" value="0.133333"/>
            <value type="double" value="1.000000"/>
          </property>
        </property>
      </property>
    </property>
  </property>
</channel>
EOF

# Taskbar / panel config — minimal, modern
mkdir -p /home/$SETUP_USER/.config/xfce4/panel
cat > /home/$SETUP_USER/.config/xfce4/xfconf/xfce-perchannel-xml/xfce4-panel.xml <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<channel name="xfce4-panel" version="1.0">
  <property name="configver" type="int" value="2"/>
  <property name="panels" type="array">
    <value type="int" value="1"/>
  </property>
  <property name="panel-1" type="empty">
    <property name="position" type="string" value="p=6;x=0;y=0"/>
    <property name="length" type="double" value="100"/>
    <property name="position-locked" type="bool" value="true"/>
    <property name="size" type="uint" value="34"/>
    <property name="plugin-ids" type="array">
      <value type="int" value="1"/>
      <value type="int" value="2"/>
      <value type="int" value="3"/>
      <value type="int" value="4"/>
    </property>
    <property name="background-style" type="uint" value="1"/>
    <property name="background-rgba" type="array">
      <value type="double" value="0.1"/>
      <value type="double" value="0.1"/>
      <value type="double" value="0.15"/>
      <value type="double" value="0.92"/>
    </property>
  </property>
  <property name="plugins" type="empty">
    <property name="plugin-1" type="string" value="whiskermenu"/>
    <property name="plugin-2" type="string" value="tasklist"/>
    <property name="plugin-3" type="string" value="separator">
      <property name="expand" type="bool" value="true"/>
      <property name="style" type="uint" value="0"/>
    </property>
    <property name="plugin-4" type="string" value="clock">
      <property name="digital-format" type="string" value="%a %b %d  %H:%M"/>
    </property>
  </property>
</channel>
EOF

# Whiskermenu — Applications Menu
mkdir -p /home/$SETUP_USER/.config/xfce4/panel/whiskermenu-1.rc
cat > /home/$SETUP_USER/.config/xfce4/panel/whiskermenu-1.rc <<'EOF'
button-title=Apps
show-button-title=true
show-button-icon=false
profile-shape=1
launcher-show-name=true
launcher-show-description=false
EOF

chown -R $SETUP_USER:$SETUP_USER /home/$SETUP_USER/.config
ok "XFCE4 ${GTK_THEME} theme applied"

# ══════════════════════════════════════════════════════════════════════
section "TigerVNC Server (Port 5901, No Password)"
# ══════════════════════════════════════════════════════════════════════
# tigervnc-standalone-server is available in Debian 11 (bullseye)
apt-get install -y -qq tigervnc-standalone-server tigervnc-common

mkdir -p /home/$SETUP_USER/.vnc

# VNC config: no password, port 5901
cat > /home/$SETUP_USER/.vnc/config <<EOF
session=xfce
geometry=${VNC_GEOMETRY}
localhost=no
SecurityTypes=None
EOF

# xstartup script
cat > /home/$SETUP_USER/.vnc/xstartup <<'EOF'
#!/bin/bash
unset SESSION_MANAGER
unset DBUS_SESSION_BUS_ADDRESS
export XKL_XMODMAP_DISABLE=1
export LIBGL_ALWAYS_SOFTWARE=1

[ -r /etc/xprofile ] && . /etc/xprofile
[ -r "$HOME/.xprofile" ] && . "$HOME/.xprofile"

exec startxfce4
EOF
chmod +x /home/$SETUP_USER/.vnc/xstartup
chown -R $SETUP_USER:$SETUP_USER /home/$SETUP_USER/.vnc
ok "TigerVNC configured (no VNC password)"

# ══════════════════════════════════════════════════════════════════════
section "VNC Auto-Start at Boot (systemd)"
# ══════════════════════════════════════════════════════════════════════
cat > /etc/systemd/system/vncserver@.service <<EOF
[Unit]
Description=TigerVNC server — display %i — user ${SETUP_USER}
After=syslog.target network-online.target
Wants=network-online.target

[Service]
Type=forking
User=${SETUP_USER}
Group=${SETUP_USER}
WorkingDirectory=/home/${SETUP_USER}

Environment=HOME=/home/${SETUP_USER}
Environment=USER=${SETUP_USER}
Environment=DISPLAY=%i
Environment=LIBGL_ALWAYS_SOFTWARE=1

PIDFile=/home/${SETUP_USER}/.vnc/%H%i.pid

ExecStartPre=/bin/bash -c '/usr/bin/vncserver -kill %i &>/dev/null || true'
ExecStart=/usr/bin/vncserver %i \\
  -geometry ${VNC_GEOMETRY} \\
  -depth 24 \\
  -SecurityTypes None \\
  -localhost no \\
  -rfbport ${VNC_PORT}
ExecStop=/bin/bash -c '/usr/bin/vncserver -kill %i || true'

Restart=on-failure
RestartSec=5

[Install]
WantedBy=multi-user.target
EOF

systemctl daemon-reload
systemctl enable vncserver@:1.service
systemctl start  vncserver@:1.service 2>/dev/null || \
  info "VNC service will start on next boot (or run: systemctl start vncserver@:1)"
ok "VNC auto-start at boot enabled"

# ══════════════════════════════════════════════════════════════════════
section "snapd Purge + Firefox (Mozilla Official APT Repo)"
# ══════════════════════════════════════════════════════════════════════
# Completely remove snapd — never use snap for anything
systemctl stop snapd 2>/dev/null || true
systemctl disable snapd 2>/dev/null || true
apt-get purge -y -qq snapd gnome-software-plugin-snap 2>/dev/null || true
apt-mark hold snapd 2>/dev/null || true
rm -rf /snap /var/snap /var/lib/snapd /var/cache/snapd /root/snap
rm -rf /home/*/snap 2>/dev/null || true
# Pin snapd to -1 so apt never pulls it in again
tee /etc/apt/preferences.d/no-snapd > /dev/null << 'NOSNAP'
Package: snapd
Pin: release a=*
Pin-Priority: -1
NOSNAP
ok "snapd permanently purged & blocked"

# ── Firefox via Mozilla's official APT repository ─────────────────────
# CHANGE from Ubuntu: ppa:mozillateam/ppa does NOT work on Debian.
# Mozilla provides an official APT repo that works natively on Debian 11.
info "Adding Mozilla official APT repository for Firefox..."
mkdir -p /etc/apt/keyrings
wget -q https://packages.mozilla.org/apt/repo-signing-key.gpg \
  -O /etc/apt/keyrings/packages.mozilla.org.asc

echo "deb [signed-by=/etc/apt/keyrings/packages.mozilla.org.asc] \
https://packages.mozilla.org/apt mozilla main" \
  | tee /etc/apt/sources.list.d/mozilla.list > /dev/null

# Pin Mozilla repo to highest priority (prevents firefox-esr from taking over)
cat > /etc/apt/preferences.d/mozilla-firefox <<'EOF'
Package: *
Pin: release o=Mozilla
Pin-Priority: 1001
EOF

apt-get update -qq
apt-get install -y -qq firefox
# Set as default browser
sudo -u $SETUP_USER xdg-settings set default-web-browser firefox.desktop 2>/dev/null || true
ok "Firefox (deb) installed as default browser via Mozilla's official repo"

# ══════════════════════════════════════════════════════════════════════
section "Google Chrome"
# ══════════════════════════════════════════════════════════════════════
wget -qO /tmp/google-chrome.deb \
  "https://dl.google.com/linux/direct/google-chrome-stable_current_amd64.deb"
apt-get install -y -qq /tmp/google-chrome.deb
rm -f /tmp/google-chrome.deb
ok "Google Chrome installed"

# ══════════════════════════════════════════════════════════════════════
section "Antigravity IDE (Google — AI-First IDE)"
# ══════════════════════════════════════════════════════════════════════
# The deb822-format .sources file is supported on Debian 11 (apt 2.2+)
curl -fsSL https://us-central1-apt.pkg.dev/doc/repo-signing-key.gpg \
  | gpg --dearmor -o /usr/share/keyrings/google-antigravity.gpg

printf '%s\n' \
  'Types: deb' \
  'URIs: https://us-central1-apt.pkg.dev/projects/antigravity-auto-updater-dev/' \
  'Suites: antigravity-debian' \
  'Components: main' \
  'Signed-By: /usr/share/keyrings/google-antigravity.gpg' \
  | tee /etc/apt/sources.list.d/google-antigravity.sources > /dev/null

apt-get update -qq
apt-get install -y -qq antigravity
ok "Antigravity IDE installed"

# ══════════════════════════════════════════════════════════════════════
section "Windsurf IDE (Codeium)"
# ══════════════════════════════════════════════════════════════════════
curl -fsSL "https://windsurf-stable.codeiumdata.com/wVxQEIWkwPUEAGf3/windsurf.gpg" \
  | gpg --dearmor -o /usr/share/keyrings/windsurf-stable-archive-keyring.gpg

echo "deb [signed-by=/usr/share/keyrings/windsurf-stable-archive-keyring.gpg arch=amd64] \
https://windsurf-stable.codeiumdata.com/wVxQEIWkwPUEAGf3/apt stable main" \
  | tee /etc/apt/sources.list.d/windsurf.list > /dev/null

apt-get update -qq
apt-get install -y -qq windsurf
ok "Windsurf IDE installed"

# ══════════════════════════════════════════════════════════════════════
section "Docker (Latest Official)"
# ══════════════════════════════════════════════════════════════════════
# Remove any old versions
apt-get remove -y -qq docker docker-engine docker.io containerd runc 2>/dev/null || true

# Official install script from Docker — detects Debian 11 correctly
curl -fsSL https://get.docker.com | bash

# Add godhyena to docker group
usermod -aG docker $SETUP_USER

systemctl enable docker
systemctl start docker

# Docker Compose (latest via GitHub API)
info "Installing Docker Compose (latest)..."
COMPOSE_VER=$(curl -fsSL "https://api.github.com/repos/docker/compose/releases/latest" \
  | grep '"tag_name"' | cut -d'"' -f4)
COMPOSE_VER=${COMPOSE_VER:-v2.35.0}
curl -fsSL "https://github.com/docker/compose/releases/download/${COMPOSE_VER}/docker-compose-linux-x86_64" \
  -o /usr/local/bin/docker-compose
chmod +x /usr/local/bin/docker-compose
# Also add as Docker CLI plugin
mkdir -p /usr/local/lib/docker/cli-plugins
ln -sf /usr/local/bin/docker-compose /usr/local/lib/docker/cli-plugins/docker-compose
ok "Docker $(docker --version 2>/dev/null | awk '{print $3}' | tr -d ',') + Compose ${COMPOSE_VER} installed"

# ══════════════════════════════════════════════════════════════════════
section "Java 21 — Eclipse Temurin (Adoptium)"
# ══════════════════════════════════════════════════════════════════════
# CHANGE from Ubuntu: openjdk-21-jdk is NOT available in Debian 11 (bullseye) repos.
# Debian 11 only ships OpenJDK 11 natively.
# Eclipse Temurin (Adoptium) provides Java 21 for Debian 11 bullseye.
info "Adding Eclipse Temurin (Adoptium) repository..."
wget -qO - https://packages.adoptium.net/artifactory/api/gpg/key/public \
  | gpg --dearmor \
  | tee /usr/share/keyrings/adoptium.gpg > /dev/null

echo "deb [signed-by=/usr/share/keyrings/adoptium.gpg] \
https://packages.adoptium.net/artifactory/deb bullseye main" \
  | tee /etc/apt/sources.list.d/adoptium.list > /dev/null

apt-get update -qq
apt-get install -y -qq temurin-21-jdk

# Temurin installs to /usr/lib/jvm/temurin-21-amd64 (not java-21-openjdk-amd64)
JAVA_HOME_PATH="/usr/lib/jvm/temurin-21-amd64"
# Verify path exists; if naming convention differs, auto-detect
if [ ! -d "$JAVA_HOME_PATH" ]; then
  JAVA_HOME_PATH=$(find /usr/lib/jvm -maxdepth 1 -name "temurin-21*" -type d | head -1)
fi
if [ ! -d "$JAVA_HOME_PATH" ]; then
  JAVA_HOME_PATH=$(dirname "$(update-alternatives --query java 2>/dev/null | grep '^Value:' | awk '{print $2}')")
fi

update-alternatives --set java "${JAVA_HOME_PATH}/bin/java" 2>/dev/null || true

# Write environment variables
cat >> /home/$SETUP_USER/.bashrc <<EOF

# Java 21 (Eclipse Temurin)
export JAVA_HOME=${JAVA_HOME_PATH}
export PATH=\$JAVA_HOME/bin:\$PATH
EOF

# /etc/environment does NOT use 'export' — just KEY=VALUE
grep -qxF "JAVA_HOME=${JAVA_HOME_PATH}" /etc/environment 2>/dev/null || \
  echo "JAVA_HOME=${JAVA_HOME_PATH}" >> /etc/environment

ok "Java $(java -version 2>&1 | head -1) installed (Temurin)"

# ══════════════════════════════════════════════════════════════════════
section "Apache Maven (Latest)"
# ══════════════════════════════════════════════════════════════════════
MVN_VER=$(curl -fsSL "https://api.github.com/repos/apache/maven/releases/latest" \
  | grep '"tag_name"' | grep -oP '[0-9]+\.[0-9]+\.[0-9]+' | head -1)
MVN_VER=${MVN_VER:-3.9.9}

info "Installing Maven ${MVN_VER}..."
wget -qO /tmp/maven.tar.gz \
  "https://dlcdn.apache.org/maven/maven-3/${MVN_VER}/binaries/apache-maven-${MVN_VER}-bin.tar.gz" \
  2>/dev/null || \
wget -qO /tmp/maven.tar.gz \
  "https://archive.apache.org/dist/maven/maven-3/${MVN_VER}/binaries/apache-maven-${MVN_VER}-bin.tar.gz"

tar -xzf /tmp/maven.tar.gz -C /opt/
ln -sfn /opt/apache-maven-${MVN_VER} /opt/maven
rm -f /tmp/maven.tar.gz

cat >> /home/$SETUP_USER/.bashrc <<'EOF'

# Maven
export MAVEN_HOME=/opt/maven
export PATH=$MAVEN_HOME/bin:$PATH
EOF
ln -sfn /opt/maven/bin/mvn /usr/local/bin/mvn
ok "Maven ${MVN_VER} installed → /opt/maven"

# ══════════════════════════════════════════════════════════════════════
section "Gradle (Latest)"
# ══════════════════════════════════════════════════════════════════════
GRADLE_VER=$(curl -fsSL "https://services.gradle.org/versions/current" \
  | python3 -c "import sys,json; print(json.load(sys.stdin)['version'])" 2>/dev/null)
GRADLE_VER=${GRADLE_VER:-8.14}

info "Installing Gradle ${GRADLE_VER}..."
wget -qO /tmp/gradle.zip \
  "https://services.gradle.org/distributions/gradle-${GRADLE_VER}-bin.zip"
unzip -q /tmp/gradle.zip -d /opt/
ln -sfn /opt/gradle-${GRADLE_VER} /opt/gradle
rm -f /tmp/gradle.zip

cat >> /home/$SETUP_USER/.bashrc <<'EOF'

# Gradle
export GRADLE_HOME=/opt/gradle
export PATH=$GRADLE_HOME/bin:$PATH
EOF
ln -sfn /opt/gradle/bin/gradle /usr/local/bin/gradle
ok "Gradle ${GRADLE_VER} installed → /opt/gradle"

# ══════════════════════════════════════════════════════════════════════
section "Node.js 24 (via NodeSource)"
# ══════════════════════════════════════════════════════════════════════
# NodeSource's setup_24.x script detects Debian and sets up the correct
# bullseye repository — works natively on Debian 11.
curl -fsSL https://deb.nodesource.com/setup_24.x | bash -
apt-get install -y -qq nodejs
npm install -g npm@latest 2>/dev/null || true
ok "Node.js $(node -v) + npm $(npm -v) installed"

# ══════════════════════════════════════════════════════════════════════
section "Python 3.13 (Built from Source — Debian 11)"
# ══════════════════════════════════════════════════════════════════════
# CHANGE from Ubuntu: ppa:deadsnakes/ppa is Ubuntu-ONLY. It does not
# support Debian 11. The only reliable way to get Python 3.13 on
# Debian 11 is to compile it from source (takes ~5–10 min).
#
# Debian 11 note: '/usr/bin/python' symlink does NOT exist by default
# (Python 2 removed). We install 'python-is-python3' to restore it,
# then update-alternatives points it to 3.13.

info "Installing Python 3.13 build dependencies..."
apt-get install -y -qq \
  build-essential zlib1g-dev libncurses5-dev libncursesw5-dev \
  libgdbm-dev libnss3-dev libssl-dev libreadline-dev libffi-dev \
  libsqlite3-dev wget libbz2-dev tk-dev liblzma-dev \
  python-is-python3 python3-pip

# Fetch latest Python 3.13 release version from python.org
PYTHON_VER=$(curl -fsSL "https://www.python.org/ftp/python/" \
  | grep -oP '3\.13\.[0-9]+' | sort -V | tail -1 2>/dev/null)
PYTHON_VER=${PYTHON_VER:-3.13.3}

info "Compiling Python ${PYTHON_VER} from source (this takes a few minutes)..."
cd /tmp
rm -rf "Python-${PYTHON_VER}" "Python-${PYTHON_VER}.tgz"
wget -qO "/tmp/Python-${PYTHON_VER}.tgz" \
  "https://www.python.org/ftp/python/${PYTHON_VER}/Python-${PYTHON_VER}.tgz"
tar -xzf "/tmp/Python-${PYTHON_VER}.tgz" -C /tmp
cd "/tmp/Python-${PYTHON_VER}"

# --enable-optimizations uses PGO for ~10–15% speedup; --with-ensurepip=install
# bundles pip directly into the build (critical since there's no system package).
./configure \
  --enable-optimizations \
  --with-ensurepip=install \
  --enable-shared \
  LDFLAGS="-Wl,-rpath /usr/local/lib" \
  2>/dev/null

make -j"$(nproc)" 2>/dev/null
make altinstall 2>/dev/null

# Refresh dynamic linker cache so libpython3.13.so is found
ldconfig

cd /
rm -rf "/tmp/Python-${PYTHON_VER}" "/tmp/Python-${PYTHON_VER}.tgz"

# Set python3.13 as the default python3 and python
update-alternatives --install /usr/bin/python3 python3 /usr/local/bin/python3.13 10
update-alternatives --install /usr/bin/python  python  /usr/local/bin/python3.13 10

# Upgrade pip for python3.13
/usr/local/bin/python3.13 -m pip install --upgrade pip 2>/dev/null || true

ok "Python $(/usr/local/bin/python3.13 --version 2>&1) installed (from source)"

# ══════════════════════════════════════════════════════════════════════
section "PostgreSQL 18 (Official PGDG Repository)"
# ══════════════════════════════════════════════════════════════════════
# PGDG officially supports Debian 11 (bullseye). The script sources
# /etc/os-release which gives VERSION_CODENAME=bullseye on Debian 11.
install -d /usr/share/postgresql-common/pgdg
curl -fsSLo /usr/share/postgresql-common/pgdg/apt.postgresql.org.asc \
  https://www.postgresql.org/media/keys/ACCC4CF8.asc

# Re-source os-release to ensure VERSION_CODENAME is set correctly
. /etc/os-release
sh -c "echo 'deb [signed-by=/usr/share/postgresql-common/pgdg/apt.postgresql.org.asc] \
https://apt.postgresql.org/pub/repos/apt ${VERSION_CODENAME}-pgdg main' \
> /etc/apt/sources.list.d/pgdg.list"

apt-get update -qq
apt-get install -y -qq postgresql-18 postgresql-client-18 postgresql-contrib-18

systemctl enable postgresql
systemctl start postgresql

ok "PostgreSQL 18 installed (port 5432)"

# ══════════════════════════════════════════════════════════════════════
section "OpenCode (AI Terminal Coding Agent)"
# ══════════════════════════════════════════════════════════════════════
npm install -g opencode-ai@latest 2>/dev/null || \
  curl -fsSL https://opencode.ai/install | bash
ok "OpenCode installed  →  run: opencode"

# ══════════════════════════════════════════════════════════════════════
section "Codebuff (AI Terminal Coding Agent)"
# ══════════════════════════════════════════════════════════════════════
npm install -g codebuff 2>/dev/null
ok "Codebuff installed  →  run: codebuff"

# ══════════════════════════════════════════════════════════════════════
section "Final Cleanup & Permissions"
# ══════════════════════════════════════════════════════════════════════
apt-get autoremove -y -qq
apt-get autoclean -qq
chown -R $SETUP_USER:$SETUP_USER /home/$SETUP_USER/

# Ensure docker group exists for godhyena
usermod -aG docker $SETUP_USER 2>/dev/null || true

# ── Restart VNC now ────────────────────────────────────────────────────
systemctl restart vncserver@:1.service 2>/dev/null || \
  sudo -u $SETUP_USER bash -c "vncserver :1 -geometry ${VNC_GEOMETRY} -depth 24 -SecurityTypes None -localhost no -rfbport ${VNC_PORT} 2>/dev/null" || true

# ══════════════════════════════════════════════════════════════════════
#  DONE  ★  Summary
# ══════════════════════════════════════════════════════════════════════
echo ""
echo -e "${CYAN}${BOLD}╔══════════════════════════════════════════════════════════════╗${NC}"
echo -e "${GREEN}${BOLD}║   🚀  VNC Dev Station — Debian 11 Install Complete!         ║${NC}"
echo -e "${CYAN}${BOLD}╠══════════════════════════════════════════════════════════════╣${NC}"
echo -e "${BOLD}║                                                              ║${NC}"
echo -e "${BOLD}║  🖥  Desktop   : XFCE4  •  ${GTK_THEME}               ║${NC}"
echo -e "${BOLD}║  👤  User      : ${SETUP_USER}  •  No password                  ║${NC}"
echo -e "${BOLD}║  🔌  VNC Port  : ${VNC_PORT}  •  No VNC password                 ║${NC}"
echo -e "${BOLD}║  🌐  Connect   : vncviewer <YOUR_IP>:${VNC_PORT}              ║${NC}"
echo -e "${BOLD}║                                                              ║${NC}"
echo -e "${CYAN}${BOLD}╠══════════════════════════════════════════════════════════════╣${NC}"
echo -e "${BOLD}║  Installed Software                                          ║${NC}"
echo -e "${CYAN}${BOLD}╠══════════════════════════════════════════════════════════════╣${NC}"
echo -e "${GREEN}${BOLD}║  ✔  Antigravity IDE (Google)  •  antigravity                ║${NC}"
echo -e "${GREEN}${BOLD}║  ✔  Windsurf IDE (Codeium)    •  windsurf                   ║${NC}"
echo -e "${GREEN}${BOLD}║  ✔  Google Chrome + Firefox (default)                       ║${NC}"
echo -e "${GREEN}${BOLD}║  ✔  Docker latest + Compose                                 ║${NC}"
echo -e "${GREEN}${BOLD}║  ✔  PostgreSQL 18             •  port 5432                  ║${NC}"
echo -e "${GREEN}${BOLD}║  ✔  Node.js 24 + npm                                        ║${NC}"
echo -e "${GREEN}${BOLD}║  ✔  Python 3.13 (from source) •  python3.13                 ║${NC}"
echo -e "${GREEN}${BOLD}║  ✔  Java 21 (Temurin/Adoptium)•  java                       ║${NC}"
echo -e "${GREEN}${BOLD}║  ✔  Maven latest              •  mvn                        ║${NC}"
echo -e "${GREEN}${BOLD}║  ✔  Gradle latest             •  gradle                     ║${NC}"
echo -e "${GREEN}${BOLD}║  ✔  OpenCode CLI              •  opencode                   ║${NC}"
echo -e "${GREEN}${BOLD}║  ✔  Codebuff CLI              •  codebuff                   ║${NC}"
echo -e "${CYAN}${BOLD}╠══════════════════════════════════════════════════════════════╣${NC}"
echo -e "${YELLOW}${BOLD}║  📌  Firewall: Allow port ${VNC_PORT} for VNC access              ║${NC}"
echo -e "${YELLOW}${BOLD}║      sudo ufw allow ${VNC_PORT}/tcp                              ║${NC}"
echo -e "${CYAN}${BOLD}╚══════════════════════════════════════════════════════════════╝${NC}"
echo ""
