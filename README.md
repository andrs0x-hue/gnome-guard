# Gnome Guard

A self-custody guard vault on **Gno.land** — entry for the **Gnome Tavern Hackathon** (DoraHacks, deadline **18 Dec 2026 08:00 WIB**).

You set your own security limits. The realm enforces them on every withdrawal. If a withdrawal breaks a rule, the transaction fails and **no funds move at all**.

This is a port of the Circuit Guard idea (OKX X Layer TapeOut Accelerate) to Gno.land: user-set limits, checked on-chain before money moves, plus an attack simulator that proves the rejections work.

## The honest limit (read this first)

A Gno realm **cannot** intercept arbitrary transfers the way an EVM guardian contract can. GNOT sitting in a normal wallet can always be sent with a plain bank message — no realm is involved.

So Gnome Guard is a **vault**: funds are only protected once the owner moves them **into** this realm. GNOT left in a wallet is unguarded. The realm, the demo, and the submission all say this plainly. Do not claim otherwise.

## What it does

One vault, one owner. The owner deposits GNOT, then withdrawals only succeed when **all** rules pass:

| Rule | Default | Setter |
| --- | --- | --- |
| Max per transaction | 1 GNOT | `SetMaxPerTx` |
| Max per day (rolling 24h, in blocks) | 5 GNOT | `SetDailyLimit` |
| Cooldown between withdrawals | 100 blocks (~6 min) | `SetCooldownBlocks` |
| Destination allowlist | off (any address) | `SetAllowlistEnabled`, `AddAllowlist`, `RemoveAllowlist` |
| Pause / kill-switch | off | `SetPaused` |

Plus:

- `Deposit` — owner-only, attach GNOT with `-send`.
- `Withdraw(to, amount)` — owner-only, enforces every rule, then sends via `BankerTypeRealmSend` (the realm can only ever send its **own** coins, and only after the books are final — checks-effects-interactions).
- `ClaimOwner` / `TransferOwner` — ownership, claimed once right after deploy.
- `CheckWithdraw(to, amount)` — read-only preview: `""` means it would pass, otherwise the rejection reason.
- `Balance`, `SpentToday`, `WithdrawCount`, `Allowlist`, … — read-only views (`gnokey query vm/qeval`).
- `Render` — the gnoweb dashboard: status, limits, daily spend, allowlist, recent withdrawals, copy-paste `gnokey` commands.

All amounts are in **ugnot** (1 GNOT = 1,000,000 ugnot). All time windows are in **blocks** (~3.5s/block on Onyx, so 24h ≈ 24,600 blocks), using `runtime.ChainHeight()` as the deterministic clock.

## Attack simulator

`scripts/simulate.sh` runs 6 cases against a local `gnodev` chain and reports PASS/FAIL per case:

1. Legit withdrawal passes.
2. Over max-per-tx rejected.
3. Over daily limit rejected.
4. Cooldown violation rejected.
5. Non-allowlisted destination rejected.
6. Withdrawal while paused rejected, then works after unpause.

The same cases exist as unit tests in `gnomeguard/gnomeguard_test.gno` (every rejection reason, plus day rollover, history cap, and formatting).

## Repo layout

```
gnomeguard/
  gnomeguard.gno       realm: state, rules, crossing wrappers, views
  render.gno           gnoweb dashboard (Render)
  gnomeguard_test.gno  17 unit tests for the rule logic
  gnomod.toml          module gno.land/r/deployer/gnomeguard (placeholder, see deploy)
scripts/
  run-tests.sh         gno fmt + lint + test (needs toolchain + GNOROOT)
  deploy-testnet.sh    deploy to Onyx testnet (onyx-1) via gnokey addpkg
  simulate.sh          6-case attack simulator on a local gnodev chain
web/
  index.html           static dashboard page (explains + links; live UI is gnoweb)
docs/
  ARCHITECTURE.md      design decisions, guard order, threat model
  DEMO-SCRIPT.md       180-second demo video script
  SUBMISSION.md        DoraHacks submission draft
  TESTS.md             what is tested, what is NOT, and the verified 2026-12-03 results
```

## Run it locally (5 minutes)

Requires the Gno toolchain (`gno`, `gnokey`, `gnodev` v1.8.1) **and** the gnolang/gno source tree as `GNOROOT` — `gno test` does not work without it (see [TESTS.md](docs/TESTS.md)).

```bash
# 1. Install the toolchain
curl -fsSL https://raw.githubusercontent.com/gnolang/gno/master/misc/install.sh | sh
export PATH="$HOME/.gno/bin:$PATH"

# 2. Clone the source tree as GNOROOT (needed by gno test / gnodev)
git clone --depth 1 https://github.com/gnolang/gno.git ~/.gno/src
export GNOROOT="$HOME/.gno/src"

# 3. Run the tests
bash scripts/run-tests.sh

# 4. Boot a local chain and open the realm
cd gnomeguard
gnodev .
# → http://localhost:8888

# 5. Run the attack simulator (second terminal, local dev keys only)
gnokey add alice && gnokey add stranger   # throwaway local keys
# restart gnodev with a premine for alice, then from the repo root:
SIM_PASSWORD='<alice-passphrase>' KEY=alice \
  OWNER_ADDR=<alice-g1> STRANGER_ADDR=<stranger-g1> \
  bash scripts/simulate.sh
# → 19/19 PASS on a live local chain (verified 2026-12-03)
```

## Deploy to the Onyx testnet

Target network: **Onyx / Test17**, chain ID `onyx-1`, RPC `https://rpc.onyx.testnets.gno.land:443` (verified live 2026-12-03). Faucet: https://faucet.gno.land (needs a human hCaptcha solve; 100/200/300 GNOT).

```bash
# 1. Create a testnet-only key (throwaway — never reuse for real funds)
gnokey add dev
#    → copy the g1... address

# 2. Fund it at https://faucet.gno.land (pick Onyx), then confirm:
gnokey query bank/balances/<your-g1-address> -remote https://rpc.onyx.testnets.gno.land:443

# 3. Deploy (substitutes your address into the module path, then addpkg)
DEPLOY_ADDR=<your-g1-address> KEY=dev bash scripts/deploy-testnet.sh

# 4. Claim ownership immediately, from the same key:
gnokey maketx call -pkgpath "gno.land/r/<your-g1-address>/gnomeguard" \
  -func ClaimOwner -gas-fee 5000ugnot -gas-wanted 5000000 \
  -chainid onyx-1 -remote https://rpc.onyx.testnets.gno.land:443 dev

# Live page after deploy:
# https://latest.testnets.gno.land/r/<your-g1-address>/gnomeguard
# (redirects to https://onyx.testnets.gno.land:443/r/<your-g1-address>/gnomeguard)
```

**Gas warning (learned 2026-12-03):** `addpkg` for this realm uses ~31.5M gas — the 5,000,000 gas wanted in the original script fails with `OutOfGasError` (first attempt: 29,323,893 gas used vs 5,000,000 wanted, tx `T/Onab7hBQt3ZOE3+MqnWx6amDtXXhvgbOh/E2kUNkI=` at height 1597978). `scripts/deploy-testnet.sh` now uses `-gas-wanted 100000000 -gas-fee 100000ugnot`. The deploy also deducts ~4.6 GNOT beyond the gas fee (package storage deposit), so fund the key with headroom.

**VM note:** from this VM, `gnokey` cannot reach the Onyx RPC directly (`tls: first record does not look like a TLS handshake` — its client ignores the egress proxy). The 2026-12-03 deploy was done with offline `gnokey maketx addpkg -broadcast=false` + `gnokey sign` (account 4553, sequence checked via curl `abci_query`), then `gnokey broadcast` through a local relay on `127.0.0.1:26657` that forwards to the RPC via a proxy-aware client. If you deploy from a normal machine, the plain `gnokey` flow in the script should work.

**Status 2026-12-04: DEPLOYED LIVE on the Onyx testnet, TESTED LIVE, demo video rendered, local git repo ready to push.** Demo video: `docs/demo-video/gnome-guard-demo.mp4` (116.7s, 1280×720, narrated slides built from live testnet data — not a screen capture; segment 6 is labelled local-simulator). Local repo committed (`e5219f7` + demo-video commit, branch `main`); push is blocked on GitHub auth — see [SUBMISSION.md](docs/SUBMISSION.md). `bash scripts/run-tests.sh`: `gno fmt` + `gno lint` clean, 17/17 unit tests pass; `bash scripts/simulate.sh`: 19/19 checks pass on a live local `gnodev` chain (see [TESTS.md](docs/TESTS.md)). Live realm: https://onyx.testnets.gno.land/r/g12uq5txhf3nfgw384t2ztmua8uknvrqc2vkvuzn/gnomeguard — deploy tx `K/npphUo2hu17hpO3FGne3rUGjPtqP5yQIvG8UYSR8w=` at height 1597987 (gas used 31,456,906), `ClaimOwner` done the same day (gnoweb shows Owner `g12uq5txhf3nfgw384t2ztmua8uknvrqc2vkvuzn`, Status live). Live test the same day: deposit 2 GNOT (tx `4Mo9aHvo+ic6XdJ40j03DKoqlMLJ6FuFV/1drNbcyLs=`), legit withdraw 0.5 GNOT (tx `hvIVg5lHH9qL2mgs5jYzBpXTGADZtJUVCn1h24S/SXI=`), over-limit 1.5 GNOT rejected on-chain (tx `nOWAOIiQK1T4w+wRGEnJEEF58L1ylHozA19VfCvTcp0=`), cooldown rejection (tx `eClgF1LgPwlSg9QU69+gSPi5JL7NFvMIT0hGpXN/Y8o=`) + 0.1 GNOT withdraw after cooldown (height 1598391) — final vault balance 1,400,000 ugnot, `WithdrawCount` 2 (see [TESTS.md](docs/TESTS.md)). Deployer balance after all live tests: 93,649,400 ugnot (93.6494 GNOT, from 100 GNOT faucet funding). No mainnet deployment is planned — this is a testnet hackathon entry, and testnet GNOT has no value.

## Demo video

Script in [docs/DEMO-SCRIPT.md](docs/DEMO-SCRIPT.md) (180 seconds): deposit → legit withdraw → four rejected attacks, each showing the exact reason → Render dashboard. Record against `gnodev` locally, or against the Onyx deployment once live.

## Submission

Draft in [docs/SUBMISSION.md](docs/SUBMISSION.md). **Not submitted yet** — submission needs a public repo URL, the live testnet link, and the demo video, plus Andreas's tap on DoraHacks. Winners must complete KYC before payout (hackathon rule).

## Security notes

- Only the owner can deposit, withdraw, or change rules. Caller identity is always `cur.Previous().Address()` — never a transaction parameter.
- Payment entry points require `cur.Previous().IsUserCall()` (per the Gno Security Guide §5.5: `IsUser()`, not `IsUserCall()`, would let an ephemeral `MsgRun` realm consume the payment envelope).
- Non-payment functions reject attached coins, so funds can't get stuck on a stray `-send`.
- Coins leave only after state is final (checks-effects-interactions).
- Known MVP limits (see [ARCHITECTURE.md](docs/ARCHITECTURE.md)): owner is claimed by the first `ClaimOwner` call after deploy (call it immediately); single-vault, single-owner design; ugnot only; pause can't recover funds if the owner loses their key — same as any self-custody vault.
- Not audited. Testnet only. Do not use with anything of value.

## License

MIT — see [LICENSE](LICENSE).
