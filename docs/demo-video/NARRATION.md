# Demo video narration — Gnome Guard (English, ~180s)

Rendered with `/opt/hatch/bin/tts` (voice Helio, English). One MP3 per
segment in this folder (`seg01.mp3` … `seg09.mp3`); slides are
`slide01.png` … `slide09.png`. Assembled by `build-video.sh` with ffmpeg.

Every number below is from the LIVE Onyx testnet deployment on 2026-12-03
unless the slide is explicitly labelled "local simulator".
Live realm: https://onyx.testnets.gno.land/r/g12uq5txhf3nfgw384t2ztmua8uknvrqc2vkvuzn/gnomeguard

## seg01 — The problem (title)

"If someone gets your session, they drain your wallet in one transaction.
Gnome Guard fixes that with a vault. You set the rules, the realm enforces
them. Money can only leave when every rule passes."

## seg02 — Setup (live)

"I deployed Gnome Guard to the Onyx testnet, claimed ownership, and
deposited two GNOT into the vault. The defaults: one GNOT max per
transaction, five GNOT per day, and a one-hundred-block cooldown between
withdrawals."

## seg03 — Legit withdrawal works (live)

"A normal withdrawal of half a GNOT goes straight through. The vault drops
from two to one point five GNOT, and the dashboard shows the withdrawal in
its history."

## seg04 — Attack 1: too big (live)

"Now the attacks. First: withdraw one point five GNOT, over the one GNOT
per-transaction cap. Rejected on chain: amount exceeds max per transaction.
The vault balance did not move."

## seg05 — Attack 2: cooldown (live)

"Second: a withdrawal inside the one-hundred-block cooldown. Rejected:
cooldown active, try again later. After the cooldown expired, the same
withdrawal went through."

## seg06 — Attacks 3, 4, 5 (local simulator)

"Three more attacks, proven in the local simulator: a daily-limit breach,
a destination that is not on the allowlist, and the kill switch. Pause the
vault, and every withdrawal is rejected until you unpause it."

## seg07 — The dashboard (live)

"Everything is visible on the realm's own page: balance, rules, daily
spend, and recent withdrawals, plus the exact commands to use it. No
separate front end to trust."

## seg08 — The honest limit

"One honest limit: a realm cannot intercept transfers from a normal
wallet. Gnome Guard protects the GNOT inside the vault. That is why the
demo starts by moving funds in."

## seg09 — Close

"Gnome Guard. Set the rules. The vault does the rest. The code, the tests,
and the live deployment are linked in the submission."

## Rendered video (verified 2026-12-04)

- File: `gnome-guard-demo.mp4` in this folder — **116.7s, 1280×720,
  H.264 + AAC, 2.06 MB**. Built by `build-video.sh` (ffmpeg) from
  `slide01–09.png` + `seg01–09.mp3`. Frames spot-checked at 5s, 55s, 105s
  and 113s — no clipped text.
- The script target was 180s; the rendered narration runs ~105s of speech,
  so the finished video is ~117s. That is a complete demo, just shorter
  than the 180s target — the length is stated here so nobody claims 180s.
- Slides are presentation cards rendered from live data, NOT screen
  captures (no screen recorder exists in the build VM). They do not claim
  to be screenshots.

## What is NOT in this video

- No screen recording was available in the build environment, so the video
  is narrated slides built from the live realm data (real URLs, real tx
  hashes, real balances). It does not claim to be a screen capture.
- Segments 1–5 and 7 show live Onyx testnet results. Segment 6 shows
  local-simulator results and is labelled as such on screen.
