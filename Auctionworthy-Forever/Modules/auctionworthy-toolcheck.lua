-- Tool Check: profession tools for skills the player has.
-- Orange X, tooltip, vendor confirm, hide from Auctionator Selling.

local Secret, PublicString, PublicNumber = AuctionworthyStringCheck.Locals()

local SPELLS = {
	alchemy = 2259,
	blacksmithing = 2018,
	enchanting = 7411,
	engineering = 4036,
	mining = 2575,
	skinning = 8613,
}

local SKILLS = {
	alchemy = 171,
	blacksmithing = 164,
	enchanting = 333,
	engineering = 202,
	mining = 186,
	skinning = 393,
}

local TOOL_IDS = {
	[2901] = "mining",
	[6206] = "mining",
	[259229] = "mining",
	[5956] = "blacksmithing",
	[285279] = "blacksmithing",
	[285280] = "blacksmithing",
	[285281] = "blacksmithing",
	[7005] = "skinning",
	[269716] = "skinning",
	[6219] = "engineering",
	[10498] = "engineering",
	[260811] = { "engineering", "mining", "blacksmithing", "skinning" },
	[6218] = "enchanting",
	[6339] = "enchanting",
	[11130] = "enchanting",
	[11145] = "enchanting",
	[16207] = "enchanting",
	[9149] = "alchemy",
	[13503] = "alchemy",
}

local NAME_TOOLS = {
	{ "blacksmith hammer", "blacksmithing" },
	{ "skinning knife", "skinning" },
	{ "mining pick", "mining" },
	{ "spectral pickaxe", "mining" },
	{ "rock chipper", "mining" },
	{ "arclight spanner", "engineering" },
	{ "gyromatic", "engineering" },
	{ "gnomish army knife", { "engineering", "mining", "blacksmithing", "skinning" } },
	{ "philosopher's stone", "alchemy" },
	{ "alchemist's stone", "alchemy" },
	{ "runed copper rod", "enchanting" },
	{ "runed silver rod", "enchanting" },
	{ "runed golden rod", "enchanting" },
	{ "runed truesilver rod", "enchanting" },
	{ "runed arcanite rod", "enchanting" },
}

local owned = {}
local pendingBuyback
local wrappedAH
local vendorHooked

local function OptionOn()
	return Auctionworthy:GetOption("toolCheck") and true or false
end

local function ItemIDFromLink(link)
	if type(link) ~= "string" or Secret(link) then
		return
	end
	local id = tonumber(link:match("item:(%d+)"))
	if id and id > 0 then
		return id
	end
end

local function ItemName(link, itemID)
	if type(link) == "string" and not Secret(link) then
		if C_Item and C_Item.GetItemInfo then
			local ok, name = pcall(C_Item.GetItemInfo, link)
			name = ok and PublicString(name)
			if name then
				return name
			end
		end
	end
	itemID = tonumber(itemID)
	if itemID and C_Item and C_Item.GetItemNameByID then
		local ok, name = pcall(C_Item.GetItemNameByID, itemID)
		name = ok and PublicString(name)
		if name then
			return name
		end
	end
	if itemID and type(GetItemInfo) == "function" then
		local ok, name = pcall(GetItemInfo, itemID)
		name = ok and PublicString(name)
		if name then
			return name
		end
	end
end

local function HasSpell(spellID)
	if type(IsPlayerSpell) == "function" then
		local ok, known = pcall(IsPlayerSpell, spellID)
		if ok and not Secret(known) and known then
			return true
		end
	end
	if type(IsSpellKnown) == "function" then
		local ok, known = pcall(IsSpellKnown, spellID)
		if ok and not Secret(known) and known then
			return true
		end
	end
	return false
end

local function SkillLineFromProfession(index)
	if not index or type(GetProfessionInfo) ~= "function" then
		return nil, nil
	end
	local ok, name, _, _, _, _, _, skillLine = pcall(GetProfessionInfo, index)
	if not ok then
		return nil, nil
	end
	return PublicNumber(skillLine), PublicString(name)
end

local function RefreshOwned()
	wipe(owned)
	for key, spellID in pairs(SPELLS) do
		if HasSpell(spellID) then
			owned[key] = true
		end
	end
	if type(GetProfessions) == "function" then
		local ok, a, b, c, d, e = pcall(GetProfessions)
		if ok then
			local list = { a, b, c, d, e }
			for i = 1, #list do
				local skillLine, name = SkillLineFromProfession(list[i])
				local lower = name and strlower(name)
				for key, id in pairs(SKILLS) do
					if skillLine == id or (lower and lower == key) then
						owned[key] = true
					end
				end
			end
		end
	end
	if type(GetNumSkillLines) == "function" and type(GetSkillLineInfo) == "function" then
		local ok, n = pcall(GetNumSkillLines)
		n = ok and tonumber(n)
		if n then
			for i = 1, n do
				local sok, name, isHeader = pcall(GetSkillLineInfo, i)
				if sok and not isHeader then
					name = PublicString(name)
					if name then
						local lower = strlower(name)
						if SPELLS[lower] then
							owned[lower] = true
						end
					end
				end
			end
		end
	end
end

local function PlayerHas(prof)
	if type(prof) == "table" then
		for i = 1, #prof do
			if owned[prof[i]] then
				return true
			end
		end
		return false
	end
	return owned[prof] and true or false
end

local function ProfForName(name)
	if type(name) ~= "string" then
		return
	end
	local lower = strlower(name)
	for i = 1, #NAME_TOOLS do
		local row = NAME_TOOLS[i]
		if lower:find(row[1], 1, true) then
			return row[2]
		end
	end
end

local function ProfForItem(link, itemID)
	itemID = tonumber(itemID) or ItemIDFromLink(link)
	if itemID and TOOL_IDS[itemID] then
		return TOOL_IDS[itemID]
	end
	return ProfForName(ItemName(link, itemID))
end

function Auctionworthy:IsOwnedProfessionTool(link, itemID)
	if not OptionOn() then
		return false
	end
	local prof = ProfForItem(link, itemID)
	if not prof then
		return false
	end
	if not next(owned) then
		RefreshOwned()
	end
	return PlayerHas(prof) and true or false
end

function Auctionworthy:RefreshToolCheck()
	RefreshOwned()
	if Auctionworthy.RefreshBagTags then
		pcall(Auctionworthy.RefreshBagTags, Auctionworthy)
	end
	local cache = _G.AuctionatorBagCacheFrame
	if type(cache) == "table" and type(cache.DoBagRefresh) == "function" then
		pcall(cache.DoBagRefresh, cache)
	end
end

local function MerchantOpen()
	local frame = MerchantFrame
	if type(frame) ~= "table" or not frame.IsShown then
		return false
	end
	local ok, shown = pcall(frame.IsShown, frame)
	return ok and shown and true or false
end

local function ContainerLink(bag, slot)
	bag = tonumber(bag)
	slot = tonumber(slot)
	if not bag or not slot then
		return
	end
	if C_Container and C_Container.GetContainerItemLink then
		local ok, link = pcall(C_Container.GetContainerItemLink, bag, slot)
		if ok then
			return PublicString(link)
		end
	end
	if type(GetContainerItemLink) == "function" then
		local ok, link = pcall(GetContainerItemLink, bag, slot)
		if ok then
			return PublicString(link)
		end
	end
end

local vendorDialog

local function HideVendorDialog()
	pendingBuyback = nil
	if vendorDialog then
		vendorDialog:Hide()
	end
end

local function BuybackLink(index)
	index = tonumber(index)
	if not index or index < 1 then
		return
	end
	if C_MerchantFrame and C_MerchantFrame.GetBuybackItemLink then
		local ok, link = pcall(C_MerchantFrame.GetBuybackItemLink, index)
		if ok then
			link = PublicString(link)
			if link then
				return link
			end
		end
	end
	if type(GetBuybackItemLink) == "function" then
		local ok, link = pcall(GetBuybackItemLink, index)
		if ok then
			link = PublicString(link)
			if link then
				return link
			end
		end
	end
end

local function BuybackCount()
	if type(GetNumBuybackItems) ~= "function" then
		return
	end
	local ok, n = pcall(GetNumBuybackItems)
	if not ok then
		return
	end
	n = PublicNumber(n)
	if n and n > 0 then
		return n
	end
end

local function ConfirmBuyback()
	local index = pendingBuyback
	HideVendorDialog()
	index = tonumber(index)
	if not index or index < 1 or type(BuybackItem) ~= "function" then
		return
	end
	BuybackItem(index)
end

local function EnsureVendorDialog()
	if vendorDialog then
		return vendorDialog
	end
	local template = BackdropTemplateMixin and "BackdropTemplate" or nil
	local dlg = CreateFrame("Frame", "AuctionworthyToolVendorDialog", UIParent, template)
	dlg:SetSize(360, 110)
	dlg:SetPoint("CENTER")
	dlg:SetFrameStrata("DIALOG")
	dlg:SetToplevel(true)
	dlg:Hide()
	if dlg.SetBackdrop then
		dlg:SetBackdrop({
			bgFile = "Interface/Tooltips/UI-Tooltip-Background",
			edgeFile = "Interface/Tooltips/UI-Tooltip-Border",
			tile = true,
			tileSize = 16,
			edgeSize = 16,
			insets = { left = 4, right = 4, top = 4, bottom = 4 },
		})
		dlg:SetBackdropColor(0, 0, 0, 1)
		dlg:SetBackdropBorderColor(0.8, 0.8, 0.8, 1)
	end
	local text = dlg:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	text:SetPoint("TOP", 0, -22)
	text:SetWidth(320)
	text:SetJustifyH("CENTER")
	text:SetText("This is a tool required for your profession")
	local buy = CreateFrame("Button", nil, dlg, "UIPanelButtonTemplate")
	buy:SetSize(100, 22)
	buy:SetPoint("BOTTOMLEFT", 32, 16)
	buy:SetText("Buy back")
	buy:SetScript("OnClick", ConfirmBuyback)
	local keep = CreateFrame("Button", nil, dlg, "UIPanelButtonTemplate")
	keep:SetSize(88, 22)
	keep:SetPoint("BOTTOMRIGHT", -32, 16)
	keep:SetText("Keep")
	keep:SetScript("OnClick", HideVendorDialog)
	vendorDialog = dlg
	return dlg
end

local function ShowVendorConfirm()
	EnsureVendorDialog():Show()
end

local function AfterVendorUse()
	if not OptionOn() or not MerchantOpen() then
		return
	end
	local n = BuybackCount()
	if not n then
		return
	end
	local link = BuybackLink(n)
	if link and Auctionworthy:IsOwnedProfessionTool(link) then
		pendingBuyback = n
		ShowVendorConfirm()
		return
	end
	if type(GetBuybackItemInfo) ~= "function" then
		return
	end
	local ok, name = pcall(GetBuybackItemInfo, n)
	name = ok and PublicString(name)
	local prof = name and ProfForName(name)
	if prof and PlayerHas(prof) then
		pendingBuyback = n
		ShowVendorConfirm()
	end
end

local function HideOneCopy(item)
	local count = tonumber(item.itemCount) or 0
	local locations = item.locations
	local slots = type(locations) == "table" and #locations or 0
	if count <= 1 then
		return
	end
	item.itemCount = count - 1
	if slots > 1 then
		locations[slots] = nil
	end
	return item
end

local function FilterContents(result)
	if not OptionOn() or type(result) ~= "table" then
		return result
	end
	local out = {}
	for i = 1, #result do
		local item = result[i]
		if type(item) == "table" then
			local link = item.itemLink
			local id = item.itemID
			if not Auctionworthy:IsOwnedProfessionTool(link, id) then
				out[#out + 1] = item
			else
				local shown = HideOneCopy(item)
				if shown then
					out[#out + 1] = shown
				end
			end
		else
			out[#out + 1] = item
		end
	end
	return out
end

local function WrapGetAll(obj)
	if type(obj) ~= "table" or type(obj.GetAllContents) ~= "function" then
		return
	end
	if obj.AuctionworthyToolCheckWrapped then
		return
	end
	local orig = obj.GetAllContents
	obj.GetAllContents = function(self, ...)
		return FilterContents(orig(self, ...))
	end
	obj.AuctionworthyToolCheckWrapped = true
end

local function HookAuctionator()
	if wrappedAH then
		return
	end
	WrapGetAll(_G.AuctionatorBagCacheMixin)
	WrapGetAll(_G.AuctionatorBagCacheFrame)
	if type(_G.AuctionatorBagCacheMixin) == "table" or type(_G.AuctionatorBagCacheFrame) == "table" then
		wrappedAH = true
	end
end

local function HookVendor()
	if vendorHooked then
		return
	end
	if C_Container and type(C_Container.UseContainerItem) == "function" then
		hooksecurefunc(C_Container, "UseContainerItem", AfterVendorUse)
		vendorHooked = true
		return
	end
	if type(_G.UseContainerItem) == "function" then
		hooksecurefunc("UseContainerItem", AfterVendorUse)
		vendorHooked = true
	end
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:RegisterEvent("SKILL_LINES_CHANGED")
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("MERCHANT_CLOSED")
frame:SetScript("OnEvent", function(_, event, name)
	if event == "ADDON_LOADED" then
		if name == "Auctionator" then
			HookAuctionator()
		end
		return
	end
	if event == "MERCHANT_CLOSED" then
		HideVendorDialog()
		return
	end
	RefreshOwned()
	HookVendor()
	HookAuctionator()
end)
