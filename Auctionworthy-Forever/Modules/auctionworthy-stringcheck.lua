-- Forever secret skip. Load before other Auctionworthy Lua (TOC order).
-- Secret values still report type "string"/"number". ==, #, concat, if-value,
-- and table keys throw while we are tainted. Run Open / PublicString / PublicNumber first.

local Check = {}
_G.AuctionworthyStringCheck = Check

function Check.Secret(value)
	return issecretvalue ~= nil and issecretvalue(value)
end

function Check.Open(value)
	if value == nil or Check.Secret(value) then
		return nil
	end
	return value
end

function Check.PublicString(value)
	value = Check.Open(value)
	if type(value) ~= "string" or value == "" then
		return nil
	end
	return value
end

function Check.PublicNumber(value)
	value = Check.Open(value)
	if type(value) == "string" then
		value = tonumber(value)
	end
	if type(value) ~= "number" then
		return nil
	end
	return value
end

function Check.Locals()
	return Check.Secret, Check.Open, Check.PublicString, Check.PublicNumber
end

function Check.Bind(addon)
	if type(addon) ~= "table" then
		return
	end
	addon.Secret = function(_, value)
		return Check.Secret(value)
	end
	addon.Open = function(_, value)
		return Check.Open(value)
	end
	addon.PublicString = function(_, value)
		return Check.PublicString(value)
	end
	addon.PublicNumber = function(_, value)
		return Check.PublicNumber(value)
	end
end
