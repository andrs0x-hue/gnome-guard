# Demo video script — Gnome Guard (180 seconds)

Record against a local `gnodev` chain (http://localhost:8888) or the Onyx testnet deployment once live. Screen-record the gnoweb realm page + a terminal. No face cam needed; voiceover in English (DoraHacks judges) or Indonesian with English subtitles — pick one, don't mix.

Total: 180s. If a take runs long, cut the intro, never the attacks.

## 0:00–0:15 — The problem (15s)

[Shot: gnoweb realm page, Render dashboard.]

> "If someone gets your session, they drain your wallet in one transaction. Gnome Guard fixes that with a vault: you set the rules, the realm enforces them. Money can only leave when every rule passes."

## 0:15–0:35 — Setup (20s)

[Shot: terminal.]

> "I deploy to the Onyx testnet, claim ownership, and deposit 5 GNOT into the vault. The defaults: 1 GNOT max per transaction, 5 GNOT per day, a 100-block cooldown."

[Commands on screen: `addpkg`, `ClaimOwner`, `Deposit -send 5000000ugnot`. Show the Render page: balance 5.000000 GNOT.]

## 0:35–0:55 — Legit withdrawal works (20s)

[Shot: terminal + Render page.]

> "A normal withdrawal of 0.5 GNOT goes straight through. Balance drops to 4.5, spent-today shows 0.5."

[Command: `Withdraw <owner> 500000`. Show OK + updated dashboard.]

## 0:55–1:20 — Attack 1 & 2: too big, too much (25s)

[Shot: terminal, failed transactions.]

> "Now the attacks. First: withdraw 2 GNOT — over the 1 GNOT per-transaction cap. Rejected: amount exceeds max per transaction. Second: I lower the daily limit to 1 GNOT and try 0.6 more — 0.5 already spent today, so 1.1 exceeds the limit. Rejected."

[Show both failures + the exact reason strings. Point out the balance did not move.]

## 1:20–1:40 — Attack 3 & 4: cooldown, allowlist (20s)

[Shot: terminal.]

> "Third: a second withdrawal inside the 100-block cooldown. Rejected. Fourth: I turn on the destination allowlist and try sending to an address that's not on it. Rejected — destination is not allowlisted."

## 1:40–2:00 — Attack 5: the kill-switch (20s)

[Shot: terminal + Render page showing PAUSED.]

> "And if everything is compromised, the kill-switch. I pause the vault — every withdrawal is now rejected. Unpause, and a legit withdrawal works again."

## 2:00–2:20 — The dashboard (20s)

[Shot: Render page, scroll through it.]

> "Everything is visible on the realm's own page: balance, rules, daily spend, allowlist, recent withdrawals — plus the exact commands to use it. No separate frontend to trust."

## 2:20–2:40 — The honest limit (20s)

[Shot: README "honest limit" section.]

> "One honest limit: a realm can't intercept transfers from a normal wallet. Gnome Guard protects the GNOT inside the vault — that's why the demo starts by moving funds in. The code, the tests, and the deploy steps are all public in the repo."

## 2:40–3:00 — Close (20s)

[Shot: repo README + live testnet link.]

> "Gnome Guard. Set the rules. The vault does the rest. Links in the submission."

---

## Shot list (check off while recording)

- [ ] `addpkg` deploy output (or the live testnet URL if deployed)
- [ ] `ClaimOwner` OK
- [ ] `Deposit` 5 GNOT OK + dashboard 5.000000
- [ ] Legit withdraw 0.5 GNOT OK + dashboard 4.500000
- [ ] Reject: 2 GNOT, reason visible
- [ ] Reject: daily limit, reason visible
- [ ] Reject: cooldown, reason visible
- [ ] Reject: non-allowlisted destination, reason visible
- [ ] Reject: paused, then unpause + legit withdraw OK
- [ ] Render dashboard scroll-through
- [ ] Repo README on screen at the close

## Notes

- Every rejection must show the **reason string** — that is the product.
- If recording locally, the realm path is `gno.land/r/deployer/gnomeguard`; on testnet it is `gno.land/r/<your-g1>/gnomeguard`. Say which one is on screen.
- Do not show any mnemonic, private key, or password on screen. Ever.
