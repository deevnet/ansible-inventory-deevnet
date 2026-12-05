#!/usr/bin/env bash
#
# set-root-password-hash.sh - put a root password hash in hypervisors' vaults
#
#   scripts/set-root-password-hash.sh dv02hyp003p01 dv02hyp004p01
#
# Prompts for a password (twice), makes a SHA-512 crypt hash with
# `openssl passwd -6`, and writes it as vault_pve_root_password_hash into
# mobile/host_vars/<host>/vault.yml for each host named: one password for all
# of them. Run it once per host for different passwords. Nothing is printed
# but the file names.
#
# The vault files must be decrypted (or absent: they are created). Afterwards:
# deevnet.builder `make hypervisor-bootstrap LIMIT=<host>` sets the password on
# the node, then `make vault` here, commit and push.

set -euo pipefail

[[ $# -ge 1 ]] || { echo "usage: $0 <host> [<host>...]" >&2; exit 2; }
cd "$(dirname "$0")/.."

for host in "$@"; do
    dir="mobile/host_vars/$host"
    [[ -d "$dir" ]] || { echo "no $dir: not a host in this inventory" >&2; exit 1; }
    if [[ -f "$dir/vault.yml" ]] && head -1 "$dir/vault.yml" | grep -q '^\$ANSIBLE_VAULT'; then
        echo "$dir/vault.yml is encrypted: run make unvault first" >&2; exit 1
    fi
done

hash=$(openssl passwd -6)
[[ "$hash" == '$6$'* ]] || { echo "openssl did not return a SHA-512 hash" >&2; exit 1; }

for host in "$@"; do
    f="mobile/host_vars/$host/vault.yml"
    touch "$f" && chmod 0600 "$f"
    # Drop any earlier hash, then append the new one.
    sed -i '/^vault_pve_root_password_hash:/d' "$f"
    printf 'vault_pve_root_password_hash: "%s"\n' "$hash" >> "$f"
    echo "wrote vault_pve_root_password_hash to $f"
done
unset hash
