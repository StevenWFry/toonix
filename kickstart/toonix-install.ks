# toonix-install.ks: turns a stock Fedora Everything netinstall into Toonix.
# Use it via an OEMDRV disc (scripts/make-oemdrv.sh) or inst.ks=<url>.
#
# Text-mode installer (anaconda TUI): no browser, no GUI toolkit needed.
# Storage and the user account are deliberately NOT set here, so the
# installer stops and asks for exactly those two things. That makes this
# safe to boot on real hardware: nothing gets wiped without you clicking.
%include toonix-common.ks

text
rootpw --lock
bootloader --timeout=2
firstboot --disable
reboot

%packages
kernel
kernel-modules
# Only the live ISO needs a browser (its installer UI runs in one)
-firefox*
%end
