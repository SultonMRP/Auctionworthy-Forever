-- Recipe tooltip: Material (AH), Material (Vendor), Result (crafted item).

local Secret = AuctionworthyStringCheck.Locals()

local PHRASE = { 0.4, 0.9, 0.85 }
local MAGENTA = { 1, 0, 1 }

local function VendorUnit(itemID)
	local price = Auctionworthy.VendorBuyPriceByItemID and Auctionworthy:VendorBuyPriceByItemID(itemID)
	price = tonumber(price)
	if not price or price <= 0 then
		return
	end
	local pack = 1
	if Auctionworthy.VendorPackSizeByItemID then
		pack = tonumber(Auctionworthy:VendorPackSizeByItemID(itemID)) or 1
	end
	if pack < 1 then
		pack = 1
	end
	return price / pack
end

local function AuctionUnit(itemID)
	if not Auctionworthy.GetAuctionPriceByItemID then
		return
	end
	local unit = Auctionworthy:GetAuctionPriceByItemID(itemID)
	unit = tonumber(unit)
	if unit and unit > 0 then
		return unit
	end
end

local function TipPhrase(tooltip, text)
	Auctionworthy:TipLine(tooltip, text, PHRASE[1], PHRASE[2], PHRASE[3])
end

local function TipMissing(tooltip, text)
	if Auctionworthy.ShowNoAuctionData and Auctionworthy:ShowNoAuctionData() then
		Auctionworthy:TipLine(tooltip, text, MAGENTA[1], MAGENTA[2], MAGENTA[3])
	end
end

local function ShiftDown()
	if type(IsShiftKeyDown) ~= "function" then
		return false
	end
	local ok, down = pcall(IsShiftKeyDown)
	if not ok or Auctionworthy:Secret(down) then
		return false
	end
	return down and true or false
end

local lastFill = {}
local FILL_METHODS = {
	"SetHyperlink",
	"SetItemByID",
	"SetItem",
	"SetSpellByID",
	"SetSpell",
	"SetAction",
	"SetBagItem",
	"SetInventoryItem",
	"SetMerchantItem",
	"SetBuybackItem",
	"SetInboxItem",
	"SetSendMailItem",
	"SetLootItem",
	"SetLootRollItem",
	"SetQuestItem",
	"SetQuestLogItem",
	"SetTradePlayerItem",
	"SetTradeTargetItem",
	"SetGuildBankItem",
	"SetTradeSkillItem",
	"SetCraftItem",
	"SetAuctionItem",
}

local function RememberFill(self, method, ...)
	if self ~= GameTooltip and self ~= ItemRefTooltip then
		return
	end
	local n = select("#", ...)
	local args = { n = n }
	for i = 1, n do
		args[i] = select(i, ...)
	end
	lastFill[self] = { method = method, args = args }
end

local function HookFillMethods(tip)
	if type(tip) ~= "table" or tip.AuctionworthyRecipeFillHook then
		return
	end
	if not hooksecurefunc then
		return
	end
	tip.AuctionworthyRecipeFillHook = true
	for i = 1, #FILL_METHODS do
		local method = FILL_METHODS[i]
		if type(tip[method]) == "function" then
			hooksecurefunc(tip, method, function(self, ...)
				RememberFill(self, method, ...)
			end)
		end
	end
	if tip.HookScript then
		tip:HookScript("OnHide", function(self)
			lastFill[self] = nil
		end)
	end
end

local function TipShown(tip)
	if type(tip) ~= "table" or not tip.IsShown then
		return false
	end
	if tip.IsForbidden then
		local okForbid, forbidden = pcall(tip.IsForbidden, tip)
		if okForbid and forbidden and not Auctionworthy:Secret(forbidden) then
			return false
		end
	end
	local ok, shown = pcall(tip.IsShown, tip)
	return ok and not Auctionworthy:Secret(shown) and shown and true or false
end

local function ReplayFill(tip)
	local fill = lastFill[tip]
	if type(fill) ~= "table" then
		return false
	end
	local method = fill.method
	local args = fill.args
	if not TipShown(tip) or type(method) ~= "string" or type(tip[method]) ~= "function" or type(args) ~= "table" then
		return false
	end
	local ok = pcall(tip[method], tip, unpack(args, 1, args.n or #args))
	return ok and true or false
end

local function RefreshTooltip(tip)
	if not TipShown(tip) or not tip.GetPrimaryTooltipData or not tip.ProcessInfo then
		return
	end
	local ok, data = pcall(tip.GetPrimaryTooltipData, tip)
	if not ok or type(data) ~= "table" or Auctionworthy:Secret(data) then
		return
	end
	pcall(tip.ProcessInfo, tip, data)
end

local function TipFirstLine(tip)
	local name = tip.GetName and tip:GetName()
	if type(name) ~= "string" or Auctionworthy:Secret(name) then
		return
	end
	local fs = _G[name .. "TextLeft1"]
	local text = fs and fs.GetText and fs:GetText()
	if type(text) ~= "string" or Auctionworthy:Secret(text) or text == "" then
		return
	end
	return text
end

local function TipHasItem(tip)
	if tip.GetItem then
		local ok, _, link = pcall(tip.GetItem, tip)
		if ok and type(link) == "string" and not Auctionworthy:Secret(link) and link ~= "" then
			return true
		end
	end
	if tip.GetPrimaryTooltipData and Enum and Enum.TooltipDataType and Enum.TooltipDataType.Item then
		local ok, data = pcall(tip.GetPrimaryTooltipData, tip)
		if ok and type(data) == "table" and not Auctionworthy:Secret(data) and data.type == Enum.TooltipDataType.Item then
			return true
		end
	end
	return false
end

local function TipIsRecipe(tip)
	local title = TipFirstLine(tip)
	if type(title) ~= "string" then
		return false
	end
	if Auctionworthy.IsRecipeItemTitle and Auctionworthy:IsRecipeItemTitle(title) then
		return true
	end
	if Auctionworthy.IsProfessionRecipeTitle and Auctionworthy:IsProfessionRecipeTitle(title) then
		return true
	end
	return false
end

-- Action-bar spells have no item/recipe lines. Rebuilding those on Shift flashes the tip.
local function TooltipNeedsShiftRefresh(tip)
	if not TipShown(tip) then
		return false
	end
	if TipHasItem(tip) then
		return true
	end
	return TipIsRecipe(tip)
end

local function RefreshIfNeeded(tip)
	if not TooltipNeedsShiftRefresh(tip) then
		return
	end
	if not ReplayFill(tip) then
		RefreshTooltip(tip)
	end
end

function Auctionworthy:PhraseRecipeTooltip(tooltip, reagents, resultLink)
	if not tooltip or type(reagents) ~= "table" or #reagents == 0 then
		return
	end
	local ah = 0
	local vendor = 0
	local ahCount = 0
	local vendorCount = 0
	local ahMissing
	for _, row in ipairs(reagents) do
		local id = tonumber(row.id)
		local qty = tonumber(row.qty) or 1
		if qty < 1 then
			qty = 1
		end
		if id and id > 0 then
			local vendorUnit = VendorUnit(id)
			if vendorUnit then
				vendor = vendor + vendorUnit * qty
				vendorCount = vendorCount + 1
			else
				ahCount = ahCount + 1
				local auctionUnit = AuctionUnit(id)
				if auctionUnit then
					ah = ah + auctionUnit * qty
				else
					ahMissing = true
				end
			end
		else
			ahCount = ahCount + 1
			ahMissing = true
		end
	end
	if ShiftDown() then
		if ahCount > 0 then
			if ahMissing then
				TipMissing(tooltip, "Material (AH): No Auction Data")
			else
				TipPhrase(tooltip, "Material (AH): " .. Auctionworthy:FormatGold(ah))
			end
		end
		if vendorCount > 0 then
			TipPhrase(tooltip, "Material (Vendor): " .. Auctionworthy:FormatGold(vendor))
		end
	end
	if type(resultLink) == "string" and not Secret(resultLink) and resultLink ~= "" and Auctionworthy.ItemResultLine then
		local line, waiting = Auctionworthy:ItemResultLine(resultLink)
		if not waiting and type(line) == "string" and line ~= "" then
			TipPhrase(tooltip, line)
		end
	end
end

function Auctionworthy:RecipeQueryLines(spellID, qty)
	spellID = tonumber(spellID)
	qty = tonumber(qty) or 1
	if not spellID or spellID < 1 then
		return
	end
	if qty < 1 then
		qty = 1
	end
	if qty > 1000 then
		qty = 1000
	end
	local reagents = Auctionworthy.AtlasReagents and Auctionworthy:AtlasReagents(spellID)
	if type(reagents) ~= "table" or #reagents == 0 then
		return "Material: No recipe data", "AH it: No Auction Data"
	end
	local ah, vendor, ahCount, vendorCount = 0, 0, 0, 0
	local ahMissing
	for i = 1, #reagents do
		local row = reagents[i]
		local id = tonumber(row.id)
		local n = (tonumber(row.qty) or 1) * qty
		if n < 1 then
			n = 1
		end
		if id and id > 0 then
			local vendorUnit = VendorUnit(id)
			if vendorUnit then
				vendor = vendor + vendorUnit * n
				vendorCount = vendorCount + 1
			else
				ahCount = ahCount + 1
				local auctionUnit = AuctionUnit(id)
				if auctionUnit then
					ah = ah + auctionUnit * n
				else
					ahMissing = true
				end
			end
		else
			ahCount = ahCount + 1
			ahMissing = true
		end
	end
	local parts = {}
	local money = Auctionworthy.FormatChatMoney
	if ahCount > 0 then
		if ahMissing or not money then
			parts[#parts + 1] = "Material (AH): No Auction Data"
		else
			parts[#parts + 1] = "Material (AH): " .. money(Auctionworthy, ah)
		end
	end
	if vendorCount > 0 and money then
		parts[#parts + 1] = "Material (Vendor): " .. money(Auctionworthy, vendor)
	end
	local matLine = table.concat(parts, " · ")
	if matLine == "" then
		matLine = "Material: No Auction Data"
	end
	local atlas = Auctionworthy.AtlasRecipe and Auctionworthy:AtlasRecipe(spellID)
	local resultID = type(atlas) == "table" and tonumber(atlas[1])
	if not resultID or resultID < 1 then
		return matLine
	end
	local resultLink = Auctionworthy.ItemLink and Auctionworthy:ItemLink(resultID)
	if Auctionworthy.ItemBindBlocksAuction and Auctionworthy:ItemBindBlocksAuction(resultLink) then
		return matLine
	end
	local profitLine
	if Auctionworthy.ItemSellLine and type(resultLink) == "string" then
		local line, waiting = Auctionworthy:ItemSellLine(resultLink, qty)
		if not waiting and type(line) == "string" and line ~= "" then
			if line:find("Can not be posted", 1, true) then
				return matLine
			end
			profitLine = line
		end
	end
	if not profitLine then
		local post = resultID and resultID > 0 and Auctionworthy.PostingPriceByItemID and Auctionworthy:PostingPriceByItemID(resultID)
		post = tonumber(post)
		if post and post > 0 and money then
			profitLine = "AH it: " .. money(Auctionworthy, post * qty)
		else
			profitLine = "AH it: No Auction Data"
		end
	end
	return matLine, profitLine
end

local lastShift
local refreshing
local watch = CreateFrame("Frame")
watch:RegisterEvent("MODIFIER_STATE_CHANGED")
watch:RegisterEvent("PLAYER_LOGIN")
watch:SetScript("OnEvent", function(_, event, key)
	if event == "PLAYER_LOGIN" then
		HookFillMethods(GameTooltip)
		HookFillMethods(ItemRefTooltip)
		return
	end
	if type(key) == "string" and Auctionworthy:Secret(key) then
		return
	end
	if type(key) == "string" and not strfind(strupper(key), "SHIFT", 1, true) then
		return
	end
	local down = ShiftDown()
	if down == lastShift then
		return
	end
	lastShift = down
	if refreshing then
		return
	end
	refreshing = true
	RefreshIfNeeded(GameTooltip)
	RefreshIfNeeded(ItemRefTooltip)
	refreshing = nil
end)
HookFillMethods(GameTooltip)
HookFillMethods(ItemRefTooltip)
