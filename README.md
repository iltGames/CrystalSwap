# Crystal Swap

Choose a Power Crystal conversion at the Achromatic Crystal in Shaper’s Terrace on WoW Forever. Save a route from the minimap and reuse it each time you open the crystal.

![Crystal Swap picker showing bag counts and Yellow to Red selected](https://raw.githubusercontent.com/iltGames/CrystalSwap/main/images/yellow-to-red.png)

[Download the latest release](https://github.com/iltGames/CrystalSwap/releases/latest) and extract the ZIP into `_forever_/Interface/AddOns`. Restart WoW after a fresh install.

## Using the picker
Click the minimap crystal or manually open the Achromatic Crystal in
Shaper’s Terrace. Choose a source row and click a destination. With the
crystal open this starts a swap immediately. Otherwise it saves your choice. A gold border and checkmark mark the saved destination.

**Every time you manually reopen the crystal** with right-click or Interact,
the addon tries the selected swap once. The choice is saved per character
across reloads and logins until you choose another route or click **Clear**.
Handle confirmations yourself. Clear cannot undo an already submitted swap.

The picker stays open after gossip closes. Press **Escape** or use **X** or the minimap icon to
hide it. The **!** on the icon means a choice is still active. Opening the
crystal shows the picker again. Drag its title to move it, or use
`/cswapreset` to restore the default position. Drag the minimap icon around
the rim to move it for this session.

Only the exact source and destination gossip IDs are accepted. Missing
options, unrelated menus, closing gossip or a four-second timeout stop the
current attempt. Check inventory before reopening. Use `/cswapids` to
print the current options locally.

## Pylon turn-ins

**Off by default.** Choose one reward on the Pylons tab to enable automatic turn-ins for this character. Hover over a reward for its item tooltip. Each turn-in spends ten of each listed color. Selecting a reward while its pylon is open can spend crystals immediately.

Open the matching pylon for each exchange. Click **Clear** on Pylons to stop. This leaves your Achromatic Crystal swap intact. Closing the picker keeps both settings active.

If the pylon doesn't respond, run `/cswapids` with the dialogue open to see quest and gossip IDs.

## Smoke test

1. Choose a route from the minimap. Open unrelated gossip and check that
   nothing converts. Close it, then open the crystal manually.
2. Verify one swap and that the picker stays visible after dialogue closes.
   Reopen the crystal and verify the same swap runs once.
3. Change the destination between openings. Hide the picker with X, reopen
   the crystal and verify the new route and the visible picker.
4. Click Clear and reopen. Check that no conversion starts. Open a submenu
   manually and verify that only its available destinations are enabled.
## Releases

Run `lua5.1 tests/CrystalSwapTests.lua` from the repository root. Update CHANGELOG.txt and bump the TOC version on main to run tests, build the installable ZIP and create a matching GitHub release. Stable GitHub releases also trigger the workflow.

Set the Actions variable `CURSEFORGE_PROJECT_ID` and secret `CURSEFORGE_API_TOKEN` to enable uploads. The manual workflow defaults to verification only. Uncheck that option to publish a matching release after configuration. A successful upload records a commit status to prevent repeat uploads.
