#!/usr/bin/env bash
# Gnome Guard — deploy to the Onyx testnet (onyx-1).
#
# Human steps first (NOT done by this script):
#   1. gnokey add <key>            (throwaway testnet-only key)
#   2. Fund the g1 address at https://faucet.gno.land (Onyx, hCaptcha)
#   3. Confirm: gnokey query bank/balances/<addr> -remote https://rpc.onyx.testnets.gno.land:443
#
# Then run:
#   DEPLOY_ADDR=<your-g1-address> KEY=<key> bash scripts/deploy-testnet.sh
#
# What this script does:
#   - copies gnomeguard/ to a temp dir with your address in the module path
#   - gnokey maketx addpkg to Onyx
#   - prints the live gnoweb URL
#   - does NOT call ClaimOwner (do that immediately yourself, same key —
#     see README; the first ClaimOwner wins)
#
# No mainnet anywhere in this script. Testnet only.
set -euo pipefail

: "${DEPLOY_ADDR:?set DEPLOY_ADDR to your g1 address, e.g. DEPLOY_ADDR=g1... bash scripts/deploy-testnet.sh}"
KEY="${KEY:-dev}"
CHAINID="onyx-1"
REMOTE="https://rpc.onyx.testnets.gno.land:443"
PKGPATH="gno.land/r/${DEPLOY_ADDR}/gnomeguard"

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TMP="$ROOT/.deploy-tmp"
rm -rf "$TMP"
mkdir -p "$TMP"
cp -r "$ROOT/gnomeguard" "$TMP/gnomeguard"
# Swap the placeholder module path for the deployer's address namespace.
sed -i "s|gno.land/r/deployer/gnomeguard|${PKGPATH}|" "$TMP/gnomeguard/gnomod.toml"
grep '^module' "$TMP/gnomeguard/gnomod.toml"

echo "== balance check =="
gnokey query "bank/balances/${DEPLOY_ADDR}" -remote "$REMOTE"

echo "== deploying $PKGPATH =="
gnokey maketx addpkg \
  -pkgpath "$PKGPATH" \
  -pkgdir "$TMP/gnomeguard" \
  -gas-fee 100000ugnot -gas-wanted 100000000 \
  -chainid "$CHAINID" -remote "$REMOTE" \
  "$KEY"
# NOTE (2026-12-03): addpkg for this realm uses ~31.5M gas. The previous
# -gas-wanted 5000000 failed with OutOfGasError on Onyx (29,323,893 used).
# 100M wanted / 100,000ugnot fee deployed successfully (tx
# K/npphUo2hu17hpO3FGne3rUGjPtqP5yQIvG8UYSR8w= at height 1597987). Also note: the deploy deducts
# ~4.6 GNOT beyond the gas fee (package storage deposit) — fund with headroom.

echo ""
echo "Deployed (or check the output above). Live page (may take a few seconds to enable):"
echo "  https://latest.testnets.gno.land/r/${DEPLOY_ADDR}/gnomeguard"
echo ""
echo "NEXT — claim ownership IMMEDIATELY, from the same key:"
echo "  gnokey maketx call -pkgpath \"$PKGPATH\" -func ClaimOwner \\"
echo "    -gas-fee 5000ugnot -gas-wanted 5000000 \\"
echo "    -chainid $CHAINID -remote $REMOTE $KEY"
rm -rf "$TMP"
