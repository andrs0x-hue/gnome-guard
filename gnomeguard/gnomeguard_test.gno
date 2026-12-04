// Unit tests for Gnome Guard.
//
// These tests drive the internal rule functions directly (explicit caller
// address + explicit block height), so every rule — including every
// rejection — is covered without a chain, a wallet, or a banker.
//
// What they do NOT cover: the thin crossing wrappers (ClaimOwner,
// Deposit, Withdraw, setters). Those need a real transaction context
// (cur.Previous().IsUserCall() and unsafe.OriginSend()), so they are
// verified on-chain / in gnodev instead — see docs/TESTS.md and
// scripts/simulate.sh.
//
// Test addresses are real, public, well-formed g1 addresses taken from
// other Onyx realms' public sources (a test constant, a realm address,
// a deployer address). They are fixtures only; no funds are involved.
//
// Run with: scripts/run-tests.sh  (needs the Gno toolchain + GNOROOT)
package gnomeguard

import (
	"strings"
	"testing"
)

// Fixture addresses (public, well-formed; distinct values are what matter).
const (
	ownerAddr = "g1manfred47kzduec920z88wfr64ylksmdcedlf5"
	aliceAddr = "g1zp5ffsaa7q7r2mvnt0f0kd2ym4dr8l2t7vxpnp"
	bobAddr   = "g1e4jarvm80rz800tmw8nvx43j2fq2z9atkya5na"
)

// setup resets the vault and claims it for ownerAddr.
func setup(t *testing.T) (owner, alice, bob address) {
	resetForTest()
	owner = address(ownerAddr)
	alice = address(aliceAddr)
	bob = address(bobAddr)
	if reason := claimOwner(owner); reason != "" {
		t.Fatalf("setup: claimOwner failed: %s", reason)
	}
	return owner, alice, bob
}

// fund deposits amount ugnot as the owner. Fails the test on rejection.
func fund(t *testing.T, owner address, amount int64) {
	if reason := depositFor(owner, amount); reason != "" {
		t.Fatalf("setup: deposit %d failed: %s", amount, reason)
	}
}

// expectOK fails the test if reason is not "".
func expectOK(t *testing.T, what, reason string) {
	if reason != "" {
		t.Fatalf("%s: expected ok, got rejection: %s", what, reason)
	}
}

// expectReason fails the test if reason is not want.
func expectReason(t *testing.T, what, reason, want string) {
	if reason != want {
		t.Fatalf("%s: expected rejection %q, got %q", what, want, reason)
	}
}

// expectInt fails the test if got != want.
func expectInt(t *testing.T, what string, got, want int64) {
	if got != want {
		t.Fatalf("%s: expected %d, got %d", what, want, got)
	}
}

// doWithdraw runs a full checked withdrawal (check + apply).
func doWithdraw(t *testing.T, caller, to address, amount, height int64) {
	if reason := checkWithdraw(caller, to, amount, height); reason != "" {
		t.Fatalf("withdraw %d at height %d rejected: %s", amount, height, reason)
	}
	applyWithdraw(caller, to, amount, height)
}

func TestClaimOwnerFirstWins(t *testing.T) {
	resetForTest()
	owner := address(ownerAddr)
	alice := address(aliceAddr)
	expectOK(t, "first claim", claimOwner(owner))
	expectReason(t, "second claim", claimOwner(alice), "owner already set")
	expectReason(t, "transfer by non-owner", transferOwner(alice, alice), "only the owner can transfer ownership")
	expectOK(t, "transfer by owner", transferOwner(owner, alice))
	if !isOwner(alice) {
		t.Fatalf("alice should be owner after transfer")
	}
	if isOwner(owner) {
		t.Fatalf("old owner should no longer be owner")
	}
}

func TestDepositRules(t *testing.T) {
	owner, _, bob := setup(t)
	expectReason(t, "deposit by non-owner", depositFor(bob, 1000000), "only the owner can deposit")
	expectReason(t, "zero deposit", depositFor(owner, 0), "deposit must be > 0 ugnot")
	expectReason(t, "negative deposit", depositFor(owner, -5), "deposit must be > 0 ugnot")
	expectOK(t, "owner deposit", depositFor(owner, 5000000))
	expectInt(t, "balance after deposit", vaultBalance, 5000000)
	expectInt(t, "total deposited", totalDeposited, 5000000)
}

func TestSetterValidation(t *testing.T) {
	owner, _, bob := setup(t)
	expectReason(t, "setMaxPerTx by non-owner", setMaxPerTxRule(bob, 100), "only the owner can change limits")
	expectReason(t, "maxPerTx zero", setMaxPerTxRule(owner, 0), "max per tx must be > 0")
	expectReason(t, "maxPerTx above daily", setMaxPerTxRule(owner, 6000000), "max per tx must be <= daily limit")
	expectReason(t, "daily below maxPerTx", setDailyLimitRule(owner, 500000), "daily limit must be >= max per tx")
	expectReason(t, "daily zero", setDailyLimitRule(owner, 0), "daily limit must be > 0")
	expectReason(t, "cooldown negative", setCooldownRule(owner, -1), "cooldown must be >= 0")
	expectOK(t, "set daily 10 GNOT", setDailyLimitRule(owner, 10000000))
	expectOK(t, "set maxPerTx 2 GNOT", setMaxPerTxRule(owner, 2000000))
	expectOK(t, "set cooldown 0", setCooldownRule(owner, 0))
	expectInt(t, "maxPerTx", maxPerTx, 2000000)
	expectInt(t, "dailyLimit", dailyLimit, 10000000)
	expectInt(t, "cooldown", cooldownBlocks, 0)
}

func TestWithdrawPass(t *testing.T) {
	owner, alice, _ := setup(t)
	fund(t, owner, 5000000)
	doWithdraw(t, owner, alice, 500000, 1000)
	expectInt(t, "balance after withdraw", vaultBalance, 4500000)
	expectInt(t, "spent today", spentToday, 500000)
	expectInt(t, "withdraw count", withdrawCount, 1)
	expectInt(t, "total withdrawn", totalWithdrawn, 500000)
	expectInt(t, "history length", int64(len(history)), 1)
}

func TestWithdrawNonOwner(t *testing.T) {
	owner, alice, bob := setup(t)
	fund(t, owner, 5000000)
	expectReason(t, "withdraw by non-owner", checkWithdraw(bob, alice, 100000, 1000), "only the owner can withdraw")
}

func TestWithdrawOverMaxPerTx(t *testing.T) {
	owner, alice, _ := setup(t)
	fund(t, owner, 5000000)
	expectReason(t, "2 GNOT over 1 GNOT max", checkWithdraw(owner, alice, 2000000, 1000), "amount exceeds max per transaction")
}

func TestWithdrawInsufficient(t *testing.T) {
	owner, alice, _ := setup(t)
	fund(t, owner, 5000000)
	expectReason(t, "6 GNOT from 5 GNOT vault", checkWithdraw(owner, alice, 6000000, 1000), "insufficient vault balance")
}

func TestWithdrawDailyLimit(t *testing.T) {
	owner, alice, _ := setup(t)
	fund(t, owner, 5000000)
	expectOK(t, "daily to 1 GNOT", setDailyLimitRule(owner, 1000000))
	doWithdraw(t, owner, alice, 500000, 1000)
	// 0.5 spent, 0.6 more would make 1.1 > 1.0 daily. Height 1200 clears
	// the 100-block cooldown, so the daily rule is the one that fires.
	expectReason(t, "second withdraw over daily", checkWithdraw(owner, alice, 600000, 1200), "amount exceeds daily limit")
}

func TestWithdrawCooldown(t *testing.T) {
	owner, alice, _ := setup(t)
	fund(t, owner, 5000000)
	doWithdraw(t, owner, alice, 100000, 1000)
	expectReason(t, "withdraw 50 blocks later", checkWithdraw(owner, alice, 100000, 1050), "cooldown active, try again later")
	// Exactly 100 blocks later the cooldown has expired (strict < check).
	expectOK(t, "withdraw 100 blocks later", checkWithdraw(owner, alice, 100000, 1100))
}

func TestWithdrawAllowlist(t *testing.T) {
	owner, alice, bob := setup(t)
	fund(t, owner, 5000000)
	expectOK(t, "enable allowlist", setAllowlistEnabledRule(owner, true))
	expectOK(t, "add alice", addAllowlistRule(owner, alice))
	expectReason(t, "withdraw to non-listed bob", checkWithdraw(owner, bob, 100000, 1000), "destination is not allowlisted")
	doWithdraw(t, owner, alice, 100000, 1000)
	expectOK(t, "disable allowlist", setAllowlistEnabledRule(owner, false))
	expectOK(t, "withdraw to bob with allowlist off", checkWithdraw(owner, bob, 100000, 1100))
}

func TestWithdrawPaused(t *testing.T) {
	owner, alice, _ := setup(t)
	fund(t, owner, 5000000)
	expectOK(t, "pause", setPausedRule(owner, true))
	expectReason(t, "withdraw while paused", checkWithdraw(owner, alice, 100000, 1000), "vault is paused")
	expectOK(t, "unpause", setPausedRule(owner, false))
	expectOK(t, "withdraw after unpause", checkWithdraw(owner, alice, 100000, 1000))
}

func TestWithdrawZeroAndNegative(t *testing.T) {
	owner, alice, _ := setup(t)
	fund(t, owner, 5000000)
	expectReason(t, "zero withdraw", checkWithdraw(owner, alice, 0, 1000), "amount must be > 0 ugnot")
	expectReason(t, "negative withdraw", checkWithdraw(owner, alice, -5, 1000), "amount must be > 0 ugnot")
}

func TestDayRollover(t *testing.T) {
	owner, alice, _ := setup(t)
	fund(t, owner, 10000000)
	expectOK(t, "daily to 1 GNOT", setDailyLimitRule(owner, 1000000))
	doWithdraw(t, owner, alice, 1000000, 1000)
	expectReason(t, "same-day top-up over daily", checkWithdraw(owner, alice, 100000, 2000), "amount exceeds daily limit")
	// One full day window later the spend resets.
	expectOK(t, "next-day withdraw", checkWithdraw(owner, alice, 1000000, 1000+DayBlocks))
	doWithdraw(t, owner, alice, 1000000, 1000+DayBlocks)
	expectInt(t, "spent in new window", spentToday, 1000000)
}

func TestAllowlistAddRemove(t *testing.T) {
	owner, alice, _ := setup(t)
	expectOK(t, "add alice", addAllowlistRule(owner, alice))
	expectReason(t, "add alice again", addAllowlistRule(owner, alice), "address already allowlisted")
	if !IsAllowlisted(alice) {
		t.Fatalf("alice should be allowlisted")
	}
	expectOK(t, "remove alice", removeAllowlistRule(owner, alice))
	expectReason(t, "remove alice again", removeAllowlistRule(owner, alice), "address is not allowlisted")
	if IsAllowlisted(alice) {
		t.Fatalf("alice should not be allowlisted after removal")
	}
	expectInt(t, "allowlist list empty", int64(len(allowlistList)), 0)
}

func TestHistoryCapped(t *testing.T) {
	owner, alice, _ := setup(t)
	fund(t, owner, 100000000)
	expectOK(t, "cooldown 0", setCooldownRule(owner, 0))
	expectOK(t, "daily 100 GNOT", setDailyLimitRule(owner, 100000000))
	for i := int64(0); i < 25; i++ {
		doWithdraw(t, owner, alice, 100000, 1000+i)
	}
	expectInt(t, "history capped at 20", int64(len(history)), MaxHistory)
	expectInt(t, "withdraw count is 25", withdrawCount, 25)
	expectInt(t, "last history amount", history[len(history)-1].Amount, 100000)
}

func TestFormatGNOT(t *testing.T) {
	cases := []struct {
		in   int64
		want string
	}{
		{0, "0.000000"},
		{1, "0.000001"},
		{999999, "0.999999"},
		{1000000, "1.000000"},
		{1500000, "1.500000"},
		{12345678, "12.345678"},
		{-500000, "-0.500000"},
	}
	for _, c := range cases {
		if got := formatGNOT(c.in); got != c.want {
			t.Fatalf("formatGNOT(%d): expected %q, got %q", c.in, c.want, got)
		}
	}
}

func TestRenderShowsState(t *testing.T) {
	owner, _, _ := setup(t)
	fund(t, owner, 2500000)
	out := Render("")
	if !strings.Contains(out, "Gnome Guard") {
		t.Fatalf("Render should name the project")
	}
	if !strings.Contains(out, ownerAddr) {
		t.Fatalf("Render should show the owner address")
	}
	if !strings.Contains(out, "2.500000") {
		t.Fatalf("Render should show the 2.5 GNOT balance, got:\n%s", out)
	}
}
