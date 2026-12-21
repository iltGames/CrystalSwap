local _, addon = ...

-- Repeatable quest IDs, not gossip option IDs. Each recipe takes ten of each color.
addon.pylons = {
    { "North", {4385, "Charge", "Red", "Yellow", itemID=11566}, {4381, "Restore", "Yellow", "Green", itemID=11562} },
    { "East",  {4382, "Force", "Green", "Blue", itemID=11563}, {4386, "Spire", "Blue", "Yellow", itemID=11567} },
    { "West",  {4383, "Ward", "Red", "Green", itemID=11564}, {4384, "Yield", "Red", "Blue", itemID=11565} },
}
local recipes = {}
for _, row in ipairs(addon.pylons) do
    for i = 2, 3 do recipes[row[i][1]] = row[i] end
end
addon.recipes = recipes

-- Gossip uses quest IDs, whereas a quest greeting uses one-based indices.
local function visitOffers(event, visit)
    if event == "GOSSIP_SHOW" then
        for _, q in ipairs(C_GossipInfo.GetActiveQuests() or {}) do
            visit(q.questID, C_GossipInfo.SelectActiveQuest, q.questID)
        end
        for _, q in ipairs(C_GossipInfo.GetAvailableQuests() or {}) do
            visit(q.questID, C_GossipInfo.SelectAvailableQuest, q.questID)
        end
    elseif event == "QUEST_GREETING" then
        if GetActiveQuestID then
            for i = 1, GetNumActiveQuests() do
                visit(GetActiveQuestID(i), SelectActiveQuest, i)
            end
        end
        if GetAvailableQuestInfo then
            for i = 1, GetNumAvailableQuests() do
                local id = select(5, GetAvailableQuestInfo(i))
                visit(id, SelectAvailableQuest, i)
            end
        end
    end
end

local page, attempted, completing, claimed
local nextClaim = 0
function addon.selectPylonQuest()
    if not page or claimed or GetTime() < nextClaim then return end
    local wanted = CrystalSwapPylon
    if not recipes[wanted] then return end
    -- A pylon can open directly to progress or the fixed reward pane.
    -- Recheck the live quest even when selection came from a picker click.
    if page == "QUEST_PROGRESS" or page == "QUEST_COMPLETE" then
        if GetQuestID() ~= wanted or (completing and completing ~= wanted) then return end
        if page == "QUEST_PROGRESS" then
            if not completing and IsQuestCompletable() then
                completing = wanted
                CompleteQuest()
            end
        elseif GetNumQuestChoices() == 0 then
            claimed = true
            nextClaim = GetTime() + 0.6
            GetQuestReward(0)
        end
        return
    end
    if attempted or completing then return end
    local action, arg
    visitOffers(page, function(id, selectQuest, index)
        if id == wanted then action, arg = selectQuest, index end
    end)
    if action then
        attempted = wanted
        action(arg)
    end
end

function addon.pylonEvent(event)
    if event == "PLAYER_LOGIN" then
        if not recipes[CrystalSwapPylon] then CrystalSwapPylon = nil end
    elseif event == "PLAYER_LEAVING_WORLD" or event == "QUEST_FINISHED" or
        event == "QUEST_TURNED_IN" then
        page, attempted, completing, claimed = nil, nil, nil, nil
    elseif event == "GOSSIP_CLOSED" then
        -- Closing gossip can be part of opening the quest progress pane.
        if page == "GOSSIP_SHOW" then page, attempted = nil, nil end
    elseif event == "GOSSIP_SHOW" or event == "QUEST_GREETING" then
        local found = false
        visitOffers(event, function(id) if recipes[id] then found = true end end)
        page = event
        if found then
            addon.selectPylonQuest()
            return true
        end
    elseif event == "QUEST_PROGRESS" or event == "QUEST_COMPLETE" or event == "QUEST_DETAIL" then
        page = nil
        local id = GetQuestID()
        if not recipes[id] then return end
        if event ~= "QUEST_DETAIL" then
            page = event
            addon.selectPylonQuest()
        end
        return true
    end
end

function addon.printPylonIDs()
    visitOffers(page or "GOSSIP_SHOW", function(id) print("Quest offer", id) end)
    local id = GetQuestID()
    if id and id > 0 then print("Current quest", id) end
end
