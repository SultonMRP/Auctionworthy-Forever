local WRITS = AuctionworthyWrits or {}
local CRATE_META = AuctionworthyCrateMeta or {}
local CRATE_CASH = AuctionworthyCrateCashback or {}
local CRATE_USES = AuctionworthyCrateUses or {}

local byNeed = {}
for writID, row in pairs(WRITS) do
	local need = tonumber(row.need)
	if need then
		local list = byNeed[need]
		if not list then
			list = {}
			byNeed[need] = list
		end
		list[#list + 1] = writID
	end
end
for _, list in pairs(byNeed) do
	table.sort(list)
end

local Secret, PublicString, PublicNumber = AuctionworthyStringCheck.Locals()

local questOfWrit = {}
for writID, row in pairs(WRITS) do
	local questID = tonumber(row and row.quest)
	if questID and questID > 0 then
		questOfWrit[writID] = questID
	end
end

local function DoneStore()
	if type(AuctionworthyWritDone) ~= "table" then
		AuctionworthyWritDone = {}
	end
	return AuctionworthyWritDone
end

local function CachedStatus(questID)
	questID = tonumber(questID)
	if not questID or questID < 1 then
		return
	end
	local saved = AuctionworthyWritDone
	if type(saved) ~= "table" then
		return
	end
	local value = saved[questID]
	if value == nil then
		value = saved[tostring(questID)]
	end
	if Secret(value) then
		return
	end
	if value == true then
		return true
	end
	if value == false then
		return false
	end
end

local function RememberStatus(questID, done)
	questID = tonumber(questID)
	if not questID or questID < 1 then
		return
	end
	if Secret(done) or type(done) ~= "boolean" then
		return
	end
	DoneStore()[questID] = done
end

local function PingQuest(questID)
	local done
	local api = C_QuestLog
	if type(api) == "table" and type(api.IsQuestFlaggedCompleted) == "function" then
		local ok, value = pcall(api.IsQuestFlaggedCompleted, questID)
		if ok then
			done = value
		end
	end
	if done == nil and type(IsQuestFlaggedCompleted) == "function" then
		local ok, value = pcall(IsQuestFlaggedCompleted, questID)
		if ok then
			done = value
		end
	end
	if Secret(done) then
		return
	end
	if done == true then
		return true
	end
	if done == false then
		return false
	end
end

-- ping: mouseover only. Cached yes stays. Cached no / nothing saved hits the server, then saves.
function Auctionworthy:WritTurnedIn(itemID, ping)
	itemID = tonumber(itemID)
	local questID = itemID and questOfWrit[itemID]
	if not questID then
		return
	end
	local cached = CachedStatus(questID)
	if cached == true then
		return true
	end
	if not ping then
		return cached
	end
	local done = PingQuest(questID)
	if type(done) ~= "boolean" then
		return cached
	end
	if cached ~= done then
		RememberStatus(questID, done)
		if Auctionworthy.RefreshBagTags then
			Auctionworthy:RefreshBagTags()
		end
	end
	return done
end

function Auctionworthy:WritStillOpen(link)
	local itemID = Auctionworthy.ItemID and Auctionworthy:ItemID(link)
	if not itemID or not questOfWrit[itemID] then
		return
	end
	return Auctionworthy:WritTurnedIn(itemID, false) == false
end

function Auctionworthy:RefreshWritDone()
	local seen = {}
	local changed = false
	for _, questID in pairs(questOfWrit) do
		if not seen[questID] then
			seen[questID] = true
			local cached = CachedStatus(questID)
			if cached ~= true then
				local done = PingQuest(questID)
				if type(done) == "boolean" and cached ~= done then
					RememberStatus(questID, done)
					changed = true
				end
			end
		end
	end
	if changed and Auctionworthy.RefreshBagTags then
		Auctionworthy:RefreshBagTags()
	end
end

local function LineText(tooltip, i)
	local name = tooltip.GetName and tooltip:GetName()
	if not name then
		return
	end
	local fs = _G[name .. "TextLeft" .. i]
	local text = fs and fs.GetText and fs:GetText()
	if type(text) == "string" and not Secret(text) then
		return strlower(text)
	end
end

local function IsStatusLine(lower)
	return lower == "writ: completed" or lower == "writ: available"
		or lower == "completed" or lower == "available"
end

local function HasStatusLine(tooltip)
	if not tooltip or (tooltip.IsForbidden and tooltip:IsForbidden()) then
		return true
	end
	local n = tooltip.NumLines and tooltip:NumLines() or 0
	for i = 1, n do
		if IsStatusLine(LineText(tooltip, i)) then
			return true
		end
	end
end

local function HasOrderLine(tooltip)
	if not tooltip or (tooltip.IsForbidden and tooltip:IsForbidden()) then
		return true
	end
	local name = tooltip.GetName and tooltip:GetName()
	if not name then
		return true
	end
	local n = tooltip.NumLines and tooltip:NumLines() or 0
	for i = 1, n do
		local lower = LineText(tooltip, i)
		if lower and not IsStatusLine(lower) and (lower:find("^writ:") or lower:find("^writ need:") or lower:find("^crate:") or lower:find("^crate cashback:")) then
			return true
		end
	end
end

local function TooltipItemID(tooltip, data)
	if type(data) == "table" and not Secret(data) then
		local id = tonumber(data.id)
		if id and id > 0 then
			return id
		end
	end
	if tooltip and tooltip.GetItem then
		local ok, _, link = pcall(tooltip.GetItem, tooltip)
		if ok and Auctionworthy.ItemID then
			return Auctionworthy:ItemID(link)
		end
	end
end

local function AddWritCost(tooltip, row)
	local qty = tonumber(row.qty) or 1
	if qty < 1 then
		qty = 1
	end
	local cost
	if Auctionworthy.CraftReagentCost then
		cost = Auctionworthy:CraftReagentCost(row.need, qty)
	end
	local label = "Writ: " .. qty .. "x " .. (row.name or "item") .. ": "
	if cost and Auctionworthy.FormatGold then
		Auctionworthy:TipLine(tooltip, label .. Auctionworthy:FormatGold(cost), 1, 0.82, 0)
	elseif Auctionworthy.ShowNoAuctionData and Auctionworthy:ShowNoAuctionData() then
		Auctionworthy:TipLine(tooltip, label .. "No Auction Data", 1, 0, 1)
	end
	local where
	if row.npc and row.zone then
		where = row.npc .. ", " .. row.zone
	else
		where = row.zone or row.npc
	end
	if type(where) == "string" and where ~= "" then
		Auctionworthy:TipLine(tooltip, "Writ: " .. where, 0.65, 0.85, 1)
	end
	local rep = tonumber(row.rep)
	if rep and rep > 0 then
		Auctionworthy:TipLine(tooltip, "Writ: " .. tostring(rep) .. " trade rep", 0.65, 0.85, 1)
	end
end

local function AddWritUses(tooltip, needID)
	local list = byNeed[needID]
	if not list then
		return
	end
	for i = 1, #list do
		local row = WRITS[list[i]]
		if row and row.writ then
			Auctionworthy:TipLine(tooltip, "Writ need: " .. row.writ, 1, 0.82, 0)
		end
	end
end

local function AddCrateCashback(tooltip, meta)
	local family = meta and meta.family
	local quality = meta and tonumber(meta.quality)
	local byQuality = family and CRATE_CASH[family]
	local copper = byQuality and quality and tonumber(byQuality[quality])
	if not copper or copper < 1 or not Auctionworthy.FormatGold then
		return
	end
	Auctionworthy:TipLine(tooltip, "Crate cashback: " .. Auctionworthy:FormatGold(copper), 0.35, 1, 0.3)
end

local function AddCrateUses(tooltip, needID)
	local list = CRATE_USES[needID]
	if type(list) ~= "table" then
		return
	end
	for i = 1, #list do
		local meta = CRATE_META[list[i]]
		local label = meta and meta.name
		if type(label) == "string" and label ~= "" then
			Auctionworthy:TipLine(tooltip, "Crate: " .. label, 1, 0.82, 0)
		end
	end
end

local byNeedName = {}
for _, row in pairs(WRITS) do
	for _, label in ipairs({ row.writ, row.name }) do
		if type(label) == "string" and label ~= "" then
			local key = strlower(label)
			local list = byNeedName[key]
			if not list then
				list = {}
				byNeedName[key] = list
			end
			local shown = row.writ or row.name
			if type(shown) == "string" and shown ~= "" then
				local found
				for i = 1, #list do
					if list[i] == shown then
						found = true
						break
					end
				end
				if not found then
					list[#list + 1] = shown
				end
			end
		end
	end
end

function Auctionworthy:WritNamesForRecipeName(name)
	if not PublicString(name) then
		return
	end
	name = strtrim(name)
	local prefix, rest = name:match("^([^:]+):%s*(.+)$")
	if rest and Auctionworthy.IsProfessionWindowTitle and Auctionworthy:IsProfessionWindowTitle(prefix) then
		name = rest
	end
	local list = byNeedName[strlower(name)]
	if type(list) ~= "table" or #list == 0 then
		return
	end
	return list
end

function Auctionworthy:WritNamesForItem(itemID)
	itemID = tonumber(itemID)
	local list = itemID and byNeed[itemID]
	if type(list) ~= "table" then
		return
	end
	local names = {}
	for i = 1, #list do
		local row = WRITS[list[i]]
		local name = row and PublicString(row.writ)
		if name then
			names[#names + 1] = name
		end
	end
	if #names == 0 then
		return
	end
	return names
end

function Auctionworthy:CrateNamesForItem(itemID)
	itemID = tonumber(itemID)
	local list = itemID and CRATE_USES[itemID]
	if type(list) ~= "table" then
		return
	end
	local names = {}
	for i = 1, #list do
		local meta = CRATE_META[list[i]]
		local name = meta and PublicString(meta.name)
		if name then
			names[#names + 1] = name
		end
	end
	if #names == 0 then
		return
	end
	return names
end

function Auctionworthy:IsWritLink(link)
	local itemID = Auctionworthy:ItemID(link)
	return itemID and WRITS[itemID] and true or false
end

function Auctionworthy:WritQueryLines(link, qty)
	local itemID = Auctionworthy:ItemID(link)
	local row = itemID and WRITS[itemID]
	if not row then
		return
	end
	qty = tonumber(qty) or 1
	if qty < 1 then
		qty = 1
	end
	local goods = (tonumber(row.qty) or 1) * qty
	if goods < 1 then
		goods = 1
	end
	local shown = row.name and ("[" .. row.name .. "]") or "[item]"
	local needLink = row.need and Auctionworthy.ItemLink and Auctionworthy:ItemLink(row.need)
	if type(needLink) == "string" and needLink:find("|H", 1, true) and not Secret(needLink) then
		shown = needLink
	end
	local cost = Auctionworthy.CraftReagentCost and Auctionworthy:CraftReagentCost(row.need, goods)
	local money = "No Auction Data"
	if cost and Auctionworthy.FormatChatMoney then
		money = Auctionworthy:FormatChatMoney(cost)
	end
	local line = "Writ: " .. goods .. "x " .. shown .. " (" .. money .. ")"
	if #line > 255 and row.name then
		line = "Writ: " .. goods .. "x [" .. row.name .. "] (" .. money .. ")"
	end
	local where
	if row.npc and row.zone then
		where = row.npc .. ", " .. row.zone
	else
		where = row.zone or row.npc
	end
	local extra
	if type(where) == "string" and where ~= "" then
		extra = "Writ: " .. where
		local rep = tonumber(row.rep)
		if rep and rep > 0 then
			extra = extra .. " (" .. tostring(rep) .. " trade rep)"
		end
	elseif tonumber(row.rep) and row.rep > 0 then
		extra = "Writ: " .. tostring(row.rep) .. " trade rep"
	end
	return line, extra
end

local function AddWritStatus(tooltip, itemID)
	if HasStatusLine(tooltip) then
		return
	end
	local done = Auctionworthy:WritTurnedIn(itemID, true)
	if done == true then
		Auctionworthy:TipLine(tooltip, "Writ: Completed", 1, 0.5, 0)
	elseif done == false then
		Auctionworthy:TipLine(tooltip, "Writ: Available", 0, 1, 0)
	end
end

function Auctionworthy:UpdateWritTooltip(tooltip, data)
	if Auctionworthy.SkipTooltip and Auctionworthy:SkipTooltip() then
		return
	end
	if not tooltip or (tooltip.IsForbidden and tooltip:IsForbidden()) then
		return
	end
	if tooltip ~= GameTooltip and tooltip ~= ItemRefTooltip then
		return
	end
	local itemID = TooltipItemID(tooltip, data)
	if not itemID then
		return
	end
	local row = WRITS[itemID]
	if row then
		AddWritStatus(tooltip, itemID)
		if Auctionworthy.WaylaidInfo and Auctionworthy:WaylaidInfo() and not HasOrderLine(tooltip) then
			AddWritCost(tooltip, row)
		end
		return
	end
	if not Auctionworthy.WaylaidInfo or not Auctionworthy:WaylaidInfo() then
		return
	end
	if HasOrderLine(tooltip) then
		return
	end
	local crate = CRATE_META[itemID]
	if crate then
		AddCrateCashback(tooltip, crate)
		return
	end
	AddWritUses(tooltip, itemID)
	AddCrateUses(tooltip, itemID)
end

local function Update(tooltip, data)
	Auctionworthy:UpdateWritTooltip(tooltip, data)
end

if TooltipDataProcessor and Enum and Enum.TooltipDataType and Enum.TooltipDataType.Item then
	TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip, data)
		if tooltip == GameTooltip or tooltip == ItemRefTooltip then
			Update(tooltip, data)
		end
	end)
else
	for _, name in ipairs({ "GameTooltip", "ItemRefTooltip" }) do
		local tooltip = _G[name]
		if tooltip and tooltip.HookScript and tooltip.HasScript and tooltip:HasScript("OnTooltipSetItem") then
			tooltip:HookScript("OnTooltipSetItem", Update)
		end
	end
end
