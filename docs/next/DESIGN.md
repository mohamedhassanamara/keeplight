# Design: the keeper of the light

## The idea

A small coast at night, covered in smog, with a lighthouse. A craving is a storm coming in from the sea. You do not fight it. You keep the light on until it passes.

The scene is the interface, not a decoration: the lamp **is** the breathing guide, the storm **is** the timer, the lanterns **are** the count of cravings ridden out, the clear air **is** the time without smoke.

## Structure

| Before | After |
|---|---|
| 5 equal tabs | **Today · Journey · (light) · Patterns · Keeper**. The lamp in the middle of the bar opens SOS from everywhere; pushed screens carry the same lamp in the corner. |
| Today: seven cards | A full-screen coast, the smoke-free time, one next action, SOS. |
| Milestones list, wishlist | Journey: a path along the shore with places to reach. Money goal and photos have their own pages. |
| Log tab | Gone. Logging is a sheet on Today, the history is in Patterns. |
| Insights | Patterns: first what to do, then the evidence. |
| Settings tab | A gear on Today. Every change saves itself. |
| Nothing | Keeper: rank, quests, weekly storm, what came back, shop. |
| Nothing | Plan: reasons, if–then plans, contact, voice note, lessons. |

## Colour

Solid colours, no blur, no gradient on controls. Amber always means "the light": the main action, progress, SOS. It is used once per screen.

| Role | Dark | Light |
|---|---|---|
| Ground | `#0B1722` | `#E9F0F2` |
| Surface | `#142431` | `#FFFFFF` |
| Raised | `#1D3140` | `#DCE7EA` |
| Line | `#294152` | `#C6D5DA` |
| Text | `#F3EFE4` | `#10222E` |
| Muted | `#9FB4C0` | `#4A6270` |
| Light (fill / as text) | `#FFC55C` / `#FFC55C` | `#FFBE4D` / `#875000` |
| Sea (calm, done) | `#7FD1C2` | `#0C6B60` |
| Storm (craving) | `#8FA6C4` | `#46618A` |
| Coral (a slip, a warning) | `#F2A08C` | `#A1402A` |

A slip is coral in charts, never red. SOS is not red: an alarm colour raises the alarm.

## Type

Readex Pro (OFL), one family, because it is drawn for easy reading and has matching Arabic. Numbers and titles are large and light; labels are small and medium. No all-caps labels.

| Style | Size / weight |
|---|---|
| Huge number | 72 / 300 |
| Title | 30 / 500 |
| Heading | 20 / 500 |
| Body | 16 / 400, line 1.5 |
| Label | 13 / 500 |

## Space and shape

Grid of 4. Screen edge 24. Corners 20 for surfaces, full for buttons. A surface groups things that belong together; a single text or number stands on the ground without a box. Touch targets are at least 48.

Icons: Phosphor (MIT), regular, filled when selected. Everything with a meaning in the world (milestones, badges, animals, tools) is drawn in code.

## Motion

One file, `core/motion.dart`.

| Name | Use |
|---|---|
| quick 160 ms | press, selection |
| base 340 ms | things appear, swap, change place |
| slow 700 ms | values, fills, pages opening |
| scene 1600 ms | light, weather, time of day |
| settle / lively springs | cards / rewards |

Rules: nothing appears or changes without a path from its old state. Numbers count from the old value. A page opens from the thing that was touched. The scene never moves fast. Looping art stops when hidden, runs at a lower rate in Low Power Mode, and has a still picture for Reduce Motion, where movement becomes a cross-fade.

Signature moments (light + particles + sound + haptics):

1. **The storm breaks**, at the end of SOS: the wind holds its breath, the clouds split from the lamp outwards, a lantern floats down to the shore and lights.
2. **A place reached**: the beam turns, stops at the milestone, its art draws itself in the light.
3. **A new rank**: the old badge turns to face you, its material changes in the light, it settles.

## Gale

A small seabird, round, cream and slate, with a tuft that follows a beat behind. Says one short sentence tied to something real. Never sad, sick or disappointed.

## Words

Short sentences. "You" and "the storm", never "failed", "streak", "Day 0", "resist". No cigarettes, no smoke as something pretty, no lungs.
