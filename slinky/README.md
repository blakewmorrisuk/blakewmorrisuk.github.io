# Slinky

A flowchart on a string. Drag on empty space to pop up a box, type in it, pull a string from the knob underneath to sprout the next box, and drag anything to watch the branches swing. Click a box with kids and its bottom splits open like a trapdoor and slurps the whole branch up inside. Click again and the branch tumbles back out, one level at a time.

## Two ways to run it

**In a browser.** Open `index.html`, or visit `/slinky/` on the site once this branch is merged. The board saves itself in the browser.

**On the Mac desktop, over everything.** Run `mac/build.sh` (it needs Xcode or the Command Line Tools), then `open mac/build/Slinky.app`. A small icon appears in the menu bar. The board floats over every app and ignores the mouse until you hold **⌃⌥** (Control+Option). While you hold the keys, the board catches clicks. Let go and your clicks pass straight through to whatever is underneath. If you are dragging or typing when you let go, the board waits until you finish.

The menu bar icon also has Keep Board Grabbed (no keys needed), Hide Board, Tidy Everything, Load PJ Example, Clear Board, and Reveal Save File. The board saves to `~/Library/Application Support/Slinky/board.json`.

## Controls

| Do this | Get this |
| --- | --- |
| Drag on empty space | A new box, sized to your drag |
| Double-click empty space | A quick box |
| Double-click a box | Edit it. Enter finishes, Shift+Enter adds a line, Tab sprouts a child |
| Drag a box | It swings, and its kids dangle behind it |
| Click a box with kids | Snap the lid shut, or pop it open |
| Shift+click | Open the whole branch at once |
| Drag the knob under a box (or Shift+drag the box) | Draw a string. Drop it on a box to tie them together, or on empty space to sprout a new box |
| Click or scroll a string | Dial the style: arrow, plain line, dashed, dotted, two-way, coil, bold |
| Scroll a box | Dial the color |
| Hover a box, then Tab / C / T / Space / Delete | Add a child, change color, tidy the branch, toggle the lid, remove |
| Hover a string, then Delete | Cut it |
| ⌘Z, Shift+⌘Z | Undo, redo |
| ? | Show the controls |

## Notes

- The Mac app covers your main display only. Keys reach the board after your first click on it, so a ⌃⌥ shortcut from another app still works while you merely hold the chord.
- If Mac Control-click misbehaves, use Keep Board Grabbed from the menu bar icon. It grabs the board with no keys held.
- Version 0.1. The Mac wrapper was written without a Mac on hand, so the first `build.sh` run is its first compile.
