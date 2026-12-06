# Auctionworthy-Forever

WotLK Auctionworthy ported to **WoW Forever / Camelot** (`Interface 16001`). Tooltip profit versus vendor using Auctionator prices.

Auctionator is optional; prices stay empty until it is enabled. Worthy never writes Auctionator’s saved variables.

`/worthy` or `/auctionworthy` opens options. `/worthy help` lists chat and click behavior. `/worthy refresh` re-reads Auctionator undercut without a `/reload`. Hold Shift on a tooltip for full-stack numbers.

## Undercut

Undercut is a **read-only** copy of Auctionator’s account or character settings.

- Static: `Undercut:` plus gold/silver/copper coin icons
- Percentage (1% of a 10g listing): `Undercut: 1%,` plus the same coin icons

## Shopping crates and writs

When a Waylaid crate or Craftsman’s writ is in your bags, a drop slot shows under Auctionator’s Shopping tab. Drop a crate or writ (matched from the start of the item name). Worthy scans fill or requested-goods prices, lists the cheapest item, opens buy, and sets the quantity.

## Share and queries

Hold the share key (options: Alt, Shift, or Ctrl) and click a crate or writ. Crates post the cheapest fill; writs post the requested goods cost. In guild, whisper, party, or raid, `?[item]` replies with auction or vendor price.

## Gather list

On-screen herbs / ore / leather from bags. Click a header to collapse; Ctrl+click a header to drag. Minimap: left click options, right click toggles the list.
