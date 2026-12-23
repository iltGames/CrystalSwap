-- Run with lua5.1 tests/CrystalSwapTests.lua
local now, timers, panel, buttons, calls, rows = 0, {}, nil, {}, {}, {}
local function noop() end
UISpecialFrames={}
local swaps, counts = nil, {}
local bags = {[11184]=0, [11188]=7, [11186]=35, [11185]=123}
C_Item = {GetItemCount=function(id, bank, charges)
    assert(bank == false and charges == false)
    return assert(bags[id])
end}
local widget = {
    SetFormattedText=function(self, fmt, value)
        counts[self.point[2].text:match("(%u%l+)|r to")] = string.format(fmt, value)
    end,
    UnregisterEvent=function(self,event) assert(self.event==event) self.event=nil end,
    GetName=function(self) return self.name end,
    SetBackdrop=noop, SetBackdropBorderColor=noop, SetHeight=noop, SetButtonState=noop,

    SetMovable=noop, EnableMouse=noop,
    StartMoving=function(self) self.dragging=true end,
    StopMovingOrSizing=function(self) self.dragging=false end,
    GetLeft=function() return 140 end, GetTop=function() return 700 end,
    SetFrameLevel=noop, SetTexture=noop, SetHighlightTexture=noop, RegisterForDrag=noop,
    SetShown=function(self,v) self.visible=v end, IsShown=function(self) return self.visible end,
    SetSize=noop, SetFrameStrata=noop, SetClampedToScreen=noop,
    SetPoint=function(self,...) self.point={...} end,
    SetColorTexture=noop, SetAllPoints=noop, SetText=function(self,text) self.text=text end, RegisterEvent=function(self,event) self.event=event end,
    ClearAllPoints=noop, CreateFontString=function(self) return setmetatable({},getmetatable(self)) end,
    CreateTexture=function(self) return self end,
    Hide=function(self) self.visible=false if self.OnHide then self:OnHide() end end, Show=function(self) self.visible=true end,
    Enable=function(self) self.enabled=true end, Disable=function(self) self.enabled=false end,
    SetScript=function(self,key,fn) self[key]=fn end,
}
local icon,cancel,closeButton
UIParent={GetLeft=function() return 0 end, GetTop=function() return 900 end}
Minimap={GetFrameLevel=function() return 1 end}
local controls={}
function CreateFrame(kind,name,parent)
    local w = setmetatable({}, {__index=widget})
    w.name=name
    if kind == "Frame" then
        if name=="CrystalSwapPanel" then panel=w end
        if panel and parent==panel and not swaps then swaps=w end
    elseif name=="CrystalSwapMinimapButton" then icon=w
    elseif name=="CrystalSwapCloseButton" then closeButton=w
    elseif #controls<9 then controls[#controls+1]=w
    else buttons[#buttons+1]=w end
    return w
end
function GetTime() return now end
C_Timer = { After=function(delay,fn) timers[#timers+1]={at=now+delay,fn=fn} end }
local function advance(seconds)
    now=now+seconds
    for i=#timers,1,-1 do
        if timers[i].at <= now then table.remove(timers,i).fn() end
    end
end
C_GossipInfo = {
    GetAvailableQuests=function() return {} end,
    GetActiveQuests=function() return {} end,
    GetOptions=function() return rows end,
    SelectOption=function(id, ...)
        assert(select("#",...)==0)
        calls[#calls+1]=id
    end,
}
SlashCmdList={}
local addon={}
assert(loadfile("Pylons.lua"))("CrystalSwap",addon)
assert(loadfile("CrystalSwap.lua"))("CrystalSwap",addon)
swaps:OnShow()
assert(swaps.event=="BAG_UPDATE_DELAYED")
assert(counts.Blue=="0 in bags" and counts.Yellow=="7 in bags")
assert(counts.Red=="35 in bags" and counts.Green=="123 in bags")
bags[11184]=10
swaps:OnEvent("BAG_UPDATE_DELAYED")
assert(counts.Blue=="10 in bags" and #calls==0)
swaps:OnHide()
assert(not swaps.event)
bags[11186]=0
swaps:OnShow()
assert(counts.Red=="0 in bags")
swaps:OnHide()
print("Crystal Swap passed: all four bag counts, inventory changes and reopening")
cancel=controls[3]
panel:OnEvent("PLAYER_LOGIN")
local yellow,red=buttons[1],buttons[2]
local function show(...)
    rows={}
    for i,id in ipairs({...}) do rows[i]={gossipOptionID=id} end
    panel:OnEvent("GOSSIP_SHOW")
end
local function close() panel:OnEvent("GOSSIP_CLOSED") end
local function expect(sequence)
    assert(table.concat(calls,",")==sequence, table.concat(calls,","))
    calls={}
end
for _,case in ipairs({{yellow,141525},{red,141527}}) do
    local button,id=case[1],case[2]
    show(11,139294,22)
    assert(panel.visible and button.enabled)
    button:OnClick()
    assert(not yellow.enabled and not red.enabled)
    red:OnClick()
    expect("139294")
    advance(1)
    yellow:OnClick()
    show(141527,141526,141525)
    button:OnClick()
    show(141525,141527)
    show(141525,141527)
    expect(tostring(id))
    button:OnClick()
    show(141525,141527)
    button:OnClick()
    expect(tostring(id))
    close()
    cancel:OnClick()
    advance(5)
end
show(139294)
yellow:OnClick()
show(141526,141527)
advance(1)
assert(not yellow.enabled and red.enabled)
yellow:OnClick()
show(141525)
expect("139294")
for _,stop in ipairs({
    close,
    function() show(7,8) end,
    function() show() end,
    function() show(139294,141525) end,
    function() advance(5) end,
}) do
    show(139294)
    red:OnClick()
    stop()
    assert(panel.visible)
    cancel:OnClick()
    show(141527)
    expect("139294")
    advance(5)
end
show(4,5)
assert(panel.visible)
show(139294)
rows={{gossipOptionID=123}}
yellow:OnClick()
expect("")
-- An old timeout must not cancel a newer request.
show(139294)
yellow:OnClick()
close()
cancel:OnClick()
advance(2)
show(139294)
red:OnClick()
advance(2.1)
show(141527)
expect("139294,139294,141527")
cancel:OnClick()
advance(5)
assert(red.enabled)
expect("")
-- Screenshot IDs indexed by source and destination in picker order.
local colors={"Blue","Yellow","Red","Green"}
local mainIds={139294,139292,139293,139291}
local destinations={
    {false,141525,141527,141526},
    {141533,false,141531,141532},
    {141529,141528,false,141530},
    {141536,141534,141535,false},
}
local function row(id,name) return {gossipOptionID=id,name=name} end
local function display(list)
    rows=list
    panel:OnEvent("GOSSIP_SHOW")
end
local function main()
    local list={}
    for i=4,1,-1 do
        list[#list+1]=row(mainIds[i],"Transmute "..colors[i].." Power Crystals")
    end
    display(list)
end
local function dest(i,j)
    return destinations[i][j]
end
local function submenu(i)
    local list={}
    for j=4,1,-1 do
        if i~=j then
            list[#list+1]=row(dest(i,j))
        end
    end
    display(list)
end
local n=0
for i=1,4 do
    for j=1,4 do
        if i~=j then
            n=n+1
            local b=buttons[n]
            main()
            assert(b.enabled)
            b:OnClick()
            b:OnClick()
            expect(tostring(mainIds[i]))
            submenu(i)
            b:OnClick()
            expect(tostring(dest(i,j)))
            close()
            cancel:OnClick()
            advance(5)
            submenu(i)
            assert(b.enabled)
            b:OnClick()
            expect(tostring(dest(i,j)))
            close()
            cancel:OnClick()
            advance(5)
        end
    end
end
assert(n==12 and #buttons==12)
display({row(139294,"Blue"),row(2,"Green"),row(3,"Green")})
assert(not buttons[10].enabled)
buttons[10]:OnClick()
expect("")
for _,list in ipairs({
    {row(141536),row(141529)}, -- mixed sources
    {row(141536),row(141536)}, -- duplicate
    {row(141529)}, -- same destination, wrong source
    {row(141534),row(999,"Transmute 10 Blue Power Crystals.")},
    {row(1,"Blue"),row(2,"Blue")},
    {row(1,"Red Power Crystals")},
    {row(1,"Where is the Blue Inn?")},
    {row(1,"Yellow to Blue")},
    {row(1,"Green to Blue or Red")},
}) do
    main()
    buttons[10]:OnClick()
    display(list)
    submenu(4)
    expect("139291")
    close()
    cancel:OnClick()
    advance(5)
end
main()
yellow:OnClick()
display({row(999,"Yellow"),row(141527,"Red")})
expect("139294")
local function preview()
    close()
    advance(5)
    if not panel.visible then icon:OnClick() end
    cancel:OnClick()
    assert(panel.visible and not cancel.visible)
end
n=0
for i=1,4 do
    for j=1,4 do
        if i~=j then
            n=n+1
            preview()
            buttons[n]:OnClick()
            buttons[n]:OnClick()
            assert(cancel.visible)
            icon:OnClick()
            assert(not panel.visible)
            advance(30)
            expect("")
            main()
            expect(tostring(mainIds[i]))
            submenu(i)
            submenu(i)
            expect(tostring(dest(i,j)))
            close()
            assert(panel.visible and cancel.visible)
            main()
            submenu(i)
            expect(mainIds[i]..","..dest(i,j))
            main()
            submenu(i)
            expect("")
        end
    end
end
preview()
yellow:OnClick()
advance(900)
show(123)
show(139294)
expect("")
close()
panel:OnEvent("PLAYER_LEAVING_WORLD")
panel:OnEvent("PLAYER_LOGIN")
main()
submenu(1)
expect("139294,141525")
close()
assert(panel.visible)
closeButton:OnClick()
assert(not panel.visible)
main()
assert(panel.visible)
cancel:OnClick()
submenu(1)
expect("139294")
close()
main()
expect("")
advance(5)
red:OnClick()
submenu(1)
close()
main()
submenu(1)
expect("139294,141527,139294,141527")
close()
main()
advance(5)
submenu(1)
main()
expect("139294")
preview()
yellow:OnClick()
advance(100)
red:OnClick()
advance(201)
show(141527,141525)
expect("141527")
preview()
buttons[10]:OnClick()
show(139294)
main()
expect("")
preview()
panel:OnDragStart()
assert(panel.dragging)
panel:OnDragStop()
assert(not panel.dragging and CrystalSwapPosition.x==140 and CrystalSwapPosition.y==-200)
icon:OnClick()
icon:OnClick()
assert(panel.point[4]==140 and panel.point[5]==-200)
main()
assert(panel.point[4]==140 and panel.point[5]==-200)
SlashCmdList.CRYSTALSWAPRESET()
assert(not CrystalSwapPosition and panel.point[1]=="CENTER")
expect("")
print("Crystal Swap passed: all 12 sticky routes, close, clear, change, timeout, movement and safety cases")

local current,offers,enough,choices
C_GossipInfo.GetAvailableQuests=function() return offers or {} end
GameTooltip={
    SetOwner=function(self,owner) self.owner=owner end,
    IsOwned=function(self,owner) return self.owner==owner end,
    SetItemByID=function(self,id) self.item=id end,
    Show=widget.Show, Hide=widget.Hide,
}
local items={11566,11562,11563,11567,11564,11565}
local function fire(e) panel:OnEvent(e) end
local saved={source='Blue',target='Red'}
CrystalSwapChoice=saved
local chosen,completed,rewards=0,0,0
GetQuestID=function() return current end
GetNumQuestChoices=function() return choices or 0 end
IsQuestCompletable=function() return enough end
CompleteQuest=function() completed=completed+1 end
GetQuestReward=function(arg) assert(arg==0) rewards=rewards+1 end
C_GossipInfo.SelectAvailableQuest=function(id) assert(id==current) chosen=chosen+1 end
C_GossipInfo.GetOptions=function() return {} end
GetAvailableQuestInfo=function(i) return false,0,true,false,offers[i].questID end
GetNumAvailableQuests=function() return #offers end
SelectAvailableQuest=function(i) assert(i==2) chosen=chosen+1 end
CrystalSwapPylon=999
fire('PLAYER_LOGIN') assert(not CrystalSwapPylon)
controls[2]:OnClick()
for i,id in ipairs({4385,4381,4382,4386,4383,4384}) do
    controls[3+i]:OnEnter()
    assert(GameTooltip.visible and GameTooltip.item==items[i])
    controls[3+i]:OnLeave()
    assert(not GameTooltip.visible and not CrystalSwapPylon)
    advance(2)
    current=id
    offers={{questID=123},{questID=id}}
    local event=i%2==0 and 'QUEST_GREETING' or 'GOSSIP_SHOW'
    fire(event)
    assert(chosen==i-1)
    controls[3+i]:OnClick()
    assert(CrystalSwapPylon==id and controls[3+i].outline.visible)
    fire(event)
    assert(chosen==i)
    fire('GOSSIP_CLOSED')
    enough=false fire('QUEST_PROGRESS') assert(completed==i-1)
    enough=true fire('QUEST_PROGRESS') fire('QUEST_PROGRESS') assert(completed==i)
    current=999 fire('QUEST_COMPLETE') assert(rewards==i-1)
    current=id choices=1 fire('QUEST_COMPLETE') assert(rewards==i-1)
    choices=0 fire('QUEST_COMPLETE') fire('QUEST_COMPLETE') assert(rewards==i)
    fire('QUEST_TURNED_IN') fire('QUEST_FINISHED')
    fire(event) assert(chosen==i) fire('GOSSIP_CLOSED')
    controls[3]:OnClick() assert(CrystalSwapChoice==saved and not CrystalSwapPylon)
end
advance(5)
fire('QUEST_PROGRESS') fire('QUEST_COMPLETE') assert(rewards==6 and completed==6)
CrystalSwapPylon=4384
fire('PLAYER_LOGIN')
fire('QUEST_COMPLETE') assert(rewards==7)
fire('QUEST_FINISHED')
advance(5)
offers={{questID=4382}}
fire('GOSSIP_SHOW') assert(chosen==6)
fire('GOSSIP_CLOSED')
assert(UISpecialFrames[1]==panel.name)
for i=1,2 do
    controls[i]:OnClick()
    assert(panel:IsShown())
    panel:Hide()
    fire('GOSSIP_CLOSED')
    assert(not panel:IsShown())
    assert(CrystalSwapChoice==saved and CrystalSwapPylon==4384)
    icon:OnClick()
    assert(panel:IsShown())
end
print("Crystal Swap passed: six pylon rewards, tooltips, Escape and independent selections")
