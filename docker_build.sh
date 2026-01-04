#!/bin/bash
set -e

echo "[*] Docker imajı hazırlanıyor..."
docker build -t antigravity-builder .

echo "[*] Konteyner içinde derleme başlatılıyor..."
# --privileged: Loopback device kullanımı için şart
# -v $(pwd):/build: Mevcut klasörü içeri aktar
docker run --rm --privileged \
    -v "$(pwd):/build" \
    -e LB_ARCHITECTURES="amd64" \
    antigravity-builder \
    /bin/bash -c "
        echo '[*] APT Sandbox sorunu için yama uygulanıyor...'
        echo 'APT::Sandbox::User \"root\";' > /etc/apt/apt.conf.d/99sandbox
        echo 'APT::Sandbox::User \"root\";' > /etc/apt/apt.conf.d/99sandbox
        chmod 1777 /tmp

        echo '[*] Kaynak dosyalar konteynerin geçici alanına taşınıyor (Dosya sistemi hatasını önlemek için)...'
        mkdir -p /tmp/work
        cp -r /build/* /tmp/work/
        cd /tmp/work
        chmod +x build_iso.sh
        ./build_iso.sh
        cd iso-build
        echo '[*] İnşa Başlıyor...'
        lb build || { echo '[!] Derleme HATALI (Build Failed)'; exit 1; }
        echo '[*] ISO ve Cache Host makineye senkronize ediliyor...'
        cp *.iso /build/
        # Cache klasörünü host'a geri kopyala ki bir sonraki sefer indirme yapmasın
        mkdir -p /build/iso-build/cache
        cp -r cache/* /build/iso-build/cache/ 2>/dev/null || true
    "

echo "[*] İşlem tamamlandı. ISO dosyasını 'iso-build' klasöründe kontrol edin."
