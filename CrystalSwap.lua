local TIMEOUT, CLICK_GUARD = 4, 0.6
local panel = CreateFrame("Frame", nil, UIParent)
panel:SetSize(326, 222)
panel:SetFrameStrata("DIALOG")
panel:SetClampedToScreen(true)
panel:Hide()

local background = panel:CreateTexture(nil, "BACKGROUND")
background:SetAllPoints()
background:SetColorTexture(0.04, 0.05, 0.09, 0.96)
local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
title:SetPoint("TOP", 0, -10)

local colors = { "Blue", "Yellow", "Red", "Green" }
local tint = { Blue="70baff", Yellow="ffdf55", Red="ff6868", Green="68eb84" }
local buttons = {}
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
    elseif not menu then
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
panel:SetScript("OnHide", finishMove)

SLASH_CRYSTALSWAPRESET1 = "/cswapreset"
SlashCmdList.CRYSTALSWAPRESET = function()
    finishMove(panel)
    CrystalSwapPosition = nil
    positionPanel()
end

local cancel = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
cancel:SetSize(78, 24)
cancel:SetPoint("BOTTOMRIGHT", -9, 8)
cancel:SetText("Clear")
local status = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
status:SetPoint("BOTTOMLEFT", 10, 14)

local icon = CreateFrame("Button", "CrystalSwapMinimapButton", Minimap)
icon:SetSize(32, 32)
icon:SetFrameStrata("MEDIUM")
icon:SetFrameLevel(Minimap:GetFrameLevel() + 8)
icon:SetPoint("CENTER", Minimap, "CENTER", -64, -46)
icon:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
local gem = icon:CreateTexture(nil, "ARTWORK")
gem:SetSize(20, 20)
gem:SetPoint("CENTER", -1, 1)
gem:SetTexture("Interface\\Icons\\INV_Misc_Gem_Crystal_02")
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

local function render()
    local choice = CrystalSwapChoice
    marker:SetShown(choice ~= nil)
    if not visible then panel:Hide() return end
    cancel:SetShown(choice ~= nil)
    status:SetText(choice and ("Each opening: " .. choice.source .. " to " .. choice.target)
        or "Choose a swap for each crystal opening")
    title:SetText(pending and "Please wait..." or "Crystal Swap")
    for _, route in ipairs(buttons) do
        local available = not menu or (menu == "main" and options[route.source])
            or (menu == route.source and options[route.target])
        if available and not pending and GetTime() >= unlockAt then
            route.button:Enable()
        else
            route.button:Disable()
        end
    end
    panel:Show()
end

cancel:SetScript("OnClick", function()
    CrystalSwapChoice = nil
    pending = nil
    render()
end)
local function togglePanel()
    visible = not visible
    if visible then positionPanel() end
    render()
end
icon:SetScript("OnClick", togglePanel)
local closeButton = CreateFrame("Button", "CrystalSwapCloseButton", panel, "UIPanelCloseButton")
closeButton:SetPoint("TOPRIGHT", -1, -1)
closeButton:SetScript("OnClick", togglePanel)
icon:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText("Crystal Swap")
    local choice = CrystalSwapChoice
    if choice then
        GameTooltip:AddLine("Each opening: " .. choice.source .. " to " .. choice.target)
    end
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

local function colored(color)
    return "|cff" .. tint[color] .. color .. "|r"
end

local function addRow(source, row)
    local label = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    local y = -32 - (row - 1) * 38
    label:SetPoint("LEFT", panel, "TOPLEFT", 10, y - 16)
    label:SetText(colored(source) .. " to")
    local x = 86
    for _, color in ipairs(colors) do
        if color ~= source then
            local target = color
            local button = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
            button:SetSize(76, 32)
            button:SetPoint("TOPLEFT", x, y)
            button:SetText(colored(target))
            button:SetScript("OnClick", function() choose(source, target) end)
            buttons[#buttons+1] = { button=button, source=source, target=target }
            x = x + 78
        end
    end
end
for row, source in ipairs(colors) do addRow(source, row) end

panel:RegisterEvent("GOSSIP_SHOW")
panel:RegisterEvent("GOSSIP_CLOSED")
panel:RegisterEvent("PLAYER_LEAVING_WORLD")
panel:RegisterEvent("PLAYER_LOGIN")
panel:SetScript("OnEvent", function(_, event)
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
    for _, row in ipairs(C_GossipInfo.GetOptions() or {}) do
        print(tostring(row.gossipOptionID), row.name or "")
    end
end
