-- Profession recipe list: green names for writ needs. Lookups only; no quest ping.

local _, PublicString, PublicNumber = AuctionworthyStringCheck.Locals()

local GREEN_R, GREEN_G, GREEN_B = 0, 1, 0
local listHooked
local boxHooked
local starHost
local stars = {}
local tickAt = 0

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
	return page
end

local function RecipeIDFromInfo(info)
	if type(info) ~= "table" then
		return
	end
	return PublicNumber(info.recipeID) or PublicNumber(info.spellID)
end

local function RecipeIDFromRow(row)
	if type(row) ~= "table" then
		return
	end
	local id = RecipeIDFromInfo(row.recipeInfo) or PublicNumber(row.recipeID) or PublicNumber(row.spellID)
	if id then
		return id
	end
	local node = Call(row, "GetElementData")
	if type(node) ~= "table" then
		return
	end
	local data = node
	if type(node.GetData) == "function" then
		data = Call(node, "GetData") or node
	end
	if type(data) ~= "table" then
		return
	end
	return RecipeIDFromInfo(data.recipeInfo) or RecipeIDFromInfo(data)
end

local function RecipeIDFromName(name)
	if not PublicString(name) then
		return
	end
	local api = C_TradeSkillUI
	if type(api) ~= "table" then
		return
	end
	local getter = api.GetFilteredRecipeIDs or api.GetAllRecipeIDs
	if type(getter) ~= "function" then
		return
	end
	local ok, ids = pcall(getter)
	if not ok or type(ids) ~= "table" then
		return
	end
	local want = strlower(name)
	for i = 1, #ids do
		local recipeID = tonumber(ids[i])
		if recipeID and type(api.GetRecipeInfo) == "function" then
			local infoOk, info = pcall(api.GetRecipeInfo, recipeID)
			local shown = infoOk and type(info) == "table" and PublicString(info.name)
			if shown and strlower(shown) == want then
				return recipeID
			end
		end
	end
end

local function RowLabel(row)
	if type(row) ~= "table" then
		return
	end
	for _, key in ipairs({ "Label", "Text", "text", "Name", "name" }) do
		local fs = row[key]
		if type(fs) == "table" and fs.GetTextColor and fs.SetTextColor then
			return fs
		end
	end
	local fs = Call(row, "GetFontString")
	if type(fs) == "table" and fs.GetTextColor and fs.SetTextColor then
		return fs
	end
	if type(row.GetRegions) == "function" then
		local ok, regions = pcall(function()
			return { row:GetRegions() }
		end)
		if ok and type(regions) == "table" then
			for i = 1, #regions do
				local rg = regions[i]
				if type(rg) == "table" and Call(rg, "GetObjectType") == "FontString" and rg.GetTextColor and rg.SetTextColor then
					if PublicString(Call(rg, "GetText")) then
						return rg
					end
				end
			end
		end
	end
	if row.GetTextColor and row.SetTextColor then
		return row
	end
end

local function MakeStarHost()
	if starHost then
		return starHost
	end
	starHost = CreateFrame("Frame", "AuctionworthyCraftUseStars", UIParent)
	starHost:SetAllPoints(UIParent)
	starHost:EnableMouse(false)
	if starHost.SetMouseMotionEnabled then
		starHost:SetMouseMotionEnabled(false)
	end
	if starHost.SetClipsChildren then
		starHost:SetClipsChildren(false)
	end
	starHost:SetFrameStrata("DIALOG")
	starHost:Hide()
	return starHost
end

local function RaiseStarHost()
	MakeStarHost()
	starHost:SetAllPoints(UIParent)
	if Auctionworthy.RaiseOverProfession then
		Auctionworthy:RaiseOverProfession(starHost)
	end
end

local function SetStarShown(star, shown)
	if not star then
		return
	end
	if shown then
		pcall(star.Show, star)
	else
		pcall(star.Hide, star)
	end
end

local function RowStar(row)
	local star = stars[row]
	if star then
		return star
	end
	MakeStarHost()
	local ok, fs = pcall(starHost.CreateFontString, starHost, nil, "OVERLAY", "GameFontHighlight")
	if not ok or type(fs) ~= "table" then
		return
	end
	fs:SetText("*")
	fs:SetTextColor(GREEN_R, GREEN_G, GREEN_B)
	fs:Hide()
	stars[row] = fs
	return fs
end

local function StripName(text)
	text = PublicString(text)
	if not text then
		return
	end
	text = text:gsub("|c%x%x%x%x%x%x%x%x", "")
	text = text:gsub("|r", "")
	text = text:gsub("|T.-|t", "")
	text = strtrim(text)
	if text == "" then
		return
	end
	return text
end

local function RowPlainName(row, fs)
	return StripName(Call(fs, "GetText")) or StripName(Call(row, "GetText"))
end

local function RowIsWrit(row, fs)
	if not Auctionworthy.WaylaidInfo or not Auctionworthy:WaylaidInfo() then
		return
	end
	local name = RowPlainName(row, fs)
	if Auctionworthy.WritNamesForRecipeName and Auctionworthy:WritNamesForRecipeName(name) then
		return true
	end
	local recipeID = RecipeIDFromRow(row) or RecipeIDFromName(name)
	local itemID = recipeID and Auctionworthy.RecipeResultItemID and Auctionworthy:RecipeResultItemID(recipeID)
	if not itemID and name and Auctionworthy.MaterialItemID then
		itemID = Auctionworthy:MaterialItemID(name)
	end
	local writs = itemID and Auctionworthy.WritNamesForItem and Auctionworthy:WritNamesForItem(itemID)
	return type(writs) == "table" and #writs > 0
end

local function PlaceStar(star, row, fs)
	star:ClearAllPoints()
	if fs and fs ~= row then
		star:SetPoint("LEFT", fs, "RIGHT", 1, 0)
		return
	end
	local nameFS = Call(row, "GetFontString")
	if type(nameFS) == "table" then
		star:SetPoint("LEFT", nameFS, "RIGHT", 1, 0)
		return
	end
	star:SetPoint("RIGHT", row, "RIGHT", -4, 0)
end

local function PaintLabel(row)
	local fs = RowLabel(row)
	local star = stars[row]
	if not RowIsWrit(row, fs) then
		SetStarShown(star, false)
		return
	end
	star = RowStar(row)
	if not star then
		return
	end
	PlaceStar(star, row, fs)
	SetStarShown(star, true)
end

local function ListRows(page)
	local list = page and page.RecipeList
	local box = list and list.ScrollBox
	local rows = {}
	if type(box) == "table" and type(box.ForEachFrame) == "function" then
		pcall(box.ForEachFrame, box, function(a, b)
			local row = type(a) == "table" and a or b
			if type(row) == "table" then
				rows[#rows + 1] = row
			end
		end)
	end
	if #rows > 0 then
		return rows, list, box
	end
	local holders = { box, box and box.ScrollTarget, list }
	for i = 1, #holders do
		local holder = holders[i]
		if type(holder) == "table" and type(holder.GetChildren) == "function" then
			local ok, kids = pcall(function()
				return { holder:GetChildren() }
			end)
			if ok and type(kids) == "table" then
				for k = 1, #kids do
					local row = kids[k]
					if type(row) == "table" then
						local isButton = Call(row, "IsObjectType", "Button")
						if isButton or row.Label or row.GetElementData or row.GetText then
							rows[#rows + 1] = row
						end
					end
				end
			end
		end
		if #rows > 0 then
			return rows, list, box
		end
	end
	return rows, list, box
end

local function HideAllStars()
	for _, star in pairs(stars) do
		SetStarShown(star, false)
	end
	if starHost then
		starHost:Hide()
	end
end

local function PaintList()
	local page = CraftPage()
	if not page then
		HideAllStars()
		return
	end
	RaiseStarHost()
	for _, star in pairs(stars) do
		SetStarShown(star, false)
	end
	starHost:Show()
	local rows = ListRows(page)
	for i = 1, #rows do
		PaintLabel(rows[i])
	end
end

local function WatchBox(box)
	if type(box) ~= "table" or boxHooked then
		return
	end
	boxHooked = true
	if hooksecurefunc and box.Update then
		hooksecurefunc(box, "Update", PaintList)
	end
	if hooksecurefunc and box.FullUpdate then
		hooksecurefunc(box, "FullUpdate", PaintList)
	end
	if box.RegisterCallback then
		local ev = ScrollBoxListMixin and ScrollBoxListMixin.Event and ScrollBoxListMixin.Event.OnAcquiredFrame
		pcall(box.RegisterCallback, box, ev or "OnAcquiredFrame", PaintList)
	end
end

local function WatchList()
	local page = CraftPage()
	if not page then
		return
	end
	local list = page.RecipeList
	if type(list) == "table" and list.SelectRecipe and hooksecurefunc and not listHooked then
		listHooked = true
		hooksecurefunc(list, "SelectRecipe", PaintList)
	end
	WatchBox(list and list.ScrollBox)
	PaintList()
end

local boot = CreateFrame("Frame")
boot:RegisterEvent("PLAYER_LOGIN")
boot:RegisterEvent("TRADE_SKILL_SHOW")
boot:RegisterEvent("TRADE_SKILL_CLOSE")
boot:RegisterEvent("TRADE_SKILL_LIST_UPDATE")
boot:RegisterEvent("TRADE_SKILL_DATA_SOURCE_CHANGED")
boot:SetScript("OnEvent", function(_, event)
	if event == "TRADE_SKILL_CLOSE" then
		HideAllStars()
		return
	end
	WatchList()
end)
boot:SetScript("OnUpdate", function(self, elapsed)
	if not CraftPage() then
		tickAt = 0
		HideAllStars()
		return
	end
	tickAt = tickAt + (elapsed or 0)
	if tickAt < 0.25 then
		return
	end
	tickAt = 0
	PaintList()
end)
WatchList()
