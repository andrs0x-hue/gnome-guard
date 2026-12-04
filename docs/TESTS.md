# Tests — Gnome Guard

## Status: VERIFIED 2026-12-03 (17/17 unit tests + 19/19 simulator checks)

**`bash scripts/run-tests.sh` passes in this VM** (gno v1.8.1, `GNOROOT=$HOME/.gno/src`, run 2026-12-03 21:2x WIB): `gno fmt` clean, `gno lint` clean, **`gno test -v ./...` 17/17 PASS, 0 FAIL** (`ok . 2.89s` on the final run). The attack simulator also passes on a live local chain — see below.

History: the first run (2026-12-03, before Andreas's 21:18 WIB go-ahead) could not run at all — `gno test` needs the gnolang/gno source tree as `GNOROOT` and that clone had failed an execution-risk check, so it was deliberately not used. Andreas then explicitly authorized using the already-cloned tree (`~/.gno/src`) and making routine build decisions autonomously, so the tree was used as GNOROOT only (no files copied from it into this repo; the toolchain binaries in `~/.gno/bin` were installed separately by the official installer).

### Bugs found and fixed while getting to green (2026-12-03)

1. **`runtime.CurrentRealm()` does not exist in Gno v1.8.1** — `gno lint` failed with `undefined: runtime.CurrentRealm`. Fixed in `init()`: `pkgPath = unsafe.CurrentRealm().PkgPath()` (the documented deploy-time lookup; `unsafe` is not used for caller auth anywhere in this realm). No test was edited to hide this — the realm code was fixed.
2. **Gas wanted too low** — first on-chain `ClaimOwner` used 2,389,753 gas, over the 2,000,000 the scripts/examples set. Raised `-gas-wanted` to 5,000,000 in `simulate.sh`, `render.gno`, `README.md`, and `deploy-testnet.sh`.
3. **Gas fee too low for the new gas wanted** — the local chain charges 1 ugnot / 1000 gas, so 5,000,000 gas needs a 5,000 ugnot fee; the scripts paid 2,000. Raised `-gas-fee` to 5000ugnot in the same places.
4. **Simulator password handling** — `gnokey maketx` reads its passphrase from a terminal; piped stdin fails with `inappropriate ioctl`, and piping a fixed list of password lines fails because the first call reads stdin to EOF. Fixed: `simulate.sh` now takes `SIM_PASSWORD` from the environment and pipes one fresh line per call with `-insecure-password-stdin` (local dev keys only — see the script header).

## Attack simulator: 19/19 PASS on a local gnodev chain (2026-12-03)

Ran `gnodev local` (chain `dev`, realm `gno.land/r/deployer/gnomeguard`, throwaway local keys `alice`/`stranger`, premine 100 GNOT / 10 GNOT) + `SIM_PASSWORD=... bash scripts/simulate.sh`. Exit 0, **19 passed, 0 failed**: owner claimed, cooldown set to 0, deposit 5 GNOT, then all 6 cases — legit withdraw passes; over max-per-tx rejected; over daily limit rejected; cooldown violation rejected; non-allowlisted destination rejected; paused vault rejects, then works after unpause.

Final on-chain state verified by `gnokey query vm/qeval`: Balance 4,300,000 ugnot, Owner `g1e0f2ass5j6q8m402kewhcqw8hqn8szzapztt2f`, SpentToday 700,000, WithdrawCount 3, TotalDeposited 5,000,000, TotalWithdrawn 700,000 — exactly the 3 successful withdrawals (0.5 + 0.1 + 0.1 GNOT). The gnoweb page (`http://127.0.0.1:8888/r/deployer/gnomeguard`) returned HTTP 200 with the realm title.

Caveat: the local chain's block height stayed at 0 during the run (empty blocks off), so cooldown-expiry-by-height and day-rollover-by-height were verified in the unit tests (boundary cases, explicit heights), not on-chain. The crossing wrappers + the real banker send ARE covered on-chain by this simulator run.

Reproduce it yourself: `gnokey add alice` / `gnokey add stranger` (local dev keys), start `gnodev local -add-account <alice-g1>=100000000ugnot ...` from `gnomeguard/`, then `SIM_PASSWORD='<pass>' KEY=alice OWNER_ADDR=... STRANGER_ADDR=... bash scripts/simulate.sh` from the repo root.

## What the 17 tests cover

File: `gnomeguard/gnomeguard_test.gno`. All tests drive the internal rule functions directly (explicit caller + explicit height), no chain needed.

| # | Test | Covers |
| --- | --- | --- |
| 1 | TestClaimOwnerFirstWins | First claim wins; second claim rejected; transfer by non-owner rejected; transfer by owner works |
| 2 | TestDepositRules | Non-owner / zero / negative deposit rejected; owner deposit updates balance + total |
| 3 | TestSetterValidation | Non-owner setter rejected; maxPerTx 0 / above daily rejected; daily below maxPerTx / zero rejected; cooldown negative rejected; valid changes apply |
| 4 | TestWithdrawPass | Legit withdrawal updates balance, spent-today, count, total, history |
| 5 | TestWithdrawNonOwner | Non-owner withdrawal rejected ("only the owner can withdraw") |
| 6 | TestWithdrawOverMaxPerTx | 2 GNOT vs 1 GNOT cap rejected |
| 7 | TestWithdrawInsufficient | 6 GNOT from a 5 GNOT vault rejected |
| 8 | TestWithdrawDailyLimit | 0.5 spent + 0.6 more vs 1 GNOT daily rejected (cooldown cleared so the daily rule is the one firing) |
| 9 | TestWithdrawCooldown | Withdraw 50 blocks later rejected; exactly 100 blocks later passes (boundary) |
| 10 | TestWithdrawAllowlist | Non-listed destination rejected; listed passes; allowlist-off passes |
| 11 | TestWithdrawPaused | Paused rejects; unpause restores |
| 12 | TestWithdrawZeroAndNegative | 0 and negative amounts rejected |
| 13 | TestDayRollover | Same-day top-up over daily rejected; one full window later the spend resets |
| 14 | TestAllowlistAddRemove | Double-add rejected; remove of non-listed rejected; removal clears lookup + list |
| 15 | TestHistoryCapped | 25 withdrawals → history capped at 20, count still 25 |
| 16 | TestFormatGNOT | 0, 1 ugnot, 0.999999, 1, 1.5, 12.345678, negative |
| 17 | TestRenderShowsState | Render contains project name, owner address, "2.500000" balance |

## What is NOT covered by unit tests

- **The crossing wrappers** (`ClaimOwner`, `Deposit`, `Withdraw`, all setters). They need a real transaction context (`cur.Previous().IsUserCall()`, `unsafe.OriginSend()`). Verified by `scripts/simulate.sh` on a local `gnodev` chain — 19/19 PASS on 2026-12-03 (see above).
- **The actual banker send.** `banker.NewBanker(banker.BankerTypeRealmSend, cur).SendCoins(...)` is one line copied from the verified cutpurse pattern on Onyx; it only executes on-chain. The simulator's CASE 1 (legit withdrawal) is the check that real coins move — verified: the vault balance dropped by exactly the withdrawn amount on-chain.
- **Testnet deployment.** Not attempted. Needs a human faucet captcha + key; see README. The Onyx gas price / fee ratio is unverified on the public testnet — the local chain charges 1 ugnot / 1000 gas, and the deploy/call examples now use 5000ugnot fee for 5,000,000 gas wanted; confirm the fee on Onyx before submitting (the deploy script prints the balance check first).
- **`gno fmt` / `gno lint` cleanliness.** Verified clean by `scripts/run-tests.sh` (2026-12-03).

## Environment checks actually performed (2026-12-03, this VM)

- Gno toolchain v1.8.1 installed to `~/.gno/bin`: `gno`, `gnokey`, `gnodev` present and reporting versions. (`gnoweb` download failed twice in the installer with a curl write error; `gnodev` serves the web UI, so it is not needed.) No standalone `go` binary is on PATH in this VM; the gno binaries are self-contained.
- Onyx testnet RPC reachable by HTTPS GET (`https://rpc.onyx.testnets.gno.land:443/status` returns node info) and `https://faucet.gno.land` returns HTTP 200. No transaction was broadcast to Onyx; `gnokey`'s ability to POST from this VM was not tested.
- `gno test` / `gno fmt` / `gno lint` on this repo: **pass** with `GNOROOT=$HOME/.gno/src` (17/17 tests, see above). Without GNOROOT they fail at stdlib setup (`package strconv is not in std`) — that is why the README quickstart sets GNOROOT first.

## Testnet deployment: LIVE on Onyx, 2026-12-03

- **Realm:** `gno.land/r/g12uq5txhf3nfgw384t2ztmua8uknvrqc2vkvuzn/gnomeguard`
- **Live URL:** https://onyx.testnets.gno.land/r/g12uq5txhf3nfgw384t2ztmua8uknvrqc2vkvuzn/gnomeguard (verified via curl: gnoweb title "gnomeguard · realm by g12u...vuzn", page contains "Gnome Guard", "Owner: g12uq5txhf3nfgw384t2ztmua8uknvrqc2vkvuzn", "Status: live")
- **Deploy tx:** `K/npphUo2hu17hpO3FGne3rUGjPtqP5yQIvG8UYSR8w=` at height 1597987, gas wanted 100,000,000, gas used 31,456,906, `OK!`
- **First attempt failed (out of gas):** tx `T/Onab7hBQt3ZOE3+MqnWx6amDtXXhvgbOh/E2kUNkI=` at height 1597978, gas wanted 5,000,000, gas used 29,323,893 during `AddInertPackagePreprocess`. Lesson: `addpkg` for this realm needs ~31.5M gas; `scripts/deploy-testnet.sh` now uses 100,000,000 wanted / 100,000ugnot fee.
- **Funding:** 100 GNOT from faucet.gno.land (account 4553, sequence 0 at start). Balance after failed tx: 99,995,000 ugnot; after deploy: 95,273,700 ugnot (deploy deducted 4,721,300 ugnot total — 100,000 gas fee + ~4,621,300, most likely the package storage deposit); after `ClaimOwner`: 95,261,300 ugnot, sequence 3.
- **ClaimOwner:** signed at sequence 2; the first broadcast reply was lost (relay returned 502) but the tx had reached the node — a retry reported "Tx already exists in cache", and gnoweb then showed the owner set. The claim tx hash was not captured (broadcast response lost); ownership is proven by the gnoweb Owner field + sequence 3 instead.
- **Deploy package:** `gnomeguard_test.gno` was excluded from the deployed package (test file only, 3 files deployed: `gnomeguard.gno`, `gnomod.toml`, `render.gno`).
- **VM workaround:** `gnokey` cannot reach the Onyx RPC directly from this VM (`tls: first record does not look like a TLS handshake`; its client ignores the egress proxy). Deploy used offline `gnokey maketx addpkg -broadcast=false` + `gnokey sign` (account/sequence from curl `abci_query`), then `gnokey broadcast` through a temporary local relay on `127.0.0.1:26657` forwarding to the RPC via a proxy-aware client. The relay was stopped after the deploy; `gnokey` on a normal machine should work directly.
- **Not yet done on the live realm:** no testnet deposit/withdraw (vault balance 0). Do that before recording the demo video.

## Live testnet test: deposit + withdraw, 2026-12-03 (21:5x WIB)

All four steps ran against the live Onyx realm (`gno.land/r/g12uq5txhf3nfgw384t2ztmua8uknvrqc2vkvuzn/gnomeguard`) from this VM, using the throwaway `dev` key (account 4553). Same workaround as the deploy: offline `gnokey maketx call -broadcast=false` + `gnokey sign` (account/sequence from curl `abci_query`) + `gnokey broadcast` through the local relay (`/tmp/rpcproxy.py`, `127.0.0.1:26657`). Direct `gnokey` RPC still fails in this VM; the relay + curl path works but the upstream is flaky — several `502` / `IncompleteRead` errors on reads and account queries during this run, all cleared on retry. Starting wallet balance: 95,261,300 ugnot.

| Step | Result | Tx hash | Height | Gas used | Notes |
| --- | --- | --- | --- | --- | --- |
| 1. Deposit 2 GNOT (`Deposit`, `-send 2000000ugnot`) | ✅ PASS | `4Mo9aHvo+ic6XdJ40j03DKoqlMLJ6FuFV/1drNbcyLs=` | 1598259 | 3,302,690 (cost 6,000 ugnot: 5,000 fee + 1,000 storage) | Vault `Balance()` 0 → 2,000,000; realm bank balance 2,000,000 ugnot; wallet 95,261,300 → 93,255,300 (2,000,000 sent + 6,000 cost, exact) |
| 2. Legit withdraw 0.5 GNOT to owner | ✅ PASS | `hvIVg5lHH9qL2mgs5jYzBpXTGADZtJUVCn1h24S/SXI=` | 1598272 | 4,295,923 (cost 115,200 ugnot: 5,000 fee + 110,200 storage for the history entry) | First attempt failed on a relay 502 at the account-query step (no tx sent); retry succeeded. Vault 2,000,000 → 1,500,000; `WithdrawCount` 0 → 1; `TotalWithdrawn` 500,000; wallet 93,255,300 → 93,640,100 (exact: +500,000 − 115,200) |
| 3. Over-limit withdraw 1.5 GNOT (max-per-tx is 1 GNOT) | ✅ PASS — rejected on-chain | `nOWAOIiQK1T4w+wRGEnJEEF58L1ylHozA19VfCvTcp0=` | 1598300 | 1,884,540 (cost 5,000 ugnot fee only) | `CheckWithdraw` preview first returned `"amount exceeds max per transaction"`; the broadcast tx then failed delivery with `gnomeguard: withdraw rejected: amount exceeds max per transaction` (panic at `gnomeguard.gno:456`), `EVENTS: []`. Vault balance, `SpentToday`, `WithdrawCount` all unchanged afterwards. Two `simulate-only` attempts before this failed on relay 502s at the account-query step, so the rejection was proven by broadcast instead — no extra gas beyond the 5,000 fee. Note: 1.5 GNOT was chosen deliberately — 2 GNOT would have tripped "insufficient vault balance" first (vault held 1.5 GNOT), not the max-per-tx rule |
| 4a. Withdraw 0.1 GNOT during cooldown (last withdraw 1598272, cooldown 100 blocks) | ✅ PASS — rejected on-chain | `eClgF1LgPwlSg9QU69+gSPi5JL7NFvMIT0hGpXN/Y8o=` | 1598319 | 2,405,678 (cost 5,000 ugnot fee only) | Rejected with `gnomeguard: withdraw rejected: cooldown active, try again later`, `EVENTS: []`, no funds moved |
| 4b. Withdraw 0.1 GNOT after cooldown expired (height 1598376) | ✅ PASS | hash not captured — see note | 1598391 | 4,531,447 (cost 80,700 ugnot: 5,000 fee + 75,700 storage) | Cooldown expires at 1598272+100 = 1598372; waited until height 1598376, then withdrew. Vault 1,500,000 → 1,400,000; `WithdrawCount` 1 → 2; `SpentToday` 600,000; `TotalWithdrawn` 600,000; realm bank 1,400,000 ugnot; gnoweb shows Balance 1.400000. Wallet 93,635,100 → 93,649,400 (see the 5,000 ugnot note below) |

**Final live state (verified 2026-12-03, height ~1598391):** vault `Balance()` 1,400,000 ugnot (1.4 GNOT), `TotalDeposited()` 2,000,000, `TotalWithdrawn()` 600,000, `SpentToday()` 600,000, `WithdrawCount()` 2, owner `g12uq5txhf3nfgw384t2ztmua8uknvrqc2vkvuzn`, wallet 93,649,400 ugnot (93.6494 GNOT), account sequence 8.

**Two honest caveats from this run:**
- The step-4b tx hash was not captured: the broadcast output was truncated (`head -12`) and the block lookup to recover it failed repeatedly on upstream `IncompleteRead` errors. The withdrawal itself is proven by the state above (vault/bank/wallet/gnoweb all agree), not by the hash.
- Wallet arithmetic is off by exactly 5,000 ugnot (expected 93,654,400 after step 4b, observed 93,649,400). The only unaccounted charge is the unsigned-tx broadcast in step 4b (my sequence lookup failed 6× on flaky upstream, so I signed with an empty sequence, then broadcast the unsigned tx — the node rejected it with `NoSignaturesError`, `GasUsed: 0`, height 0 — yet 5,000 ugnot, exactly one gas fee, is missing). Most likely the CheckTx-failed broadcast still deducted the gas fee. No funds were lost beyond testnet dust; recorded here so the trail adds up.
