# Slinky

Draw a flowchart directly on your screen. Slinky floats over your other apps; hold ⌃⌥ (Control+Option) to use it.

## Using it

- **New box:** drag on empty space. The box appears where you drew it, ready for typing.
- **Type:** start typing. Press Return when you are done, or Shift+Return for a new line.
- **Move:** drag the box. Orange guides show when it lines up with another box.
- **Resize:** select the box, then drag a corner or an edge.
- **Long text:** if the text does not fit, the box fades at the bottom. Hover over it to see everything.
- **Line:** drag outward from any side of a box. Release in empty space and the line waits there.
- **Next box:** draw a box at the end of a waiting line and the two connect. Tab also adds a connected box below the selected one.
- **Line style:** click a line to choose arrow, plain, dashed or both ends.
- **Delete:** select a box or line and press Delete. ⌘Z undoes, ⇧⌘Z redoes.

## Mac app

Run `mac/build.sh` (needs Xcode or the Command Line Tools), then `open mac/build/Slinky.app`.

Slinky lives in the menu bar. The board covers your main display and lets clicks pass through to the apps underneath. Hold ⌃⌥ and the board takes the mouse. If you are dragging or typing when you let go, it waits until you finish. Hovering over a box with long text opens it even when you are not holding the keys.

The menu bar icon also has Keep Board Grabbed (no keys needed), Hide Board, Clear Board and Reveal Save File. The board is saved to `~/Library/Application Support/Slinky/board.json`.

## Browser preview

Open `index.html` in a browser. The board is saved in that browser.
