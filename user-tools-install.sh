#!/bin/bash
# Kali Internal Pentest Bootstrap Script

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
    wget

sudo systemctl enable --now docker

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

[ ! -d ~/tools/PetitPotam ] && git clone https://github.com/topotam/PetitPotam ~/tools/PetitPotam
[ ! -d ~/tools/DFSCoerce ] && git clone https://github.com/Wh04m1001/DFSCoerce ~/tools/DFSCoerce
[ ! -d ~/tools/ShadowCoerce ] && git clone https://github.com/Wh04m1001/ShadowCoerce ~/tools/ShadowCoerce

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

alias ip-grepper="grep -o '[0-9]\\{1,3\\}\\.[0-9]\\{1,3\\}\\.[0-9]\\{1,3\\}\\.[0-9]\\{1,3\\}'"

# SUDO-FORCED BHCE LAUNCH (fixed)
alias bhce='sudo systemctl start docker; sudo docker-compose -f ~/bloodhound-ce/docker/docker-compose.yml up -d; xdg-open http://localhost:8080 >/dev/null 2>&1 &'

EOF
    fi
}

append_rc ~/.bashrc
append_rc ~/.zshrc

source ~/.zshrc || true
source ~/.bashrc || true

echo "Pentest environment ready. Open a fresh terminal."
echo "Use: bhce"
