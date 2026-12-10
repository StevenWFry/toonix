# toonix-install.ks: turns a stock Fedora Everything netinstall into Toonix.
# Use it via an OEMDRV disc (scripts/make-oemdrv.sh) or inst.ks=<url>.
#
# Storage and the user account are deliberately NOT set here, so the
# installer stops and asks for exactly those two things. That makes this
# safe to boot on real hardware: nothing gets wiped without you clicking.
%include toonix-common.ks

graphical
rootpw --lock
bootloader --timeout=2
firstboot --disable
reboot

%packages
kernel
kernel-modules
%end
