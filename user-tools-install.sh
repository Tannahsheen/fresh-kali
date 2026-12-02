#!/bin/bash
# Kali Internal Pentest Bootstrap Script
# Includes: pentest tools, SSH hardening, XRDP remote desktop,
#           zsh + Oh My Zsh + ohmy-pentest-report prompt theme

set -e

echo "Starting Kali pentest tool installation..."

# ----------------------------------------
# Ensure pipx exists
# ----------------------------------------
if ! command -v pipx >/dev/null 2>&1; then
    echo "pipx not found. Installing..."
    python3 -m pip install --user pipx --break-system-packages
    python3 -m pipx ensurepath
fi

export PATH="$HOME/.local/bin:$PATH"

# ----------------------------------------
# pipx installer helpers
# ----------------------------------------
install_pipx_git() {
    local repo_url=$1
    local pkg_name=$2

    if pipx list | grep -qi "$pkg_name"; then
        echo "$pkg_name already installed. Skipping."
    else
        echo "Installing $pkg_name from $repo_url..."
        pipx install "git+$repo_url" || echo "pipx install for $pkg_name failed, continuing."
    fi
}

install_pipx_pypi() {
    local pkg_name=$1

    if pipx list | grep -qi "$pkg_name"; then
        echo "$pkg_name already installed. Skipping."
    else
        echo "Installing $pkg_name from PyPI..."
        pipx install "$pkg_name" || echo "pipx install for $pkg_name failed, continuing."
    fi
}

# ----------------------------------------
# APT tools
# ----------------------------------------
sudo apt update

sudo apt install -y \
    nmap \
    masscan \
    ffuf \
    feroxbuster \
    seclists \
    git \
    docker.io \
    docker-compose \
    metasploit-framework \
    proxychains4 \
    smbclient \
    samba-common-bin \
    ldap-utils \
    rlwrap \
    ruby \
    ruby-dev \
    build-essential \
    wget \
    openssh-server \
    xrdp \
    xfce4 \
    xfce4-goodies \
    dbus-x11 \
    xorg

sudo systemctl enable --now docker

# ----------------------------------------
# SSH Setup & Hardening
# ----------------------------------------
echo ""
echo "[*] Configuring SSH..."

sudo systemctl enable --now ssh

# Back up original config
sudo cp /etc/ssh/sshd_config /etc/ssh/sshd_config.bak

# Write SSH config — password auth only (VPN-protected box)
sudo tee /etc/ssh/sshd_config.d/99-pentest.conf > /dev/null << 'SSHEOF'
# Pentest box SSH config (VPN-only, password auth)

Port 2222

PermitRootLogin no
PasswordAuthentication yes


MaxAuthTries 10
LoginGraceTime 30
ClientAliveInterval 300
ClientAliveCountMax 2
X11Forwarding yes
PrintLastLog yes

PermitEmptyPasswords no
UsePAM yes
SSHEOF

# Generate host keys if missing
sudo ssh-keygen -A

echo "[*] SSH configured on port 2222."
echo "    >> Make sure your OS user has a strong password set (passwd \$USER)"

sudo systemctl restart ssh

# ----------------------------------------
# XRDP / Remote Desktop Setup
# ----------------------------------------
echo ""
echo "[*] Configuring XRDP (RDP on port 3389)..."

# Tell XRDP to use XFCE (most reliable on Kali)
cat > ~/.xsession << 'XSEOF'
xfce4-session
XSEOF
chmod +x ~/.xsession

# Fix common XRDP/polkit auth issue
sudo tee /etc/polkit-1/localauthority/50-local.d/45-allow-colord.pkla > /dev/null << 'POLKIT'
[Allow Colord all Users]
Identity=unix-user:*
Action=org.freedesktop.color-manager.create-device;org.freedesktop.color-manager.create-profile;org.freedesktop.color-manager.delete-device;org.freedesktop.color-manager.delete-profile;org.freedesktop.color-manager.modify-device;org.freedesktop.color-manager.modify-profile
ResultAny=no
ResultInactive=no
ResultActive=yes
POLKIT

# Enable and start XRDP
sudo systemctl enable --now xrdp
sudo systemctl enable --now xrdp-sesman

echo "[*] XRDP configured on port 3389 (default)."
echo "    >> Connect with any RDP client: mstsc, Remmina, FreeRDP"
echo "    >> RDP login: use the box's OS username/password"

# ----------------------------------------
# pipx tools
# ----------------------------------------
install_pipx_git "https://github.com/Pennyw0rth/NetExec" "netexec"
install_pipx_pypi "impacket"
install_pipx_git "https://github.com/lgandx/Responder" "responder"
install_pipx_git "https://github.com/aboul3la/Sublist3r" "sublist3r"
install_pipx_pypi "certipy-ad"
install_pipx_git "https://github.com/dirkjanm/mitm6" "mitm6"

# ----------------------------------------
# Kerbrute ARM64 binary
# ----------------------------------------
if ! command -v kerbrute >/dev/null 2>&1; then
    wget -O kerbrute https://github.com/ropnop/kerbrute/releases/latest/download/kerbrute_linux_arm64
    chmod +x kerbrute
    sudo mv kerbrute /usr/local/bin/
fi

# ----------------------------------------
# evil-winrm
# ----------------------------------------
sudo gem install evil-winrm || true

# ----------------------------------------
# Coercion tools cloned to ~/tools
# ----------------------------------------
mkdir -p ~/tools

[ ! -d ~/tools/PetitPotam ]    && git clone https://github.com/topotam/PetitPotam    ~/tools/PetitPotam
[ ! -d ~/tools/DFSCoerce ]     && git clone https://github.com/Wh04m1001/DFSCoerce   ~/tools/DFSCoerce
[ ! -d ~/tools/ShadowCoerce ]  && git clone https://github.com/Wh04m1001/ShadowCoerce ~/tools/ShadowCoerce

# ----------------------------------------
# BloodHound CE via docker-compose
# ----------------------------------------
if [ ! -d ~/bloodhound-ce ]; then
    git clone https://github.com/SpecterOps/BloodHound ~/bloodhound-ce
fi

cd ~/bloodhound-ce/docker
sudo docker-compose up -d || echo "BloodHound CE containers failed to start (likely ARM64 architecture)."
cd ~

# ----------------------------------------
# Zsh: Oh My Zsh + ohmy-pentest-report theme
# https://github.com/sikumy/ohmy-pentest-report
# (runs before the rc aliases so the OMZ installer
#  doesn't move them into .zshrc.pre-oh-my-zsh)
# ----------------------------------------
echo ""
echo "[*] Setting up zsh + ohmy-pentest-report theme..."

sudo apt install -y zsh curl git

if [ ! -d "$HOME/.oh-my-zsh" ]; then
    RUNZSH=no CHSH=no sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)" "" --unattended
fi

ZSH_CUSTOM="${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}"
mkdir -p "$ZSH_CUSTOM/themes" "$ZSH_CUSTOM/plugins"

# Theme repo + theme file (OMZ loads $ZSH_CUSTOM/themes/<name>.zsh-theme)
if [ ! -d "$ZSH_CUSTOM/themes/ohmy-pentest-report" ]; then
    git clone https://github.com/sikumy/ohmy-pentest-report "$ZSH_CUSTOM/themes/ohmy-pentest-report"
else
    git -C "$ZSH_CUSTOM/themes/ohmy-pentest-report" pull --ff-only || true
fi
cp "$ZSH_CUSTOM/themes/ohmy-pentest-report/ohmy-pentest-report.zsh-theme" \
   "$ZSH_CUSTOM/themes/ohmy-pentest-report.zsh-theme"

# Plugins (same set as the Mac)
[ ! -d "$ZSH_CUSTOM/plugins/zsh-autosuggestions" ] && \
    git clone https://github.com/zsh-users/zsh-autosuggestions "$ZSH_CUSTOM/plugins/zsh-autosuggestions"
[ ! -d "$ZSH_CUSTOM/plugins/zsh-syntax-highlighting" ] && \
    git clone https://github.com/zsh-users/zsh-syntax-highlighting "$ZSH_CUSTOM/plugins/zsh-syntax-highlighting"

# .zshrc: theme, plugins, and the git async-prompt fix (must precede sourcing OMZ)
sed -i 's/^ZSH_THEME=.*/ZSH_THEME="ohmy-pentest-report"/' ~/.zshrc
sed -i 's/^plugins=(.*)/plugins=(git zsh-autosuggestions zsh-syntax-highlighting web-search)/' ~/.zshrc
if ! grep -q "async-prompt force" ~/.zshrc; then
    sed -i "/^source \$ZSH\/oh-my-zsh.sh/i zstyle ':omz:alpha:lib:git' async-prompt force" ~/.zshrc
fi

# Default shell -> zsh
if [ "$(getent passwd "$USER" | cut -d: -f7)" != "$(command -v zsh)" ]; then
    sudo chsh -s "$(command -v zsh)" "$USER"
fi

echo "[*] Theme installed. In a new shell: enableall | setip tun0 | setip public"
echo "    Command log: ~/.pentest_history"

# ----------------------------------------
# Add aliases/functions to both zsh & bash
# ----------------------------------------
append_rc() {
    local rcfile=$1
    touch "$rcfile"

    if ! grep -q "mkcd()" "$rcfile"; then
        cat << 'EOF' >> "$rcfile"

function mkcd() { mkdir "$1"; cd "$1"; }

function td() {
    directory=$(tr -dc 'a-zA-Z0-9' < /dev/urandom | fold -w 32 | head -n 1)
    mkdir "/tmp/$directory"
    cd "/tmp/$directory"
}

function tf() {
    file=tf-$(tr -dc 'a-zA-Z0-9' < /dev/urandom | fold -w 5 | head -n 1)
    vim "/tmp/$file"
    echo "$file"
}

function cl() {
    DIR="$1"; [ -z "$DIR" ] && DIR="$HOME"
    builtin cd "$DIR" && ls
}

alias ip-grepper="grep -o '[0-9]\{1,3\}\.[0-9]\{1,3\}\.[0-9]\{1,3\}\.[0-9]\{1,3\}'"

# BloodHound CE
alias bhce='sudo systemctl start docker; sudo docker-compose -f ~/bloodhound-ce/docker/docker-compose.yml up -d; xdg-open http://localhost:8080 >/dev/null 2>&1 &'

# Remote access status
alias check-remote='echo "=== SSH ===" && sudo systemctl status ssh --no-pager -l | grep -E "Active|Port" ; echo "=== XRDP ===" && sudo systemctl status xrdp --no-pager -l | grep Active'

# Show box IPs (quick ref for operators)
alias myips='ip -4 addr show | grep -oP "(?<=inet )[\d.]+" | grep -v 127'

# --- Recon / Scanning ---
# Quick scan: top ports, version+script detection, save all formats
# Usage: nmapq <target> <output-basename>
function nmapq() { sudo nmap -sCV -T4 --open -oA "$2" "$1"; }

# Full scan: all 65535 ports, then version+script on found ports
# Usage: nmapfull <target> <output-basename>
function nmapfull() {
    sudo nmap -p- -T4 --open "$1" -oG "${2}_allports" \
    && ports=$(grep -oP '\d+(?=/open)' "${2}_allports.gnmap" | paste -sd,) \
    && sudo nmap -sCV -p "$ports" "$1" -oA "${2}_detail"
}

# --- Listeners ---
# rlwrap netcat listener: usage: rlnc <port>
function rlnc() { rlwrap nc -lvnp "$1"; }

# MSF multi/handler shorthand: usage: handler <port> <payload>
# e.g. handler 4444 windows/x64/meterpreter/reverse_tcp
function handler() {
    sudo msfconsole -q -x "use multi/handler; set LHOST 0.0.0.0; set LPORT $1; set payload $2; run"
}

EOF
    fi
}

append_rc ~/.bashrc
append_rc ~/.zshrc

source ~/.zshrc 2>/dev/null || true
source ~/.bashrc 2>/dev/null || true

# ----------------------------------------
# Summary
# ----------------------------------------
echo ""
echo "============================================"
echo " Pentest environment ready."
echo "============================================"
echo ""
echo " SSH  → port 2222 (password auth)"
echo "       Set a password if needed: passwd \$USER"
echo ""
echo " RDP  → port 3389"
echo "       Connect with mstsc / Remmina / FreeRDP"
echo "       Use OS username + password"
echo ""
echo " Box IPs:"
ip -4 addr show | grep -oP "(?<=inet )[\d.]+" | grep -v 127 | sed 's/^/       /'
echo ""
echo " Aliases:  bhce | check-remote | myips"
echo " Functions: nmapq | nmapfull | rlnc | handler"
echo " Prompt:   ohmy-pentest-report (enableall, setip <iface|ip|public>)"
echo "           commands logged to ~/.pentest_history"
echo "============================================"
echo " Open a fresh terminal to load shell aliases."
