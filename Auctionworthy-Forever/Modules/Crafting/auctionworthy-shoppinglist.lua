-- ItemRef recipe popup: + writes Auctionator shopping list of reagents (AH closed is fine).

local Secret, PublicString, PublicNumber = AuctionworthyStringCheck.Locals()

local CALLER_ID = "Auctionworthy-Forever"
local shopButton

local function Yell(text)
	if not PublicString(text) then
		return
	end
	print("|cff00ff00Auctionworthy:|r " .. text)
end

local function AuctionatorAPI()
	local addon = Auctionator
	if type(addon) == "table" and type(addon.API) == "table" and type(addon.API.v1) == "table" then
		return addon.API.v1
	end
end

local function ItemNameByID(itemID)
	itemID = tonumber(itemID)
	if not itemID or itemID < 1 then
		return
	end
	if C_Item and C_Item.GetItemNameByID then
		local ok, name = pcall(C_Item.GetItemNameByID, itemID)
		if ok and PublicString(name) then
			return name
		end
	end
	if GetItemInfo then
		local ok, name = pcall(GetItemInfo, itemID)
		if ok and PublicString(name) then
			return name
		end
	end
end

local function RequestName(itemID)
	itemID = tonumber(itemID)
	if not itemID or itemID < 1 then
		return
	end
	if C_Item and C_Item.RequestLoadItemDataByID then
		pcall(C_Item.RequestLoadItemDataByID, itemID)
	elseif GetItemInfo then
		pcall(GetItemInfo, itemID)
	end
end

local function SkipVendor(itemID)
	itemID = tonumber(itemID)
	if not itemID or itemID < 1 or not Auctionworthy.VendorBuyPriceByItemID then
		return false
	end
	local price = Auctionworthy:VendorBuyPriceByItemID(itemID)
	price = tonumber(price)
	return price and price > 0
end

local function ListTitle(title)
	if not PublicString(title) then
		return "Worthy"
	end
	local name = title:match(":%s*(.+)$") or title
	name = strtrim(name)
	if name == "" then
		name = title
	end
	return "Worthy: " .. name
end

local function SearchTerm(api, name, qty)
	if not PublicString(name) then
		return
	end
	qty = tonumber(qty) or 1
	if qty < 1 then
		qty = 1
	end
	if api and api.ConvertToSearchString then
		local ok, term = pcall(api.ConvertToSearchString, CALLER_ID, {
			searchString = name,
			isExact = true,
			quantity = qty,
		})
		if ok and PublicString(term) then
			return term
		end
	end
	if qty > 1 then
		return '"' .. name .. '";x' .. qty
	end
	return '"' .. name .. '"'
end

local function BuildTerms(api, reagents)
	local terms = {}
	local missing = 0
	for i = 1, #reagents do
		local row = reagents[i]
		local id = tonumber(row.id)
		if not SkipVendor(id) then
			local name = PublicString(row.name) and row.name or nil
			if not name and id then
				name = ItemNameByID(id)
				if not name then
					RequestName(id)
					missing = missing + 1
				end
			end
			local term = SearchTerm(api, name, row.qty)
			if term then
				terms[#terms + 1] = term
			end
		end
	end
	return terms, missing
end

local pending

local function SendList(title, reagents, tries)
	local api = AuctionatorAPI()
	if not api or not api.CreateShoppingList then
		Yell("Auctionator did not take the list (open the auction house once, then try again).")
		return
	end
	tries = tries or 0
	local terms, missing = BuildTerms(api, reagents)
	if missing > 0 and tries < 4 and C_Timer and C_Timer.After then
		pending = { title = title, reagents = reagents }
		C_Timer.After(0.5, function()
			local hold = pending
			pending = nil
			if hold then
				SendList(hold.title, hold.reagents, tries + 1)
			end
		end)
		return
	end
	if #terms == 0 then
		Yell("Nothing to add (vendor mats only, or names not ready).")
		return
	end
	local listName = ListTitle(title)
	local ok = pcall(api.CreateShoppingList, CALLER_ID, listName, terms)
	if ok then
		Yell("Shopping list \"" .. listName .. "\" is in Auctionator (Shopping tab).")
	else
		Yell("Auctionator did not take the list (open the auction house once, then try again).")
	end
end

local function RecipeOnRef()
	if not ItemRefTooltip or not Auctionworthy.RecipeReagentsFromTooltip then
		return
	end
	if ItemRefTooltip.IsShown and not ItemRefTooltip:IsShown() then
		return
	end
	return Auctionworthy:RecipeReagentsFromTooltip(ItemRefTooltip)
end

local function OnPlusClick()
	local title, reagents = RecipeOnRef()
	if type(reagents) ~= "table" or #reagents == 0 then
		Yell("No reagents on this recipe.")
		return
	end
	SendList(title, reagents)
end

local function SetPlusShown(shown)
	if not shopButton then
		return
	end
	if shown then
		shopButton:Show()
	else
		shopButton:Hide()
	end
end

local function RefreshPlus()
	if not shopButton then
		return
	end
	local _, reagents = RecipeOnRef()
	SetPlusShown(type(reagents) == "table" and #reagents > 0)
end

local function MakePlus()
	if shopButton or not ItemRefTooltip then
		return
	end
	local btn = CreateFrame("Button", "AuctionworthyRecipeShopButton", ItemRefTooltip)
	btn:SetSize(24, 24)
	btn:SetPoint("BOTTOMRIGHT", ItemRefTooltip, "BOTTOMRIGHT", 2, -2)
	btn:SetFrameLevel((ItemRefTooltip:GetFrameLevel() or 1) + 5)
	btn:SetNormalTexture("Interface\\Buttons\\UI-PlusButton-Up")
	btn:SetPushedTexture("Interface\\Buttons\\UI-PlusButton-Down")
	btn:SetHighlightTexture("Interface\\Buttons\\UI-PlusButton-Hilight")
	btn:SetScript("OnClick", OnPlusClick)
	btn:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_LEFT")
		GameTooltip:SetText("Auctionator shopping list")
		GameTooltip:AddLine("Adds this recipe's reagents (not vendor mats).", 1, 1, 1, true)
		GameTooltip:Show()
	end)
	btn:SetScript("OnLeave", function()
		GameTooltip:Hide()
	end)
	btn:Hide()
	shopButton = btn
end

local function WatchRef()
	if not ItemRefTooltip or ItemRefTooltip.AuctionworthyShopHook then
		return
	end
	ItemRefTooltip.AuctionworthyShopHook = true
	MakePlus()
	if ItemRefTooltip.HookScript then
		ItemRefTooltip:HookScript("OnShow", RefreshPlus)
		ItemRefTooltip:HookScript("OnHide", function()
			SetPlusShown(false)
		end)
	end
	if hooksecurefunc and ItemRefTooltip.SetHyperlink then
		hooksecurefunc(ItemRefTooltip, "SetHyperlink", RefreshPlus)
	end
	if hooksecurefunc and ItemRefTooltip.SetSpellByID then
		hooksecurefunc(ItemRefTooltip, "SetSpellByID", RefreshPlus)
	end
end

local boot = CreateFrame("Frame")
boot:RegisterEvent("PLAYER_LOGIN")
boot:SetScript("OnEvent", WatchRef)
WatchRef()

local host
local craftButton
local useLabel
local craftListHooked
local craftFormHooked
local paintedTitle
local paintedRecipe
local tabDirty
local useTick = 0

local function Call(obj, method, ...)
	if type(obj) ~= "table" or type(obj[method]) ~= "function" then
		return
	end
	local ok, a, b, c = pcall(obj[method], obj, ...)
	if not ok then
		return
	end
	return a, b, c
end

local function ApiCall(fn, ...)
	if type(fn) ~= "function" then
		return
	end
	local ok, a, b, c = pcall(fn, ...)
	if not ok then
		return
	end
	return a, b, c
end

local function ItemIDFromLink(link)
	link = PublicString(link)
	if not link then
		return
	end
	local id = tonumber(link:match("item:(%d+)"))
	if id and id > 0 then
		return id
	end
end

local function ItemIDFromButton(btn)
	if type(btn) ~= "table" then
		return
	end
	local id = PublicNumber(Call(btn, "GetItemID"))
		or PublicNumber(btn.itemID)
		or PublicNumber(btn.item)
	if id and id > 0 then
		return id
	end
	local item = btn.item
	if type(item) == "table" then
		id = PublicNumber(item.itemID) or PublicNumber(Call(item, "GetItemID"))
		if id and id > 0 then
			return id
		end
		id = ItemIDFromLink(PublicString(item.itemLink) or PublicString(Call(item, "GetItemLink")))
		if id then
			return id
		end
	end
	return ItemIDFromLink(
		PublicString(btn.itemLink)
			or PublicString(Call(btn, "GetItemLink"))
			or PublicString(Call(btn, "GetItem"))
	)
end

local function Children(frame)
	if type(frame) ~= "table" or type(frame.GetChildren) ~= "function" then
		return {}
	end
	local ok, kids = pcall(function()
		return { frame:GetChildren() }
	end)
	if ok and type(kids) == "table" then
		return kids
	end
	return {}
end

local function FrameName(frame)
	return PublicString(Call(frame, "GetName"))
end

local function ProfessionFrame()
	local f = _G.ProfessionsFrame
	if type(f) ~= "table" then
		return
	end
	if FrameName(f) ~= "ProfessionsFrame" then
		return
	end
	if f.IsShown and not f:IsShown() then
		return
	end
	return f
end

local function FrameTitle(frame)
	if type(frame) ~= "table" then
		return
	end
	local text = PublicString(Call(frame.TitleContainer and frame.TitleContainer.TitleText, "GetText"))
		or PublicString(Call(frame.TitleText, "GetText"))
		or PublicString(Call(frame, "GetTitleText"))
	if not text then
		return
	end
	text = strtrim(text)
	if text == "" then
		return
	end
	return text
end

local function CraftPage()
	local f = ProfessionFrame()
	if not f then
		return
	end
	if not Auctionworthy.IsProfessionWindowTitle or not Auctionworthy:IsProfessionWindowTitle(FrameTitle(f)) then
		return
	end
	local page = f.CraftingPage
	if type(page) ~= "table" then
		return
	end
	if page.IsShown and not page:IsShown() then
		return
	end
	return page, f
end

local function ButtonLabel(btn)
	return PublicString(Call(btn, "GetText"))
end

local function IsCreateAll(btn)
	if type(btn) ~= "table" then
		return false
	end
	local text = ButtonLabel(btn)
	if not text then
		return false
	end
	local lower = strlower(text)
	if lower:find("^create all") then
		return true
	end
	local glob = PublicString(_G.CREATE_ALL)
	if glob then
		local prefix = strlower(glob)
		if lower:sub(1, #prefix) == prefix then
			return true
		end
	end
	return false
end

local function ScanCreateAll(frame, depth)
	if type(frame) ~= "table" or (depth or 0) > 2 then
		return
	end
	if IsCreateAll(frame) then
		return frame
	end
	if IsCreateAll(frame.CreateAllButton) then
		return frame.CreateAllButton
	end
	local kids = Children(frame)
	for i = 1, #kids do
		local hit = ScanCreateAll(kids[i], (depth or 0) + 1)
		if hit then
			return hit
		end
	end
end

local function CreateAllButton(page)
	if type(page) ~= "table" then
		return
	end
	if IsCreateAll(page.CreateAllButton) then
		return page.CreateAllButton
	end
	local create = page.CreateButton
	if type(create) == "table" then
		local parent = Call(create, "GetParent") or page
		if IsCreateAll(parent.CreateAllButton) then
			return parent.CreateAllButton
		end
		local hit = ScanCreateAll(parent, 0)
		if hit then
			return hit
		end
	end
	return ScanCreateAll(page, 0)
end

local function RecipeFromCraft()
	local page = CraftPage()
	if not page then
		return
	end
	local form = page.SchematicForm
	local recipeID, recipeName, resultID
	if type(form) == "table" then
		local info = form.currentRecipeInfo
		if type(info) ~= "table" and form.GetRecipeInfo then
			info = Call(form, "GetRecipeInfo")
		end
		if type(info) == "table" then
			recipeID = PublicNumber(info.recipeID) or PublicNumber(info.spellID)
			recipeName = PublicString(info.name)
			resultID = PublicNumber(info.itemID) or PublicNumber(info.craftedItemID) or PublicNumber(info.outputItemID)
		end
	end
	local api = C_TradeSkillUI
	if not recipeID and type(api) == "table" then
		recipeID = PublicNumber(ApiCall(api.GetSelectedRecipeID))
	end
	if recipeID and type(api) == "table" then
		local info = ApiCall(api.GetRecipeInfo, recipeID)
		if type(info) == "table" then
			recipeName = recipeName or PublicString(info.name)
			resultID = resultID or PublicNumber(info.itemID) or PublicNumber(info.craftedItemID) or PublicNumber(info.outputItemID)
		end
	end
	local reagents
	if recipeID and type(api) == "table" then
		local schematic = ApiCall(api.GetRecipeSchematic, recipeID, false)
		if type(schematic) == "table" then
			resultID = resultID or PublicNumber(schematic.outputItemID) or PublicNumber(schematic.itemID)
			local slots = schematic.reagentSlotSchematics
			if type(slots) == "table" then
				reagents = {}
				for i = 1, #slots do
					local slot = slots[i]
					if type(slot) == "table" and (slot.reagentType == nil or slot.reagentType == 1) then
						local first = type(slot.reagents) == "table" and slot.reagents[1]
						local itemID = type(first) == "table" and PublicNumber(first.itemID)
						local qty = PublicNumber(slot.quantityRequired) or 1
						if itemID and itemID > 0 and qty > 0 then
							reagents[#reagents + 1] = {
								id = itemID,
								qty = qty,
								name = ItemNameByID(itemID),
							}
						end
					end
				end
			end
		end
	end
	if type(form) == "table" then
		resultID = resultID or ItemIDFromButton(form.OutputIcon)
	end
	if not resultID and recipeID and type(api) == "table" then
		local output = ApiCall(api.GetRecipeOutputItemData, recipeID)
		if type(output) == "table" then
			resultID = PublicNumber(output.itemID) or ItemIDFromLink(output.hyperlink)
		end
	end
	if (not reagents or #reagents == 0) and recipeID and Auctionworthy.AtlasReagents then
		reagents = Auctionworthy:AtlasReagents(recipeID)
	end
	if type(reagents) ~= "table" or #reagents == 0 then
		return recipeName, nil, recipeID, recipeName, resultID
	end
	local title = recipeName
	local prof = FrameTitle(ProfessionFrame())
	if PublicString(prof) and PublicString(recipeName) then
		title = prof .. ": " .. recipeName
	end
	return title, reagents, recipeID, recipeName, resultID
end

local function OnCraftPlusClick()
	local title, reagents = RecipeFromCraft()
	if type(reagents) ~= "table" or #reagents == 0 then
		Yell("No reagents on this recipe.")
		return
	end
	SendList(title, reagents)
end

local function Locked()
	if not InCombatLockdown then
		return false
	end
	local ok, locked = pcall(InCombatLockdown)
	if not ok or Secret(locked) or locked then
		return true
	end
	return false
end

-- Child of the crafting page so it shares that window's strata and stacking order.
local function MakeHost()
	if host then
		return host
	end
	local page = CraftPage()
	if not page or Locked() then
		return
	end
	host = CreateFrame("Frame", "AuctionworthyCraftUseHost", page)
	host:SetSize(24, 24)
	host:EnableMouse(false)
	host:Hide()
	return host
end

local function RaiseHost(page, createAll)
	if not host then
		return
	end
	local level = PublicNumber(Call(createAll, "GetFrameLevel")) or PublicNumber(Call(page, "GetFrameLevel")) or 1
	local formLevel = PublicNumber(Call(page.SchematicForm, "GetFrameLevel"))
	if formLevel and formLevel > level then
		level = formLevel
	end
	if host:GetFrameLevel() ~= level + 5 then
		host:SetFrameLevel(level + 5)
	end
end

local function SyncHost()
	if not host then
		return
	end
	local plusOn = craftButton and craftButton.IsShown and craftButton:IsShown()
	local textOn = useLabel and useLabel.IsShown and useLabel:IsShown()
	if plusOn or textOn then
		host:Show()
	else
		host:Hide()
	end
end

local function SetCraftShown(shown)
	if not craftButton or Locked() then
		return
	end
	if shown then
		craftButton:Show()
	else
		craftButton:Hide()
	end
	SyncHost()
end

local function SetUseShown(shown)
	if not useLabel or Locked() then
		return
	end
	if shown then
		useLabel:Show()
	else
		useLabel:SetText("")
		useLabel:Hide()
	end
	SyncHost()
end

local function RememberUse(title, recipeID)
	paintedTitle = title
	paintedRecipe = recipeID
	tabDirty = false
end

local function UseIsStale(title, recipeID)
	if tabDirty and (not recipeID or recipeID == paintedRecipe) then
		return true
	end
	if not paintedTitle or not title or title == paintedTitle then
		return false
	end
	return not recipeID or recipeID == paintedRecipe
end

local function SelectedRecipeID(page)
	if type(page) == "table" then
		local form = page.SchematicForm
		local info = type(form) == "table" and form.currentRecipeInfo
		if type(info) ~= "table" and type(form) == "table" and form.GetRecipeInfo then
			info = Call(form, "GetRecipeInfo")
		end
		if type(info) == "table" then
			local id = PublicNumber(info.recipeID) or PublicNumber(info.spellID)
			if id then
				return id
			end
		end
	end
	local api = C_TradeSkillUI
	if type(api) == "table" then
		return PublicNumber(ApiCall(api.GetSelectedRecipeID))
	end
end

local function CrateLineRank(name)
	local lower = strlower(name)
	if lower:find("ore", 1, true) then
		return 1
	end
	if lower:find("ingot", 1, true) then
		return 2
	end
	return 3
end

local function UniqueCrateNames(itemIDs)
	if not Auctionworthy.CrateNamesForItem or type(itemIDs) ~= "table" then
		return
	end
	local names = {}
	local seen = {}
	for i = 1, #itemIDs do
		local list = Auctionworthy:CrateNamesForItem(itemIDs[i])
		if type(list) == "table" then
			for j = 1, #list do
				local name = list[j]
				if PublicString(name) and not seen[name] then
					seen[name] = true
					names[#names + 1] = name
				end
			end
		end
	end
	if #names == 0 then
		return
	end
	table.sort(names, function(a, b)
		local ra, rb = CrateLineRank(a), CrateLineRank(b)
		if ra ~= rb then
			return ra < rb
		end
		return a < b
	end)
	return names
end

local function IsMiningWindow()
	local title = FrameTitle(ProfessionFrame())
	return PublicString(title) and strlower(title) == "mining"
end

local function MiningBarItemID(recipeName, reagents)
	if PublicString(recipeName) and Auctionworthy.MaterialItemID then
		local id = Auctionworthy:MaterialItemID(recipeName)
		if id then
			return id
		end
		local metal = recipeName:match("^[Ss]melt%s+(.+)$")
		if metal then
			id = Auctionworthy:MaterialItemID(metal .. " Bar")
			if id then
				return id
			end
		end
	end
	local oreID = type(reagents) == "table" and reagents[1] and tonumber(reagents[1].id)
	if oreID and Auctionworthy.AtlasMiningBarID then
		return Auctionworthy:AtlasMiningBarID(oreID)
	end
end

local function UseLines(recipeID, recipeName, reagents, resultID)
	if not Auctionworthy.WaylaidInfo or not Auctionworthy:WaylaidInfo() then
		return
	end
	local mining = IsMiningWindow()
	if mining and (not reagents or #reagents == 0) and recipeID and Auctionworthy.AtlasReagents then
		reagents = Auctionworthy:AtlasReagents(recipeID)
	end
	local itemID = PublicNumber(resultID)
		or (recipeID and Auctionworthy.RecipeResultItemID and Auctionworthy:RecipeResultItemID(recipeID))
	if not itemID and PublicString(recipeName) and Auctionworthy.MaterialItemID then
		itemID = Auctionworthy:MaterialItemID(recipeName)
	end
	if not itemID and mining then
		itemID = MiningBarItemID(recipeName, reagents)
	end
	local lines = {}
	local writs = (itemID and Auctionworthy.WritNamesForItem and Auctionworthy:WritNamesForItem(itemID))
		or (Auctionworthy.WritNamesForRecipeName and Auctionworthy:WritNamesForRecipeName(recipeName))
	if type(writs) == "table" then
		for i = 1, #writs do
			lines[#lines + 1] = "Writ: " .. writs[i]
		end
	end
	local crateIDs = {}
	if itemID then
		crateIDs[#crateIDs + 1] = itemID
	end
	if mining then
		local barID = MiningBarItemID(recipeName, reagents)
		if barID then
			crateIDs[#crateIDs + 1] = barID
		end
		if type(reagents) == "table" then
			for i = 1, #reagents do
				local id = reagents[i] and tonumber(reagents[i].id)
				if id and id > 0 then
					crateIDs[#crateIDs + 1] = id
				end
			end
		end
	end
	local crates = UniqueCrateNames(crateIDs)
	if type(crates) == "table" then
		for i = 1, #crates do
			lines[#lines + 1] = "Crate: " .. crates[i]
		end
	end
	if #lines == 0 then
		return
	end
	return table.concat(lines, "\n")
end

local function MakeCraftPlus()
	if craftButton then
		return
	end
	if not MakeHost() then
		return
	end
	local btn = CreateFrame("Button", "AuctionworthyCraftShopButton", host)
	btn:SetSize(24, 24)
	btn:SetPoint("CENTER")
	btn:SetNormalTexture("Interface\\Buttons\\UI-PlusButton-Up")
	btn:SetPushedTexture("Interface\\Buttons\\UI-PlusButton-Down")
	btn:SetHighlightTexture("Interface\\Buttons\\UI-PlusButton-Hilight")
	btn:SetScript("OnClick", OnCraftPlusClick)
	btn:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText("Auctionator shopping list")
		GameTooltip:AddLine("Adds this recipe's reagents (not vendor mats).", 1, 1, 1, true)
		GameTooltip:Show()
	end)
	btn:SetScript("OnLeave", function()
		GameTooltip:Hide()
	end)
	btn:Hide()
	craftButton = btn
end

local function MakeUseLabel()
	if useLabel then
		return
	end
	if not MakeHost() then
		return
	end
	local fs = host:CreateFontString("AuctionworthyCraftUseLabel", "OVERLAY", "GameFontHighlightSmall")
	fs:SetJustifyH("LEFT")
	fs:SetJustifyV("BOTTOM")
	fs:SetWordWrap(false)
	if fs.SetMaxLines then
		fs:SetMaxLines(8)
	end
	fs:SetTextColor(1, 0.82, 0)
	fs:Hide()
	useLabel = fs
end

local function LineWidth(fs, line)
	if type(fs) ~= "table" or not PublicString(line) then
		return 0
	end
	fs:SetWordWrap(false)
	if fs.SetMaxLines then
		fs:SetMaxLines(1)
	end
	fs:SetWidth(512)
	fs:SetText(line)
	if fs.GetUnboundedStringWidth then
		local w = fs:GetUnboundedStringWidth()
		if type(w) == "number" and w > 0 then
			return w
		end
	end
	local w = fs.GetStringWidth and fs:GetStringWidth()
	if type(w) == "number" and w > 0 then
		return w
	end
	return 0
end

local function PlaceUseLabel(page, createAll, recipeID, recipeName, reagents, resultID)
	MakeUseLabel()
	if not useLabel then
		return
	end
	recipeID = recipeID or SelectedRecipeID(page)
	local title = FrameTitle(ProfessionFrame())
	if UseIsStale(title, recipeID) then
		SetUseShown(false)
		return
	end
	local text = UseLines(recipeID, recipeName, reagents, resultID)
	if not PublicString(text) then
		SetUseShown(false)
		RememberUse(title, recipeID)
		return
	end
	useLabel:ClearAllPoints()
	if craftButton and craftButton.IsShown and craftButton:IsShown() then
		useLabel:SetPoint("BOTTOMLEFT", craftButton, "TOPLEFT", 0, 4)
	elseif host then
		useLabel:SetPoint("BOTTOMLEFT", host, "BOTTOMLEFT", 0, 0)
	else
		SetUseShown(false)
		return
	end
	local lines = 0
	local maxW = 0
	for line in text:gmatch("[^\n]+") do
		local w = LineWidth(useLabel, line)
		if w > maxW then
			maxW = w
		end
		lines = lines + 1
	end
	if lines < 1 then
		lines = 1
	end
	useLabel:SetWordWrap(false)
	useLabel:SetText(text)
	if useLabel.SetMaxLines then
		useLabel:SetMaxLines(lines)
	end
	if maxW > 0 then
		useLabel:SetWidth(maxW + 8)
	end
	local fontHeight
	if useLabel.GetFont then
		local _, size = useLabel:GetFont()
		fontHeight = tonumber(size)
	end
	local lineH = (useLabel.GetLineHeight and useLabel:GetLineHeight()) or ((fontHeight or 12) + 4)
	useLabel:SetHeight(lineH * lines + 6)
	RememberUse(title, recipeID)
	SetUseShown(true)
end

local function PlaceCraftPlus()
	if Locked() then
		return
	end
	MakeCraftPlus()
	local page = CraftPage()
	local createAll = CreateAllButton(page)
	if not page or not createAll or not host then
		SetCraftShown(false)
		SetUseShown(false)
		return
	end
	RaiseHost(page, createAll)
	local _, reagents, recipeID, recipeName, resultID = RecipeFromCraft()
	if type(reagents) == "table" and #reagents > 0 and craftButton then
		host:ClearAllPoints()
		host:SetPoint("BOTTOM", createAll, "TOP", -30, 15)
		SetCraftShown(true)
	else
		if host then
			host:ClearAllPoints()
			host:SetPoint("BOTTOMLEFT", createAll, "TOPLEFT", 0, 43)
		end
		SetCraftShown(false)
	end
	PlaceUseLabel(page, createAll, recipeID, recipeName, reagents, resultID)
end

local function WatchCraft()
	if Locked() then
		return
	end
	local f = _G.ProfessionsFrame
	if type(f) ~= "table" then
		return
	end
	local page = f.CraftingPage
	local list = page and page.RecipeList
	if type(list) == "table" and list.SelectRecipe and hooksecurefunc and not craftListHooked then
		craftListHooked = true
		hooksecurefunc(list, "SelectRecipe", PlaceCraftPlus)
	end
	local form = page and page.SchematicForm
	if type(form) == "table" and form.Init and hooksecurefunc and not craftFormHooked then
		craftFormHooked = true
		hooksecurefunc(form, "Init", PlaceCraftPlus)
	end
	MakeCraftPlus()
	PlaceCraftPlus()
end

local craftBoot = CreateFrame("Frame")
craftBoot:RegisterEvent("PLAYER_LOGIN")
craftBoot:RegisterEvent("TRADE_SKILL_SHOW")
craftBoot:RegisterEvent("TRADE_SKILL_CLOSE")
craftBoot:RegisterEvent("TRADE_SKILL_LIST_UPDATE")
craftBoot:RegisterEvent("TRADE_SKILL_DATA_SOURCE_CHANGED")
craftBoot:RegisterEvent("PLAYER_REGEN_ENABLED")
craftBoot:RegisterEvent("PLAYER_REGEN_DISABLED")
craftBoot:SetScript("OnEvent", function(_, event)
	if event == "PLAYER_REGEN_DISABLED" then
		-- Clear before lockdown so a frozen line cannot outlive its recipe.
		SetUseShown(false)
		return
	end
	if event == "TRADE_SKILL_CLOSE" then
		SetCraftShown(false)
		SetUseShown(false)
		RememberUse(nil, nil)
		return
	end
	if event == "TRADE_SKILL_DATA_SOURCE_CHANGED" then
		tabDirty = true
		SetUseShown(false)
	end
	WatchCraft()
	PlaceCraftPlus()
end)
craftBoot:SetScript("OnUpdate", function(_, elapsed)
	if Locked() then
		return
	end
	if not CraftPage() then
		useTick = 0
		SetCraftShown(false)
		SetUseShown(false)
		return
	end
	useTick = useTick + (elapsed or 0)
	if useTick < 0.25 then
		return
	end
	useTick = 0
	PlaceCraftPlus()
end)
WatchCraft()
