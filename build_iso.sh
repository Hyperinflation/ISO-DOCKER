#!/bin/bash

# Antigravity ISO Build Script (v2 - Dockerized)
# Bu script artık Docker konteyneri içinde çalışacak şekilde sadeleştirilmiştir.

set -e
GREEN='\033[0;32m'
RED='\033[0;31m'
NC='\033[0m'

echo -e "${GREEN}[*] Antigravity ISO Derleme Süreci (Docker Mode) Başlatılıyor...${NC}"

# 1. Temizlik ve Hazırlık
# Konteyner her çalıştığında temiz bir iso-build klasörü oluşturuyoruz.
# ANCAK: İndirilen paketleri (cache) koruyoruz ki tekrar internet harcamayalım.
if [ -d "iso-build/cache" ]; then
    echo -e "${GREEN}[*] Paket önbelleği korunuyor (Cache Hit)...${NC}"
    mv iso-build/cache /tmp/lb_cache_backup
fi

if [ -d "iso-build" ]; then
    echo -e "${RED}[!] Eski 'iso-build' klasörü temizleniyor...${NC}"
    rm -rf iso-build
fi

mkdir iso-build
cd iso-build

if [ -d "/tmp/lb_cache_backup" ]; then
    echo -e "${GREEN}[*] Önbellek geri yükleniyor...${NC}"
    mv /tmp/lb_cache_backup cache
fi

# 3. Ortam Değişkenleri (Docker içinde tanımlı ama garanti olsun)
export LB_MODE="debian"
# Ubuntu live-build'in varsayılanlarını ezmek için en garanti yöntem.
export LB_MODE="debian"
export LB_DISTRIBUTION="bookworm"
export LB_MIRROR_BOOTSTRAP="http://deb.debian.org/debian"
export LB_MIRROR_CHROOT="http://deb.debian.org/debian"
export LB_MIRROR_BINARY="http://deb.debian.org/debian"
export LB_ARCHITECTURES="amd64"

echo -e "${GREEN}[*] lb config çalıştırılıyor (Debian Modu)...${NC}"

lb config \
    --mode debian \
    --distribution bookworm \
    --archive-areas "main contrib non-free-firmware" \
    --mirror-bootstrap "http://deb.debian.org/debian" \
    --mirror-chroot "http://deb.debian.org/debian" \
    --mirror-binary "http://deb.debian.org/debian" \
    --security false \
    --debian-installer false \
    --bootloader grub-efi \
    --architectures amd64 \
    --apt-recommends true \
    --apt-options "--yes -o APT::Sandbox::User=root" \
    --keyring-packages debian-archive-keyring \
    --iso-volume "Antigravity OS"

# 4. Güvenlik Depolarını Elle Ekleme (Debian Bookworm Düzeltmesi)
# live-build varsayılan olarak 'bookworm/updates' kullanıyor (404 hatası), doğrusu 'bookworm-security'.
echo -e "${GREEN}[*] Güvenlik depoları manuel yapılandırılıyor...${NC}"
mkdir -p config/archives
echo "deb http://security.debian.org/debian-security bookworm-security main contrib non-free-firmware" > config/archives/security.list.chroot
cp config/archives/security.list.chroot config/archives/security.list.binary

# 4.1 APT Sandbox Fix (CHROOT İÇİN)
# 4.1 APT Sandbox Fix (CHROOT İÇİN)
mkdir -p config/includes.chroot/etc/apt/apt.conf.d
echo 'APT::Sandbox::User "root";' > config/includes.chroot/etc/apt/apt.conf.d/99sandbox

# 4.2 Dummy Dictionaries Package (EQUIVS STRATEJİSİ - FINAL BOSS)
# Sorunlu paketi "taklit eden" ama içi boş olan bir paket üretip kuracağız.
# Böylece bağımlılıklar (Calamares vb.) mutlu olacak ama bozuk script çalışmayacak.

# 4.2 Dummy Dictionaries Package (LOCAL REPO STRATEJİSİ - GENİŞLETİLMİŞ)
# Sorunlu paketi ve onun arkadaşlarını "taklit eden" .deb paketlerini üretip config/packages.chroot içine atıyoruz.
echo -e "${GREEN}[*] Fake dictionary paketleri üretiliyor...${NC}"

mkdir -p config/packages.chroot

create_fake_deb() {
    PKG_NAME=$1
    mkdir -p /tmp/fake-pkg/DEBIAN
    cat <<CONTROL > /tmp/fake-pkg/DEBIAN/control
Package: $PKG_NAME
Version: 99:9.99.99
Section: text
Priority: optional
Architecture: all
Maintainer: Antigravity <root@localhost>
Description: Fake $PKG_NAME to bypass install errors
CONTROL
    dpkg-deb --build /tmp/fake-pkg config/packages.chroot/${PKG_NAME}_9.99.99_all.deb
    rm -rf /tmp/fake-pkg
}

# Sorun çıkaran tüm çeteyi sahte paketlerle değiştiriyoruz
create_fake_deb "dictionaries-common"
create_fake_deb "aspell"
create_fake_deb "aspell-en"
create_fake_deb "hunspell"
create_fake_deb "hunspell-en-us"
create_fake_deb "libtext-iconv-perl"

# 4. Paket Listeleri
echo -e "${GREEN}[*] Paket listeleri oluşturuluyor...${NC}"
mkdir -p config/package-lists
cat <<EOF > config/package-lists/calamares.list.chroot
calamares
calamares-settings-debian
task-xfce-desktop
network-manager-gnome
gparted
weston
locales
EOF

# 5. Masaüstü Kısayolu (Calamares)
echo -e "${GREEN}[*] Masaüstü kısayolu oluşturuluyor...${NC}"
mkdir -p config/includes.chroot/etc/skel/Desktop
cat <<EOF > config/includes.chroot/etc/skel/Desktop/install-debian.desktop
[Desktop Entry]
Name=Install Antigravity OS
GenericName=Live Installer
Comment=Install the operating system to disk
Exec=sudo -E calamares
Icon=calamares
Terminal=false
Type=Application
Categories=System;
StartupNotify=true
EOF
chmod +x config/includes.chroot/etc/skel/Desktop/install-debian.desktop

# 6. GRUB Özelleştirme Hook'u
echo -e "${GREEN}[*] GRUB hook oluşturuluyor...${NC}"
mkdir -p config/hooks/normal

cat <<'EOF' > config/hooks/normal/99-custom-grub-menus.hook.binary
#!/bin/sh
GRUB_CFG="binary/boot/grub/grub.cfg"
if [ -f "$GRUB_CFG" ]; then
    echo "Customizing GRUB menu in $GRUB_CFG..."
    sed -i 's|Debian GNU/Linux Live (kernel .*)|\1|g' "$GRUB_CFG"
    sed -i 's|"Debian GNU/Linux Live"|"Antigravity OS (Live Mode)"|g' "$GRUB_CFG"
    sed -i 's|"Debian GNU/Linux Live (fail-safe mode)"|"Antigravity OS (Recovery Mode - Live)"|g' "$GRUB_CFG"
    sed -i 's|set timeout=.*|set timeout=10|g' "$GRUB_CFG"
else
    echo "Warning: $GRUB_CFG not found."
fi
EOF
chmod +x config/hooks/normal/99-custom-grub-menus.hook.binary

echo -e "${GREEN}[*] Yapılandırma TAMAMLANDI!${NC}"
echo -e "${GREEN}[*] Docker scripti otomatik olarak lb build işlemini başlatacak...${NC}"
