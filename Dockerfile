FROM debian:bookworm

# Etkileşimsiz kurulum için ortam değişkenleri
ENV DEBIAN_FRONTEND=noninteractive

# Gerekli paketleri yükle
RUN apt-get update && apt-get install -y \
    live-build \
    debootstrap \
    xorriso \
    debian-archive-keyring \
    sudo \
    grub-efi-amd64-bin \
    mtools \
    dosfstools \
    locales \
    && rm -rf /var/lib/apt/lists/*

# Locale Ayarları (Perl hatalarını önlemek için)
RUN echo "en_US.UTF-8 UTF-8" > /etc/locale.gen && \
    locale-gen && \
    update-locale LANG=en_US.UTF-8
ENV LANG=en_US.UTF-8
ENV LC_ALL=en_US.UTF-8

# Çalışma dizinini ayarla
WORKDIR /build

# Scripti kopyalamak yerine bind mount kullanacağız, bu sadece hazırlık
CMD ["/bin/bash"]
