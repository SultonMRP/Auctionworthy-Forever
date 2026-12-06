-- Separate crate slot under Auctionator's Shopping tab. Does not resize the tab.
-- Shown while Shopping is selected. Drop a Waylaid crate or Craftsman's Writ
-- (name prefix) to ping fill / requested-goods listings.

local CALLER_ID = "Auctionworthy-Forever"
local SLOT_SIZE = 32
local STRIP_H = 44
local EMPTY_ICON = "Interface\\Buttons\\UI-EmptySlot"
local HINT_ICON = 236994

local strip
local slot
local icon
local shoppingHooked
local tabHooked
local selectHooked
local busHooked
local buyHooked
local crateID
local crateLink
local crateName
local cheapestLine
local ourSearch
local pendingCheap
local busSource = {}
local OpenCheapestBuy
local crateGlows = {}
local glowTick
local watch
local bagGlowHooked
local bagAddonHooked = {}

local Secret, Open, PublicString, PublicNumber = AuctionworthyStringCheck.Locals()

local function Skip()
	return Auctionworthy.SkipClicks and Auctionworthy:SkipClicks()
end

local function ShoppingFrame()
	return AuctionatorShoppingFrame
end

local function ShoppingTab()
	local tab = _G["LibAHFrame-1.0-AuctionatorTabs_Shopping"] or _G.AuctionatorTabs_Shopping
	if tab then
		return tab
	end
	local lib = LibStub and LibStub("LibAHTab-1-0", true)
	if lib and lib.GetButton then
		local ok, button = pcall(lib.GetButton, lib, "AuctionatorTabs_Shopping")
		if ok then
			return button
		end
	end
end

local function Protected(frame)
	if not frame or not frame.IsProtected then
		return false
	end
	local ok, locked = pcall(frame.IsProtected, frame)
	return ok and locked and true or false
end

-- Auctionator parents this frame to AuctionHouseFrame, then LibAHTab
-- shows/hides it with the Shopping tab. Same chain as the tab itself.
local function ShoppingHost()
	local frame = ShoppingFrame()
	if frame and not Protected(frame) then
		return frame
	end
	local tab = ShoppingTab()
	if tab and tab.frameRef and not Protected(tab.frameRef) then
		return tab.frameRef
	end
end

local function FrameVisible(frame)
	if not frame then
		return false
	end
	if frame.IsVisible then
		local ok, vis = pcall(frame.IsVisible, frame)
		if ok then
			return vis and true or false
		end
	end
	if frame.IsShown then
		local ok, shown = pcall(frame.IsShown, frame)
		return ok and shown and true or false
	end
	return false
end

local function NamePrefix(name, prefix)
	name = PublicString(name)
	if not name or not prefix then
		return false
	end
	return strlower(name):find(prefix, 1, true) == 1
end

local function CratePrefix(name)
	return NamePrefix(name, "waylaid crate")
end

local function WritPrefix(name)
	return NamePrefix(name, "craftsman's writ")
end

local function SlotPrefix(name)
	return CratePrefix(name) or WritPrefix(name)
end

local function KnownCrateID(itemID)
	itemID = tonumber(itemID)
	if not itemID or itemID < 1 then
		return false
	end
	local recipes = AuctionworthyCrateRecipes
	if type(recipes) == "table" and recipes[itemID] then
		return true
	end
	local crates = AuctionworthyCrateIDs
	if type(crates) == "table" then
		for _, id in pairs(crates) do
			if tonumber(id) == itemID then
				return true
			end
		end
	end
	return false
end

local function KnownWritID(itemID)
	itemID = tonumber(itemID)
	if not itemID or itemID < 1 then
		return false
	end
	local writs = AuctionworthyWrits
	return type(writs) == "table" and writs[itemID] and true or false
end

local function ItemName(itemID, link)
	link = PublicString(link)
	if link then
		local shown = PublicString(link:match("|h%[(.-)%]|h"))
		if shown then
			return shown
		end
	end
	itemID = tonumber(itemID)
	if not itemID then
		return
	end
	if C_Item and C_Item.GetItemNameByID then
		local ok, name = pcall(C_Item.GetItemNameByID, itemID)
		if ok then
			name = PublicString(name)
			if name then
				return name
			end
		end
	end
	if C_Item and C_Item.GetItemInfo then
		local ok, name = pcall(C_Item.GetItemInfo, itemID)
		if ok then
			name = PublicString(name)
			if name then
				return name
			end
		end
	end
end

local function IsCrateItem(itemID, link)
	if KnownCrateID(itemID) or KnownWritID(itemID) then
		return true
	end
	return SlotPrefix(ItemName(itemID, link))
end

local function ItemIcon(itemID)
	itemID = tonumber(itemID)
	if not itemID then
		return EMPTY_ICON
	end
	if C_Item and C_Item.GetItemIconByID then
		local ok, file = pcall(C_Item.GetItemIconByID, itemID)
		if ok and not Secret(file) then
			if type(file) == "number" or (type(file) == "string" and file ~= "") then
				return file
			end
		end
	end
	return EMPTY_ICON
end

local function NameKey(name)
	name = PublicString(name)
	if not name then
		return ""
	end
	return strlower(strtrim(name))
end

local function WritBundles(itemID)
	itemID = tonumber(itemID)
	local writs = AuctionworthyWrits
	local row = itemID and type(writs) == "table" and writs[itemID]
	if not row then
		return
	end
	local qty = tonumber(row.qty) or 1
	if qty < 1 then
		qty = 1
	end
	return {
		{
			name = PublicString(row.name) or row.name,
			qty = qty,
			itemID = tonumber(row.need),
		},
	}
end

local function CrateBundles(itemID, link)
	local writ = WritBundles(itemID)
	if writ then
		return writ
	end
	link = PublicString(link)
	if not link and Auctionworthy.ItemLink then
		link = Auctionworthy:ItemLink(itemID)
	end
	if not link and itemID then
		link = "item:" .. tonumber(itemID)
	end
	if Auctionworthy.CachedBundles then
		return Auctionworthy:CachedBundles(link)
	end
end

local function LastBag()
	return NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4
end

local function ItemCount(itemID)
	itemID = tonumber(itemID)
	if not itemID or itemID < 1 then
		return 0
	end
	if C_Item and C_Item.GetItemCount then
		local ok, count = pcall(C_Item.GetItemCount, itemID, false)
		count = ok and Auctionworthy:PublicNumber(count)
		if count and count > 0 then
			return count
		end
	end
	if GetItemCount then
		local ok, count = pcall(GetItemCount, itemID, false)
		count = ok and Auctionworthy:PublicNumber(count)
		if count and count > 0 then
			return count
		end
	end
	return 0
end

local function KnownCrateOwned()
	local recipes = AuctionworthyCrateRecipes
	if type(recipes) == "table" then
		for id in pairs(recipes) do
			if ItemCount(id) > 0 then
				return true
			end
		end
	end
	local crates = AuctionworthyCrateIDs
	if type(crates) == "table" then
		for _, id in pairs(crates) do
			if ItemCount(id) > 0 then
				return true
			end
		end
	end
	return false
end

local function KnownWritOwned()
	local writs = AuctionworthyWrits
	if type(writs) ~= "table" then
		return false
	end
	for id in pairs(writs) do
		if ItemCount(id) > 0 then
			return true
		end
	end
	return false
end

local function PlayerHasCrate()
	if KnownCrateOwned() or KnownWritOwned() then
		return true
	end
	local getSlots = C_Container and C_Container.GetContainerNumSlots or GetContainerNumSlots
	local getLink = C_Container and C_Container.GetContainerItemLink or GetContainerItemLink
	local getID = C_Container and C_Container.GetContainerItemID or GetContainerItemID
	if not getSlots then
		return false
	end
	for bag = 0, LastBag() do
		local okSlots, slots = pcall(getSlots, bag)
		slots = okSlots and tonumber(slots) or 0
		for index = 1, slots do
			local itemID
			if getID then
				local ok, id = pcall(getID, bag, index)
				if ok then
					itemID = tonumber(id)
				end
			end
			local link
			if getLink then
				local ok, value = pcall(getLink, bag, index)
				if ok then
					link = PublicString(value)
				end
			end
			if IsCrateItem(itemID, link) then
				return true
			end
		end
	end
	return false
end

local function CursorItem()
	if not GetCursorInfo then
		return
	end
	local ok, kind, a, b = pcall(GetCursorInfo)
	if not ok or Secret(kind) or kind ~= "item" then
		return
	end
	local itemID = tonumber(a)
	local link = PublicString(b)
	if link and not link:find("item:", 1, true) then
		link = nil
	end
	if (not itemID or itemID < 1) and link and Auctionworthy.ItemID then
		itemID = Auctionworthy:ItemID(link)
	end
	if not itemID or itemID < 1 then
		return
	end
	return itemID, link
end

local function FillNames(bundles)
	local names = {}
	if type(bundles) ~= "table" then
		return names
	end
	local seen = {}
	for i = 1, #bundles do
		local name = PublicString(bundles[i] and bundles[i].name)
		if name then
			local key = NameKey(name)
			if key ~= "" and not seen[key] then
				seen[key] = true
				names[#names + 1] = name
			end
		end
	end
	return names
end

local function CheapestFromResults(bundles, results)
	if type(bundles) ~= "table" or type(results) ~= "table" then
		return
	end
	local byName = {}
	for i = 1, #results do
		local entry = results[i]
		if type(entry) == "table" then
			local price = tonumber(entry.minPrice)
			if price and price > 0 then
				local name = PublicString(entry.name)
				if not name and entry.itemKey then
					name = ItemName(entry.itemKey.itemID, entry.itemLink)
				end
				local key = NameKey(name)
				if key ~= "" and (not byName[key] or price < byName[key].price) then
					byName[key] = {
						price = price,
						itemKey = entry.itemKey,
						itemID = entry.itemKey and tonumber(entry.itemKey.itemID),
					}
				end
			end
		end
	end
	local best
	for i = 1, #bundles do
		local bundle = bundles[i]
		local hit = byName[NameKey(bundle and bundle.name)]
		local price = hit and hit.price
		local qty = bundle and tonumber(bundle.qty)
		if price and qty and qty > 0 then
			local total = math.floor(price * qty)
			if not best or total < best.total then
				best = {
					total = total,
					qty = qty,
					name = PublicString(bundle.name) or bundle.name,
					itemID = tonumber(bundle.itemID) or hit.itemID,
					itemKey = hit.itemKey,
				}
			end
		end
	end
	return best
end

local function CheapestFromCache(bundles)
	if type(bundles) ~= "table" or not Auctionworthy.GetAuctionPriceByItemID then
		return
	end
	local best
	for i = 1, #bundles do
		local bundle = bundles[i]
		local qty = bundle and tonumber(bundle.qty)
		if qty and qty > 0 then
			local id = tonumber(bundle.itemID)
			if (not id or id < 1) and Auctionworthy.MaterialItemID then
				id = Auctionworthy:MaterialItemID(bundle.name)
			end
			local unit = id and Auctionworthy:GetAuctionPriceByItemID(id)
			unit = tonumber(unit)
			if unit and unit > 0 then
				local total = math.floor(unit * qty)
				if not best or total < best.total then
					best = {
						total = total,
						qty = qty,
						name = PublicString(bundle.name) or bundle.name,
						itemID = id,
					}
				end
			end
		end
	end
	return best
end

local function SetSlotIcon(file)
	if not icon then
		return
	end
	icon:SetTexture(file or EMPTY_ICON)
	if file and file ~= EMPTY_ICON then
		icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	else
		icon:SetTexCoord(0, 1, 0, 1)
	end
end

local function TempListName()
	local temp = "temporary"
	if type(AUCTIONATOR_L_TEMPORARY_LOWER_CASE) == "string" and AUCTIONATOR_L_TEMPORARY_LOWER_CASE ~= "" then
		temp = AUCTIONATOR_L_TEMPORARY_LOWER_CASE
	end
	return CALLER_ID .. " (" .. temp .. ")"
end

local function DeleteTempList()
	local mgr = Auctionator and Auctionator.Shopping and Auctionator.Shopping.ListManager
	if not mgr or not mgr.Delete then
		return
	end
	local name = TempListName()
	if mgr.GetIndexForName then
		local ok, index = pcall(mgr.GetIndexForName, mgr, name)
		if not ok or index == nil then
			return
		end
	end
	pcall(mgr.Delete, mgr, name)
end

local function ClearCrate()
	crateID = nil
	crateLink = nil
	crateName = nil
	cheapestLine = nil
	ourSearch = false
	pendingCheap = nil
	DeleteTempList()
	SetSlotIcon(EMPTY_ICON)
end

local function StartExactSearch(names)
	if type(names) ~= "table" or #names == 0 then
		return false
	end
	DeleteTempList()
	local frame = ShoppingFrame()
	if frame and frame.DoSearch then
		local quoted = {}
		for i = 1, #names do
			quoted[i] = '"' .. names[i] .. '"'
		end
		local ok = pcall(frame.DoSearch, frame, quoted, {})
		if ok then
			return true
		end
	end
	return false
end

local function SetSearchBox(text)
	text = PublicString(text)
	local frame = ShoppingFrame()
	local opts = frame and frame.SearchOptions
	if opts and opts.SetSearchTerm then
		pcall(opts.SetSearchTerm, opts, text or "")
	end
end

local function RelistCheapest(best)
	if not best or not PublicString(best.name) then
		ourSearch = false
		pendingCheap = nil
		return
	end
	pendingCheap = best
	ourSearch = "cheap"
	cheapestLine = "Listing cheapest…"
	SetSearchBox(best.name)
	if StartExactSearch({ best.name }) then
		return
	end
	ourSearch = false
	if Auctionworthy.FormatChatMoney then
		cheapestLine = "Cheapest: " .. best.qty .. "x " .. best.name .. " (" .. Auctionworthy:FormatChatMoney(best.total) .. ")"
	else
		cheapestLine = "Cheapest: " .. best.qty .. "x " .. best.name
	end
end

local function PingFills(bundles)
	local names = FillNames(bundles)
	if #names == 0 then
		cheapestLine = "No fill list for this crate."
		return
	end
	pendingCheap = nil
	cheapestLine = "Scanning fill prices…"
	ourSearch = "scan"
	if StartExactSearch(names) then
		return
	end
	ourSearch = false
	local best = CheapestFromCache(bundles)
	if best then
		RelistCheapest(best)
		return
	end
	if Auctionworthy.CheapestLine then
		cheapestLine = Auctionworthy:CheapestLine(bundles)
	else
		cheapestLine = "Could not search the auction house."
	end
end

local function PlaceCrate()
	if Skip() then
		return
	end
	local itemID, link = CursorItem()
	if not itemID then
		return
	end
	local name = ItemName(itemID, link)
	if not IsCrateItem(itemID, link) and not SlotPrefix(name) then
		return
	end
	if ClearCursor then
		pcall(ClearCursor)
	end
	crateID = itemID
	crateLink = link
	crateName = name
	SetSlotIcon(ItemIcon(itemID))
	cheapestLine = nil
	PingFills(CrateBundles(itemID, link))
end

local function EnsureStrip()
	if strip then
		return strip
	end
	local host = ShoppingHost()
	if not host then
		return
	end
	local template = BackdropTemplateMixin and "BackdropTemplate" or nil
	strip = CreateFrame("Frame", "AuctionworthyShopCrateStrip", host, template)
	if Protected(strip) then
		strip:Hide()
		strip = nil
		return
	end
	strip:SetHeight(STRIP_H)
	strip:SetWidth(90)
	if strip.SetBackdrop then
		strip:SetBackdrop({
			bgFile = "Interface\\Buttons\\WHITE8X8",
			edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
			tile = true,
			tileSize = 8,
			edgeSize = 12,
			insets = { left = 3, right = 3, top = 3, bottom = 3 },
		})
		strip:SetBackdropColor(0.08, 0.08, 0.08, 0.92)
		strip:SetBackdropBorderColor(0.7, 0.55, 0.2, 1)
	end
	strip:EnableMouse(true)
	local hint = strip:CreateTexture(nil, "ARTWORK")
	hint:SetTexture(HINT_ICON)
	hint:SetSize(SLOT_SIZE * 0.8, SLOT_SIZE * 0.8)
	hint:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	hint:SetPoint("CENTER", strip, "CENTER", -20, 0)
	slot = CreateFrame("Button", "AuctionworthyShopCrateSlot", strip)
	slot:SetSize(SLOT_SIZE, SLOT_SIZE)
	slot:SetPoint("CENTER", strip, "CENTER", 20, 0)
	slot:EnableMouse(true)
	slot:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	slot:RegisterForDrag("LeftButton")
	icon = slot:CreateTexture(nil, "ARTWORK")
	icon:SetAllPoints()
	SetSlotIcon(EMPTY_ICON)
	local border = slot:CreateTexture(nil, "OVERLAY")
	border:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
	border:SetBlendMode("ADD")
	border:SetAlpha(0.45)
	border:SetPoint("CENTER", slot, "CENTER", 0, 0)
	border:SetSize(SLOT_SIZE + 16, SLOT_SIZE + 16)
	slot:SetScript("OnReceiveDrag", PlaceCrate)
	slot:SetScript("OnClick", function(_, button)
		if Skip() then
			return
		end
		if button == "RightButton" then
			ClearCrate()
			return
		end
		PlaceCrate()
	end)
	slot:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		if crateLink and crateLink:find("|H", 1, true) then
			GameTooltip:SetHyperlink(crateLink)
		elseif crateID then
			if GameTooltip.SetItemByID then
				GameTooltip:SetItemByID(crateID)
			else
				GameTooltip:SetText(crateName or "Waylaid crate or writ")
			end
		else
			GameTooltip:SetText("Waylaid crate or writ")
			GameTooltip:AddLine("Drop a Waylaid crate or Craftsman's Writ here. Worthy scans fill prices, then lists only the cheapest item. Writ quantity is the requested goods amount.", 1, 1, 1, true)
		end
		if cheapestLine and cheapestLine ~= "" then
			GameTooltip:AddLine(cheapestLine, 1, 0.82, 0, true)
		end
		GameTooltip:Show()
	end)
	slot:SetScript("OnLeave", function()
		GameTooltip:Hide()
	end)
	strip:SetScript("OnReceiveDrag", PlaceCrate)
	strip:Hide()
	return strip
end

local function AttachStrip()
	local tab = ShoppingTab()
	local host = ShoppingHost()
	if not strip or not tab or not host then
		return false
	end
	if strip.GetParent and strip:GetParent() ~= host then
		strip:SetParent(host)
	end
	strip:ClearAllPoints()
	strip:SetPoint("TOPLEFT", tab, "BOTTOMLEFT", 0, -2)
	strip:SetPoint("TOPRIGHT", tab, "BOTTOMRIGHT", 0, -2)
	return true
end

local function ShoppingOpen()
	if not FrameVisible(_G.AuctionHouseFrame) then
		return false
	end
	if FrameVisible(ShoppingFrame()) then
		return true
	end
	local tab = ShoppingTab()
	return tab and FrameVisible(tab.frameRef)
end

local function Locked()
	if InCombatLockdown then
		local ok, locked = pcall(InCombatLockdown)
		if ok and (Secret(locked) or locked) then
			return true
		end
	end
	return false
end

local function ValidBagSlot(bag, slot)
	bag = tonumber(bag)
	slot = tonumber(slot)
	if not bag or not slot or slot < 1 or slot > 128 then
		return false
	end
	if bag < 0 or bag > 50 then
		return false
	end
	return true
end

local function ButtonBagAndSlot(button)
	if not button then
		return
	end
	if type(button.GetSlot) == "function" then
		local ok, a, b = pcall(button.GetSlot, button)
		if ok then
			if ValidBagSlot(a, b) then
				return a, b
			end
			if ValidBagSlot(b, a) then
				return b, a
			end
		end
	end
	if type(button.GetSlotAndBagID) == "function" then
		local ok, a, b = pcall(button.GetSlotAndBagID, button)
		if ok then
			if ValidBagSlot(b, a) then
				return b, a
			end
			if ValidBagSlot(a, b) then
				return a, b
			end
		end
	end
	local bag, slot
	if type(button.GetBagID) == "function" then
		local ok, value = pcall(button.GetBagID, button)
		if ok then
			bag = value
		end
	end
	if bag == nil and type(button.GetBag) == "function" then
		local ok, value = pcall(button.GetBag, button)
		if ok then
			bag = value
		end
	end
	if bag == nil then
		bag = button.bag
	end
	if type(button.GetID) == "function" then
		local ok, value = pcall(button.GetID, button)
		if ok then
			slot = value
		end
	end
	if bag == nil and type(button.GetParent) == "function" then
		local parent = button:GetParent()
		if parent and parent.GetID then
			local ok, value = pcall(parent.GetID, parent)
			if ok then
				bag = value
			end
		end
	end
	if ValidBagSlot(bag, slot) then
		return bag, slot
	end
end

local function SlotIsCrate(bag, slot)
	if not ValidBagSlot(bag, slot) then
		return false
	end
	local getID = C_Container and C_Container.GetContainerItemID or GetContainerItemID
	local getLink = C_Container and C_Container.GetContainerItemLink or GetContainerItemLink
	local itemID
	if getID then
		local ok, id = pcall(getID, bag, slot)
		if ok then
			itemID = tonumber(id)
		end
	end
	local link
	if getLink then
		local ok, value = pcall(getLink, bag, slot)
		if ok then
			link = PublicString(value)
		end
	end
	return IsCrateItem(itemID, link)
end

local function EachBagButton(visit)
	local bags = NUM_CONTAINER_FRAMES or 13
	for i = 1, bags do
		local bag = _G["ContainerFrame" .. i]
		if type(bag) == "table" and type(bag.Items) == "table" then
			for _, button in ipairs(bag.Items) do
				visit(button)
			end
		end
		for j = 1, 36 do
			visit(_G["ContainerFrame" .. i .. "Item" .. j])
		end
	end
	local container = _G.ContainerFrameContainer
	if type(container) == "table" and type(container.ContainerFrames) == "table" then
		for _, bag in ipairs(container.ContainerFrames) do
			if type(bag) == "table" and type(bag.Items) == "table" then
				for _, button in ipairs(bag.Items) do
					visit(button)
				end
			end
		end
	end
	local combined = _G.ContainerFrameCombinedBags
	if type(combined) == "table" then
		if type(combined.EnumerateValidItems) == "function" then
			local okIter, a, b, c = pcall(combined.EnumerateValidItems, combined)
			if okIter then
				if type(a) == "function" then
					for i, button in a, b, c do
						visit(type(button) == "table" and button or i)
					end
				end
			end
		end
		if type(combined.Items) == "table" then
			for _, button in pairs(combined.Items) do
				visit(button)
			end
		end
		for j = 1, 200 do
			visit(_G["ContainerFrameCombinedBagsItem" .. j])
		end
		if combined.GetChildren then
			local okKids, kids = pcall(function()
				return { combined:GetChildren() }
			end)
			if okKids and type(kids) == "table" then
				for i = 1, #kids do
					visit(kids[i])
					if type(kids[i]) == "table" and kids[i].GetChildren then
						local okInner, inner = pcall(function()
							return { kids[i]:GetChildren() }
						end)
						if okInner and type(inner) == "table" then
							for j = 1, #inner do
								visit(inner[j])
							end
						end
					end
				end
			end
		end
	end
end

-- From GlowingBars: clean ants flipbook, or classic IconAlert ants. Yellow tint.
local GLOW_YELLOW = { 1, 0.86, 0.12 }
local GLOW_SCALE = 1.4
local GLOW_ANTS_SCALE = 0.85
local LINE_ATLAS = "rotationhelper_ants_flipbook"
local BORDER_FILE = "Interface\\SpellActivationOverlay\\IconAlert"
local BORDER_COORDS = { 0.0078125, 0.5078125, 0.27734375, 0.52734375 }
local ANTS_FILE = "Interface\\SpellActivationOverlay\\IconAlertAnts"
local ANTS_SHEET = 256
local ANTS_CELL = 48
local ANTS_FRAMES = 22
local ANTS_FRAME_SECONDS = 0.017

local function HideCrateGlow(button)
	local glow = button and crateGlows[button]
	if glow then
		glow:Hide()
	end
end

local function HideAllCrateGlows()
	for _, glow in pairs(crateGlows) do
		glow:Hide()
	end
end

local function TintYellow(texture)
	if not texture then
		return
	end
	pcall(texture.SetDesaturated, texture, true)
	pcall(texture.SetBlendMode, texture, "ADD")
	pcall(texture.SetVertexColor, texture, GLOW_YELLOW[1], GLOW_YELLOW[2], GLOW_YELLOW[3], 0.95)
end

local function SizeGlow(glow, button)
	local w, h = 36, 36
	if button.GetSize then
		local ok, a, b = pcall(button.GetSize, button)
		if ok then
			w = tonumber(a) or w
			h = tonumber(b) or h
		end
	end
	glow:SetSize(w * GLOW_SCALE, h * GLOW_SCALE)
	if glow.ants then
		glow.ants:SetSize(w * GLOW_SCALE * GLOW_ANTS_SCALE, h * GLOW_SCALE * GLOW_ANTS_SCALE)
	end
end

local function StartAntsMarch(frame, ants)
	local columns = math.floor(ANTS_SHEET / ANTS_CELL)
	local cell = ANTS_CELL / ANTS_SHEET
	local step = 0
	local carried = 0
	local function draw()
		local left = (step % columns) * cell
		local top = math.floor(step / columns) * cell
		ants:SetTexCoord(left, left + cell, top, top + cell)
	end
	draw()
	frame:SetScript("OnUpdate", function(_, elapsed)
		carried = carried + elapsed
		if carried < ANTS_FRAME_SECONDS then
			return
		end
		local advance = math.floor(carried / ANTS_FRAME_SECONDS)
		carried = carried - advance * ANTS_FRAME_SECONDS
		step = (step + advance) % ANTS_FRAMES
		draw()
	end)
end

local function AddLineGlow(glow)
	local texture = glow:CreateTexture(nil, "OVERLAY")
	texture:SetAllPoints(glow)
	local ok = pcall(texture.SetAtlas, texture, LINE_ATLAS, false, nil, true)
	local atlas
	if ok and texture.GetAtlas then
		local okAtlas, name = pcall(texture.GetAtlas, texture)
		if okAtlas then
			atlas = PublicString(name) or (type(name) == "string" and name ~= "" and name)
		end
	end
	if not atlas then
		texture:Hide()
		return false
	end
	TintYellow(texture)
	local group = glow:CreateAnimationGroup()
	if not group or not group.CreateAnimation then
		return true
	end
	local flipOk, flip = pcall(group.CreateAnimation, group, "FlipBook")
	if not flipOk or not flip then
		return true
	end
	flip:SetTarget(texture)
	flip:SetFlipBookRows(6)
	flip:SetFlipBookColumns(5)
	flip:SetFlipBookFrames(30)
	flip:SetFlipBookFrameWidth(0)
	flip:SetFlipBookFrameHeight(0)
	flip:SetDuration(1)
	group:SetLooping("REPEAT")
	glow:SetScript("OnShow", function()
		group:Play()
	end)
	glow:SetScript("OnHide", function()
		group:Stop()
	end)
	return true
end

local function AddClassicGlow(glow)
	local inner = CreateFrame("Frame", nil, glow)
	inner:SetAllPoints(glow)
	local border = inner:CreateTexture(nil, "OVERLAY")
	border:SetTexture(BORDER_FILE)
	border:SetTexCoord(unpack(BORDER_COORDS))
	border:SetAllPoints(inner)
	TintYellow(border)
	local ants = inner:CreateTexture(nil, "OVERLAY")
	ants:SetTexture(ANTS_FILE)
	ants:SetPoint("CENTER", inner, "CENTER")
	TintYellow(ants)
	glow.ants = ants
	StartAntsMarch(glow, ants)
end

local function EnsureCrateGlow(button)
	local glow = crateGlows[button]
	if glow then
		return glow
	end
	if Locked() then
		return
	end
	local ok, frame = pcall(CreateFrame, "Frame", nil, button)
	if not ok or not frame then
		frame = CreateFrame("Frame", nil, UIParent)
	end
	if Protected(frame) then
		frame:Hide()
		return
	end
	glow = frame
	glow:EnableMouse(false)
	if glow.SetIgnoreParentAlpha then
		pcall(glow.SetIgnoreParentAlpha, glow, true)
	end
	if glow.GetParent and glow:GetParent() == UIParent then
		glow:SetFrameStrata("TOOLTIP")
		glow:SetFrameLevel(200)
	elseif button.GetFrameLevel then
		local okLevel, level = pcall(button.GetFrameLevel, button)
		level = okLevel and tonumber(level)
		if level then
			pcall(glow.SetFrameLevel, glow, level + 6)
		end
	end
	if not AddLineGlow(glow) then
		AddClassicGlow(glow)
	end
	glow:Hide()
	crateGlows[button] = glow
	return glow
end

local function ButtonShown(button)
	if not button or not button.IsShown then
		return false
	end
	local ok, shown = pcall(button.IsShown, button)
	if not ok or Secret(shown) or not shown then
		return false
	end
	if button.IsVisible then
		local okVis, vis = pcall(button.IsVisible, button)
		if not okVis or Secret(vis) or not vis then
			return false
		end
	end
	return true
end

local function ButtonIsCrate(button)
	if type(button.info) == "table" then
		local itemID = tonumber(button.info.itemID)
		local link = PublicString(button.info.hyperlink or button.info.itemLink)
		if IsCrateItem(itemID, link) then
			return true
		end
	end
	local bag, slot = ButtonBagAndSlot(button)
	if SlotIsCrate(bag, slot) then
		return true
	end
	local link
	if type(button.GetItemLink) == "function" then
		local ok, value = pcall(button.GetItemLink, button)
		if ok then
			link = PublicString(value)
		end
	end
	if not link then
		link = PublicString(button.itemLink)
	end
	local itemID = tonumber(button.itemID)
	if (not itemID or itemID < 1) and type(button.GetItemID) == "function" then
		local ok, id = pcall(button.GetItemID, button)
		if ok then
			itemID = tonumber(id)
		end
	end
	if type(button.info) == "table" then
		link = link or PublicString(button.info.hyperlink or button.info.itemLink)
		itemID = itemID or tonumber(button.info.itemID)
	end
	return IsCrateItem(itemID, link)
end

local function PlaceCrateGlow(button)
	if type(button) ~= "table" or not button.SetPoint then
		return
	end
	if not ShoppingOpen() or not ButtonShown(button) or not ButtonIsCrate(button) then
		HideCrateGlow(button)
		return
	end
	local glow = EnsureCrateGlow(button)
	if not glow then
		return
	end
	glow:ClearAllPoints()
	glow:SetPoint("CENTER", button, "CENTER", 0, 0)
	SizeGlow(glow, button)
	glow:Show()
end

function Auctionworthy:ShopCrateGlow(button)
	PlaceCrateGlow(button)
end

local function UpdateCrateGlows()
	if not ShoppingOpen() then
		HideAllCrateGlows()
		return
	end
	EachBagButton(function(button)
		PlaceCrateGlow(button)
	end)
	for button in pairs(crateGlows) do
		PlaceCrateGlow(button)
	end
end

local function HookItemUpdate(key, addon)
	if bagAddonHooked[key] or type(addon) ~= "table" then
		return
	end
	local item = addon.Item
	if type(item) ~= "table" or type(item.Update) ~= "function" or not hooksecurefunc then
		return
	end
	hooksecurefunc(item, "Update", PlaceCrateGlow)
	bagAddonHooked[key] = true
end

local function HookBagGlow()
	if hooksecurefunc and not bagGlowHooked then
		bagGlowHooked = true
		if type(_G.SetItemButtonTexture) == "function" then
			hooksecurefunc("SetItemButtonTexture", PlaceCrateGlow)
		end
		if type(_G.SetItemButtonCount) == "function" then
			hooksecurefunc("SetItemButtonCount", PlaceCrateGlow)
		end
		local mixin = _G.ContainerFrameItemButtonMixin
		if type(mixin) == "table" then
			if type(mixin.UpdateItem) == "function" then
				hooksecurefunc(mixin, "UpdateItem", PlaceCrateGlow)
			elseif type(mixin.Update) == "function" then
				hooksecurefunc(mixin, "Update", PlaceCrateGlow)
			end
		end
	end
	HookItemUpdate("bagnon", _G.Bagnon)
	HookItemUpdate("bagnonium", _G.Bagnonium)
	HookItemUpdate("bagbrother", _G.BagBrother)
end

local function GlowTick(_, elapsed)
	glowTick = (glowTick or 0) + elapsed
	if glowTick < 0.12 then
		return
	end
	glowTick = 0
	UpdateCrateGlows()
end

local function SetGlowWatch(on)
	if not watch then
		return
	end
	if on then
		watch:SetScript("OnUpdate", GlowTick)
	else
		watch:SetScript("OnUpdate", nil)
		HideAllCrateGlows()
	end
end

local function UpdateStrip()
	local hasCrate = PlayerHasCrate()
	if crateID and not hasCrate then
		ClearCrate()
	end
	if not ShoppingOpen() or not hasCrate then
		if strip then
			strip:Hide()
		end
		SetGlowWatch(false)
		return
	end
	if not EnsureStrip() then
		return
	end
	if not AttachStrip() then
		strip:Hide()
		SetGlowWatch(false)
		return
	end
	strip:Show()
	SetGlowWatch(true)
	if Auctionworthy.RefreshBagTags then
		pcall(Auctionworthy.RefreshBagTags, Auctionworthy)
	end
	UpdateCrateGlows()
end

local function FinishCheapLine(best)
	if best and PublicString(best.name) then
		local money = best.total
		if Auctionworthy.FormatChatMoney then
			money = Auctionworthy:FormatChatMoney(best.total)
		end
		cheapestLine = "Cheapest: " .. best.qty .. "x " .. best.name .. " (" .. money .. ")"
	else
		cheapestLine = "No listings for this crate's fills."
	end
	if slot and GameTooltip:IsOwned(slot) then
		slot:GetScript("OnEnter")(slot)
	end
end

local function OnSearchEnd(_, _, results)
	if not ourSearch then
		return
	end
	local bundles = CrateBundles(crateID, crateLink)
	if ourSearch == "scan" then
		local best = CheapestFromResults(bundles, results) or CheapestFromCache(bundles)
		if not best then
			ourSearch = false
			FinishCheapLine()
			return
		end
		local function go()
			RelistCheapest(best)
			if slot and GameTooltip:IsOwned(slot) then
				slot:GetScript("OnEnter")(slot)
			end
		end
		if C_Timer and C_Timer.After then
			C_Timer.After(0, go)
		else
			go()
		end
		return
	end
	if ourSearch == "cheap" then
		ourSearch = false
		FinishCheapLine(pendingCheap or CheapestFromResults(bundles, results))
		local snapshot = results
		local function go()
			if OpenCheapestBuy then
				OpenCheapestBuy(snapshot)
			end
		end
		if C_Timer and C_Timer.After then
			C_Timer.After(0, go)
		else
			go()
		end
	end
end

local function FillQty()
	return pendingCheap and tonumber(pendingCheap.qty)
end

local function ApplyFillQty(buy, rowData)
	local qty = FillQty()
	if not qty or qty < 1 then
		return
	end
	if rowData then
		local rowID = rowData.itemKey and tonumber(rowData.itemKey.itemID)
		if pendingCheap.itemID and rowID and rowID ~= pendingCheap.itemID then
			return
		end
		rowData.purchaseQuantity = qty
	end
	buy = buy or _G.AuctionatorBuyCommodityFrame
	if not buy then
		return
	end
	buy.selectedQuantity = qty
	local box = buy.DetailsContainer and buy.DetailsContainer.Quantity
	if box then
		if box.SetNumber then
			pcall(box.SetNumber, box, qty)
		elseif box.SetText then
			pcall(box.SetText, box, tostring(qty))
		end
	end
	if buy.UpdateView then
		pcall(buy.UpdateView, buy)
	end
end

local function PrefillBuyQuantity(_, _, rowData)
	local buy = _G.AuctionatorBuyCommodityFrame
	ApplyFillQty(buy, rowData)
	if C_Timer and C_Timer.After then
		C_Timer.After(0, function()
			ApplyFillQty(buy or _G.AuctionatorBuyCommodityFrame, rowData)
		end)
	end
end

local function RowMatches(entry, best)
	if type(entry) ~= "table" or not best then
		return false
	end
	local id = entry.itemKey and tonumber(entry.itemKey.itemID)
	if best.itemID and id then
		return id == best.itemID
	end
	local name = PublicString(entry.plainItemName or entry.name)
	return name and NameKey(name) == NameKey(best.name)
end

local function PickRow(results, best)
	if type(results) ~= "table" or not best then
		return
	end
	for i = 1, #results do
		if RowMatches(results[i], best) then
			return results[i]
		end
	end
	if #results == 1 and type(results[1]) == "table" then
		return results[1]
	end
end

local function MakeItemKey(itemID)
	itemID = tonumber(itemID)
	if not itemID or itemID < 1 or not C_AuctionHouse or not C_AuctionHouse.MakeItemKey then
		return
	end
	local ok, key = pcall(C_AuctionHouse.MakeItemKey, itemID)
	if ok then
		return key
	end
end

local function FireShowBuy(rowData, itemKeyInfo)
	if not rowData or not itemKeyInfo then
		return
	end
	local addon = Auctionator
	local bus = addon and addon.EventBus
	if not bus or not bus.RegisterSource or not bus.Fire then
		return
	end
	local buying = addon.Buying and addon.Buying.Events
	local tab = addon.Shopping and addon.Shopping.Tab and addon.Shopping.Tab.Events
	pcall(function()
		bus:RegisterSource(busSource, "Auctionworthy crate buy")
		if itemKeyInfo.isCommodity and buying and buying.ShowCommodityBuy then
			bus:Fire(busSource, buying.ShowCommodityBuy, rowData, itemKeyInfo)
		elseif buying and buying.ShowItemBuy then
			bus:Fire(busSource, buying.ShowItemBuy, rowData, itemKeyInfo)
		end
		if tab and tab.BuyScreenShown then
			bus:Fire(busSource, tab.BuyScreenShown)
		end
		if bus.UnregisterSource then
			bus:UnregisterSource(busSource)
		end
	end)
	PrefillBuyQuantity(nil, nil, rowData)
end

function OpenCheapestBuy(results)
	local best = pendingCheap
	if not best then
		return
	end
	local row = PickRow(results, best)
	local key = (row and row.itemKey) or best.itemKey or MakeItemKey(best.itemID)
	if not key then
		return
	end
	local rowData = row or {}
	rowData.itemKey = key
	local qty = tonumber(best.qty)
	if qty and qty > 0 then
		rowData.purchaseQuantity = qty
	end
	local function got(info)
		if info then
			FireShowBuy(rowData, info)
		end
	end
	local info
	if C_AuctionHouse and C_AuctionHouse.GetItemKeyInfo then
		local ok, loaded = pcall(C_AuctionHouse.GetItemKeyInfo, key)
		if ok then
			info = loaded
		end
	end
	if info then
		got(info)
		return
	end
	if Auctionator and Auctionator.AH and Auctionator.AH.GetItemKeyInfo then
		pcall(Auctionator.AH.GetItemKeyInfo, key, got)
	end
end

local function HookBuyFrame()
	if buyHooked then
		return
	end
	local buy = _G.AuctionatorBuyCommodityFrame
	if not buy then
		return
	end
	buyHooked = true
	if buy.HookScript then
		pcall(buy.HookScript, buy, "OnShow", function()
			PrefillBuyQuantity(nil, nil, nil)
		end)
	end
	if hooksecurefunc and buy.ReceiveEvent then
		pcall(hooksecurefunc, buy, "ReceiveEvent", function(self, eventName, rowData)
			local showBuy = Auctionator and Auctionator.Buying and Auctionator.Buying.Events and Auctionator.Buying.Events.ShowCommodityBuy
			if showBuy then
				local ok, same = pcall(function()
					return eventName == showBuy
				end)
				if ok and not same then
					return
				end
			end
			PrefillBuyQuantity(self, eventName, rowData)
		end)
	end
end

local function HookBus()
	if busHooked then
		return
	end
	local addon = Auctionator
	if not addon or not addon.EventBus or not addon.EventBus.Register then
		return
	end
	local events = {}
	local searchEnd = addon.Shopping and addon.Shopping.Tab and addon.Shopping.Tab.Events and addon.Shopping.Tab.Events.SearchEnd
	local showBuy = addon.Buying and addon.Buying.Events and addon.Buying.Events.ShowCommodityBuy
	if searchEnd then
		events[#events + 1] = searchEnd
	end
	if showBuy then
		events[#events + 1] = showBuy
	end
	if #events == 0 then
		return
	end
	local listener = {
		ReceiveEvent = function(_, eventName, ...)
			if eventName == searchEnd then
				OnSearchEnd(_, eventName, ...)
			elseif eventName == showBuy then
				PrefillBuyQuantity(_, eventName, ...)
			end
		end,
	}
	local ok = pcall(addon.EventBus.Register, addon.EventBus, listener, events)
	if ok then
		busHooked = true
	end
end

local function HookSelect()
	if selectHooked or not hooksecurefunc then
		return
	end
	local lib = LibStub and LibStub("LibAHTab-1-0", true)
	if not lib or not lib.SetSelected then
		return
	end
	selectHooked = true
	hooksecurefunc(lib, "SetSelected", function(_, tabID)
		tabID = PublicString(tabID) or tabID
		if tabID == "AuctionatorTabs_Shopping" then
			if C_Timer and C_Timer.After then
				C_Timer.After(0, UpdateStrip)
			else
				UpdateStrip()
			end
		elseif strip then
			strip:Hide()
		end
	end)
end

local function HookShopping()
	HookBus()
	HookBuyFrame()
	HookBagGlow()
	HookSelect()
	local tab = ShoppingTab()
	if tab and tab.HookScript and not tabHooked then
		pcall(tab.HookScript, tab, "OnShow", UpdateStrip)
		pcall(tab.HookScript, tab, "OnHide", function()
			if not ShoppingOpen() and strip then
				strip:Hide()
			end
		end)
		pcall(tab.HookScript, tab, "OnClick", function()
			if C_Timer and C_Timer.After then
				C_Timer.After(0, UpdateStrip)
			else
				UpdateStrip()
			end
		end)
		tabHooked = true
	end
	local frame = ShoppingFrame()
	if frame and frame.HookScript and not shoppingHooked then
		pcall(frame.HookScript, frame, "OnShow", UpdateStrip)
		pcall(frame.HookScript, frame, "OnHide", UpdateStrip)
		shoppingHooked = true
	end
	UpdateStrip()
end

watch = CreateFrame("Frame")
watch:RegisterEvent("AUCTION_HOUSE_SHOW")
watch:RegisterEvent("AUCTION_HOUSE_CLOSED")
watch:RegisterEvent("PLAYER_REGEN_ENABLED")
watch:RegisterEvent("BAG_UPDATE_DELAYED")
watch:RegisterEvent("ADDON_LOADED")
watch:SetScript("OnEvent", function(_, event, name)
	if event == "AUCTION_HOUSE_CLOSED" or event == "AUCTION_HOUSE_SHOW" then
		DeleteTempList()
		ClearCrate()
		if event == "AUCTION_HOUSE_CLOSED" then
			SetGlowWatch(false)
			if strip then
				strip:Hide()
			end
			return
		end
	end
	if event == "ADDON_LOADED" then
		if name == "Bagnon" or name == "Bagnonium" or name == "BagBrother" or name == "Baganator" then
			HookBagGlow()
			return
		end
		if name ~= "Auctionator" and name ~= "Auctionworthy-Forever" then
			return
		end
	end
	HookShopping()
end)
