# AggroYell

A loud, escalating threat warning for **World of Warcraft 3.3.5a (Wrath of the Lich King)**.

It watches your threat against whatever you're fighting and warns you the moment you climb
into pull range. The warning **escalates** as you approach 100%: the text grows and shifts
from yellow through orange to red, and the alert sound repeats faster and faster.

Then it screams `!!! AGGRO !!!` when you actually take it.

---

## Features

- Escalating warning — text size, colour and sound repeat rate all scale with your threat.
- Threat bar with a marker showing where your warning threshold sits.
- One-shot raid-warning message the instant you pull aggro, naming the mob.
- Five built-in alert sounds, all shipped with the 3.3.5a client (no extra files).
- Full in-game options panel (Interface → AddOns → AggroYell) *and* slash commands.
- Filters so it stays quiet when it shouldn't matter: solo, out of combat, or when you're
  the one tanking on purpose.
- Freely movable, position saved per account.
- Built-in 5-second preview so you can tune it without pulling a boss.
- No dependencies, no libraries.

---

## Installation

1. Download the addon (or grab the `AggroYell.zip` release).
2. Extract so that you end up with:

   ```
   World of Warcraft 3.3.5a\Interface\AddOns\AggroYell\AggroYell.toc
   World of Warcraft 3.3.5a\Interface\AddOns\AggroYell\AggroYell.lua
   ```

   The folder **must** be named `AggroYell` — not `AggroYell-main`, which is what GitHub's
   "Download ZIP" gives you. Rename it.
3. Restart the game client (or `/reload` if it was already running).
4. Make sure **AggroYell** is ticked in the AddOns list on the character select screen.

---

## First-time setup

The warning appears centred, 160px above the middle of your screen, and the frame is
**locked** (click-through — it won't eat your mouse clicks).

To move it:

```
/ay unlock      -- runs a 5s preview so you can see it, and lets you drag
                -- drag it where you want it
/ay lock        -- lock it back down
```

Then check it feels right:

```
/ay test        -- 5-second preview, ramps from your threshold up to 100%
```

Your position and settings save automatically.

---

## Understanding the threat percentage

The numbers here are **scaled** threat percentages — the same ones Omen shows.

**100% means you are at the pull threshold for your range**, not that you have as much
threat as the tank. The game API already accounts for range:

- **Melee** pull at 100% of the tank's threat.
- **Ranged** pull at 130% of the tank's threat.

So a caster sitting at 100% scaled threat has 130% of the tank's raw threat and is pulling
*right now*. You don't have to do that maths yourself — just watch the one number.

The bar is drawn on a **0–110%** scale, so there's a little headroom past the pull point
rather than the bar simply pinning at full.

---

## Slash commands

Both `/ay` and `/aggroyell` work. Typing `/ay help` (or any unrecognised command) prints
this list in-game.

| Command | What it does |
|---|---|
| `/ay` | Open the options panel |
| `/ay config` | Same as above |
| `/ay on` | Enable warnings |
| `/ay off` | Disable warnings and hide the display |
| `/ay toggle` | Flip enabled/disabled |
| `/ay unlock` | Run a preview and allow dragging the warning frame |
| `/ay lock` | Lock the frame down again (click-through) |
| `/ay test` | 5-second preview ramping from threshold to 100% |
| `/ay threshold <n>` | Start warning at this threat %. Range **50–100**, default **90** |
| `/ay solo` | Toggle the group-only requirement (default: group only) |
| `/ay sound` | Toggle audio on/off |
| `/ay reset` | Restore every setting to its default |

### Examples

```
/ay threshold 80    -- warn earlier; more reaction time on a twitchy pull
/ay threshold 95    -- warn late; less noise on fights you out-threat comfortably
/ay solo            -- also warn while solo (off by default)
/ay sound           -- visual only, no audio
/ay test            -- see exactly what it looks and sounds like
```

---

## Options panel

`/ay` opens it, or find it under **Interface → AddOns → AggroYell**. Everything below is
also reachable there, with live preview.

| Option | Default | Notes |
|---|---|---|
| **Enabled** | on | Master switch |
| **Warn at threat %** | `90` | 50–100. Where the warning starts |
| **Only while in a group** | on | Solo threat rarely matters |
| **Only while in combat** | on | |
| **Stay quiet if I am tanking** | off | Turn **on** if you're the tank — see below |
| **Play sound** | on | |
| **Fastest repeat (sec)** | `0.40` | Sound interval at 100% threat |
| **Slowest repeat (sec)** | `1.30` | Sound interval at the threshold |
| **Show warning text** | on | The big `THREAT 94%` / `!!! AGGRO !!!` text |
| **Show threat bar** | on | The bar underneath |
| **Also use raid warning frame** | on | One-shot message through Blizzard's raid warning display |
| **Font size** | `28` | 12–60. Grows by up to +10 as threat climbs |
| **Bar width** | `220` | 100–500 pixels |
| **Sound** | Raid Warning | Picking one plays it immediately as a preview |
| **Test Warning** | — | Same as `/ay test` |
| **Reset Position** | — | Puts the frame back at centre, +160 |

### Sounds

All five ship with the 3.3.5a client, so nothing extra to install:

| Name | File |
|---|---|
| Raid Warning *(default)* | `Sound\Interface\RaidWarning.wav` |
| Alarm | `Sound\Interface\AlarmClockWarning3.wav` |
| PvP Flag | `Sound\Spells\PVPFlagTaken.wav` |
| Bell | `Sound\Interface\AuctionWindowOpen.wav` |
| Error | `Sound\Interface\Error.wav` |

If a sound file can't be played for any reason, it falls back to the built-in
`RaidWarning` sound so you're never left with a silent warning.

---

## Playing a tank

Tick **"Stay quiet if I am tanking"** (there's no slash shortcut for this one — use the
options panel). While you actually hold aggro the addon says nothing, so it isn't
screaming at you for doing your job.

The moment you **lose** threat and start climbing back, warnings resume normally — which
is arguably the more useful signal for a tank anyway.

---

## What the display shows

```
        THREAT  94%              <- yellow → orange → red as it climbs, and grows
   [========|==      ]           <- bar; the | marker is your threshold
```

- **`THREAT 94%`** — you're in the danger zone but haven't pulled.
- **`!!! AGGRO !!!`** — you're tanking it, or you've hit 100%.
- Text colour ramps **yellow at your threshold → red at 100%**.
- Text grows by up to **+10pt** over that same range.
- Sound repeat accelerates from `maxInterval` at the threshold to `minInterval` at 100%.

The one-shot raid warning (`AGGRO - Patchwerk`) fires **once**, the instant you take
threat — not repeatedly.

---

## Tuning the escalation

The sound cadence is defined by two values and the gap between your threshold and 100%:

- At the **threshold** → repeats every `maxInterval` (default 1.30s) — a slow, background tick.
- At **100%** → repeats every `minInterval` (default 0.40s) — an urgent hammering.
- In between it interpolates linearly.

A **lower threshold** gives you a longer runway and a gentler ramp. A **higher** one means
the warning only fires when it's nearly too late, but is much less chatty. `90` is a
reasonable middle ground; drop to `80` on fights where you're threat-capped constantly.

If it's still too noisy, widen the gap between the two intervals rather than turning sound
off entirely — e.g. fastest `0.4`, slowest `2.5` keeps the early warning almost unnoticeable
while the 100% alarm stays urgent.

---

## Settings reference

Stored in `AggroYellDB`:

| Setting | Default | Where to change it |
|---|---|---|
| `enabled` | `true` | `/ay on` / `off` / `toggle` |
| `threshold` | `90` | `/ay threshold` or panel |
| `onlyGroup` | `true` | `/ay solo` or panel |
| `onlyCombat` | `true` | panel |
| `ignoreTank` | `false` | panel |
| `sound` | `true` | `/ay sound` or panel |
| `soundName` | `Raid Warning` | panel dropdown |
| `minInterval` | `0.40` | panel (0.2–2.0) |
| `maxInterval` | `1.30` | panel (0.5–4.0) |
| `showText` | `true` | panel |
| `showBar` | `true` | panel |
| `raidWarn` | `true` | panel |
| `fontSize` | `28` | panel (12–60) |
| `barWidth` | `220` | panel (100–500) |
| `locked` | `true` | `/ay lock` / `unlock` |
| `point` / `x` / `y` | `CENTER, 0, 160` | drag while unlocked, or Reset Position |

To wipe your settings entirely, `/ay reset`, or delete
`WTF\Account\<ACCOUNT>\SavedVariables\AggroYell.lua` while logged out.

---

## How threat is detected

The addon polls `UnitDetailedThreatSituation` every **0.1s** against a small set of units:
`target`, `focus` and `targettarget`. It reports on whichever of them you have the highest
threat on.

3.3.5a has no `boss1`–`boss4` unit IDs, so those three are all the client can reach. In
practice this covers everything that matters — if you're not targeting the mob, its target
or your focus, it isn't the thing about to kill you.

Polling stops entirely when you leave combat or when the filters (`onlyCombat`,
`onlyGroup`) exclude the situation, so there's no idle cost.

---

## Troubleshooting

**No warning ever appears.**
By default it only runs **in a group** and **in combat**. Solo-testing on a dummy will show
nothing. Either join a group, or `/ay solo` to drop the group requirement. `/ay test` works
anywhere regardless of filters.

**It warns constantly.**
Raise the threshold (`/ay threshold 95`), or if you're tanking, tick **"Stay quiet if I am
tanking"** in the options panel.

**No sound.**
Check `/ay sound` is on, then confirm the game's **Sound Effects** volume and **Enable
Sound** are on in the game options. The addon falls back to the built-in raid warning if a
sound file fails to load, so silence usually means game-side audio settings.

**The threat % doesn't match Omen.**
It should — both use the same scaled percentage from the same API. If they differ, they're
watching different mobs; AggroYell reports whichever of target/focus/targettarget you have
the *highest* threat on, which isn't always your current target.

**The frame eats my mouse clicks.**
You left it unlocked. `/ay lock`.

**The frame is off-screen / I can't find it.**
`/ay reset`, or **Reset Position** in the options panel.

**The options panel opens to the wrong page.**
Known Blizzard quirk in this client version; the addon already calls the open function
twice to work around it. If it still lands wrong, click **AggroYell** in the AddOns list
on the left.

---

## Compatibility

- **Client:** 3.3.5a (build 12340) only. Interface version `30300`.
- **Realms:** works on Warmane, AzerothCore, TrinityCore and Blizzlike private realms.
- **Dependencies:** none.
- Works alongside Omen and other threat meters — it reads the same API, it doesn't hook them.
- Does not touch protected frames, so it's safe in combat.

---

## License

Free to use and modify.
