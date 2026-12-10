# toonix-live.ks: live ISO, built with livemedia-creator --make-iso.
%include toonix-common.ks

zerombr
clearpart --all
part / --size=9216 --fstype=ext4
bootloader --location=none
rootpw --lock --iscrypted locked
shutdown

%packages
kernel
kernel-modules
kernel-modules-extra
dracut-live
livesys-scripts
anaconda-live
@anaconda-tools
glibc-all-langpacks
%end

%post
# Live session plumbing (mirrors what Fedora's own live images do)
systemctl enable livesys.service livesys-late.service
if [ -f /etc/sysconfig/livesys ]; then
    sed -i 's/^livesys_session=.*/livesys_session="xfce"/' /etc/sysconfig/livesys
    grep -q '^livesys_session=' /etc/sysconfig/livesys || echo 'livesys_session="xfce"' >> /etc/sysconfig/livesys
fi
systemctl enable tmp.mount || true
rm -f /var/lib/rpm/__db* /core* /boot/*-rescue*
rm -f /etc/machine-id
touch /etc/machine-id
%end
