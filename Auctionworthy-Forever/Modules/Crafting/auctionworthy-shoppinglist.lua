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

local craftButton
local craftWatched
local craftPageHooked
local craftListHooked
local craftFormHooked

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

local function Locked()
	if not InCombatLockdown then
		return false
	end
	local ok, locked = pcall(InCombatLockdown)
	return ok and locked and true or false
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
	local recipeID, recipeName
	if type(form) == "table" and form.GetRecipeInfo then
		local info = Call(form, "GetRecipeInfo")
		if type(info) == "table" then
			recipeID = PublicNumber(info.recipeID) or PublicNumber(info.spellID)
			recipeName = PublicString(info.name)
		end
	end
	local api = C_TradeSkillUI
	if not recipeID and type(api) == "table" then
		recipeID = PublicNumber(ApiCall(api.GetSelectedRecipeID))
	end
	if not recipeName and recipeID and type(api) == "table" then
		local info = ApiCall(api.GetRecipeInfo, recipeID)
		if type(info) == "table" then
			recipeName = PublicString(info.name)
			if not recipeID then
				recipeID = PublicNumber(info.recipeID)
			end
		end
	end
	local reagents
	if recipeID and type(api) == "table" then
		local schematic = ApiCall(api.GetRecipeSchematic, recipeID, false)
		local slots = type(schematic) == "table" and schematic.reagentSlotSchematics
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
	if (not reagents or #reagents == 0) and recipeID and Auctionworthy.AtlasReagents then
		reagents = Auctionworthy:AtlasReagents(recipeID)
	end
	if type(reagents) ~= "table" or #reagents == 0 then
		return recipeName, nil
	end
	local title = recipeName
	local prof = FrameTitle(ProfessionFrame())
	if PublicString(prof) and PublicString(recipeName) then
		title = prof .. ": " .. recipeName
	end
	return title, reagents
end

local function OnCraftPlusClick()
	local title, reagents = RecipeFromCraft()
	if type(reagents) ~= "table" or #reagents == 0 then
		Yell("No reagents on this recipe.")
		return
	end
	SendList(title, reagents)
end

local function SetCraftShown(shown)
	if not craftButton then
		return
	end
	if Locked() then
		return
	end
	if shown then
		craftButton:Show()
	else
		craftButton:Hide()
	end
end

local function MakeCraftPlus()
	if craftButton then
		return
	end
	local page = CraftPage()
	if not page then
		return
	end
	local btn = CreateFrame("Button", "AuctionworthyCraftShopButton", page)
	btn:SetSize(24, 24)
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

local function PlaceCraftPlus()
	if Locked() then
		return
	end
	MakeCraftPlus()
	if not craftButton then
		return
	end
	local page = CraftPage()
	local createAll = CreateAllButton(page)
	if not page or not createAll then
		SetCraftShown(false)
		return
	end
	local _, reagents = RecipeFromCraft()
	if type(reagents) ~= "table" or #reagents == 0 then
		SetCraftShown(false)
		return
	end
	craftButton:ClearAllPoints()
	craftButton:SetPoint("BOTTOM", createAll, "TOP", -30, 15)
	local level = Call(createAll, "GetFrameLevel") or Call(page, "GetFrameLevel") or 1
	craftButton:SetFrameLevel(level + 5)
	SetCraftShown(true)
end

local function WatchCraft()
	local f = _G.ProfessionsFrame
	if type(f) ~= "table" then
		return
	end
	if not craftWatched then
		craftWatched = true
		if f.HookScript then
			f:HookScript("OnShow", function()
				MakeCraftPlus()
				PlaceCraftPlus()
			end)
			f:HookScript("OnHide", function()
				SetCraftShown(false)
			end)
		end
	end
	local page = f.CraftingPage
	if type(page) == "table" and page.HookScript and not craftPageHooked then
		craftPageHooked = true
		page:HookScript("OnShow", function()
			MakeCraftPlus()
			PlaceCraftPlus()
		end)
		page:HookScript("OnHide", function()
			SetCraftShown(false)
		end)
	end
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
craftBoot:SetScript("OnEvent", function(_, event)
	if event == "TRADE_SKILL_CLOSE" then
		SetCraftShown(false)
		return
	end
	WatchCraft()
	PlaceCraftPlus()
end)
WatchCraft()
