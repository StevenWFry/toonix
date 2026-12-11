# Build image for the heimdall-kvm runner label: everything ci-build.sh and the
# QEMU test need, plus node for actions/checkout. Rebuild: see heimdall/README.md
FROM registry.fedoraproject.org/fedora:45
RUN dnf -y install lorax lorax-lmc-novirt anaconda-tui pykickstart xorriso python3-pillow \
        policycoreutils mtools dosfstools isomd5sum curl \
        nodejs git-core rsync findutils procps-ng \
        qemu-system-x86-core qemu-img socat ImageMagick \
 && dnf clean all \
 && printf 'keepcache=True\n' >> /etc/dnf/dnf.conf
