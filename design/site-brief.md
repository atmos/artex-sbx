# Marketing site brief

What was decided for the artex-sbx marketing page, written out so it can be
built. The approved design is page 9 of the canvas at
https://claude.ai/artifact/Pu8yieQumGgZeDcGNHgozA (private to the owner). Its source
is beside this file as `page-9.dc.html`: the markup inside `<x-dc>` and the `<style>`
in `<helmet>` are the design; the `support.js` line, `<x-dc>`, `<helmet>` and the
`text/x-dc` script are the canvas's wrapper and are not part of the site.

## The pitch

How do you run ARTEX alongside your work stuff. The reader has ARTEX, or wants it,
and a Mac that also holds a VPN, dev servers, repos and keys.

- Headline: **Run ARTEX with confidence.**
- Voice: plain, calm, second person. Short sentences. No hype.
- Call the allow-list "the allow-list", never "the list". It matches the command,
  `network-allow-list`.

## The page, top to bottom

1. The headline alone, with no paragraph under it and no header bar above it.
2. "Quickstart": `up`, `down`, `backup`, then a plain grey sentence that
   nothing starts at login or boot.
3. "What ARTEX can reach": eight ruled rows, each with a small light and
   a word. Six are dark (BLOCKED, NOT SHARED, SEPARATE). Two are lit and say OPEN:
   your LiteLLM gateway, and the target you are testing. One row is titled "Isolated Docker".
4. "Where the separation stops": two lines only.
5. Footer: the repository link, and "ARTEX is BaaRai/ARTEX, v0.7.2, unmodified."

Every claim comes from `README.md`, except two that come from the script: no folder
of the Mac is shared into the guest (`mounts: []`), and hosts behind a VPN are blocked
like any other address (an inference from how the gate works, not tested with a VPN).

## The look

Somewhere between Prince and the Joker. Flat colour, no gradients, no illustration,
no texture, no rounded cards, no shadows. Thin rules group things.

| Role | Colour |
| --- | --- |
| Ground | `#150b1f` |
| Code block ground | `#0d0614` |
| Rules | `#45305a` |
| Text | `#efe7f5` |
| Muted text | `#b3a3c4` |
| Violet | `#a45cff` |
| Acid green, the "on" colour and the button | `#6fe04a` |
| Gold, command names | `#f2c230` |
| Pale lilac | `#f4ecfa` |

Type: `"Helvetica Neue", Helvetica, Arial, sans-serif`, and the system monospace for
commands. No web fonts. Labels are 11px, uppercase, letterspaced.

The mark is an open switch as a circuit diagram draws one: wire, terminal, a green
lever lifted off the second terminal, wire. The circuit is open until you close it.

## What the phone has to do

Nobody installs this from a phone. The page has to look good enough there that the
reader keeps the tab open, and make "later" easy.

- Nothing scrolls sideways at 375px.
- A favicon that is recognisable at 16px, a short `<title>` with the name first, a
  `theme-color` that matches the ground, and a share preview image.
- One file, no build step, no scripts or fonts loaded from anywhere else.
- Dark only.

## Tried and dropped: do not bring back

- The TR-808 look (charcoal with red, orange, yellow and white) and anything drawn as
  hardware.
- Any picture of ARTEX's own pages: the coloured keys, the two-letter codes, the row
  of lights that steps like a sequencer.
- A four-square logo. It reads as Microsoft's.
- A junction-box panel with switches for the main list. The switch survives only as
  the mark.
- A row styled as a command called `nothing`.
- A "Not tested yet" line on the page.

## Open

- An egress cap in the gate (count upload bytes per allow-list entry, cap the rate, a
  budget per hour) was discussed and not decided. It is not on the page.
- "Run ARTEX, from your Mac, against production." was the other headline in the
  running. It is not on the page.
- The README has not been reworked to match.
