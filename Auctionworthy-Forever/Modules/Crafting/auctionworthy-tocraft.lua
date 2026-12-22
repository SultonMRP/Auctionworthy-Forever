-- Chat recipe tooltips: reagent parse -> recipephraser.

local Secret, PublicString, PublicNumber = AuctionworthyStringCheck.Locals()

local PROFESSION_TITLES = {
	["alchemy:"] = true,
	["blacksmithing:"] = true,
	["cooking:"] = true,
	["enchanting:"] = true,
	["engineering:"] = true,
	["first aid:"] = true,
	["leatherworking:"] = true,
	["mining:"] = true,
	["poisons:"] = true,
	["tailoring:"] = true,
}

function Auctionworthy:IsProfessionRecipeTitle(plain)
	if type(plain) ~= "string" or plain == "" then
		return
	end
	local t = strlower(plain)
	local colon = t:find(":", 1, true)
	if not colon then
		return
	end
	return PROFESSION_TITLES[t:sub(1, colon)] and true or false
end

function Auctionworthy:IsProfessionWindowTitle(plain)
	if type(plain) ~= "string" or plain == "" then
		return
	end
	local t = strlower(strtrim(plain))
	if t == "" then
		return
	end
	return PROFESSION_TITLES[t .. ":"] and true or false
end

local STRATA_RANK = {
	BACKGROUND = 1,
	LOW = 2,
	MEDIUM = 3,
	HIGH = 4,
	DIALOG = 5,
	FULLSCREEN = 6,
	FULLSCREEN_DIALOG = 7,
	TOOLTIP = 8,
}

local STRATA_ABOVE = {
	"LOW",
	"MEDIUM",
	"HIGH",
	"DIALOG",
	"FULLSCREEN",
	"FULLSCREEN_DIALOG",
	"FULLSCREEN_DIALOG",
	"FULLSCREEN_DIALOG",
}

function Auctionworthy:RaiseOverProfession(frame)
	if type(frame) ~= "table" or not frame.SetFrameStrata then
		return
	end
	local pf = _G.ProfessionsFrame
	local strata = "MEDIUM"
	local level = 1
	if type(pf) == "table" then
		if type(pf.GetFrameStrata) == "function" then
			local ok, value = pcall(pf.GetFrameStrata, pf)
			value = ok and PublicString(value)
			if value then
				strata = value
			end
		end
		if type(pf.GetFrameLevel) == "function" then
			local ok, value = pcall(pf.GetFrameLevel, pf)
			value = ok and PublicNumber(value)
			if value then
				level = value
			end
		end
	end
	local rank = STRATA_RANK[strupper(strata)] or 3
	pcall(frame.SetFrameStrata, frame, STRATA_ABOVE[rank] or "DIALOG")
	pcall(frame.SetFrameLevel, frame, level + 50)
end

local function Strip(text)
	if type(text) ~= "string" then
		return ""
	end
	text = text:gsub("|c%x%x%x%x%x%x%x%x", "")
	text = text:gsub("|r", "")
	text = text:gsub("|H.-|h%[(.-)%]|h", "%1")
	text = text:gsub("|H.-|h(.-)|h", "%1")
	text = text:gsub("|T.-|t", "")
	text = text:gsub("|n", " ")
	text = text:gsub("%s+", " ")
	return strtrim(text)
end

local function LeftLines(tooltip)
	local texts = {}
	if not tooltip or (tooltip.IsForbidden and tooltip:IsForbidden()) then
		return texts
	end
	local name = tooltip.GetName and tooltip:GetName()
	if not name then
		return texts
	end
	local n = tooltip.NumLines and tooltip:NumLines() or 0
	for i = 1, n do
		local fs = _G[name .. "TextLeft" .. i]
		local text = fs and fs.GetText and fs:GetText()
		if type(text) == "string" and not Secret(text) and text ~= "" then
			texts[#texts + 1] = Strip(text)
		end
	end
	return texts
end

local function IsStopLine(plain)
	local lower = strlower(plain)
	if lower:find("^permanently") or lower:find("^requires ") then
		return true
	end
	if lower:find("^creates") or lower:find("^use:") then
		return true
	end
	if lower:find("charges") then
		return true
	end
	if lower:find("^spellid") or lower:find("^iconid") then
		return true
	end
	if lower:find("^no auction") or lower:find("^undercut") then
		return true
	end
	if lower:find("^auction ") or lower:find("^sell price") or lower:find("^deposit") then
		return true
	end
	if lower:find("^total cost") or lower:find("^itemid") then
		return true
	end
	if lower:find("^material %(") or lower:find("^result:") or lower:find("^%-= recipe") or lower:find("^shift: material") then
		return true
	end
	if lower:find("^tools:") then
		return true
	end
	return false
end

local function IsReagentWrap(plain)
	if IsStopLine(plain) or plain:find("%.") then
		return false
	end
	return plain:find(",") or plain:find("%(%d+%)") and true or false
end

local function CutFlavor(blob)
	if type(blob) ~= "string" then
		return ""
	end
	blob = blob:gsub("%s+[Cc]reates%s+.*$", "")
	blob = blob:gsub("%s+[Uu]se:%s*.*$", "")
	blob = blob:gsub("%s+[Pp]ermanently%s+.*$", "")
	return strtrim(blob:gsub(",%s*$", ""))
end

local RECIPE_ITEM_PREFIXES = {
	"pattern: ", "plans: ", "schematic: ", "recipe: ",
	"formula: ", "manual: ", "design: ", "technique: ",
}

function Auctionworthy:IsRecipeItemTitle(plain)
	if type(plain) ~= "string" then
		return false
	end
	local lower = strlower(plain)
	for i = 1, #RECIPE_ITEM_PREFIXES do
		local prefix = RECIPE_ITEM_PREFIXES[i]
		if lower:sub(1, #prefix) == prefix then
			return true
		end
	end
	return false
end

local function ReagentBlob(lines)
	local parts = {}
	local capture = false
	for _, plain in ipairs(lines) do
		local lower = strlower(plain)
		if not capture then
			if lower:find("^reagents:") then
				capture = true
				parts[#parts + 1] = strtrim(plain:sub(10))
			end
		else
			if not IsReagentWrap(plain) then
				break
			end
			parts[#parts + 1] = plain
		end
	end
	local blob = CutFlavor(strtrim(table.concat(parts, " ")))
	if blob ~= "" then
		return blob
	end
	for _, plain in ipairs(lines) do
		if IsReagentWrap(plain) then
			return CutFlavor(plain)
		end
	end
	return ""
end

local function ParseReagents(blob)
	local rows = {}
	blob = CutFlavor(blob)
	if type(blob) ~= "string" or blob == "" then
		return rows
	end
	for chunk in blob:gmatch("[^,]+") do
		chunk = strtrim(chunk)
		if chunk ~= "" then
			local name, qty = chunk:match("^(.-)%s*%((%d+)%)%s*$")
			if name then
				rows[#rows + 1] = { name = strtrim(name), qty = tonumber(qty) or 1 }
			else
				rows[#rows + 1] = { name = chunk, qty = 1 }
			end
		end
	end
	return rows
end

local function HasRecipePhrase(lines)
	for _, plain in ipairs(lines) do
		local lower = strlower(plain)
		if lower:find("^material %(ah%):") or lower:find("^material %(vendor%):") or lower:find("^result:") or lower:find("^result %(") or lower:find("^total cost:") or lower:find("^shift: material") then
			return true
		end
	end
	return false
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

local function PositiveItemID(id)
	id = tonumber(id)
	if id and id > 0 then
		return id
	end
end

function Auctionworthy:RecipeResultItemID(recipeID)
	recipeID = tonumber(recipeID)
	if not recipeID or recipeID < 1 then
		return
	end
	local api = C_TradeSkillUI
	if type(api) == "table" then
		if type(api.GetRecipeInfo) == "function" then
			local ok, info = pcall(api.GetRecipeInfo, recipeID)
			if ok and type(info) == "table" then
				local id = PositiveItemID(info.itemID) or PositiveItemID(info.craftedItemID)
					or PositiveItemID(info.resultItemID) or PositiveItemID(info.outputItemID)
					or ItemIDFromLink(info.hyperlink)
				if id then
					return id
				end
			end
		end
		if type(api.GetRecipeSchematic) == "function" then
			local ok, schematic = pcall(api.GetRecipeSchematic, recipeID, false)
			if ok and type(schematic) == "table" then
				local id = PositiveItemID(schematic.outputItemID) or PositiveItemID(schematic.itemID)
					or ItemIDFromLink(schematic.outputItemLink) or ItemIDFromLink(schematic.hyperlink)
				if id then
					return id
				end
			end
		end
		if type(api.GetRecipeItemLink) == "function" then
			local ok, link = pcall(api.GetRecipeItemLink, recipeID)
			if ok then
				local id = ItemIDFromLink(link)
				if id then
					return id
				end
			end
		end
	end
	if Auctionworthy.AtlasRecipe then
		local row = Auctionworthy:AtlasRecipe(recipeID)
		return PositiveItemID(type(row) == "table" and row[1])
	end
end

local function RecipeResultLink(tooltip, spellID)
	if tooltip and tooltip.GetPrimaryTooltipData then
		local ok, data = pcall(tooltip.GetPrimaryTooltipData, tooltip)
		if ok and type(data) == "table" and not Secret(data) then
			local embedded = data.hyperlink
			if type(embedded) == "string" and not Secret(embedded) then
				local embeddedID = ItemIDFromLink(embedded)
				local recipeID = not Secret(data.id) and tonumber(data.id) or nil
				if embeddedID and recipeID and embeddedID ~= recipeID then
					return embedded
				end
				if embeddedID and (not recipeID or recipeID < 1) then
					return embedded
				end
			end
		end
	end
	if spellID and Auctionworthy.AtlasRecipe then
		local row = Auctionworthy:AtlasRecipe(spellID)
		local resultID = type(row) == "table" and tonumber(row[1])
		if resultID and resultID > 0 and Auctionworthy.ItemLink then
			return Auctionworthy:ItemLink(resultID)
		end
	end
end

function Auctionworthy:TooltipSpellID(tooltip)
	if not tooltip or (tooltip.IsForbidden and tooltip:IsForbidden()) then
		return
	end
	if tooltip.GetSpell then
		local ok, name, rank, id = pcall(tooltip.GetSpell, tooltip)
		if ok then
			if not Secret(id) then
				id = tonumber(id)
			else
				id = nil
			end
			if (not id or id < 1) and not Secret(rank) then
				id = tonumber(rank)
			end
			if id and id > 0 then
				return id
			end
		end
	end
	if tooltip.GetPrimaryTooltipData then
		local dataOk, data = pcall(tooltip.GetPrimaryTooltipData, tooltip)
		if dataOk and type(data) == "table" and not Secret(data) and type(data.lines) == "table" then
			for _, line in pairs(data.lines) do
				if type(line) == "table" and not Secret(line) and not Secret(line.spellID) then
					local sid = tonumber(line.spellID)
					if sid and sid > 0 then
						return sid
					end
				end
			end
		end
	end
	local tipName = tooltip.GetName and tooltip:GetName()
	if not tipName then
		return
	end
	local n = tooltip.NumLines and tooltip:NumLines() or 0
	for i = 1, n do
		local fs = _G[tipName .. "TextLeft" .. i]
		local text = fs and fs.GetText and fs:GetText()
		if type(text) == "string" and not Secret(text) and text ~= "" then
			local sid = text:match("[Ss]pell[Ii][Dd]:?%s*(%d+)")
			sid = tonumber(sid)
			if sid and sid > 0 then
				return sid
			end
		end
	end
end

function Auctionworthy:RecipeReagentsFromTooltip(tooltip, titlePrefix)
	if not tooltip or (tooltip.IsForbidden and tooltip:IsForbidden()) then
		return
	end
	local lines = LeftLines(tooltip)
	local title = lines[1]
	if type(title) ~= "string" then
		return
	end
	local lower = strlower(title)
	if type(titlePrefix) == "string" and titlePrefix ~= "" then
		if not lower:find("^" .. strlower(titlePrefix) .. ":") then
			return
		end
	elseif not Auctionworthy:IsProfessionRecipeTitle(title) and not Auctionworthy:IsRecipeItemTitle(title) then
		return
	end
	local reagents = ParseReagents(ReagentBlob(lines))
	local spellID = Auctionworthy:TooltipSpellID(tooltip)
	local atlas = spellID and Auctionworthy.AtlasReagents and Auctionworthy:AtlasReagents(spellID)
	if #reagents == 0 then
		if not atlas then
			return title, nil, spellID
		end
		reagents = atlas
	elseif atlas and #atlas == #reagents then
		for i, row in ipairs(reagents) do
			if not row.id and atlas[i] and atlas[i].id then
				row.id = atlas[i].id
			end
			if row.name and row.id and Auctionworthy.RememberMaterial then
				Auctionworthy:RememberMaterial(row.name, row.id)
			end
		end
	end
	for _, row in ipairs(reagents) do
		if not row.id and row.name and Auctionworthy.MaterialItemID then
			row.id = Auctionworthy:MaterialItemID(row.name)
		end
	end
	if type(reagents) ~= "table" or #reagents == 0 then
		return title, nil, spellID
	end
	return title, reagents, spellID
end

function Auctionworthy:UpdateProfessionRecipeTooltip(tooltip, titlePrefix)
	if not tooltip or (tooltip.IsForbidden and tooltip:IsForbidden()) then
		return
	end
	if Auctionworthy.SkipTooltip and Auctionworthy:SkipTooltip() then
		return
	end
	if Auctionworthy.GetOption and not Auctionworthy:GetOption("recipePhrase") then
		return
	end
	local title, reagents, spellID = Auctionworthy:RecipeReagentsFromTooltip(tooltip, titlePrefix)
	if type(title) ~= "string" then
		return
	end
	local lines = LeftLines(tooltip)
	if HasRecipePhrase(lines) then
		return
	end
	if type(reagents) ~= "table" or #reagents == 0 then
		return
	end
	if not Auctionworthy.PhraseRecipeTooltip then
		return
	end
	Auctionworthy:PhraseRecipeTooltip(tooltip, reagents, RecipeResultLink(tooltip, spellID))
end

local function Update(tooltip)
	Auctionworthy:UpdateProfessionRecipeTooltip(tooltip)
end

local function Watch(tooltip)
	if not tooltip then
		return
	end
	tooltip:HookScript("OnShow", function(self)
		Update(self)
	end)
	if tooltip.SetSpellByID then
		hooksecurefunc(tooltip, "SetSpellByID", function(self)
			Update(self)
		end)
	end
	if tooltip.SetSpell then
		hooksecurefunc(tooltip, "SetSpell", function(self)
			Update(self)
		end)
	end
	if tooltip.SetHyperlink then
		hooksecurefunc(tooltip, "SetHyperlink", function(self)
			Update(self)
		end)
	end
end

if TooltipDataProcessor and Enum and Enum.TooltipDataType then
	if Enum.TooltipDataType.Spell then
		TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Spell, Update)
	end
	if Enum.TooltipDataType.Item then
		TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, Update)
	end
else
	Watch(GameTooltip)
	Watch(ItemRefTooltip)
end
