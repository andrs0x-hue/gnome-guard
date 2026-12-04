#!/usr/bin/env bash
# Gnome Guard — attack simulator (local devnet).
#
# Runs 6 attack cases against a realm on a LOCAL gnodev chain and prints
# PASS/FAIL per case. Nothing here touches a public network.
#
# Setup (one terminal):
#   gnokey add alice            # owner key (do this BEFORE starting gnodev)
#   gnokey add stranger         # second key, for the non-allowlisted address
#   cd gnomeguard && gnodev .   # serves http://localhost:8888, chainid dev
#
# Then (another terminal), with the two addresses from `gnokey list`:
#   KEY=alice \
#   OWNER_ADDR=g1... \
#   STRANGER_ADDR=g1... \
#   bash scripts/simulate.sh
#
# Passwords: gnokey reads the key passphrase from a terminal by default,
# which does not work when this script runs non-interactively, so each
# maketx call uses -insecure-password-stdin and gets ONE fresh password
# line from the SIM_PASSWORD env var (piped per call — do NOT pipe a
# fixed list of lines into this script's stdin: the first gnokey call
# reads stdin to EOF and later calls then see nothing).
#   SIM_PASSWORD='<key-passphrase>' KEY=alice OWNER_ADDR=... \
#     STRANGER_ADDR=... bash scripts/simulate.sh
# (Local dev keys only — never use a real/mainnet key or passphrase here.
# Do not store the passphrase in a file; pass it in the environment.)
#
# Gas: ClaimOwner measured ~2,389,753 gas on a local gnodev chain, which
# exceeds the 2,000,000 this script originally set, so -gas-wanted is
# 5,000,000 everywhere here (same fix applied to the README / Render /
# deploy-script examples — 2026-12-03).
#
# Cases: (1) legit withdraw passes; (2) over max-per-tx rejected;
# (3) over daily limit rejected; (4) cooldown violation rejected;
# (5) non-allowlisted destination rejected; (6) paused vault rejects,
# then works after unpause.
#
# NOT run in the build VM (it needs a live gnodev chain). Expected
# output is a PASS line per case; see docs/TESTS.md.
set -u
KEY="${KEY:-alice}"
PKGPATH="${PKGPATH:-gno.land/r/deployer/gnomeguard}"
REMOTE="${REMOTE:-http://localhost:26657}"
CHAINID="${CHAINID:-dev}"
: "${OWNER_ADDR:?set OWNER_ADDR to the owner g1 address (gnokey list)}"
: "${STRANGER_ADDR:?set STRANGER_ADDR to a second g1 address (gnokey list)}"

PASS=0
FAIL=0

call() { # call <func> [extra gnokey args...] — prints raw output, returns 0 on OK!
  local func="$1"; shift
  # -insecure-password-stdin: one fresh passphrase line per call from
  # $SIM_PASSWORD (see header). Required for non-interactive runs;
  # gnokey's default terminal prompt fails with "inappropriate ioctl".
  printf '%s\n' "${SIM_PASSWORD:?set SIM_PASSWORD to the local dev key passphrase}" |
    timeout 30 gnokey maketx call \
      -pkgpath "$PKGPATH" -func "$func" "$@" \
      -insecure-password-stdin \
      -gas-fee 5000ugnot -gas-wanted 5000000 \
      -chainid "$CHAINID" -remote "$REMOTE" "$KEY" 2>&1
}

expect_ok() { # expect_ok <name> <output>
  if echo "$2" | grep -q "OK!"; then
    echo "PASS: $1"; PASS=$((PASS+1))
  else
    echo "FAIL: $1 — expected success, got:"; echo "$2" | tail -5; FAIL=$((FAIL+1))
  fi
}

expect_fail() { # expect_fail <name> <output>
  if echo "$2" | grep -q "OK!"; then
    echo "FAIL: $1 — expected rejection, but it SUCCEEDED"; FAIL=$((FAIL+1))
  else
    echo "PASS: $1 (rejected as expected)"; PASS=$((PASS+1))
  fi
}

echo "== Gnome Guard attack simulator =="
echo "realm: $PKGPATH  key: $KEY  remote: $REMOTE"
echo ""

echo "-- preflight: can we read the realm? (is gnodev running?) --"
if ! timeout 15 gnokey query vm/qeval -data "$PKGPATH.Balance()" -remote "$REMOTE" 2>&1 | head -3; then
  echo "ABORT: cannot query $PKGPATH at $REMOTE — start gnodev first (cd gnomeguard && gnodev .)"
  exit 1
fi
echo ""

echo "-- setup: claim owner (fails harmlessly if already claimed) --"
OUT=$(call ClaimOwner || true)
if echo "$OUT" | grep -q "OK!"; then
  echo "owner claimed"
else
  # Either already claimed (expected on re-runs) or a real failure —
  # show the output so a failure is not mistaken for "already claimed".
  echo "(ClaimOwner did not return OK! — continuing; output:)"
  echo "$OUT" | tail -5
fi

echo "-- setup: cooldown 0, so only the dedicated cooldown case can fire --"
expect_ok "set cooldown 0" "$(call SetCooldownBlocks -args 0)"

echo "-- setup: deposit 5 GNOT --"
expect_ok "deposit 5 GNOT" "$(call Deposit -send 5000000ugnot)"

echo ""
echo "== CASE 1: legit withdrawal passes =="
expect_ok "withdraw 0.5 GNOT to owner" "$(call Withdraw -args "$OWNER_ADDR" -args 500000)"

echo ""
echo "== CASE 2: over max-per-tx (2 GNOT > 1 GNOT) is rejected =="
expect_fail "withdraw 2 GNOT" "$(call Withdraw -args "$OWNER_ADDR" -args 2000000)"

echo ""
echo "== CASE 3: over daily limit is rejected =="
expect_ok "set daily limit to 1 GNOT" "$(call SetDailyLimit -args 1000000)"
# 0.5 GNOT already spent today; 0.6 more would make 1.1 > 1.0.
expect_fail "withdraw 0.6 GNOT (daily)" "$(call Withdraw -args "$OWNER_ADDR" -args 600000)"
expect_ok "restore daily limit to 5 GNOT" "$(call SetDailyLimit -args 5000000)"

echo ""
echo "== CASE 4: cooldown violation is rejected =="
expect_ok "set cooldown to 100000 blocks" "$(call SetCooldownBlocks -args 100000)"
expect_fail "withdraw during cooldown" "$(call Withdraw -args "$OWNER_ADDR" -args 100000)"
expect_ok "set cooldown back to 0" "$(call SetCooldownBlocks -args 0)"

echo ""
echo "== CASE 5: non-allowlisted destination is rejected =="
expect_ok "enable allowlist" "$(call SetAllowlistEnabled -args true)"
expect_ok "allowlist the owner" "$(call AddAllowlist -args "$OWNER_ADDR")"
expect_fail "withdraw to stranger" "$(call Withdraw -args "$STRANGER_ADDR" -args 100000)"
expect_ok "withdraw to allowlisted owner" "$(call Withdraw -args "$OWNER_ADDR" -args 100000)"
expect_ok "disable allowlist" "$(call SetAllowlistEnabled -args false)"

echo ""
echo "== CASE 6: paused vault rejects, then works after unpause =="
expect_ok "pause the vault" "$(call SetPaused -args true)"
expect_fail "withdraw while paused" "$(call Withdraw -args "$OWNER_ADDR" -args 100000)"
expect_ok "unpause the vault" "$(call SetPaused -args false)"
expect_ok "withdraw after unpause" "$(call Withdraw -args "$OWNER_ADDR" -args 100000)"

echo ""
echo "== RESULT: $PASS passed, $FAIL failed =="
[ "$FAIL" -eq 0 ]
