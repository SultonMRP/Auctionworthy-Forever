# Auctionworthy-Forever

WotLK Auctionworthy ported to **WoW Forever / Camelot** (`Interface 16001`). Tooltip profit versus vendor using Auctionator prices.

Auctionator is optional; prices stay empty until it is enabled. Worthy never writes Auctionator’s saved variables.

`/worthy` or `/auctionworthy` opens options. `/worthy help` lists chat and click behavior. `/worthy refresh` re-reads Auctionator undercut without a `/reload`.

## Tooltips

Item tips can show auction costs, auction price, profit or loss, vendor value, and undercut. Profit uses a green **A** (auction) or red **V** (vendor), same idea as bag tags. Hold **Shift** to expand Brief Profit and to show Auction it! / Sell to vendor! Chat and `?` replies still use AH it / Vendor it.

Recipes show Result for the crafted item. Hold Shift for Material (AH) and Material (Vendor). That Shift expand also works on recipe links in OneForAll, chat, and loot.

A **+** on a recipe chat popup, and on the profession window just above Create All, writes an Auctionator shopping list of that recipe’s reagents. Vendor mats are skipped. The auction house can stay closed. The craft-window + only shows when the window title is a real profession (Blacksmithing, First Aid, and the rest), not the profession list or another addon.

On a real profession tab, recipes that fill a Craftsman’s writ get a green `*` after the name. **Writ:** above the **+** names the writ. Mining smelt lists **Crate:** ore, then **Crate:** ingot. Turn on **Waylaid/writ info**.

## Options

Esc → Options → AddOns → Auctionworthy-Forever. Search finds ticks by name (type Brief for Brief Profit). General, Tooltips, and Gather List use the game’s own checkboxes, sliders, and dropdowns. Crate Query is on the main page; the box shows `?` until you change the prefix.

## Undercut

Undercut is a **read-only** copy of Auctionator’s account or character settings.

- Static: `Undercut:` plus gold/silver/copper coin icons
- Percentage (1% of a 10g listing): `Undercut: 1%,` plus the same coin icons

## Shopping crates and writs

When a Waylaid crate or Craftsman’s writ is in your bags, a drop slot shows under Auctionator’s Shopping tab. Drop a crate or writ (matched from the start of the item name). Worthy scans fill or requested-goods prices, lists the cheapest item, opens buy, and sets the quantity.

Writ tips show **Writ: Available** (green) or **Writ: Completed** (orange). Each character can turn a writ in once. Hover or run an Auctionator scan to check; the answer is saved for that character. Available writs get an underline on the bag A/V letter.

## Share and queries

Hold the share key (options: Alt, Shift, or Ctrl) and click a crate or writ. Crates post the cheapest fill; writs post the requested goods cost. In guild, whisper, party, or raid, `?[item]` replies with auction or vendor price, plus `[Scanned 35mins ago]` from Auctionator’s last AH scan.

`?[Alchemy: recipe]` from a profession listing whispers material cost, then AH profit of the crafted item. Soulbound / BoP results skip the AH line. Crafting sub-mats (bolts, bars, and the like) still get AH. No recipe `?` reply in combat, while dead, or as a ghost.

## Gather list

On-screen herbs / ore / leather from bags. Click a header to collapse; Ctrl+click a header to drag. Minimap: left click options, right click toggles the list. The tip also shows **Last AH scan** in the same ago wording.
