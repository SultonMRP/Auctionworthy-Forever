-- On-screen gather list. Same columns as AuctionworthyWA. Click a title to collapse.
-- Snapshot still comes from auctionworthy-weakaura.lua.

local LINE_H = 14
local HEADER_H = 16
local GAP = 8
local FONT_SIZE = 12

local SECTIONS = {
	{ key = "herbs", title = "Herbs", collapse = "collapseGatherHerbs", skill = "herbalism" },
	{ key = "ores", title = "Ore", collapse = "collapseGatherOre", skill = "mining" },
	{ key = "leathers", title = "Leathers", collapse = "collapseGatherLeathers", skill = "skinning" },
}

local panel
local headers = {}
local lines = {}
local measure
local lineCount = 0
local pendingUpdate = false
local headerDrag
local FONT_FILE = "Interface\\AddOns\\Auctionworthy-Forever\\Media\\Fonts\\FiraMono-Medium.ttf"

do
	local LSM = LibStub and LibStub("LibSharedMedia-3.0", true)
	if LSM and LSM.Register then
		LSM:Register("font", "Fira Mono Medium", FONT_FILE)
	end
end

local function ListBlocked()
	if Auctionworthy.InCombat and Auctionworthy:InCombat() then
		return true
	end
	if Auctionworthy.PlayerDead and Auctionworthy:PlayerDead() then
		return true
	end
	return false
end

local function Secret(value)
	return Auctionworthy.Secret and Auctionworthy:Secret(value)
end

local function FontPath()
	local LSM = LibStub and LibStub("LibSharedMedia-3.0", true)
	if LSM and LSM.Fetch then
		local path = LSM:Fetch("font", "Fira Mono Medium", true)
		if type(path) == "string" and path ~= "" then
			return path
		end
	end
	return FONT_FILE
end

local function ApplyFont(fs, size, flags)
	if not fs then
		return
	end
	local path = FontPath()
	local ok = pcall(fs.SetFont, fs, path, size or FONT_SIZE, flags or "OUTLINE")
	if not ok then
		fs:SetFontObject(GameFontHighlightSmall)
	end
end

local function OptionOn(key)
	return Auctionworthy:GetOption(key) and true or false
end

local function MoneyText(copper)
	if Auctionworthy.FormatChatMoney then
		local ok, text = pcall(Auctionworthy.FormatChatMoney, Auctionworthy, copper)
		if ok and type(text) == "string" and text ~= "" then
			return text
		end
	end
	local value = math.floor(tonumber(copper) or 0)
	if value <= 0 then
		return "0c"
	end
	local gold = math.floor(value / 10000)
	local silver = math.floor((value % 10000) / 100)
	local cop = value % 100
	local parts = {}
	if gold > 0 then
		parts[#parts + 1] = gold .. "g"
	end
	if silver > 0 then
		parts[#parts + 1] = silver .. "s"
	end
	if cop > 0 or #parts == 0 then
		parts[#parts + 1] = cop .. "c"
	end
	return table.concat(parts, " ")
end

local function SectionTotalText(rows)
	if type(rows) ~= "table" then
		return
	end
	local ahSum = 0
	local profitSum = 0
	local anyAh = false
	local anyProfit = false
	for i = 1, #rows do
		local row = rows[i]
		if row then
			if type(row.total) == "number" then
				ahSum = ahSum + row.total
				anyAh = true
			end
			if type(row.profit) == "number" then
				profitSum = profitSum + row.profit
				anyProfit = true
			end
		end
	end
	if not anyAh then
		return
	end
	if not anyProfit then
		profitSum = 0
	end
	return MoneyText(ahSum) .. " (" .. MoneyText(profitSum) .. ")"
end

local function SnapshotMaxLeft(wa)
	local maxLeft = 0
	if type(wa) ~= "table" then
		return maxLeft
	end
	local keys = { "herbs", "ores", "leathers", "skins" }
	for k = 1, #keys do
		local rows = wa[keys[k]]
		if type(rows) == "table" then
			for i = 1, #rows do
				local name = rows[i] and rows[i].name
				local count = rows[i] and rows[i].count
				if type(name) == "string" then
					local left = string.format("%s (%d)", name, tonumber(count) or 0)
					if #left > maxLeft then
						maxLeft = #left
					end
				end
			end
		end
	end
	return maxLeft
end

-- Same prefix as a gather row: 16px icon, name column, two spaces, then AH price.
local function PriceColumnX(maxLeft)
	if not measure or not maxLeft or maxLeft < 1 then
		return 0
	end
	measure:SetText("|T134400:16:16:0:0|t " .. string.rep(" ", maxLeft) .. "  ")
	local w = measure:GetStringWidth()
	if Secret(w) then
		return 0
	end
	return tonumber(w) or 0
end

local function KeepBehind()
	if not panel then
		return
	end
	panel:SetFrameStrata("BACKGROUND")
	panel:SetFrameLevel(1)
	if panel.SetFixedFrameStrata then
		pcall(panel.SetFixedFrameStrata, panel, true)
	end
end

local function CtrlDown()
	if ListBlocked() then
		return false
	end
	if not IsControlKeyDown then
		return false
	end
	local ok, down = pcall(IsControlKeyDown)
	if not ok or Secret(down) then
		return false
	end
	return down and true or false
end

local function PinTopLeft()
	if not panel or ListBlocked() then
		return
	end
	local left, top = panel:GetLeft(), panel:GetTop()
	if Secret(left) or Secret(top) then
		return
	end
	left = tonumber(left)
	top = tonumber(top)
	if not left or not top then
		return
	end
	panel:ClearAllPoints()
	panel:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
end

local function ApplyListPos()
	if not panel or ListBlocked() then
		return
	end
	local pos = Auctionworthy:GetOption("gatherListPos")
	panel:ClearAllPoints()
	if type(pos) == "table" then
		local x, y = tonumber(pos.x), tonumber(pos.y)
		if x and y and not Secret(x) and not Secret(y) then
			if pos.point == "TOPLEFT" then
				panel:SetPoint("TOPLEFT", UIParent, pos.relativePoint or "BOTTOMLEFT", x, y)
			else
				panel:SetPoint(pos.point, UIParent, pos.relativePoint or pos.point, x, y)
				PinTopLeft()
			end
			return
		end
	end
	panel:SetPoint("TOPLEFT", UIParent, "CENTER", -400, 200)
end

local function SaveListPos()
	if not panel or ListBlocked() then
		return
	end
	PinTopLeft()
	local left, top = panel:GetLeft(), panel:GetTop()
	if Secret(left) or Secret(top) then
		return
	end
	left = tonumber(left)
	top = tonumber(top)
	if not left or not top then
		return
	end
	Auctionworthy:SetOption("gatherListPos", {
		point = "TOPLEFT",
		relativePoint = "BOTTOMLEFT",
		x = left,
		y = top,
	})
end

local function EnsurePanel()
	if panel then
		return panel
	end
	if ListBlocked() then
		pendingUpdate = true
		return
	end
	local template = BackdropTemplateMixin and "BackdropTemplate" or nil
	panel = CreateFrame("Frame", "AuctionworthyGatherList", UIParent, template)
	panel:SetSize(480, 40)
	panel:EnableMouse(false)
	KeepBehind()
	panel:SetMovable(true)
	panel:SetClampedToScreen(true)
	panel:Hide()
	ApplyListPos()
	Auctionworthy:ApplyGatherListLook()
	for i = 1, #SECTIONS do
		local spec = SECTIONS[i]
		local btn = CreateFrame("Button", nil, panel)
		btn:SetSize(480, HEADER_H)
		btn:EnableMouse(true)
		btn:RegisterForClicks("LeftButtonUp")
		local fs = btn:CreateFontString(nil, "OVERLAY")
		ApplyFont(fs, FONT_SIZE, "OUTLINE")
		fs:SetJustifyH("LEFT")
		fs:SetPoint("TOPLEFT", btn, "TOPLEFT", 0, 0)
		fs:SetTextColor(1, 0.82, 0)
		btn.label = fs
		local totalWord = btn:CreateFontString(nil, "OVERLAY")
		ApplyFont(totalWord, FONT_SIZE, "OUTLINE")
		totalWord:SetJustifyH("RIGHT")
		totalWord:SetTextColor(1, 0.82, 0)
		totalWord:SetText("Total: ")
		totalWord:Hide()
		btn.totalWord = totalWord
		local total = btn:CreateFontString(nil, "OVERLAY")
		ApplyFont(total, FONT_SIZE, "OUTLINE")
		total:SetJustifyH("LEFT")
		total:SetTextColor(1, 1, 1)
		total:Hide()
		btn.total = total
		btn.spec = spec
		btn:SetScript("OnMouseDown", function()
			if ListBlocked() or not CtrlDown() then
				return
			end
			headerDrag = true
			panel:StartMoving()
		end)
		btn:SetScript("OnMouseUp", function()
			if not headerDrag then
				return
			end
			panel:StopMovingOrSizing()
			SaveListPos()
		end)
		btn:SetScript("OnClick", function(self)
			if headerDrag then
				headerDrag = nil
				return
			end
			if ListBlocked() then
				return
			end
			local key = self.spec.collapse
			Auctionworthy:SetOption(key, not OptionOn(key))
			if Auctionworthy.UpdateGatherList then
				Auctionworthy:UpdateGatherList()
			end
		end)
		headers[i] = btn
	end
	measure = panel:CreateFontString(nil, "OVERLAY")
	ApplyFont(measure, FONT_SIZE, "OUTLINE")
	measure:SetJustifyH("LEFT")
	measure:Hide()
	return panel
end

local function GetLine(i)
	local fs = lines[i]
	if fs then
		return fs
	end
	if not panel then
		return
	end
	fs = panel:CreateFontString(nil, "OVERLAY")
	ApplyFont(fs, FONT_SIZE, "OUTLINE")
	fs:SetJustifyH("LEFT")
	fs:SetTextColor(1, 1, 1)
	lines[i] = fs
	return fs
end

local function HideUnusedLines(from)
	for i = from, lineCount do
		if lines[i] then
			lines[i]:Hide()
		end
	end
end

function Auctionworthy:UpdateGatherList()
	if Auctionworthy.InCombat and Auctionworthy:InCombat() then
		pendingUpdate = true
		return
	end
	if Auctionworthy.PlayerDead and Auctionworthy:PlayerDead() then
		pendingUpdate = true
		return
	end
	if Auctionworthy:GetOption("showGatherList") == false then
		if panel then
			panel:Hide()
		end
		return
	end
	if not EnsurePanel() then
		return
	end
	KeepBehind()
	local wa = AuctionworthyWA
	if type(wa) ~= "table" then
		wa = {}
	end
	local used = 1
	local y = 0
	local priceX = PriceColumnX(SnapshotMaxLeft(wa))
	for i = 1, #SECTIONS do
		local spec = SECTIONS[i]
		local rows = wa[spec.key]
		if spec.key == "leathers" and (not rows or #rows == 0) then
			rows = wa.skins
		end
		local n = type(rows) == "table" and #rows or 0
		local header = headers[i]
		local showSection = OptionOn("showAllGatherProfessions") or (spec.skill and wa[spec.skill])
		if header and not showSection then
			header:Hide()
		elseif header then
			local collapsed = OptionOn(spec.collapse)
			local mark = collapsed and "►" or "▼"
			header.label:SetText(mark .. " " .. spec.title)
			if header.total then
				local totalText = not collapsed and SectionTotalText(rows)
				if totalText and priceX > 0 then
					if header.totalWord then
						header.totalWord:ClearAllPoints()
						header.totalWord:SetPoint("TOPRIGHT", header, "TOPLEFT", priceX, 0)
						header.totalWord:Show()
					end
					header.total:ClearAllPoints()
					header.total:SetPoint("TOPLEFT", header, "TOPLEFT", priceX, 0)
					header.total:SetText(totalText)
					header.total:Show()
				else
					if header.totalWord then
						header.totalWord:Hide()
					end
					header.total:Hide()
				end
			end
			header:ClearAllPoints()
			header:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, -y)
			header:Show()
			y = y + HEADER_H
			if not collapsed then
				for r = 1, n do
					local row = rows[r]
					local fs = GetLine(used)
					if fs then
						fs:ClearAllPoints()
						fs:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, -y)
						fs:SetText(row.line or "")
						fs:Show()
						used = used + 1
						y = y + LINE_H
					end
				end
			end
			y = y + GAP
		end
	end
	HideUnusedLines(used)
	lineCount = math.max(lineCount, used - 1)
	if y < 1 then
		panel:Hide()
		return
	end
	panel:SetHeight(y)
	Auctionworthy:ApplyGatherListLook()
	panel:Show()
	PinTopLeft()
end

function Auctionworthy:ApplyGatherListLook()
	if not panel then
		return
	end
	if ListBlocked() then
		pendingUpdate = true
		return
	end
	local scale = tonumber(Auctionworthy:GetOption("gatherListScale")) or 1
	if Secret(scale) or scale < 0.5 then
		scale = 0.5
	elseif scale > 2 then
		scale = 2
	end
	local alpha = tonumber(Auctionworthy:GetOption("gatherListAlpha")) or 1
	if Secret(alpha) or alpha < 0.2 then
		alpha = 0.2
	elseif alpha > 1 then
		alpha = 1
	end
	panel:SetScale(scale)
	panel:SetAlpha(alpha)
end

local defer = CreateFrame("Frame")
defer:RegisterEvent("PLAYER_REGEN_ENABLED")
defer:RegisterEvent("PLAYER_REGEN_DISABLED")
defer:RegisterEvent("PLAYER_ALIVE")
defer:RegisterEvent("PLAYER_UNGHOST")
defer:RegisterEvent("PLAYER_DEAD")
defer:SetScript("OnEvent", function(_, event)
	if event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_DEAD" then
		headerDrag = nil
		pendingUpdate = true
		if panel then
			panel:StopMovingOrSizing()
		end
		return
	end
	if not pendingUpdate then
		return
	end
	if ListBlocked() then
		return
	end
	pendingUpdate = false
	if Auctionworthy.RefreshGatherSnapshot then
		Auctionworthy:RefreshGatherSnapshot()
	elseif Auctionworthy.UpdateGatherList then
		Auctionworthy:UpdateGatherList()
	end
end)
