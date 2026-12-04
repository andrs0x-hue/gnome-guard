# DoraHacks submission draft — Gnome Guard

**Hackathon:** Gnome Tavern Hackathon (Gno.land)
**Status: DRAFT — NOT SUBMITTED.** Fill in the bracketed fields after the testnet deploy + video are done, then submit on DoraHacks. Do not submit this draft as-is.

## Title

Gnome Guard — a self-custody guard vault for Gno.land

## Tagline (one line)

Set your own security rules; the vault enforces them on every withdrawal — attacks get rejected with a reason, not a drained balance.

## Short description (for the DoraHacks form)

Gnome Guard is a port of the Circuit Guard idea to Gno.land: a vault realm where the owner sets withdrawal limits (max per transaction, max per day, cooldown, destination allowlist, pause/kill-switch) and the realm enforces them on every withdrawal. A withdrawal that breaks any rule fails the whole transaction, so no funds move. Includes a 6-case attack simulator (legit pass, over-limit, over-daily, cooldown, non-allowlisted, paused) and a gnoweb dashboard showing the vault state and the exact commands to use it.

Honest limit, stated in the repo and the video: a Gno realm cannot intercept transfers from a normal wallet — funds are protected once moved into the vault.

## Links (fill in before submitting)

- Public repo: [TODO — `gh auth login` in the VM (or on Andreas's machine), then `git push` this repo; paste the GitHub URL here. Local repo is committed and ready: commit `e5219f7`, branch `main`, 15 files, secret sweep clean 2026-12-04 — see Pre-submit checklist.]
- Live testnet deployment: https://onyx.testnets.gno.land/r/g12uq5txhf3nfgw384t2ztmua8uknvrqc2vkvuzn/gnomeguard (also via https://latest.testnets.gno.land/r/g12uq5txhf3nfgw384t2ztmua8uknvrqc2vkvuzn/gnomeguard) — deployed 2026-12-03, deploy tx `K/npphUo2hu17hpO3FGne3rUGjPtqP5yQIvG8UYSR8w=` at height 1597987, `ClaimOwner` done (gnoweb shows Owner `g12uq5txhf3nfgw384t2ztmua8uknvrqc2vkvuzn`, Status live)
- Demo video (180s): [TODO — upload `docs/demo-video/gnome-guard-demo.mp4` to YouTube (or another public host) and paste the link here. Video is rendered from live testnet data; source slides + narration in `docs/demo-video/`. Do NOT paste a repo file path — DoraHacks needs a playable link.]
- Dashboard: the realm's own gnoweb page (same URL as the deployment)

## Track / category

dApp (DeFi / security tooling). Realm + gnoweb dashboard; no required theme.

## What was built

- `gnomeguard.gno` — vault realm: deposit, rule-enforced withdrawal via `BankerTypeRealmSend`, owner-only setters, allowlist, pause, read-only views (`Balance`, `CheckWithdraw`, …), `Render` dashboard.
- `gnomeguard_test.gno` — 17 unit tests for the rule logic (status: **17/17 PASS**, `gno fmt` + `gno lint` clean, verified 2026-12-03 — see `docs/TESTS.md`).
- `scripts/simulate.sh` — 6-case attack simulator for a local `gnodev` chain (**19/19 PASS** on a live local chain, 2026-12-03 — see `docs/TESTS.md`).
- `scripts/deploy-testnet.sh` — Onyx testnet deploy (chain `onyx-1`).
- `web/index.html` — static project page (the live UI is the realm's gnoweb page).

## Judging criteria (self-assessment)

- **Technical quality (40%):** real enforcement in a realm, not a mock — every rule is checked on-chain before coins move, state-first-then-send (CEI), `IsUserCall` payment guards per the Gno Security Guide. Verified: 17/17 unit tests + 19/19 simulator checks on a live local chain (2026-12-03, `docs/TESTS.md`), **plus a live Onyx testnet deployment the same day** (tx `K/npphUo2hu17hpO3FGne3rUGjPtqP5yQIvG8UYSR8w=`, height 1597987; `ClaimOwner` done, gnoweb shows Owner + Status live) **and a live testnet deposit/withdraw test the same day** — deposit 2 GNOT, legit withdraw 0.5 GNOT, over-limit 1.5 GNOT rejected on-chain with "amount exceeds max per transaction", cooldown rejection + 0.1 GNOT withdraw after cooldown; final vault balance 1,400,000 ugnot, `WithdrawCount` 2 (see `docs/TESTS.md`).
- **User appeal (20%):** anyone who has ever worried about a drained wallet understands it in 10 seconds; the dashboard shows rules, spend, and history with no extra app to install.
- **Creativity (20%):** the Circuit Guard concept re-expressed for what Gno actually offers (vault, not guardian), with the limit stated honestly instead of hidden.
- **Docs and demo (20%):** README with the honest limit up front, architecture + tests docs, 180s demo script, copy-paste `gnokey` commands on the realm page itself.

## Team

- Andreas (RemyArgy) — solo. [TODO — confirm DoraHacks display name / team name before submitting.]

## Prize / payout notes

- Prizes are paid in GNOT; winners must complete KYC before payout (hackathon rule) and provide a Gno.land wallet address.
- No mainnet deployment; testnet only.

## DoraHacks submission flow (read-only check, 2026-12-03)

Verified from the hackathon detail page (https://dorahacks.io/hackathon/gnome-tavern/detail)
on 2026-12-03; a fresh text fetch on 2026-12-04 returned HTTP 405, so the
field list below is from the 2026-12-03 read, not a new fetch. Do NOT sign
in or submit until the repo + video URLs exist.

- Registration/submission is via the on-page **Register** and **Submit Build**
  buttons on the detail page (they lead to sign-in/submission; not clicked).
  No separate external rules/registration URL exists — the full Terms and
  Conditions (14 sections) are published inline on that same page.
- The form requires: a public code repo link (GitHub/GitLab/Bitbucket),
  a demo video, the live testnet deployment link, and a short description.
- Winners must provide a Gno.land wallet address and complete KYC/identity
  verification before payout (KYC deadline 22 Dec 2026 per the timeline;
  Terms §5 also says verification within 30 days of notification or the
  prize is forfeited).
- Submit tap needed from Andreas's DoraHacks account — Muse has no
  DoraHacks login and must not create one.

## Pre-submit checklist

- [x] `bash scripts/run-tests.sh` green with GNOROOT set — 17/17 PASS, recorded in `docs/TESTS.md` (2026-12-03)
- [x] `bash scripts/simulate.sh` green on a local `gnodev` chain — 19/19 PASS (2026-12-03)
- [x] Deployed to Onyx testnet (2026-12-03, tx `K/npphUo2hu17hpO3FGne3rUGjPtqP5yQIvG8UYSR8w=`, height 1597987); `ClaimOwner` done (gnoweb Owner + Status live)
- [x] Test deposit + withdraw on the live testnet realm — DONE 2026-12-03: deposit 2 GNOT (tx `4Mo9aHvo+ic6XdJ40j03DKoqlMLJ6FuFV/1drNbcyLs=`), legit withdraw 0.5 GNOT (tx `hvIVg5lHH9qL2mgs5jYzBpXTGADZtJUVCn1h24S/SXI=`), over-limit 1.5 GNOT rejected on-chain (tx `nOWAOIiQK1T4w+wRGEnJEEF58L1ylHozA19VfCvTcp0=`), cooldown rejection (tx `eClgF1LgPwlSg9QU69+gSPi5JL7NFvMIT0hGpXN/Y8o=`) + 0.1 GNOT withdraw after cooldown (height 1598391). Final vault balance 1,400,000 ugnot, `WithdrawCount` 2. See `docs/TESTS.md`
- [x] Live testnet URL works: `https://onyx.testnets.gno.land/r/g12uq5txhf3nfgw384t2ztmua8uknvrqc2vkvuzn/gnomeguard` (verified 2026-12-03, gnoweb title "gnomeguard · realm by g12u...vuzn")
- [x] Demo video rendered — `docs/demo-video/gnome-guard-demo.mp4`
  (116.7s, 1280×720, verified 2026-12-04; narrated slides from live
  testnet data, NOT a screen capture — no screen recorder in the build
  VM; segment 6 is labelled local-simulator on screen). Sources +
  narration in `docs/demo-video/`. Still needs: upload to YouTube/public
  host, link pasted above.
- [x] Local git repo ready to push — `git init`, committed `e5219f7`
  (branch `main`, 15 files), secret sweep clean 2026-12-04 (no mnemonics,
  no private keys, no password values; only the public deployer address
  `g12uq5txhf3nfgw384t2ztmua8uknvrqc2vkvuzn`, local-dev `alice`, and test
  fixtures). `.gitignore` covers `.deploy-tmp/`, `test-wallet/`, `*.tx`.
  BLOCKED on push: `gh` is not logged in (`gh auth status`: not logged
  into any GitHub hosts) and no git credential exists in this VM.
  Needs Andreas: `gh auth login` (secure flow, never his password in
  chat), create repo, `git push`. Do NOT create a GitHub account for him.
- [ ] DoraHacks form filled with the links above; submit before **18 Dec 2026 08:00 WIB**
