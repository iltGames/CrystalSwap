local _, addon = ...
local TIMEOUT, CLICK_GUARD = 4, 0.6
local panel = CreateFrame("Frame", "CrystalSwapPanel", UIParent, "BackdropTemplate")
table.insert(UISpecialFrames, panel:GetName())
panel:SetSize(394, 298)
panel:SetFrameStrata("DIALOG")
panel:SetClampedToScreen(true)
panel:Hide()

panel:SetBackdrop({
    bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
    edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
    tile = true, tileSize = 32, edgeSize = 28,
    insets = { left=7, right=7, top=7, bottom=7 },
})
local crystalIcon = "Interface\\Icons\\INV_Misc_Gem_Crystal_02"
local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
title:SetPoint("TOP", 0, -16)
for _, y in ipairs({ -80, -248 }) do
    local divider = panel:CreateTexture(nil, "ARTWORK")
    divider:SetPoint("TOPLEFT", 18, y)
    divider:SetPoint("TOPRIGHT", -18, y)
    divider:SetHeight(1)
    divider:SetColorTexture(0.85, 0.62, 0.25, 0.55)
end

local colors = { "Blue", "Yellow", "Red", "Green" }
local tint = { Blue="70baff", Yellow="ffdf55", Red="ff6868", Green="68eb84" }
local buttons = {}
local swaps = CreateFrame("Frame", nil, panel)
local pylons = CreateFrame("Frame", nil, panel)
for _, page in ipairs({swaps, pylons}) do
    page:SetPoint("TOPLEFT", 0, -34)
    page:SetPoint("BOTTOMRIGHT")
end
local showingPylons = false
local function tab(text, x)
    local button = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    button:SetPoint("TOP", x, -45)
    button:SetSize(170, 28)
    button:SetText(text)
    return button
end
local swapTab, pylonTab = tab("Crystal Swaps", -89), tab("Pylons", 89)
local pylonButtons = {}
local menu, options, pending
local unlockAt = 0
local visible, dialogueOpen = false, false
local moving
local function positionPanel()
    if moving then return end
    panel:ClearAllPoints()
    local pos = CrystalSwapPosition
    if type(pos) == "table" and type(pos.x) == "number" and type(pos.y) == "number" then
        panel:SetPoint("TOPLEFT", UIParent, "TOPLEFT", pos.x, pos.y)
    elseif showingPylons and QuestFrame and QuestFrame:IsShown() then
        panel:SetPoint("TOPLEFT", QuestFrame, "TOPRIGHT", 8, -32)
    elseif not menu and not (showingPylons and GossipFrame and GossipFrame:IsShown()) then
        panel:SetPoint("CENTER", UIParent, "CENTER")
    elseif GossipFrame then
        panel:SetPoint("TOPLEFT", GossipFrame, "TOPRIGHT", 8, -32)
    else
        panel:SetPoint("CENTER", UIParent, "CENTER", 180, 0)
    end
end

panel:SetMovable(true)
panel:EnableMouse(true)
panel:RegisterForDrag("LeftButton")
panel:SetScript("OnDragStart", function(self)
    moving = true
    self:StartMoving()
end)
local function finishMove(self)
    if not moving then return end
    self:StopMovingOrSizing()
    moving = nil
    local x, y = self:GetLeft(), self:GetTop()
    if x and y then
        CrystalSwapPosition = { x=x-UIParent:GetLeft(), y=y-UIParent:GetTop() }
    end
    positionPanel()
end
panel:SetScript("OnDragStop", finishMove)
panel:SetScript("OnHide", function(self)
    -- Escape hides the frame directly, bypassing the minimap toggle.
    if not self:IsShown() then visible = false end
    finishMove(self)
end)

SLASH_CRYSTALSWAPRESET1 = "/cswapreset"
SlashCmdList.CRYSTALSWAPRESET = function()
    finishMove(panel)
    CrystalSwapPosition = nil
    positionPanel()
end

local cancel = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
cancel:SetSize(78, 24)
cancel:SetPoint("BOTTOMRIGHT", -18, 16)
cancel:SetText("Clear")
local status = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
status:SetPoint("LEFT", panel, "BOTTOMLEFT", 20, 28)

local icon = CreateFrame("Button", "CrystalSwapMinimapButton", Minimap)
icon:SetSize(32, 32)
icon:SetFrameStrata("MEDIUM")
icon:SetFrameLevel(Minimap:GetFrameLevel() + 8)
icon:SetPoint("CENTER", Minimap, "CENTER", -64, -46)
icon:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
local gem = icon:CreateTexture(nil, "ARTWORK")
gem:SetSize(20, 20)
gem:SetPoint("CENTER", -1, 1)
gem:SetTexture(crystalIcon)
local border = icon:CreateTexture(nil, "OVERLAY")
border:SetSize(54, 54)
border:SetPoint("TOPLEFT")
border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
local marker = icon:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
marker:SetPoint("BOTTOMRIGHT", 1, -2)
marker:SetText("!")
icon:RegisterForDrag("LeftButton")
icon:SetScript("OnDragStart", function(self)
    self:SetScript("OnUpdate", function()
        local x, y = GetCursorPosition()
        local cx, cy = Minimap:GetCenter()
        local scale = Minimap:GetEffectiveScale()
        x, y = x / scale - cx, y / scale - cy
        local distance = math.sqrt(x*x + y*y)
        if distance < 1 then return end
        local factor = (Minimap:GetWidth() / 2 + 2) / distance
        self:ClearAllPoints()
        self:SetPoint("CENTER", Minimap, "CENTER", x * factor, y * factor)
    end)
end)
icon:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)

-- The same destination has a different gossip ID for each source.
local menus = {
    main   = { Blue=139294, Red=139293, Yellow=139292, Green=139291 },
    Blue   = { Red=141527, Green=141526, Yellow=141525 },
    Red    = { Green=141530, Blue=141529, Yellow=141528 },
    Yellow = { Blue=141533, Green=141532, Red=141531 },
    Green  = { Blue=141536, Red=141535, Yellow=141534 },
}
local byID = {}
for page, entries in pairs(menus) do
    for color, id in pairs(entries) do
        byID[id] = {page=page, color=color}
    end
end

local function readMenu()
    local page, ids = nil, {}
    for _, row in ipairs(C_GossipInfo.GetOptions() or {}) do
        local id = row.gossipOptionID
        local entry = byID[id]
        if entry then
            -- Reject mixed menus and duplicate IDs, even if the target is present.
            if (page and page ~= entry.page) or ids[entry.color] then return end
            page = entry.page
            ids[entry.color] = id
        end
    end
    return page, ids
end

local function colored(color)
    return "|cff" .. tint[color] .. color .. "|r"
end

local function render()
    local choice = CrystalSwapChoice
    local recipe = addon.recipes[CrystalSwapPylon]
    marker:SetShown(choice ~= nil or recipe ~= nil)
    if not visible then panel:Hide() return end
    swaps:SetShown(not showingPylons)
    pylons:SetShown(showingPylons)
    swapTab:SetButtonState(showingPylons and "NORMAL" or "PUSHED", not showingPylons)
    pylonTab:SetButtonState(showingPylons and "PUSHED" or "NORMAL", showingPylons)
    title:SetText("|T" .. crystalIcon .. ":22|t " .. (pending and "Please wait..." or "Crystal Swap"))
    panel:Show()
    if showingPylons then
        cancel:SetShown(recipe ~= nil)
        status:SetText(recipe and ("Auto turn-in: Crystal " .. recipe[2])
            or "Choose a reward for each pylon opening")
        for id, button in pairs(pylonButtons) do
            local selected = id == CrystalSwapPylon
            button.outline:SetShown(selected)
            button:SetText((selected and "|TInterface\\Buttons\\UI-CheckBox-Check:18|t" or "")
                .. "Crystal " .. addon.recipes[id][2])
        end
        return
    end
    cancel:SetShown(choice ~= nil)
    status:SetText(choice and ("Each opening: " .. colored(choice.source) .. " to " .. colored(choice.target))
        or "Choose a swap for each crystal opening")
    for _, route in ipairs(buttons) do
        local selected = choice and choice.source == route.source and choice.target == route.target
        route.outline:SetShown(selected == true)
        route.button:SetText((selected and "|TInterface\\Buttons\\UI-CheckBox-Check:20|t" or "")
            .. colored(route.target))
        local available = not menu or (menu == "main" and options[route.source])
            or (menu == route.source and options[route.target])
        if available and not pending and GetTime() >= unlockAt then
            route.button:Enable()
        else
            route.button:Disable()
        end
    end
end

swapTab:SetScript("OnClick", function()
    showingPylons = false
    render()
end)
pylonTab:SetScript("OnClick", function()
    showingPylons = true
    render()
end)
cancel:SetScript("OnClick", function()
    if showingPylons then
        CrystalSwapPylon = nil
    else
        CrystalSwapChoice = nil
        pending = nil
    end
    render()
end)
local function togglePanel()
    visible = not visible
    if visible then positionPanel() end
    render()
end
icon:SetScript("OnClick", togglePanel)
local closeButton = CreateFrame("Button", "CrystalSwapCloseButton", panel, "UIPanelCloseButton")
closeButton:SetPoint("TOPRIGHT", -6, -6)
closeButton:SetScript("OnClick", togglePanel)
icon:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText("Crystal Swap")
    local choice = CrystalSwapChoice
    if choice then
        GameTooltip:AddLine("Each opening: " .. choice.source .. " to " .. choice.target)
    end
    local recipe = addon.recipes[CrystalSwapPylon]
    if recipe then GameTooltip:AddLine("Pylon auto turn-in: Crystal " .. recipe[2]) end
    GameTooltip:AddLine("Click to toggle the picker. Drag to move.", 1, 1, 1)
    GameTooltip:Show()
end)
icon:SetScript("OnLeave", function() GameTooltip:Hide() end)

local function choose(source, target, opening)
    if pending or (not opening and GetTime() < unlockAt) then return end
    if not menu then
        CrystalSwapChoice = {source=source, target=target}
        render()
        return
    end
    if menu ~= "main" and menu ~= source then return end
    local key = menu == "main" and source or target
    local current, ids = readMenu()
    if current ~= menu or not ids[key] or ids[key] ~= options[key] then
        menu, options = current, ids
        render()
        return
    end

    CrystalSwapChoice = {source=source, target=target}
    local request = { source=source, target=target, navigating=menu == "main" }
    pending = request
    unlockAt = GetTime() + CLICK_GUARD
    render()
    C_Timer.After(CLICK_GUARD, render)
    C_Timer.After(TIMEOUT, function()
        if pending == request then
            pending = nil
            menu, options = readMenu()
            render()
        end
    end)
    C_GossipInfo.SelectOption(ids[key])
end

local function choiceButton(parent, x, y, width)
    local button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    button:SetSize(width, 32)
    button:SetPoint("TOPLEFT", x, y)
    local outline = CreateFrame("Frame", nil, button, "BackdropTemplate")
    outline:SetPoint("TOPLEFT", -3, 3)
    outline:SetPoint("BOTTOMRIGHT", 3, -3)
    outline:SetBackdrop({ edgeFile="Interface\\Tooltips\\UI-Tooltip-Border", edgeSize=14 })
    outline:SetBackdropBorderColor(1, 0.8, 0.15)
    outline:EnableMouse(false)
    button.outline = outline
    return button
end

local function hideRewardTooltip(self)
    if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
end

for i, row in ipairs(addon.pylons) do
    local y = -52 - (i-1)*54
    local label = pylons:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    label:SetPoint("LEFT", pylons, "TOPLEFT", 20, y-20)
    label:SetText(row[1])
    for col = 2, 3 do
        local recipe = row[col]
        local button = choiceButton(pylons, 76 + (col-2)*152, y, 145)
        local cost = pylons:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        cost:SetPoint("TOP", button, "BOTTOM", 0, -2)
        cost:SetText("10 " .. colored(recipe[3]) .. " + 10 " .. colored(recipe[4]))
        button:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetItemByID(recipe.itemID)
            GameTooltip:Show()
        end)
        button:SetScript("OnLeave", hideRewardTooltip)
        button:SetScript("OnHide", hideRewardTooltip)
        button:SetScript("OnClick", function()
            CrystalSwapPylon = recipe[1]
            render()
            addon.selectPylonQuest()
        end)
        pylonButtons[recipe[1]] = button
    end
end

local crystalIDs = { Blue=11184, Green=11185, Red=11186, Yellow=11188 }
local bagCounts = {}
local function addRow(source, row)
    local label = swaps:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    local y = -54 - (row - 1) * 40
    label:SetPoint("RIGHT", swaps, "TOPLEFT", 83, y - 9)
    label:SetText(colored(source) .. " to")
    local count = swaps:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    count:SetPoint("TOPRIGHT", label, "BOTTOMRIGHT", 0, -2)
    bagCounts[source] = count
    local x = 94
    for _, color in ipairs(colors) do
        if color ~= source then
            local target = color
            local button = choiceButton(swaps, x, y, 90)
            button:SetScript("OnClick", function() choose(source, target) end)
            buttons[#buttons+1] = { button=button, outline=button.outline, source=source, target=target }
            x = x + 96
        end
    end
end
for row, source in ipairs(colors) do addRow(source, row) end

local function updateBagCounts()
    for color, count in pairs(bagCounts) do
        count:SetFormattedText("%d in bags", C_Item.GetItemCount(crystalIDs[color], false, false))
    end
end
swaps:SetScript("OnShow", function(self)
    self:RegisterEvent("BAG_UPDATE_DELAYED")
    updateBagCounts()
end)
swaps:SetScript("OnEvent", updateBagCounts)
swaps:SetScript("OnHide", function(self)
    self:UnregisterEvent("BAG_UPDATE_DELAYED")
end)

panel:RegisterEvent("GOSSIP_SHOW")
panel:RegisterEvent("GOSSIP_CLOSED")
panel:RegisterEvent("PLAYER_LEAVING_WORLD")
panel:RegisterEvent("PLAYER_LOGIN")
for _, event in ipairs({"QUEST_GREETING", "QUEST_PROGRESS", "QUEST_COMPLETE", "QUEST_DETAIL",
    "QUEST_FINISHED", "QUEST_TURNED_IN"}) do
    panel:RegisterEvent(event)
end
panel:SetScript("OnEvent", function(_, event)
    if addon.pylonEvent(event) then
        if not visible or not showingPylons then
            showingPylons, visible = true, true
            positionPanel()
        end
        render()
        return
    end
    if event:match("^QUEST_") then return end
    if event == "PLAYER_LOGIN" then
        local choice = CrystalSwapChoice
        if type(choice) ~= "table" or not tint[choice.source]
            or not menus[choice.source][choice.target] then
            CrystalSwapChoice = nil
        end
        render()
        return
    end
    if event ~= "GOSSIP_SHOW" then
        dialogueOpen = false
        menu, options, pending = nil, nil, nil
        render()
        return
    end

    -- Only a close followed by a new opening can reuse the saved choice.
    local opening = not dialogueOpen
    dialogueOpen = true
    menu, options = readMenu()
    if opening and menu then
        showingPylons = false
        if not visible then
            visible = true
            positionPanel()
        end
        local choice = CrystalSwapChoice
        if choice and ((menu == "main" and options[choice.source]) or
            (menu == choice.source and options[choice.target])) then
            choose(choice.source, choice.target, true)
            return
        end
    end
    if pending and pending.navigating and menu == pending.source and options[pending.target] then
        pending.navigating = false
        C_GossipInfo.SelectOption(options[pending.target])
        return
    end
    pending = nil
    render()
end)

SLASH_CRYSTALSWAP1 = "/cswapids"
SlashCmdList.CRYSTALSWAP = function()
    addon.printPylonIDs()
    for _, row in ipairs(C_GossipInfo.GetOptions() or {}) do
        print(tostring(row.gossipOptionID), row.name or "")
    end
end
