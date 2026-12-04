#!/usr/bin/env python3
"""Render the 9 demo-video slides (1280x720 PNG) from live testnet data.

Slides are presentation cards built from verified live values — they are
NOT screenshots. Terminal blocks show real commands / tx hashes / reason
strings from the live Onyx test (see docs/TESTS.md).
"""
import os
from PIL import Image, ImageDraw, ImageFont

OUT = os.path.dirname(os.path.abspath(__file__))
W, H = 1280, 720
BG = (13, 17, 23)
PANEL = (22, 27, 34)
GREEN = (63, 185, 80)
RED = (248, 81, 73)
AMBER = (210, 153, 34)
WHITE = (230, 237, 243)
MUTED = (139, 148, 158)
BLUE = (88, 166, 255)

SANS = "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"
SANSB = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
MONO = "/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf"


def font(path, size):
    return ImageFont.truetype(path, size)


def slide(num, kicker, title_lines, body_lines, accent=GREEN, tag=None):
    img = Image.new("RGB", (W, H), BG)
    d = ImageDraw.Draw(img)
    d.rectangle([0, 0, W, 6], fill=accent)
    y = 56
    d.text((64, y), kicker, font=font(SANSB, 26), fill=accent)
    y += 52
    for line in title_lines:
        d.text((64, y), line, font=font(SANSB, 52), fill=WHITE)
        y += 64
    y += 24
    for line in body_lines:
        if line.startswith(">> "):
            d.text((64, y), line[3:], font=font(MONO, 22), fill=MUTED)
            y += 36
            continue
        f = font(MONO, 30) if line.startswith("$ ") or line.startswith("  ") else font(SANS, 30)
        col = RED if "REJECTED" in line or "exceeds" in line or "cooldown active" in line else (
            GREEN if line.startswith("OK") or "PASS" in line else MUTED if line.startswith("  ") else WHITE)
        d.text((64, y), line, font=f, fill=col)
        y += 44
    if tag:
        d.text((64, H - 56), tag, font=font(SANS, 22), fill=MUTED)
    d.text((W - 260, H - 56), f"GNOME GUARD  {num}/9", font=font(SANSB, 22), fill=MUTED)
    img.save(os.path.join(OUT, f"slide{num:02d}.png"))


LIVE = "LIVE ON ONYX TESTNET  •  2026-12-03"
REALM = "gno.land/r/g12uq5txhf3nfgw384t2ztmua8uknvrqc2vkvuzn/gnomeguard"

slide(1, "GNOME GUARD  •  GNOME TAVERN HACKATHON", ["Set the rules.", "The vault does the rest."],
      ["A self-custody guard vault on Gno.land.",
       "Withdrawals only pass when every rule passes.",
       "",
       "Live realm:",
       ">> onyx.testnets.gno.land/r/g12uq5txhf3nfgw384t2ztmua8uknvrqc2vkvuzn/gnomeguard"], tag=LIVE)

slide(2, "SETUP  •  DEPLOYED LIVE", ["Deployed. Claimed. Funded."],
      ["$ gnokey maketx addpkg gnomeguard  (onyx-1)",
       "OK!  tx K/npphUo2hu17hpO3FGne3rUGjPtqP5yQIvG8UYSR8w=",
       "$ Deposit 2 GNOT  →  vault balance 2.000000 GNOT",
       "",
       "Rules:  max 1 GNOT / tx  •  max 5 GNOT / day",
       "        cooldown 100 blocks  •  allowlist off  •  pause ready"],
      tag=LIVE)

slide(3, "LEGIT WITHDRAWAL  •  IT WORKS", ["0.5 GNOT out, no drama."],
      ["$ Withdraw 0.5 GNOT → owner",
       "OK!  tx hvIVg5lHH9qL2mgs5jYzBpXTGADZtJUVCn1h24S/SXI=",
       "",
       "Vault:  2.000000 → 1.500000 GNOT",
       "Spent today: 0.500000 GNOT  •  Withdrawals: 1"],
      tag=LIVE)

slide(4, "ATTACK 1  •  TOO BIG", ["1.5 GNOT vs a 1 GNOT cap."],
      ["$ Withdraw 1.5 GNOT → owner",
       "REJECTED on-chain:",
       "  gnomeguard: withdraw rejected:",
       "  amount exceeds max per transaction",
       "",
       "tx nOWAOIiQK1T4w+wRGEnJEEF58L1ylHozA19VfCvTcp0=",
       "Vault balance did not move."],
      accent=RED, tag=LIVE)

slide(5, "ATTACK 2  •  COOLDOWN", ["Too soon? Try again later."],
      ["$ Withdraw 0.1 GNOT  (inside 100-block cooldown)",
       "REJECTED on-chain:",
       "  cooldown active, try again later",
       "  tx eClgF1LgPwlSg9QU69+gSPi5JL7NFvMIT0hGpXN/Y8o=",
       "",
       "After the cooldown expired, the same 0.1 GNOT",
       "withdrawal went through.  Vault: 1.400000 GNOT"],
      accent=RED, tag=LIVE)

slide(6, "ATTACKS 3–5  •  LOCAL SIMULATOR", ["Daily limit. Allowlist. Kill-switch."],
      ["$ Withdraw over the daily limit  →  REJECTED",
       "$ Withdraw to a non-allowlisted address  →  REJECTED",
       "$ Pause vault, then withdraw  →  REJECTED",
       "$ Unpause, withdraw again  →  OK",
       "",
       "Simulator: 19/19 checks pass on a live local chain."],
      accent=AMBER, tag="LOCAL gnodev SIMULATOR  •  19/19 PASS  •  NOT testnet footage")

slide(7, "THE DASHBOARD  •  LIVE VALUES", ["Everything on one page."],
      ["Balance:          1.400000 GNOT",
       "Total deposited:  2.000000 GNOT",
       "Total withdrawn:  0.600000 GNOT   •   Withdrawals: 2",
       "Max / tx: 1.000000  •  Daily: 5.000000  •  Spent: 0.600000",
       "Cooldown: 100 blocks  •  Allowlist: off  •  Status: live"],
      tag=LIVE)

slide(8, "THE HONEST LIMIT", ["A realm can't guard a wallet."],
      ["Gno realms cannot intercept transfers from a",
       "normal wallet. Gnome Guard protects the GNOT",
       "inside the vault — that's why the demo starts",
       "by moving funds in.",
       "",
       "The code, the tests and the deploy steps are public."],
      accent=AMBER, tag="Stated in the README, the submission, and here.")

slide(9, "GNOME GUARD", ["Set the rules.", "The vault does the rest."],
      ["Live realm:",
       ">> onyx.testnets.gno.land/r/g12uq5txhf3nfgw384t2ztmua8uknvrqc2vkvuzn/gnomeguard",
       "Tests: 17/17 unit  •  19/19 simulator  •  live testnet: 4/4",
       "Repo + demo links in the DoraHacks submission."],
      tag="Gnome Tavern Hackathon  •  Gno.land  •  2026-12-03")

print("slides written to", OUT)
