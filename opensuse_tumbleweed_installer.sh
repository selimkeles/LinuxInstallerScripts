#!/bin/bash

# Tumbleweed only. -y = no confirm. Unknown package names get skipped by zypper
# (it prints "Package 'x' not found"), so scroll the output if something is missing.

# Quota is a tool to compare btrfs snapshots for their RSS and USS values, WHich allows analysis between current and selected snapshots shared data space and exclusive data space. After big updates and huge file changes quotas changes a lot and they need heavy recalculations which might create system freeze. So disable them.
sudo btrfs quota disable /
sudo snapper set-config NUMBER_LIMIT=10 NUMBER_LIMIT_IMPORTANT=10

sudo zypper --gpg-auto-import-keys refresh

sudo rpm --import https://packages.microsoft.com/keys/microsoft.asc &&
echo -e "[code]\nname=Visual Studio Code\nbaseurl=https://packages.microsoft.com/yumrepos/vscode\nenabled=1\nautorefresh=1\ntype=rpm-md\ngpgcheck=1\ngpgkey=https://packages.microsoft.com/keys/microsoft.asc" | sudo tee /etc/zypp/repos.d/vscode.repo > /dev/null
sudo zypper install code -y

# Coding
sudo zypper install -t pattern devel_basis devel_C_C++ devel_kernel -y
sudo zypper install coreutils \
kernel-default-devel \
make cmake clang Bear git \
gcc gcc-c++ \
openocd cross-arm-none-gcc16 cross-arm-none-newlib-devel \
avr-gcc cross-avr-binutils avr-libc \
nodejs npm-default \
python3-pip python313-pyserial \
sqlitebrowser \
meld \
opencode \
tio \
-y

# MSP430 GCC (TI full installer: compiler + gdb + headers)
# If the wget fails (TI sometimes wants a login), download the .7z manually into /tmp/msp430 and re-run from here
sudo zypper install 7zip -y
mkdir -p /tmp/msp430
cd /tmp/msp430
wget https://dr-download.ti.com/software-development/ide-configuration-compiler-or-debugger/MD-LlCjWuAbzH/9.3.1.2/msp430-gcc-full-linux-x64-installer-9.3.1.2.7z
7zz x msp430-gcc-full-linux-x64-installer-9.3.1.2.7z || 7z x msp430-gcc-full-linux-x64-installer-9.3.1.2.7z
chmod +x *.run
sudo ./*.run --mode unattended --prefix /opt/ti/msp430-gcc
echo 'export PATH="/opt/ti/msp430-gcc/bin:$PATH"' | sudo tee /etc/profile.d/msp430-gcc.sh
echo 'export PATH="/opt/ti/msp430-gcc/bin:$PATH"' >> ~/.bashrc
# headers/linker scripts end up in /opt/ti/msp430-gcc/include (use -I and -L with it)
cd ~

# arduino-cli (not in the repos, installs to ~/.local/bin)
mkdir -p ~/.local/bin
export PATH="$HOME/.local/bin:$PATH"
curl -fsSL https://raw.githubusercontent.com/arduino/arduino-cli/master/install.sh | BINDIR="$HOME/.local/bin" sh
arduino-cli config init
arduino-cli config add board_manager.additional_urls https://arduino.esp8266.com/stable/package_esp8266com_index.json
arduino-cli config add board_manager.additional_urls https://espressif.github.io/arduino-esp32/package_esp32_index.json
arduino-cli core update-index
arduino-cli core install esp32:esp32
arduino-cli core install esp8266:esp8266

# Text Editing
sudo zypper install nano \
vim \
texlive-scheme-full \
libreoffice \
-y

# Media (packman gives the full codecs, vendor change = dnf's --allowerasing)
sudo zypper install inkscape -y
sudo zypper addrepo -cfp 90 https://ftp.gwdg.de/pub/linux/misc/packman/suse/openSUSE_Tumbleweed/ packman
sudo zypper --gpg-auto-import-keys refresh
sudo zypper dist-upgrade --from packman --allow-vendor-change -y
sudo zypper install --allow-vendor-change ffmpeg libavcodec-full vlc vlc-codecs gstreamer-plugins-libav -y
sudo zypper install flatpak -y
sudo flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
flatpak install flathub com.stremio.Stremio -y

# General (docker comes from the normal repos, no docker-ce repo needed)
sudo zypper install htop \
MozillaFirefox \
MozillaThunderbird \
fastfetch \
tree \
dos2unix \
qbittorrent \
sqlite3 \
hplip \
zip \
kcolorchooser \
suse-prime \
rclone \
uv \
docker docker-compose docker-buildx containerd \
-y
sudo systemctl enable --now docker.service

# User groups (log out and back in to take effect)
# video = NVIDIA device files, docker = docker without sudo, dialout = serial ports
# One by one, so a missing group does not block the others
for g in video docker dialout; do sudo usermod -aG "$g" "$USER"; done

# PCB Stuff
sudo zypper install kicad -y
sudo zypper install qucs-s -y
flatpak install flathub com.solvespace.SolveSpace -y
# sudo zypper install wine winetricks -y
# cd /tmp/
# wget https://ltspice.analog.com/software/LTspice64.msi
# wine LTspice64.msi

# nvidia drivers
# open modules = RTX 20xx and newer. Older cards: nvidia-driver-G06-kmp-default nvidia-userspace-meta-G06
# check https://en.opensuse.org/SDB:NVIDIA_drivers if G06 became G07
# secure boot on = enroll the MOK key on next reboot
sudo zypper install openSUSE-repos-Tumbleweed-NVIDIA -y
sudo zypper --gpg-auto-import-keys refresh
sudo zypper install nvidia-open-driver-G06-signed-kmp-default -y -l

mkdir -p ~/Projects
cd ~/Projects
mkdir -p ~/Projects/LaTeX
cd ~/Projects/LaTeX
git clone git@github.com:selimkeles/CV.git
git clone git@github.com:selimkeles/ReportDraft.git
git clone git@github.com:rpgtex/DND-5e-LaTeX-Template.git

cd ~/Projects
mkdir -p Repos
cd ~/Projects/Repos

git clone git@github.com:selimkeles/AquaPrime.git "AquaPrime/PWA App"
git clone git@github.com:selimkeles/ESP8266_Firebase_DEMO.git "AquaPrime/ESPKartı"
git clone git@github.com:selimkeles/KlimaKontrol.git
git clone git@github.com:vedderb/bldc.git bldc
git clone git@github.com:selimkeles/MonsterAdvancer3.5.git "DnDStuff/MonsterAdvancer3.5"
git clone git@github.com:selimkeles/WildShape-Calculator.git "DnDStuff/WildShape"
git clone git@github.com:selimkeles/fedoraconfig.git fedoraconfig
git clone git@github.com:selimkeles/LI3MDL.git "MülakatProjeleri/LI3MDL"
git clone git@github.com:selimkeles/luna_assingment.git "MülakatProjeleri/luna_assingment"
git clone git@github.com:selimkeles/PatikaStoreApp.git "MülakatProjeleri/PatikaProjects/PatikaStoreApp"
git clone git@github.com:selimkeles/my_project_template.git my_project_template
git clone git@github.com:Ultrawipf/OpenFFBoard.git OpenFFBoard
git clone git@github.com:Empa-Teknoloji/Accelerator-Workshops-EdgeAI.git "Study/Accelerator-Workshops-EdgeAI"
git clone git@github.com:selimkeles/C_Examples.git "Study/C_Examples"
git clone git@github.com:agelastic/eudyptula.git "Study/eudyptula"
git clone git@github.com:selimkeles/MSP430G2553_Examples.git "Study/MSP430G2553_Examples"
git clone git@github.com:selimkeles/SVM_baremetal.git SVM_baremetal
git clone https://github.com/selimkeles/TaskScheduler.git TaskScheduler
git clone git@github.com:selimkeles/macrodb.git xmacro_db

cd ~/Projects
mkdir -p ~/Projects/PCB
cd ~/Projects/PCB

git clone git@github.com:selimkeles/DC_Bus.git DC_Bus
git clone git@github.com:kitspace/kicad_footprints.git kicad_footprints
git clone https://github.com/selimkeles/MeltaKiCadLibrary.git MELTA_LIB
git clone --recurse-submodules https://github.com/selimkeles/SVM_baremetal_hardware.git SVM_baremetal_hardware
