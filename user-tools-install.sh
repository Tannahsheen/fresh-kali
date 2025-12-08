#!/bin/bash
# user-tools-installer.sh
# Run as a normal user after installing Kali.
# Installs core pentest tools via apt and pipx, plus BloodHound CE.

set -e

echo "Starting pentest tool installation..."

# ----------------------------------------
# Ensure pipx exists
# ----------------------------------------
if ! command -v pipx >/dev/null 2>&1; then
    echo "pipx not found. Installing via pip user install..."
    python3 -m pip install --user pipx --break-system-packages
    python3 -m pipx ensurepath
    echo "pipx installed. Restart your shell or source ~/.bashrc if needed."
fi

export PATH="$HOME/.local/bin:$PATH"

# ----------------------------------------
# Helpers
# ----------------------------------------
install_pipx_git() {
    local repo_url=$1
    local pkg_name=$2

    if pipx list | grep -i "$pkg_name" >/dev/null 2>&1; then
        echo "$pkg_name already installed. Skipping."
        return
    fi

    echo "Installing $pkg_name from $repo_url..."
    pipx install --force "git+$repo_url"
}

install_pipx_pypi() {
    local pkg_name=$1

    if pipx list | grep -i "$pkg_name" >/dev/null 2>&1; then
        echo "$pkg_name already installed. Skipping."
        return
    fi

    echo "Installing $pkg_name from PyPI..."
    pipx install --force "$pkg_name"
}

# ----------------------------------------
# APT tools
# ----------------------------------------
echo "Updating apt package index..."
sudo apt update

echo "Installing apt-based tools..."
sudo apt install -y \
    nmap \
    masscan \
    ffuf \
    feroxbuster \
    seclists

# ----------------------------------------
# pipx tools
# ----------------------------------------
echo "Installing NetExec..."
install_pipx_git "https://github.com/Pennyw0rth/NetExec.git" "netexec"

echo "Installing Impacket..."
install_pipx_pypi "impacket"

echo "Installing Responder..."
install_pipx_git "https://github.com/lgandx/Responder.git" "responder"

echo "Installing Sublist3r..."
install_pipx_git "https://github.com/aboul3la/Sublist3r.git" "sublist3r"

echo "Installing Certipy..."
install_pipx_pypi "certipy-ad"

# ----------------------------------------
# BloodHound CE
# ----------------------------------------
echo "Checking for BloodHound CE..."

if command -v bloodhound-ce >/dev/null 2>&1; then
    echo "BloodHound CE already installed. Skipping."
else
    echo "Installing BloodHound CE..."
    curl -LO https://ghst.ly/getbhce
    sudo bash getbhce
    rm getbhce
fi

# ----------------------------------------
# PATH sanity
# ----------------------------------------
if [[ ":$PATH:" != *":$HOME/.local/bin:"* ]]; then
    echo 'export PATH="$HOME/.local/bin:$PATH"' >> ~/.bashrc
    export PATH="$HOME/.local/bin:$PATH"
fi

echo "Pentest tools installed successfully. System ready."
