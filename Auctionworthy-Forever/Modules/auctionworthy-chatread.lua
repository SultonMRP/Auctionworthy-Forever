-- Chat line scrape for item-link clicks. Prat sender cache.
-- Own 200-local budget (must not live in Auctionworthy.lua).

local Secret, Open, PublicString, PublicNumber = AuctionworthyStringCheck.Locals()

local function HasText(haystack, needle)
	haystack = PublicString(haystack)
	needle = PublicString(needle)
	if not haystack or not needle then
		return false
	end
	return strlower(haystack):find(strlower(needle), 1, true) and true or false
end

-- Prat rewrites the visible line ([G] [26:Name]). Keep the channel and sender it already parsed.
local pratPosts = {}

local function RememberPratMessage(message)
	if type(message) ~= "table" then
		return
	end
	local channel = message.CHATGROUP or message.CHATTYPE
	if type(channel) ~= "string" or Secret(channel) then
		return
	end
	channel = strupper(channel)
	if channel == "WHISPER_INFORM" then
		return
	end
	local sender = message.PLAYERLINK
	if not PublicString(sender) then
		sender = message.PLAYER
	end
	local body = message.MESSAGE
	if not PublicString(sender) or not PublicString(body) then
		return
	end
	local found = false
	for itemID in body:gmatch("item:(%d+)") do
		itemID = tonumber(itemID)
		if itemID and itemID > 0 then
			found = true
			pratPosts[#pratPosts + 1] = {
				channel = channel,
				sender = sender,
				itemID = itemID,
			}
		end
	end
	if not found then
		return
	end
	while #pratPosts > 40 do
		table.remove(pratPosts, 1)
	end
end

local pratListener = {}
function pratListener:Prat_PostAddMessage(_, message)
	RememberPratMessage(message)
end

local pratHooked
local function HookPratMessages()
	if pratHooked then
		return
	end
	local prat = _G.Prat
	if not prat or type(prat.RegisterChatEvent) ~= "function" then
		return
	end
	prat.RegisterChatEvent(pratListener, "Prat_PostAddMessage")
	pratHooked = true
end

local function LineLooksLikeChannel(line, channel)
	if type(line) ~= "string" then
		return false
	end
	if channel == "GUILD" then
		return HasText(line, ":GUILD") or HasText(line, "[G]") or HasText(line, "[Guild]")
	end
	if channel == "WHISPER" then
		if HasText(line, "[W To]") or HasText(line, ":WHISPER_INFORM") then
			return false
		end
		return HasText(line, ":WHISPER") or HasText(line, "[W From]") or HasText(line, "whispers:")
	end
	return false
end

local function PratOwner(link, line)
	local itemID = Auctionworthy:ItemID(link)
	if not itemID then
		return
	end
	local hinted
	if LineLooksLikeChannel(line, "GUILD") then
		hinted = "GUILD"
	elseif LineLooksLikeChannel(line, "WHISPER") then
		hinted = "WHISPER"
	end
	for i = #pratPosts, 1, -1 do
		local row = pratPosts[i]
		if row.itemID == itemID and (not hinted or row.channel == hinted) then
			return row.sender, hinted or row.channel
		end
	end
end

-- UnitName is the portrait's first name. GetUnitName("player") is the chat
-- name, "First Last".
local function PlayerChatName()
	if GetUnitName then
		local name = GetUnitName("player")
		if PublicString(name) then
			return name
		end
	end
	local short = UnitName and UnitName("player")
	if PublicString(short) then
		return short
	end
end

local function BareName(name)
	if type(name) ~= "string" or Secret(name) then
		return
	end
	name = strtrim(name:gsub("%-.+$", ""))
	if name == "" then
		return
	end
	return strlower(name)
end

local function IsLocalPlayer(target)
	local mine = BareName(PlayerChatName())
	local theirs = BareName(target)
	return mine ~= nil and mine == theirs
end

local function WhisperLineMark()
	local pattern = CHAT_WHISPER_GET
	if type(pattern) ~= "string" then
		return "whispers:"
	end
	local mark = strtrim(pattern:gsub("%%s", ""))
	if mark == "" then
		return "whispers:"
	end
	return mark
end

local function LineIsWhisper(line)
	return HasText(line, WhisperLineMark())
end

local function LineIsGuild(line)
	if type(line) ~= "string" then
		return false
	end
	if HasText(line, "|Hchannel:GUILD|h") or HasText(line, "[Guild]") or HasText(line, "[G]") then
		return true
	end
	local pattern = CHAT_GUILD_GET
	if type(pattern) ~= "string" then
		return false
	end
	local mark = strtrim(pattern:gsub("%%s", ""))
	return mark ~= "" and HasText(line, mark)
end

local function PlayerNameFromLine(line)
	if type(line) ~= "string" or Secret(line) then
		return
	end
	local data = line:match("|Hplayer:([^|]+)|h")
	if not PublicString(data) then
		return
	end
	local name = data:match("^(.-):%d+:") or data:match("^([^:]+)")
	if not PublicString(name) then
		return
	end
	return name
end

-- |Hplayer:Name:line:GUILD:|h is the channel that owns the clicked line.
local function OwnerChannel(line)
	if type(line) ~= "string" or Secret(line) then
		return
	end
	local data = line:match("|Hplayer:([^|]+)|h")
	if type(data) == "string" then
		local name, chatType = data:match("^(.-):%d+:([^:]*)")
		if type(name) == "string" and name ~= "" then
			if chatType == "" or chatType == "0" then
				chatType = nil
			end
			return name, chatType and strupper(chatType) or nil
		end
	end
	local name = PlayerNameFromLine(line)
	if LineIsGuild(line) then
		return name, "GUILD"
	end
	if LineIsWhisper(line) then
		return name, "WHISPER"
	end
	return name
end

local function MouseoverFontText(region)
	if not region or not region.GetObjectType or region:GetObjectType() ~= "FontString" then
		return
	end
	if region.IsShown then
		local shown = region:IsShown()
		if Secret(shown) or not shown then
			return
		end
	end
	if not region.IsMouseOver then
		return
	end
	local over = region:IsMouseOver()
	if Secret(over) or not over then
		return
	end
	local text = PublicString(region.GetText and region:GetText())
	if not text then
		return
	end
	return text
end

local function MouseoverLineOnFrame(frame, itemID)
	if not frame or not frame.GetRegions then
		return
	end
	local fallback
	local count = frame:GetNumRegions() or 0
	for i = 1, count do
		local text = MouseoverFontText(select(i, frame:GetRegions()))
		if text then
			if itemID and text:find("item:" .. itemID, 1, true) then
				return text
			end
			fallback = text
		end
	end
	return fallback
end

local function ForEachChatFrame(callback)
	local seen = {}
	local n = NUM_CHAT_WINDOWS or 10
	for i = 1, n do
		local frame = _G["ChatFrame" .. i]
		if frame then
			seen[frame] = true
			if callback(frame) then
				return true
			end
		end
	end
	local list = _G.CHAT_FRAMES
	if type(list) == "table" then
		for _, entry in ipairs(list) do
			local frame = type(entry) == "string" and _G[entry] or entry
			if type(frame) == "table" and not seen[frame] then
				if callback(frame) then
					return true
				end
			end
		end
	end
end

local function LineOnFrameWithItem(frame, itemID, mouseOnly)
	if not frame or not itemID then
		return
	end
	local needle = "item:" .. itemID
	local last
	if type(frame.visibleLines) == "table" then
		for _, line in ipairs(frame.visibleLines) do
			local over = line.IsMouseOver and line:IsMouseOver()
			if not mouseOnly or (not Secret(over) and over) then
				local info = line.messageInfo
				local text = PublicString(type(info) == "table" and info.message or (line.GetText and line:GetText()))
				if text and text:find(needle, 1, true) then
					if not Secret(over) and over then
						return text
					end
					last = text
				end
			end
		end
	end
	if last then
		return last
	end
	if not frame.GetRegions then
		return
	end
	local count = frame:GetNumRegions() or 0
	for i = 1, count do
		local region = select(i, frame:GetRegions())
		if region and region.GetObjectType and region:GetObjectType() == "FontString" then
			local over = region.IsMouseOver and region:IsMouseOver()
			if not mouseOnly or (not Secret(over) and over) then
				local text = PublicString(region.GetText and region:GetText())
				if text and text:find(needle, 1, true) then
					if not Secret(over) and over then
						return text
					end
					last = text
				end
			end
		end
	end
	return last
end

local function MessageTextUnderMouse(frame, itemID)
	if not frame or type(frame.visibleLines) ~= "table" then
		return
	end
	local fallback
	for _, line in ipairs(frame.visibleLines) do
		local over = line.IsMouseOver and line:IsMouseOver()
		if not Secret(over) and over then
			local info = line.messageInfo
			local text = PublicString(type(info) == "table" and info.message or (line.GetText and line:GetText()))
			if text then
				if itemID and text:find("item:" .. itemID, 1, true) then
					return text
				end
				fallback = fallback or text
			end
		end
	end
	return fallback
end

local function MouseoverChatLine(preferred, link)
	local itemID = Auctionworthy:ItemID(link)
	if preferred then
		local text = MouseoverLineOnFrame(preferred, itemID)
		if text then
			return text
		end
	end
	local found
	ForEachChatFrame(function(frame)
		if frame ~= preferred then
			local text = MouseoverLineOnFrame(frame, itemID)
			if text then
				found = text
				return true
			end
		end
	end)
	return found
end

local function MouseIsOverChatFrame()
	local hit
	ForEachChatFrame(function(frame)
		local visible = frame.IsVisible and frame:IsVisible()
		local over = frame.IsMouseOver and frame:IsMouseOver()
		if not Secret(visible) and visible and not Secret(over) and over then
			hit = frame
			return true
		end
	end)
	return hit
end

local function FullChatLine(chatFrame, link)
	local itemID = Auctionworthy:ItemID(link)
	if chatFrame then
		local text = MessageTextUnderMouse(chatFrame, itemID) or LineOnFrameWithItem(chatFrame, itemID, false)
		if text then
			return text
		end
	end
	local found
	ForEachChatFrame(function(frame)
		if frame ~= chatFrame then
			local text = MessageTextUnderMouse(frame, itemID)
			if text then
				found = text
				return true
			end
		end
	end)
	if found then
		return found
	end
	found = MouseoverChatLine(chatFrame, link)
	if found then
		return found
	end
	ForEachChatFrame(function(frame)
		local text = LineOnFrameWithItem(frame, itemID, false)
		if text then
			found = text
			return true
		end
	end)
	return found
end

local function LootActionAt(lower)
	if type(lower) ~= "string" then
		return
	end
	local at = lower:find("receives loot", 1, true)
	if at then
		return at
	end
	at = lower:find("receive loot", 1, true)
	if at then
		return at
	end
	at = lower:find(" won:", 1, true)
	if at then
		return at
	end
	return lower:find(" has won", 1, true)
end

local function LineIsLoot(line)
	if type(line) ~= "string" or Secret(line) then
		return false
	end
	return LootActionAt(strlower(line)) and true or false
end

-- "Vaspera Rex receives loot: [item]". "Name won: [item]". "You receive loot" has no other player.
-- Names on this client are "First Surname", so the whole prefix is the whisper target.
local function LooterFromLine(line)
	if type(line) ~= "string" or Secret(line) then
		return
	end
	local at = LootActionAt(strlower(line))
	if not at then
		return
	end
	local head = line:sub(1, at - 1)
	local linked = head:match("|Hplayer:([^|]+)|h")
	if PublicString(linked) then
		local name = linked:match("^(.-):%d+:") or linked:match("^([^:]+)")
		if PublicString(name) then
			return strtrim(name)
		end
	end
	local plain = head:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|cn[^|]*", ""):gsub("|r", "")
	plain = plain:gsub("|H.-|h", ""):gsub("|h", "")
	plain = strtrim(plain)
	plain = plain:gsub("^%d%d?:%d%d:%d%d%s*", "")
	plain = plain:gsub("^%d%d?:%d%d%s*", "")
	plain = strtrim(plain)
	plain = plain:gsub("^[Ll]oot:%s*", "")
	plain = strtrim(plain)
	for _ = 1, 3 do
		local tag, rest = plain:match("^%[([^%]]+)%]%s*(.+)$")
		if not tag or tag:find(" ", 1, true) or not rest then
			break
		end
		plain = strtrim(rest)
	end
	local wrapped = plain:match("^%[([^%]]+)%]$")
	if wrapped then
		plain = strtrim(wrapped)
	end
	if strlower(plain) == "you" then
		return
	end
	if not PublicString(plain) or #plain > 40 or plain:find("|", 1, true) or plain:find("%", 1, true) or plain:find(":", 1, true) then
		return
	end
	return plain
end

local function LineIsOutgoingWhisper(line)
	return HasText(line, "[W To]") or HasText(line, ":WHISPER_INFORM")
end

-- The person on the line owns the item link. Key-click whispers them.
local function ClassifyLine(line, link)
	if LineIsOutgoingWhisper(line) then
		return "WHISPER_OUT"
	end
	if LineIsLoot(line) then
		local looter = LooterFromLine(line)
		if looter then
			return "LOOT", looter
		end
		return "LOOT", PlayerChatName()
	end
	local pratSender, pratChannel = PratOwner(link, line)
	if pratChannel == "GUILD" then
		return "GUILD", pratSender
	end
	if pratChannel == "WHISPER" then
		return "WHISPER", pratSender
	end
	local name, channel = line and OwnerChannel(line)
	if channel == "WHISPER_INFORM" then
		return "WHISPER_OUT", name
	end
	if channel == "GUILD" or LineIsGuild(line) then
		return "GUILD", name
	end
	if channel == "WHISPER" or LineIsWhisper(line) then
		return "WHISPER", name
	end
	if pratSender then
		return pratChannel or channel or "CHANNEL", pratSender
	end
	if PublicString(name) then
		return channel or "CHANNEL", name
	end
end


function Auctionworthy:HookPratMessages()
	HookPratMessages()
end

function Auctionworthy:MouseOverChat()
	return MouseIsOverChatFrame()
end

function Auctionworthy:ReadClick(chatFrame, link)
	local line = FullChatLine(chatFrame, link)
	if not line then
		return
	end
	return ClassifyLine(line, link)
end

function Auctionworthy:LineLooter(line)
	return LooterFromLine(line)
end

function Auctionworthy:IsLocalPlayer(name)
	return IsLocalPlayer(name) and true or false
end
