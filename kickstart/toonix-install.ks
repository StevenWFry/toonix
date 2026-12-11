# toonix-install.ks: turns a stock Fedora Everything netinstall into Toonix.
# Use it via the Toonix netinstall ISO, an OEMDRV disc, or inst.ks=<url>.
#
# Install flow (Omarchy-style): a %pre script asks five things on tty6
# (username, full name, git email, password, disk), then generates the
# storage and user kickstart snippets. Anaconda gets a complete kickstart,
# so its text UI never stops at the hub. The disk is wiped and the root
# filesystem is LUKS2-encrypted with the same password as the user.
#
# build-ks.sh inserts "%include /tmp/toonix-storage.ks" and
# "%include /tmp/toonix-user.ks" after the "text" line (they can't be here,
# because ksflatten/ksvalidator would try to read them at build time).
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

%pre --erroronfail
#!/bin/bash
ANS=/tmp/toonix-answers
STORAGE=/tmp/toonix-storage.ks
USERKS=/tmp/toonix-user.ks

q() { python3 -c 'import shlex,sys; print(shlex.quote(sys.argv[1]))' "$1"; }

if [ ! -s "$ANS" ]; then
    exec </dev/tty6 >/dev/tty6 2>&1
    chvt 6
    clear
    R=$'\e[1;31m'; B=$'\e[1m'; N=$'\e[0m'
    echo
    echo "   ${R}▲${N}  ${B}Toonix installer${N}"
    echo
    echo "   Five questions, then it installs. The disk you pick gets wiped and"
    echo "   encrypted with your password."
    echo

    while :; do
        read -r -p "   Username: " TUSER
        [[ "$TUSER" =~ ^[a-z_][a-z0-9_-]{0,31}$ ]] && [ "$TUSER" != root ] && break
        echo "   lowercase letters, digits, - and _ only, please"
    done
    read -r -p "   Full name: " TNAME
    while :; do
        read -r -p "   Email (for git): " TEMAIL
        [[ "$TEMAIL" == *@*.* ]] && break
        echo "   that doesn't look like an email address"
    done
    while :; do
        read -r -s -p "   Password (login + disk encryption): " P1; echo
        read -r -s -p "   Again: " P2; echo
        if [ "$P1" != "$P2" ]; then echo "   didn't match, try again"; continue; fi
        if [ "${#P1}" -lt 8 ]; then echo "   at least 8 characters, please"; continue; fi
        break
    done
    read -r -p "   Hostname [toonix]: " THOST
    THOST=${THOST:-toonix}

    # Disks: real ones only (no install media, loop, zram or optical)
    SRC=$(findmnt -no SOURCE /run/install/repo 2>/dev/null)
    SRC=${SRC:+/dev/$(lsblk -no PKNAME "$SRC" 2>/dev/null | head -1)}
    [ "$SRC" = /dev/ ] && SRC=""
    mapfile -t DISKS < <(lsblk -dpno NAME,TYPE,RO | awk '$2=="disk" && $3=="0" {print $1}' | grep -v -e zram -e loop ${SRC:+-e "^$SRC$"})
    if [ ${#DISKS[@]} -eq 0 ]; then echo "   no installable disk found"; sleep 30; exit 1; fi
    echo
    for i in "${!DISKS[@]}"; do
        printf "   %d) %s  %s  %s\n" $((i+1)) "${DISKS[$i]}" \
            "$(lsblk -dno SIZE "${DISKS[$i]}")" "$(lsblk -dno MODEL "${DISKS[$i]}")"
    done
    while :; do
        read -r -p "   Install to which disk? [1]: " n
        n=${n:-1}
        [[ "$n" =~ ^[0-9]+$ ]] && [ "$n" -ge 1 ] && [ "$n" -le ${#DISKS[@]} ] && break
    done
    TDISK=$(basename "${DISKS[$((n-1))]}")
    echo
    read -r -p "   ${R}Erase /dev/$TDISK and install Toonix?${N} Type yes: " ok
    [ "$ok" = yes ] || { echo "   cancelled, rebooting"; sleep 5; reboot -f; }

    {
        echo "TUSER=$(q "$TUSER")"; echo "TNAME=$(q "$TNAME")"; echo "TEMAIL=$(q "$TEMAIL")"
        echo "TPASS=$(q "$P1")"; echo "THOST=$(q "$THOST")"; echo "TDISK=$(q "$TDISK")"
    } > "$ANS"
    chmod 600 "$ANS"
    echo; echo "   Installing. Get a coffee; a small one."
    sleep 2
    chvt 1
fi

# shellcheck source=/dev/null
. "$ANS"
cat > "$STORAGE" <<EOF
ignoredisk --only-use=$TDISK
zerombr
clearpart --all --initlabel --drives=$TDISK
autopart --type=btrfs --encrypted --luks-version=luks2 --passphrase=$(q "$TPASS")
network --hostname=$THOST
EOF
cat > "$USERKS" <<EOF
user --name=$TUSER --gecos=$(q "$TNAME") --groups=wheel --plaintext --password=$(q "$TPASS")
EOF
chmod 600 "$STORAGE" "$USERKS"
# What %post needs (no password)
{ echo "TUSER=$(q "$TUSER")"; echo "TNAME=$(q "$TNAME")"; echo "TEMAIL=$(q "$TEMAIL")"; } > /tmp/toonix-git
%end

%post --nochroot
[ -f /tmp/toonix-git ] && install -m 600 /tmp/toonix-git /mnt/sysroot/root/.toonix-git
%end

%post
if [ -f /root/.toonix-git ]; then
    . /root/.toonix-git
    runuser -u "$TUSER" -- git config --global user.name "$TNAME"
    runuser -u "$TUSER" -- git config --global user.email "$TEMAIL"
    runuser -u "$TUSER" -- git config --global init.defaultBranch main
    rm -f /root/.toonix-git
fi
%end
