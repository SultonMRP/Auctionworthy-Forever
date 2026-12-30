-- Game Options → AddOns → Auctionworthy-Forever. Native Settings rows
-- (CreateCheckbox / CreateSlider / CreateDropdown). Search matches the option name.

local optionsCategory

local GENERAL_CHECKS = {
	{ label = "A/V on bag and bank icons", key = "showBagTags", tip = "Green A (auction), red V (vendor), or orange X (profession tool) on bag and bank icons." },
	{ label = "Ignore ? requests", key = "ignoreQuestionRequests", tip = "Do not reply when someone (or you) posts ? plus an item link in chat." },
	{ label = "Self check", key = "selfCheck", tip = "Answer your own ? item-link questions in chat." },
	{ label = "Tool Check", key = "toolCheck", tip = "If you have that profession: orange X on tools, a Buy back prompt if you vendor one, hide the last copy from Auctionator Selling. Extra copies still list." },
}

local TOOLTIP_SECTIONS = {
	{
		title = "Combat",
		checks = {
			{ label = "Combat Check", key = "tooltipCombatCheck", tip = "Hide Auctionworthy tooltip lines while you are in combat." },
		},
	},
	{
		title = "Recipes",
		checks = {
			{ label = "Recipe phrasing", key = "recipePhrase", tip = "On patterns and profession recipes: Result for the crafted item. Hold Shift for Material (AH) and Material (Vendor). Unlimited vendor mats (thread, dye) stay on Vendor. Leather, herbs, and limited vendor stock count as AH." },
		},
	},
	{
		title = "Sell lines",
		checks = {
			{ label = "Brief Profit", key = "briefProfit", tip = "Only the Profit (A) / Profit (V) line. Press shift to show hidden values and Auction it! / Sell to vendor!." },
			{ label = "Price the current stack", key = "showFullStack", tip = "Price the stack count you are hovering, not a single item." },
			{ label = "Process gray quality items", key = "processGrayQuality", tip = "Price poor-quality junk. Off skips gray items." },
			{ label = "Show Auction Costs", key = "showAuctionCosts", tip = "Show the 5% auction house cut and the deposit on the tooltip." },
			{ label = "Show Auction Price", key = "showAuctionPrice", tip = "Show the posting price (after undercut, if that is on)." },
			{ label = "Show No Auction Data", key = "showNoAuctionData", tip = "Show a magenta No Auction Data line when Auctionator has no price." },
			{ label = "Show Profit/Loss Options", key = "showProfitOptions", tip = "Show profit or loss after the 5% cut, plus how that compares to vendor." },
			{ label = "Show vendor value", key = "showVendorValue", tip = "Show what a vendor pays for the item. Merchant windows always show this." },
		},
	},
	{
		title = "Undercut",
		checks = {
			{ label = "Apply Auctionator undercut", key = "applyUndercut", tip = "Use Auctionator's undercut on the posting price we compare to vendor." },
			{ label = "Show Undercut", key = "showUndercut", tip = "Show how much the undercut changed the market price." },
		},
	},
	{
		title = "Waylaid / writ",
		checks = {
			{ label = "Waylaid/writ info", key = "waylaidInfo", tip = "On empty Waylaid crates and Craftsman's Writs, show fill-bundle costs before auction values. Profession window: green * after writ recipes, and Writ / Crate lines above the shopping-list +." },
		},
	},
}

local GATHER_CHECKS = {
	{ label = "Show all gather professions in list", key = "showAllGatherProfessions", tip = "List herbs, ore, and leather even if you do not have that gathering skill." },
	{ label = "Show gather list", key = "showGatherList", tip = "Show the on-screen herb / ore / leather list. Ctrl+click a header to drag." },
}

local Secret, PublicString = AuctionworthyStringCheck.Locals()

local function OptionOn(key)
	return Auctionworthy:GetOption(key) and true or false
end

local function ApplyOptionSideEffects(key)
	if key == "toolCheck" and Auctionworthy.RefreshToolCheck then
		Auctionworthy:RefreshToolCheck()
	end
	if (key == "showBagTags" or key == "processGrayQuality") and Auctionworthy.RefreshBagTags then
		Auctionworthy:RefreshBagTags()
	end
	if (key == "showAllGatherProfessions" or key == "showGatherList") and Auctionworthy.RefreshGatherSnapshot then
		Auctionworthy:RefreshGatherSnapshot()
	end
	if key == "showGatherList" and Auctionworthy.UpdateGatherList then
		Auctionworthy:UpdateGatherList()
	end
	if (key == "gatherListScale" or key == "gatherListAlpha") and Auctionworthy.ApplyGatherListLook then
		Auctionworthy:ApplyGatherListLook()
	end
end

local function MakeLanding(frameName, titleText, noteText)
	local frame = CreateFrame("Frame", frameName)
	frame.name = titleText
	local title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	title:SetPoint("TOPLEFT", 16, -16)
	title:SetText(titleText)
	local info = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	info:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
	info:SetJustifyH("LEFT")
	info:SetWidth(520)
	info:SetText(noteText)
	return frame, info
end

local function RegisterCategory(frame)
	if Settings and Settings.RegisterCanvasLayoutCategory then
		local cat = Settings.RegisterCanvasLayoutCategory(frame, "Auctionworthy-Forever")
		if Settings.RegisterAddOnCategory then
			Settings.RegisterAddOnCategory(cat)
		end
		return cat
	end
	if InterfaceOptions_AddCategory then
		InterfaceOptions_AddCategory(frame)
	end
	return true
end

local function BindSetting(setting, key)
	if type(setting) ~= "table" or not setting.SetValueChangedCallback then
		return
	end
	pcall(setting.SetValueChangedCallback, setting, function(_, value)
		if Auctionworthy:Secret(value) then
			return
		end
		ApplyOptionSideEffects(key)
	end)
end

local function SavedTable()
	if type(AuctionworthySavedOptions) == "table" then
		return AuctionworthySavedOptions
	end
end

local function RegisterCheckboxSetting(category, key, name, default, tip)
	if type(category) ~= "table" or not Settings or not Settings.RegisterAddOnSetting or not Settings.CreateCheckbox then
		return
	end
	local tbl = SavedTable()
	if not tbl then
		return
	end
	local ok, setting = pcall(Settings.RegisterAddOnSetting, category, "Auctionworthy_" .. key, key, tbl, "boolean", name, default and true or false)
	if not ok or type(setting) ~= "table" then
		return
	end
	pcall(Settings.CreateCheckbox, category, setting, tip)
	BindSetting(setting, key)
end

local function AddSettingsHeader(category, title)
	if type(category) ~= "table" or type(title) ~= "string" then
		return
	end
	local layout
	if SettingsPanel and SettingsPanel.GetLayout then
		local ok, found = pcall(SettingsPanel.GetLayout, SettingsPanel, category)
		if ok then
			layout = found
		end
	end
	if type(layout) ~= "table" or not layout.AddInitializer then
		return
	end
	if CreateSettingsListSectionHeaderInitializer then
		pcall(layout.AddInitializer, layout, CreateSettingsListSectionHeaderInitializer(title))
		return
	end
	if Settings.CreateElementInitializer then
		pcall(layout.AddInitializer, layout, Settings.CreateElementInitializer("SettingsListSectionHeaderTemplate", { name = title, tooltip = title }))
	end
end

local function RegisterChecks(category, list)
	if type(list) ~= "table" then
		return
	end
	for i = 1, #list do
		local row = list[i]
		if type(row) == "table" and type(row.key) == "string" and type(row.label) == "string" then
			RegisterCheckboxSetting(category, row.key, row.label, OptionOn(row.key), row.tip)
		end
	end
end

local function RegisterVerticalSubcategory(parentCat, name)
	if type(parentCat) ~= "table" or not Settings or not Settings.RegisterVerticalLayoutSubcategory then
		return
	end
	local ok, category = pcall(Settings.RegisterVerticalLayoutSubcategory, parentCat, name)
	if not ok or type(category) ~= "table" then
		return
	end
	if Settings.RegisterAddOnCategory then
		pcall(Settings.RegisterAddOnCategory, category)
	end
	return category
end

local function RegisterShareDropdown(category)
	if type(category) ~= "table" or not Settings or not Settings.RegisterAddOnSetting or not Settings.CreateDropdown or not Settings.CreateControlTextContainer then
		return
	end
	local tbl = SavedTable()
	if not tbl then
		return
	end
	local default = "ALT"
	local cur = Auctionworthy:GetOption("shareModifier")
	if type(cur) == "string" and not Auctionworthy:Secret(cur) then
		default = cur
	end
	local ok, setting = pcall(Settings.RegisterAddOnSetting, category, "Auctionworthy_shareModifier", "shareModifier", tbl, "string", "Waylaid/writ share key", default)
	if not ok or type(setting) ~= "table" then
		return
	end
	local function GetOptions()
		local container = Settings.CreateControlTextContainer()
		for _, entry in ipairs(Auctionworthy:ShareModifiers()) do
			container:Add(entry.key, entry.label)
		end
		return container:GetData()
	end
	pcall(Settings.CreateDropdown, category, setting, GetOptions, "Hold this key and click a Waylaid crate or Craftsman's Writ to share the cheapest fill.")
end

local function RegisterNumberSlider(category, key, name, minV, maxV, step, default, tip, formatFn)
	if type(category) ~= "table" or not Settings or not Settings.RegisterAddOnSetting or not Settings.CreateSlider or not Settings.CreateSliderOptions then
		return
	end
	local tbl = SavedTable()
	if not tbl then
		return
	end
	local ok, setting = pcall(Settings.RegisterAddOnSetting, category, "Auctionworthy_" .. key, key, tbl, "number", name, default)
	if not ok or type(setting) ~= "table" then
		return
	end
	local sliderOptions = Settings.CreateSliderOptions(minV, maxV, step)
	if type(sliderOptions) == "table" and sliderOptions.SetLabelFormatter and formatFn and MinimalSliderWithSteppersMixin and MinimalSliderWithSteppersMixin.Label then
		pcall(sliderOptions.SetLabelFormatter, sliderOptions, MinimalSliderWithSteppersMixin.Label.Right, formatFn)
	end
	pcall(Settings.CreateSlider, category, setting, sliderOptions, tip)
	BindSetting(setting, key)
end

local function RegisterTooltipVertical(parentCat)
	local category = RegisterVerticalSubcategory(parentCat, "Tooltips")
	if not category then
		return
	end
	for i = 1, #TOOLTIP_SECTIONS do
		local section = TOOLTIP_SECTIONS[i]
		AddSettingsHeader(category, section.title)
		RegisterChecks(category, section.checks)
	end
end

local function RegisterGeneralVertical(parentCat)
	local category = RegisterVerticalSubcategory(parentCat, "General")
	if not category then
		return
	end
	RegisterChecks(category, GENERAL_CHECKS)
	RegisterShareDropdown(category)
end

local function RegisterGatherVertical(parentCat)
	local category = RegisterVerticalSubcategory(parentCat, "Gather List")
	if not category then
		return
	end
	RegisterChecks(category, GATHER_CHECKS)
	RegisterNumberSlider(category, "gatherListScale", "Scale", 0.5, 2, 0.05, 1, "Size of the on-screen gather list.", function(value)
		value = tonumber(value) or 1
		return math.floor(value * 100 + 0.5) .. "%"
	end)
	RegisterNumberSlider(category, "gatherListAlpha", "Transparency", 0.2, 1, 0.05, 1, "How see-through the on-screen gather list is. Solid is easier to read.", function(value)
		value = tonumber(value) or 1
		if value >= 0.99 then
			return "Solid"
		end
		return math.floor((1 - value) * 100 + 0.5) .. "%"
	end)
end

local function QueryPrefixText()
	local text = Auctionworthy:CrateQuery()
	if Secret(text) or type(text) ~= "string" or text == "" then
		return "?"
	end
	return text
end

local function PaintQueryBox(box)
	box:SetText(QueryPrefixText())
	if box.SetCursorPosition then
		pcall(box.SetCursorPosition, box, 0)
	end
	if box.SetTextColor then
		box:SetTextColor(1, 1, 1, 1)
	end
end

local function CommitQueryBox(box)
	local typed = PublicString(box:GetText())
	if typed then
		Auctionworthy:CommitCrateQuery(typed)
	end
	PaintQueryBox(box)
end

local function MakeQueryBox(parent, anchor)
	local queryBox
	local okBox, madeBox = pcall(CreateFrame, "EditBox", "AuctionworthyCrateQueryBox", parent, "LargeInputBoxTemplate")
	if okBox and type(madeBox) == "table" then
		queryBox = madeBox
	else
		queryBox = CreateFrame("EditBox", "AuctionworthyCrateQueryBox", parent, "InputBoxTemplate")
	end
	queryBox:SetSize(120, 24)
	queryBox:SetPoint("LEFT", anchor, "RIGHT", 16, 0)
	queryBox:SetAutoFocus(false)
	queryBox:SetMaxLetters(Auctionworthy:CrateQueryMax())
	queryBox:SetFontObject(ChatFontNormal)
	queryBox:SetTextInsets(8, 8, 0, 0)
	queryBox:SetJustifyH("LEFT")
	if queryBox.Instructions and queryBox.Instructions.SetText then
		queryBox.Instructions:SetText("?")
	end
	PaintQueryBox(queryBox)
	queryBox:SetScript("OnShow", PaintQueryBox)
	queryBox:SetScript("OnEditFocusGained", function(self)
		self:HighlightText()
	end)
	queryBox:SetScript("OnEnterPressed", function(self)
		CommitQueryBox(self)
		self:ClearFocus()
	end)
	queryBox:SetScript("OnEscapePressed", function(self)
		PaintQueryBox(self)
		self:ClearFocus()
	end)
	queryBox:SetScript("OnEditFocusLost", CommitQueryBox)
	return queryBox
end

local function EnsureOptionsPanel()
	if AuctionworthyOptionsFrame then
		return AuctionworthyOptionsFrame
	end

	local parent, info = MakeLanding(
		"AuctionworthyOptionsFrame",
		"Auctionworthy-Forever",
		"Auctionator prices. /worthy  ·  /worthy refresh  ·  /worthy help\nPick a category on the left."
	)

	local queryLabel = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	queryLabel:SetPoint("TOPLEFT", info, "BOTTOMLEFT", 0, -24)
	queryLabel:SetText("Crate Query")
	local queryBox = MakeQueryBox(parent, queryLabel)
	local queryNote = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	queryNote:SetPoint("TOPLEFT", queryLabel, "BOTTOMLEFT", 0, -16)
	queryNote:SetWidth(500)
	queryNote:SetJustifyH("LEFT")
	queryNote:SetText("Query plus one item link replies with the price. A number after the link (x10, *10, or 10) is that many.")
	parent:SetScript("OnShow", function()
		PaintQueryBox(queryBox)
	end)

	optionsCategory = RegisterCategory(parent)
	RegisterGeneralVertical(optionsCategory)
	RegisterTooltipVertical(optionsCategory)
	RegisterGatherVertical(optionsCategory)

	return parent
end

function Auctionworthy:EnsureOptionsPanel()
	return EnsureOptionsPanel()
end

function Auctionworthy:SyncSetting(key, value)
	if type(key) ~= "string" then
		return
	end
	if Settings and Settings.GetSetting then
		local setting = Settings.GetSetting("Auctionworthy_" .. key)
		if type(setting) == "table" and setting.SetValue then
			pcall(setting.SetValue, setting, value)
		end
	end
	ApplyOptionSideEffects(key)
end

function Auctionworthy:OpenOptions()
	EnsureOptionsPanel()
	if optionsCategory and Settings and Settings.OpenToCategory and optionsCategory.GetID then
		local ok = pcall(Settings.OpenToCategory, optionsCategory:GetID())
		if ok then
			return
		end
	end
	if InterfaceOptionsFrame_OpenToCategory and AuctionworthyOptionsFrame then
		InterfaceOptionsFrame_OpenToCategory(AuctionworthyOptionsFrame)
		InterfaceOptionsFrame_OpenToCategory(AuctionworthyOptionsFrame)
	end
end
