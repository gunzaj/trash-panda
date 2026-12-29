---
version: 2.0
name: TrashPanda
description: A raccoon lives in your Mac's trash can and he is hungry. Hot orange alley light, soot black, neon-green eyes, solid sticker colors, and fat condensed poster type. Every color comes from the app icon.

colors:
  blaze: "#FF7A00"          # the alley. Hero fields only, never small text
  blaze-deep: "#E85D00"     # bottom of the hero gradient
  soot: "#171314"           # ink on any bright color, and the primary button
  acid: "#8CF01E"           # Safe Snacks. Also the raccoon's eyes
  acid-text: "#2F7A00"      # acid as text, light mode (dark mode uses acid)
  mustard: "#FFCB1F"        # Chewy
  mustard-text: "#8A5A00"
  sky: "#8FB4FF"            # Not Food
  sky-text: "#2B55C4"
  canvas: { light: "#EFEDEB", dark: "#141112" }
  sidebar: { light: "#E5E2DF", dark: "#0E0C0D" }
  card: { light: "#FFFFFF", dark: "#211D1E" }

typography:
  poster: SF Pro, black, compressed width   # 30 to 76 pt. Headlines and big numbers
  title: SF Pro, heavy, condensed width     # 17 to 24 pt
  body: SF Pro, regular and semibold        # 11 to 14 pt
  path: SF Mono                             # file paths and Terminal commands only

rounded: { chip: 7, control: 11, card: 16, stage: 22 }
spacing: { xs: 4, sm: 8, md: 14, lg: 22, xl: 32 }

motion:
  spring: { response: 0.34, damping: 0.68 }
  toss: 0.62s arc, 1.2 turns, lands in the mouth
  reduce-motion: raccoon holds a pose, tosses become fades, no crumbs
---

# TrashPanda design

Structure follows the free getdesign.md format (closest relative: the Clay template, for its illustrated
mascot hero and flat single-color cards). The palette and voice are TrashPanda's own.

## The idea

The raccoon is the interface. Junk is food. Picking something means feeding it to him, by click or by drag.
He watches the cursor, opens his mouth when a snack comes near, chews, and gets sleepy when there is
nothing left to eat.

## Rules

1. **One orange field per screen.** The stage on Dumpster Dive, the card table in Sniff Test, the feast while cleaning. Everything else stays quiet.
2. **Color means safety.** Acid is safe, mustard is chewy, sky is yours. None of the three is ever decoration.
3. **Bright fills carry soot text.** Never white on acid, mustard or orange. Contrast is at least 7:1 on all of them.
4. **Primary buttons are soot on orange, acid elsewhere.** One primary per screen.
5. **Poster type is for numbers and headlines.** Labels are sentence case. No tracked capitals.
6. **Mono is for paths and commands.** Nothing else.

## Safety rules for anything playful

These outrank fun. A cleaner that makes deleting feel like winning can hurt people.

- Feeding only *picks* an item. Nothing moves until the confirmation sheet, and then only to the Trash.
- Only Safe Snacks sit on the stage. Chewy items go through Sniff Test, one decision each. Not Food items are never in a game.
- Rank counts Safe Snacks only. Tossing Chewy or personal files earns nothing.
- Badges reward care (reading, keeping, checking the Trash) at least as often as cleaning.
- No streaks, no reminders, no guilt.
- Size claims say "once you empty the Trash", because that is when macOS returns the space.

## Voice

Deadpan, hungry, street-smart. Short sentences. The joke never replaces the fact: a line about danger is
always written straight.

## SwiftUI constraints

- No `@State`, `@Environment`, `#Preview` or `@Observable`. The app must build with Command Line Tools only, so state lives in `ObservableObject` classes.
- No NavigationSplitView, HSplitView or `List(.sidebar)`.
