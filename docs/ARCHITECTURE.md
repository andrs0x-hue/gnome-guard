# Architecture — Gnome Guard

## The idea in one paragraph

Circuit Guard (OKX X Layer) turns user-set security limits into NAND circuits that a Guardian contract checks before a transaction executes. Gno.land has no tape-out circuits and no way to intercept arbitrary transfers, so the idea is re-expressed in the primitive Gno actually offers: a **vault realm**. The owner moves GNOT into the realm, and the realm only lets it back out when the owner's own rules pass. Same user story (set limits, attacks get rejected with a reason), different enforcement point.

## Why a vault, not a guardian

On an EVM chain, a wallet can route its transactions through a guardian contract, so the guardian sees every spend. On Gno.land, a plain bank send moves GNOT with no realm involved at all — there is no hook to intercept it. Any design claiming to "guard a wallet" on Gno would be false. The vault is the honest design: the protected funds live **in** the realm, and the realm is the only thing that can release them.

Consequence: the README, the Render page, and the submission all state this limit. A user who leaves GNOT in their wallet is unprotected, and the demo shows funds being moved into the vault first.

## State

Single vault, single owner. All amounts in ugnot, all time in blocks.

| Field | Meaning |
| --- | --- |
| `owner`, `ownerSet` | Vault owner; claimed once via `ClaimOwner`. |
| `paused` | Kill-switch. |
| `vaultBalance` | ugnot held, tracked in state (auditable without the bank). |
| `maxPerTx`, `dailyLimit`, `cooldownBlocks` | The three numeric rules. |
| `allowlistEnabled`, `allowlist`, `allowlistList` | Destination allowlist (map for lookup, slice for Render order). |
| `spentToday`, `dayStartHeight`, `dayStarted` | Rolling ~24h window (24,600 blocks). |
| `lastWithdrawHeight`, `withdrawCount`, `totalDeposited`, `totalWithdrawn` | Bookkeeping. |
| `history` | Last 20 successful withdrawals (capped). |

## Guard order

Every mutating entry point, in order:

1. **`cur.Previous().IsUserCall()`** — direct wallet calls only. Per the Gno Security Guide §5.5, `IsUser()` would also accept `MsgRun` ephemeral realms, which could consume the payment envelope before the realm sees it. Payment functions must use `IsUserCall()`.
2. **Caller identity from `cur.Previous().Address()`** — never from a transaction parameter (Security Guide §5.6).
3. **Payment functions read the amount from `unsafe.OriginSend()`**; non-payment functions reject attached coins so funds can't get stuck on a stray `-send`.
4. **Rule check** (`checkWithdraw`) — owner first, then paused, amount, balance, max-per-tx, daily, cooldown, allowlist. First failure wins; the reason is the panic message, so a failed transaction moves nothing.
5. **State first, coins second** (checks-effects-interactions): `applyWithdraw` finalises the books, then `banker.NewBanker(banker.BankerTypeRealmSend, cur).SendCoins(...)` moves the coins. A `BankerTypeRealmSend` banker can only spend the realm's **own** coins.

`Deposit` is owner-only on purpose: a stranger's deposit would gift funds to the owner with no way to take them back.

## Testability decision

The crossing wrappers need a real transaction context (`cur`, `OriginSend`), which unit tests can't fake. So all rule logic lives in **pure internal functions** (`checkWithdraw`, `applyWithdraw`, `depositFor`, setters, `formatGNOT`) that take an explicit caller address and block height and return `""` or a reason string — no panics, no coin movement. The 17 unit tests drive those functions through every rule and every rejection. The wrappers are ~3 lines each (guard → internal call → panic on reason, plus the banker send in `Withdraw`) and are verified on-chain via `scripts/simulate.sh` instead. See `docs/TESTS.md` for the exact coverage boundary.

## Time: blocks, not wall clock

Cooldowns and the daily window use `runtime.ChainHeight()`. Block time on Onyx is ~3.5s, so the day window is 24,600 blocks (the same constant other Onyx realms use for "1 day"). Block height is deterministic across validators; wall-clock time is not available to realms in a trustworthy form.

## Known limits (MVP trade-offs, stated on purpose)

1. **Owner claim race.** `ClaimOwner` succeeds for the first caller after deploy. The deployer must call it immediately, from the deployer key. A production version would set the owner in `init()` from the deployer; that path was not verified against the docs, so it was cut rather than guessed.
2. **Single vault, single owner.** No multi-user sub-vaults, no guardians for other people's wallets. That is v2.
3. **ugnot only.** No GRC20 support (would need a token lister + `TransferFrom` allowance flow).
4. **Pause is owner-controlled.** The owner can always unpause; the kill-switch protects against a stolen session only while the owner still holds their key. If the owner loses their key, funds are locked — the same as any self-custody vault.
5. **Allowlist off by default.** A fresh vault allows any destination until the owner turns the allowlist on. This is a usability choice for the demo; the secure default would be on, but then a fresh vault couldn't withdraw anywhere until configured.
6. **No recovery / social recovery.** Out of scope for the MVP.
7. **Not audited.** Testnet only.

## What would change for mainnet

- Owner set in `init()` from the deployer (verify the API first).
- Allowlist on by default.
- Per-user sub-vaults instead of one vault per deployment.
- A timelock on rule *loosening* (tightening instant, loosening delayed 24h) so a stolen session can't just raise the limits and drain.
- An independent audit before any real funds.
