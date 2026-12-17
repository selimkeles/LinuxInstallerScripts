#!/bin/bash

# Coding
# sudo rpm --import https://packages.microsoft.com/keys/microsoft.asc &&
# echo -e "[code]\nname=Visual Studio Code\nbaseurl=https://packages.microsoft.com/yumrepos/vscode\nenabled=1\nautorefresh=1\ntype=rpm-md\ngpgcheck=1\ngpgkey=https://packages.microsoft.com/keys/microsoft.asc" | sudo tee /etc/yum.repos.d/vscode.repo > /dev/null
# sudo dnf install code -y
sudo dnf copr enable nielsenb/msp430-development-tools -y
sudo dnf install @development-tools \
coreutils \
kernel-devel \
make cmake clang bear git \
gcc gcc-c++ \
openocd arm-none-eabi-gcc arm-none-eabi-newlib \
avr-gcc avr-gcc-c++ \
msp430-elf-gcc msp430-elf-binutils msp430-elf-gdb mspds msp430flasher msp430-gcc-support-files \
nodejs npm \
arduino-cli \
pip \
sqlitebrowser \
meld \
opencode \
tio \
-y

arduino-cli config add board_manager.additional_urls http://arduino.esp8266.com/stable/package_esp8266com_index.json
arduino-cli config add board_manager.additional_urls https://espressif.github.io/arduino-esp32/package_esp32_index.json
arduino-cli core update-index
arduino-cli core install esp32:esp32
arduino-cli core install esp8266:esp8266

# Text Editing
sudo dnf install nano \
vim \
texlive-scheme-full \
libreoffice-calc \
libreoffice-writer \
-y

# Media
sudo dnf install inkscape \
vlc \
ffmpeg \
--allowerasing \
-y
flatpak install flathub com.stremio.Stremio -y

# General
sudo dnf config-manager addrepo --from-repofile https://download.docker.com/linux/fedora/docker-ce.repo
sudo dnf install \
htop \
firefox \
thunderbird \
fastfetch \
tree \
dos2unix \
qbittorrent \
sqlite3 \
hplip \
kcolorchooser \
zip \
rclone \
uv \
docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin \
-y

# User groups (log out and back in to take effect)
# video = NVIDIA device files, docker = docker without sudo, dialout = serial ports
# One by one, so a missing group does not block the others
for g in video docker dialout; do sudo usermod -aG "$g" "$USER"; done

# # asusctl
# sudo dnf install --nogpgcheck --repofrompath 'terra,https://repos.fyralabs.com/terra$releasever' terra-release -y
# sudo dnf install asusctl asusctl-rog-gui -y
# sudo systemctl enable --now asusd.service
# sudo dnf swap tuned-ppd power-profiles-daemon --allowerasing
# sudo systemctl enable --now power-profiles-daemon.service

# PCB Stuff
sudo dnf install dnf-plugins-core -y
sudo dnf copr enable @kicad/kicad-stable -y
sudo dnf install kicad kicad-packages3d kicad-doc -y
sudo dnf copr enable rustyclanker/Solvespace -y
sudo dnf install solvespace -y
sudo dnf install qucs-s -y
# sudo dnf install wine winetricks -y
# cd /tmp/
# wget https://ltspice.analog.com/software/LTspice64.msi
# wine LTspice64.msi

# nvidia prop drivers
sudo dnf install https://mirrors.rpmfusion.org/free/fedora/rpmfusion-free-release-$(rpm -E %fedora).noarch.rpm https://mirrors.rpmfusion.org/nonfree/fedora/rpmfusion-nonfree-release-$(rpm -E %fedora).noarch.rpm
sudo dnf install akmod-nvidia xorg-x11-drv-nvidia-cuda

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
