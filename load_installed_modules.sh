#!/bin/bash
# Load the modules just installed by DKMS. With Secure Boot enabled the
# kernel rejects them until the DKMS Machine Owner Key is enrolled.
set -u

KVER="${1:-$(uname -r)}"

if [ "$KVER" != "$(uname -r)" ]; then
    echo "Modules installed for kernel $KVER; they will load when that kernel boots."
    exit 0
fi

if modprobe aic_load_fw && modprobe aic8800_fdrv && modprobe aic_zlp_quirk; then
    echo "AIC8800 modules loaded."
    exit 0
fi

MOK_DER="/var/lib/shim-signed/mok/MOK.der"
sb_state="$(mokutil --sb-state 2>/dev/null || true)"
key_state="$(mokutil --test-key "$MOK_DER" 2>&1 || true)"

if printf '%s\n' "$sb_state" | grep -q 'SecureBoot enabled' \
    && [ -f "$MOK_DER" ] \
    && printf '%s\n' "$key_state" | grep -q 'is not enrolled'; then
    cat <<EOF

The modules are installed, but Secure Boot rejected their signature
(Key was rejected by service). The DKMS key is not enrolled yet.

Reboot, then in the blue MOK manager choose:
  Enroll MOK -> Continue -> Yes
and enter the one-time password you set below.
After login the modules load from /etc/modules-load.d/aic8800.conf.

EOF
    if mokutil --list-new 2>/dev/null | grep -q 'Certificate'; then
        echo "A MOK enrollment request is already waiting. Reboot to confirm it."
        exit 0
    fi
    if [ -t 0 ]; then
        echo "Set a one-time enrollment password (it is not your login password)."
        mokutil --import "$MOK_DER" || true
        echo "Reboot now and confirm the enrollment."
    else
        echo "Run: sudo mokutil --import $MOK_DER"
        echo "Then reboot and confirm the enrollment."
    fi
    exit 0
fi

echo "AIC8800 modules are installed, but loading them failed." >&2
exit 1
