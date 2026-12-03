local S = Interfacer_S

function S.CollectHoverNodes(rootW, outList, depth, withGlow)
    if not rootW or (depth and depth > 5) then return end
    local d = (depth or 0) + 1
    if rootW.GetNamedChildren then
        local ok, chs = pcall(function() return rootW:GetNamedChildren() end)
        if ok and type(chs) == "table" then
            for _, ch in pairs(chs) do
                local cn = ch.GetName and ch:GetName() or ""
                if cn ~= "TrigZone_Quest" and cn ~= "TrigZone_Emotes" then
                    local low = string.lower(cn)
                    if low == "highlight" or low == "over" or (withGlow and low == "glow") then
                        table.insert(outList, ch)
                    end
                    S.CollectHoverNodes(ch, outList, d, withGlow)
                end
            end
        end
    end
end

S.appliedPanelFade = setmetatable({}, { __mode = "k" })
function S.ApplyPanelOpacity(w, value)
    if not w then return end
    if S.appliedPanelFade[w] == value then
        if value >= 1.0 or not w.GetFade then return end
        local ok, cur = pcall(function() return w:GetFade() end)
        if ok and type(cur) == "number" and cur <= value + 0.01 then return end
    end
    S.appliedPanelFade[w] = value
    pcall(function() w:SetFade(value) end)
end

function S.DiscoverQuestAndEmotesWidgets()
    if not stateMainForm then return end
    if #S.questTargetWidgets > 0 and #S.emotesTargetWidgets > 0 then return end
    local qMap, eMap, qList, eList = {}, {}, {}, {}
    local function AddW(w, map, list)
        if w and not map[w] then
            map[w] = true
            local bp = w.GetPlacementPlain and w:GetPlacementPlain()
            local item = {
                btn = w,
                hoverNodes = {},
                baseW = (bp and bp.sizeX and bp.sizeX > 8) and bp.sizeX or 32,
                baseH = (bp and bp.sizeY and bp.sizeY > 8) and bp.sizeY or 32
            }
            S.CollectHoverNodes(w, item.hoverNodes, 0)
            item.nextScanMs = (common and common.GetAbsTimeMs and common.GetAbsTimeMs() or 0) + 2000
            table.insert(list, item)
        end
    end

    local qt = stateMainForm:GetChildUnchecked("QuestTracker", false) or stateMainForm:GetChildUnchecked("ContextQuestTracker", false)
    if qt then
        local mp = qt:GetChildUnchecked("MainPanel", false) or qt:GetChildUnchecked("MainPanel", true)
        local tb = (mp and (mp:GetChildUnchecked("ToolbarPanel", false) or mp:GetChildUnchecked("ToolbarPanel", true)))
                   or qt:GetChildUnchecked("ToolbarPanel", true)
        if tb then AddW(tb, qMap, qList) end
    end

    local cl = stateMainForm:GetChildUnchecked("ChatLog", false) or stateMainForm:GetChildUnchecked("ContextChatLog", false) or stateMainForm:GetChildUnchecked("Chat", false)
    if cl then
        S.chatLogWidget = cl
        local area = cl:GetChildUnchecked("Area", false) or cl:GetChildUnchecked("Area", true)
        if area then S.chatLogAreaWidget = area end
        local dock = cl:GetChildUnchecked("Dock", false) or cl:GetChildUnchecked("Dock", true)
        if dock then
            if S.genCfg.hideEmotesPanel then
                pcall(function() dock:SetPriority(1) end)
            end
            AddW(dock, eMap, eList)
        end
    end

    if #qList > 0 then S.questTargetWidgets = qList end
    if #eList > 0 then S.emotesTargetWidgets = eList end
end

S.HIDDEN_FADE = 0.01
function S.ApplyPanelFade(w, wantShown)
    S.ApplyPanelOpacity(w, wantShown and 1.0 or S.HIDDEN_FADE)
end

S.CHAT_STANDARD = 28
S.CHAT_SCALE = 1.2
S.CHAT_ZONE_PX = 10
S.CHAT_SNAP_MS = 170
S.CHAT_SLIDE_MS = 150
S.CHAT_WANT_HOLD_MS = 220
S.CHAT_FLIP_MS = 400
S.chatTweens = {}
S.chatStickState = {
    attached = false, lastPanelPosX = 0,
    lastPanelChangeMs = 0, magnetDone = false,
    wantTarget = S.CHAT_STANDARD, wantPending = nil, wantPendingMs = 0,
    lastFlipMs = 0
}

function S.GetChatPanelWidget()
    local area = S.chatLogAreaWidget
    if not area then return nil end
    local ok, panel = pcall(function() return area:GetChildUnchecked("Panel02", true) end)
    if ok and panel then return panel end
    return nil
end

local function SetChatPosX(w, value)
    local ok, pl = pcall(function() return w:GetPlacementPlain() end)
    if not ok or not pl then return end
    w:SetPlacementPlain({
        alignX = pl.alignX, alignY = pl.alignY,
        posX = value, posY = pl.posY,
        highPosX = pl.highPosX, highPosY = pl.highPosY,
        sizeX = pl.sizeX, sizeY = pl.sizeY
    })
end

local function TweenActive(w)
    for _, tw in ipairs(S.chatTweens) do
        if tw.w == w then return true end
    end
    return false
end

local function TweenChatPosX(w, to, durMs)
    local ok, pl = pcall(function() return w:GetPlacementPlain() end)
    if not ok or not pl or math.abs(pl.posX - to) < 0.01 then return end
    for k = #S.chatTweens, 1, -1 do
        if S.chatTweens[k].w == w then table.remove(S.chatTweens, k) end
    end
    S.chatTweens[#S.chatTweens + 1] = {
        w = w, from = pl.posX, to = to,
        t0 = common.GetAbsTimeMs(), dur = math.max(1, durMs)
    }
end

function S.StepChatTweens()
    if #S.chatTweens == 0 then return end
    local now = common.GetAbsTimeMs()
    for k = #S.chatTweens, 1, -1 do
        local tw = S.chatTweens[k]
        local t = (now - tw.t0) / tw.dur
        if t >= 1 then
            SetChatPosX(tw.w, tw.to)
            table.remove(S.chatTweens, k)
        else
            local e = t * t * (3 - 2 * t)
            SetChatPosX(tw.w, tw.from + (tw.to - tw.from) * e)
        end
    end
end

function S.ApplyChatStick(showEmotes)
    local area = S.chatLogAreaWidget
    local panel = S.GetChatPanelWidget()
    if not area or not panel then return end
    local okP, ppl = pcall(function() return panel:GetPlacementPlain() end)
    local okA, apl = pcall(function() return area:GetPlacementPlain() end)
    if not okP or not okA or not ppl or not apl then return end

    local st = S.chatStickState
    local now = common.GetAbsTimeMs()
    local offset = ppl.posX
    local panelBusy = TweenActive(panel)

    if panelBusy then
        st.lastPanelPosX = offset
        st.lastPanelChangeMs = now
    elseif math.abs(offset - st.lastPanelPosX) > 0.01 then
        st.lastPanelPosX = offset
        st.lastPanelChangeMs = now
        st.magnetDone = false
    end

    local idle = (now - st.lastPanelChangeMs) > 130
    local zone = S.CHAT_ZONE_PX / S.CHAT_SCALE
    local attached = math.abs(offset) <= zone

    if not attached then
        if st.attached then
            st.attached = false
        end
        if idle and offset >= S.CHAT_STANDARD
            and math.abs(apl.posX - S.CHAT_STANDARD) > 0.01
            and not TweenActive(area) then
            SetChatPosX(panel, offset - S.CHAT_STANDARD)
            SetChatPosX(area, S.CHAT_STANDARD)
            st.lastPanelPosX = offset - S.CHAT_STANDARD
            st.lastPanelChangeMs = now
        end
        return
    end

    if not st.attached then
        st.attached = true
    end

    if idle and not st.magnetDone and math.abs(offset) > 0.01 then
        st.magnetDone = true
        TweenChatPosX(panel, 0, S.CHAT_SNAP_MS)
        return
    end

    local hidden = S.genCfg.hideEmotesPanel and not showEmotes
    local want = hidden and 0 or S.CHAT_STANDARD

    if want ~= st.wantTarget then
        local flippedBack = st.lastFlipMs > 0 and (now - st.lastFlipMs) < S.CHAT_FLIP_MS
        if flippedBack then
            if st.wantPending ~= want then
                st.wantPending = want
                st.wantPendingMs = now
            elseif (now - st.wantPendingMs) > S.CHAT_WANT_HOLD_MS then
                st.wantTarget = want
                st.wantPending = nil
                st.lastFlipMs = now
            end
        else
            st.wantTarget = want
            st.wantPending = nil
            st.lastFlipMs = now
        end
    else
        st.wantPending = nil
    end
    want = st.wantTarget

    if math.abs(apl.posX - want) > 0.01 and not panelBusy and not TweenActive(area) then
        TweenChatPosX(area, want, S.CHAT_SLIDE_MS)
    end
end

function S.ApplyQuestAndEmotesHoverFade()
    local forceShow = (S.myWindow and S.myWindow:IsVisible()) or S.wasDraggingRow
    local showQuest = forceShow or (not S.genCfg.hideQuestPanel) or S.panelHoverState.quest
    local showEmotes = forceShow or (not S.genCfg.hideEmotesPanel) or S.panelHoverState.emotes
    for _, it in ipairs(S.emotesTargetWidgets) do
        if showEmotes then
            local okV, vis = pcall(function() return it.btn:IsVisible() end)
            if okV and not vis then
                pcall(function() it.btn:Show(true) end)
            end
        end
        S.ApplyPanelFade(it.btn, showEmotes)
    end
    for _, it in ipairs(S.questTargetWidgets) do
        S.ApplyPanelFade(it.btn, showQuest)
    end
    S.ApplyChatStick(showEmotes)
end

S.ApplyPanelsHoverFade = function()
    local lSide, rSide = S.GetPinSides()
    local enRoot, evCont = S.GetEventRootAndParent()
    local forceShow = (not S.genCfg.autoHidePanels) or (S.myWindow and S.myWindow:IsVisible()) or S.wasDraggingRow
    local showLeft = forceShow or S.panelHoverState.left
    local showRight = forceShow or S.panelHoverState.right

    if lSide then S.ApplyPanelOpacity(lSide, showLeft and 1.0 or S.HIDDEN_FADE) end
    if rSide then S.ApplyPanelOpacity(rSide, showRight and 1.0 or S.HIDDEN_FADE) end

    if S.emeraldSepBack then S.emeraldSepBack:SetFade(showLeft and 0.35 or 0.0) end
    if S.emeraldSepCore then S.emeraldSepCore:SetFade(showLeft and 0.50 or 0.0) end

    if enRoot then S.ApplyPanelOpacity(enRoot, showLeft and 1.0 or S.HIDDEN_FADE) end
    if evCont and evCont ~= enRoot then S.ApplyPanelOpacity(evCont, showLeft and 1.0 or S.HIDDEN_FADE) end

    S.ApplyQuestAndEmotesHoverFade()
end

function S.FinalizeRectTriggerBtn(existingSensBtn, sensName, targetList, isEnabled)
    if not mainForm then return existingSensBtn end
    local targetItem = targetList and targetList[1]
    local targetW = targetItem and targetItem.btn
    if not isEnabled or not targetW then
        if existingSensBtn then existingSensBtn:Show(false) end
        return existingSensBtn
    end

    local btn = existingSensBtn
    if not btn then
        local trigBtnDesc = S.GetAddonWidget("LibGUI_Main", "HoverSensor")
        if trigBtnDesc then
            local ok, sb = pcall(function() return mainForm:CreateWidgetByDesc(trigBtnDesc) end)
            if ok and sb then btn = sb end
        end
    end

    if btn then
        local parent = mainForm
        if sensName == "TrigZone_Emotes" then
            parent = S.chatLogWidget or mainForm
        elseif sensName == "TrigZone_Quest" then
            local okP, p = pcall(function() return targetW:GetParent() end)
            if okP and p then parent = p end
        end
        if not parent then return btn end
        if btn:GetParent() ~= parent then
            parent:AddChild(btn)
        end
        btn:SetName(sensName)
        local sensPrio = 0
        if sensName == "TrigZone_Quest" or sensName == "TrigZone_Emotes" then
            local okTp, tp = pcall(function() return targetW:GetPriority() end)
            local tprio = (okTp and type(tp) == "number") and tp or 0
            sensPrio = math.max(0, tprio - 1)
        end
        local rect = targetW:GetRealRect()
        local x1, y1, x2, y2 = rect.x1, rect.y1, rect.x2, rect.y2
        S.sensorRects = S.sensorRects or {}
        if not (x2 - x1 > 4 and y2 - y1 > 4) then
            local cached = S.sensorRects[sensName]
            if cached then
                x1, y1, x2, y2 = cached[1], cached[2], cached[3], cached[4]
            else
                return btn
            end
        else
            S.sensorRects[sensName] = { x1, y1, x2, y2 }
        end
        local function IncludeChildren(w, depth)
            if depth > 2 then return end
            for _, child in pairs(w:GetNamedChildren()) do
                if child:IsVisible() then
                    local r = child:GetRealRect()
                    if r.x > 0 and r.y > 0 then
                        x1, y1 = math.min(x1, r.x1), math.min(y1, r.y1)
                        x2, y2 = math.max(x2, r.x2), math.max(y2, r.y2)
                    end
                    IncludeChildren(child, depth + 1)
                end
            end
        end
        if sensName == "TrigZone_Emotes" then IncludeChildren(targetW, 0) end
        local screen = parent:GetRealRect()
        x1, y1 = math.max(screen.x1, x1 - 4), math.max(screen.y1, y1 - 4)
        x2, y2 = math.min(screen.x2, x2 + 4), math.min(screen.y2, y2 + 4)
        local px, py = x1 - screen.x1, y1 - screen.y1
        local placement = btn:GetPlacementPlain()
        local width, height = math.max(1, x2 - x1), math.max(1, y2 - y1)
        if placement.posX ~= px or placement.posY ~= py or placement.sizeX ~= width
            or placement.sizeY ~= height or placement.alignX ~= WIDGET_ALIGN_LOW_ABS then
            btn:SetPlacementPlain({
                alignX = WIDGET_ALIGN_LOW_ABS, alignY = WIDGET_ALIGN_LOW_ABS,
                posX = px, posY = py, sizeX = width, sizeY = height
            })
        end
        btn:SetPriority(sensPrio)
        btn:SetFade(1.0)
        btn:SetTransparentInput(true)
        btn:Show(isEnabled)
    end

    return btn
end

S.UpdateVisualTriggerBoxes = function(leftWidthPx, rightWidthPx)
    if not mainForm then return end
    local lSide, rSide = S.GetPinSides()
    if not lSide or not rSide then return end

    local trigBtnDesc = S.GetTriggerButtonDesc()

    local function BuildZone(existingSensBtn, parentSide, sensName, isRight, widthPx)
        local zoneW = math.max(80, widthPx + S.TRIGGER_PAD)
        local zoneH = 48 + S.TRIGGER_PAD

        if trigBtnDesc and not existingSensBtn then
            local ok, sb = pcall(function() return mainForm:CreateWidgetByDesc(trigBtnDesc) end)
            if ok and sb then
                parentSide:AddChild(sb)
                sb:SetName(sensName)
                pcall(function() sb:SetPriority(S.SIDE_SENSOR_PRIORITY) end)
                sb:SetFade(0.0)
                sb:SetTransparentInput(true)
                sb:Show(true)
                existingSensBtn = sb
            end
        end

        if existingSensBtn then
            local want = {
                alignX = isRight and WIDGET_ALIGN_HIGH or WIDGET_ALIGN_LOW,
                alignY = WIDGET_ALIGN_HIGH,
                posX = 0, highPosX = 0, posY = 0, highPosY = 0,
                sizeX = zoneW, sizeY = zoneH
            }
            if S.PlacementDiffers(existingSensBtn, want) then
                existingSensBtn:SetPlacementPlain(want)
            end
            local okP, pr = pcall(function() return existingSensBtn:GetPriority() end)
            if not okP or pr ~= S.SIDE_SENSOR_PRIORITY then
                pcall(function() existingSensBtn:SetPriority(S.SIDE_SENSOR_PRIORITY) end)
            end
            local okF, fd = pcall(function() return existingSensBtn:GetFade() end)
            if not okF or fd ~= 0.0 then existingSensBtn:SetFade(0.0) end
            local okT, tp = pcall(function() return existingSensBtn:GetTransparentInput() end)
            if not okT or tp ~= true then existingSensBtn:SetTransparentInput(true) end
            local okV, vis = pcall(function() return existingSensBtn:IsVisible() end)
            local wantVis = S.genCfg.autoHidePanels and true or false
            if not okV or vis ~= wantVis then existingSensBtn:Show(wantVis) end
        end

        return existingSensBtn
    end

    S.leftTrigSensorBtn = BuildZone(S.leftTrigSensorBtn, lSide, "TrigZone_Left", false, leftWidthPx)
    S.rightTrigSensorBtn = BuildZone(S.rightTrigSensorBtn, rSide, "TrigZone_Right", true, rightWidthPx)

    S.DiscoverQuestAndEmotesWidgets()
    S.questTrigSensorBtn = S.FinalizeRectTriggerBtn(
        S.questTrigSensorBtn, "TrigZone_Quest", S.questTargetWidgets, S.genCfg.hideQuestPanel)
    S.emotesTrigSensorBtn = S.FinalizeRectTriggerBtn(
        S.emotesTrigSensorBtn, "TrigZone_Emotes", S.emotesTargetWidgets, S.genCfg.hideEmotesPanel)
end

function S.IsWidgetHoveredFast(it, skipVisibility)
    local b = it and it.btn
    if not b then return false end
    if not skipVisibility and not b:IsVisible() then return false end
    local p = b:GetPlacementPlain()
    if p and it.baseW and it.baseH then
        local cw, ch = p.sizeX or 0, p.sizeY or 0
        if (cw > it.baseW + 0.1 and cw < 95) or (ch > it.baseH + 0.1 and ch < 95) then
            return true
        end
    end
    local inn = it.inner
    if inn then
        local ip = inn:GetPlacementPlain()
        if ip and it.innerW and it.innerH then
            local iw, ih = ip.sizeX or 0, ip.sizeY or 0
            if (iw > it.innerW + 0.1 and iw < 95) or (ih > it.innerH + 0.1 and ih < 95) then
                return true
            end
        end
    end
    return false
end

function S.CheckButtonsHovered(btnList)
    for _, it in ipairs(btnList) do
        if S.IsWidgetHoveredFast(it) then return true end
        if it.isEv then
            local nodes = it.hoverNodes
            if not nodes then
                nodes = {}
                S.CollectHoverNodes(it.btn, nodes, 0)
                it.hoverNodes = nodes
            end
            for _, node in ipairs(nodes) do
                if node:IsVisible() and node:GetFade() > 0.05 then return true end
            end
        end
    end
    return false
end

function S.GetEffectiveFade(w)
    local total, cur, depth = 1.0, w, 0
    while cur and depth < 6 do
        local ok, f = pcall(function() return cur:GetFade() end)
        if ok and type(f) == "number" then total = total * f end
        if total <= 0.05 then return total end
        local okP, parent = pcall(function() return cur:GetParent() end)
        cur = (okP and parent) or nil
        depth = depth + 1
    end
    return total
end

function S.CheckExtraListHovered(targetList)
    if not targetList then return false end
    local nowMs = (common and common.GetAbsTimeMs and common.GetAbsTimeMs()) or 0
    for _, it in ipairs(targetList) do
        local nodes = it.hoverNodes
        if not nodes or #nodes == 0 or (it.nextScanMs and nowMs >= it.nextScanMs) then
            nodes = {}
            S.CollectHoverNodes(it.btn, nodes, 0)
            it.hoverNodes = nodes
            it.nextScanMs = nowMs + 2000
        end
        for _, hn in ipairs(nodes) do
            local okV, vis = pcall(function() return hn:IsVisible() end)
            if okV and vis and S.GetEffectiveFade(hn) > 0.05 then return true end
        end
    end
    return false
end

S.hoverLastSeen = {}

function S.GetSideStripRect(sideName)
    local list = (sideName == "TrigZone_Right") and S.currentRightWidgets or S.currentLeftWidgets
    local x1, y1, x2, y2
    for _, it in ipairs(list or {}) do
        local b = it.btn
        if b and b.GetRealRect then
            local ok, r = pcall(function() return b:GetRealRect() end)
            if ok and type(r) == "table" and r.x2 > r.x1 and r.y2 > r.y1 then
                x1 = x1 and math.min(x1, r.x1) or r.x1
                y1 = y1 and math.min(y1, r.y1) or r.y1
                x2 = x2 and math.max(x2, r.x2) or r.x2
                y2 = y2 and math.max(y2, r.y2) or r.y2
            end
        end
    end
    return x1, y1, x2, y2
end

function S.SidePointOnStrip(sideName, px, py)
    if type(px) ~= "number" or type(py) ~= "number" then return false end
    local x1, y1, x2, y2 = S.GetSideStripRect(sideName)
    if not x1 then return false end
    local t = 4
    return px >= (x1 - t) and px <= (x2 + t) and py >= (y1 - t) and py <= (y2 + t)
end

local function KeepHoverDuringTransition(key, hovered, maxMs)
    local now = common.GetAbsTimeMs()
    if hovered then S.hoverLastSeen[key] = now return true end
    return S.hoverLastSeen[key] ~= nil and now - S.hoverLastSeen[key] < (maxMs or 400)
end

local function StripGrace(key)
    local untilMs = S.sideStripUntil and S.sideStripUntil[key]
    if not untilMs or untilMs <= 0 then return false end
    return common.GetAbsTimeMs() < untilMs
end

S.hoverMisses = S.hoverMisses or {}
local function HoverSettled(key, hovered)
    if hovered then
        S.hoverMisses[key] = 0
        return true
    end
    S.hoverMisses[key] = (S.hoverMisses[key] or 0) + 1
    return S.hoverMisses[key] < 3
end

S.PollZonesNow = function()
    local changed = false

    if not S.genCfg.autoHidePanels then
        S.leftTrigHovered, S.rightTrigHovered = false, false
        S.wishHovered = false
        if not S.panelHoverState.left or not S.panelHoverState.right then
            S.panelHoverState.left, S.panelHoverState.right = true, true
            changed = true
        end
        if S.leftTrigSensorBtn then S.leftTrigSensorBtn:Show(false) end
        if S.rightTrigSensorBtn then S.rightTrigSensorBtn:Show(false) end
    else
        if S.leftTrigSensorBtn and not S.leftTrigSensorBtn:IsVisible() then S.leftTrigSensorBtn:Show(true) end
        if S.rightTrigSensorBtn and not S.rightTrigSensorBtn:IsVisible() then S.rightTrigSensorBtn:Show(true) end
        local lHov = S.leftTrigHovered or S.wishHovered or S.CheckButtonsHovered(S.currentLeftWidgets)
        local rHov = S.rightTrigHovered or S.CheckButtonsHovered(S.currentRightWidgets)
        lHov = HoverSettled("left", lHov)
        rHov = HoverSettled("right", rHov)
        lHov = KeepHoverDuringTransition("left", lHov, S.SIDE_TRANSITION_MS)
        rHov = KeepHoverDuringTransition("right", rHov, S.SIDE_TRANSITION_MS)
        if not lHov and StripGrace("left") then lHov = true end
        if not rHov and StripGrace("right") then rHov = true end
        if lHov ~= S.panelHoverState.left or rHov ~= S.panelHoverState.right then
            S.panelHoverState.left = lHov
            S.panelHoverState.right = rHov
            changed = true
        end
    end

    if not S.genCfg.hideQuestPanel then
        S.questTrigHovered = false
        if not S.panelHoverState.quest then S.panelHoverState.quest = true changed = true end
    else
        local qHov = S.questTrigHovered or S.CheckExtraListHovered(S.questTargetWidgets)
        if qHov and S.ChatCoversSensor(S.questTrigSensorBtn) then qHov = false end
        if qHov and S.QuestPointerDroppedDown() then qHov = false end
        qHov = KeepHoverDuringTransition("quest", qHov)
        if qHov ~= S.panelHoverState.quest then
            S.panelHoverState.quest = qHov
            changed = true
        end
    end

    if not S.genCfg.hideEmotesPanel then
        S.emotesTrigHovered = false
        if not S.panelHoverState.emotes then S.panelHoverState.emotes = true changed = true end
    else
        local eHov = S.emotesTrigHovered or S.CheckExtraListHovered(S.emotesTargetWidgets)
        eHov = KeepHoverDuringTransition("emotes", eHov)
        if eHov ~= S.panelHoverState.emotes then
            S.panelHoverState.emotes = eHov
            changed = true
        end
    end

    if changed then
        S.ApplyPanelsHoverFade()
    else
        S.ApplyQuestAndEmotesHoverFade()
    end
end

S.QUEST_OVER_NAMES = { "PanelContainer", "DailyQuestPanel" }

function S.GetQuestOverRects()
    local out = {}
    local tb = S.questTargetWidgets[1] and S.questTargetWidgets[1].btn
    if not tb or not tb.GetParent then return out end
    local okP, par = pcall(function() return tb:GetParent() end)
    if not okP or not par or not par.GetChildUnchecked then return out end
    for _, nm in ipairs(S.QUEST_OVER_NAMES) do
        local ch
        local okC, c1 = pcall(function() return par:GetChildUnchecked(nm, false) end)
        if okC and c1 then ch = c1 end
        if not ch then
            local okC2, c2 = pcall(function() return par:GetChildUnchecked(nm, true) end)
            if okC2 and c2 then ch = c2 end
        end
        if ch then
            local okV, vis = pcall(function() return ch:IsVisible() end)
            if okV and vis then
                local okR, r = pcall(function() return ch:GetRealRect() end)
                if okR and type(r) == "table" and r.x > 8 and r.y > 8 then
                    out[#out + 1] = r
                end
            end
        end
    end
    return out
end

function S.GetQuestBarRect()
    local tb = S.questTargetWidgets[1] and S.questTargetWidgets[1].btn
    if not tb or not tb.GetRealRect then return nil end
    local okB, b = pcall(function() return tb:GetRealRect() end)
    if not okB or type(b) ~= "table" or not (b.x > 4 and b.y > 4) then return nil end
    return b
end

function S.QuestPointOverWindow(px, py)
    if type(px) ~= "number" or type(py) ~= "number" then return false end
    for _, r in ipairs(S.GetQuestOverRects()) do
        if px >= r.x1 and px <= r.x2 and py >= r.y1 and py <= r.y2 then return true end
    end
    return false
end

S.QUEST_BOTTOM_BAND_PX = 8
S.QUEST_BODY_TOL_PX = 3
function S.QuestPointOnBarBody(px, py)
    if type(px) ~= "number" or type(py) ~= "number" then return false end
    local b = S.GetQuestBarRect()
    if not b then return false end
    local t = S.QUEST_BODY_TOL_PX
    if px < (b.x1 - t) or px > (b.x2 + t) then return false end
    if py < (b.y1 - t) or py > (b.y2 - S.QUEST_BOTTOM_BAND_PX) then return false end
    return not S.QuestPointOverWindow(px, py)
end

function S.QuestPointerDroppedDown()
    local p = S.lastQuestPoint
    if not p or p.active then return false end
    return not S.QuestPointOnBarBody(p.x, p.y)
end

function S.GetChatPanelRect()
    local cl = S.chatLogWidget
    if not cl or not cl.GetChildUnchecked then return nil end
    local okA, area = pcall(function() return cl:GetChildUnchecked("Area", false) end)
    if not okA or not area then return nil end
    local okP, panel = pcall(function() return area:GetChildUnchecked("Panel02", true) end)
    if not okP or not panel then return nil end
    local okV, vis = pcall(function() return panel:IsVisible() end)
    if not okV or not vis then return nil end
    local okR, r = pcall(function() return panel:GetRealRect() end)
    if not okR or not r or not (r.x > 8 and r.y > 8) then return nil end
    return r
end

function S.ChatCoversSensor(sensBtn)
    if not sensBtn then return false end
    local chat = S.GetChatPanelRect()
    if not chat then return false end
    local okR, sr = pcall(function() return sensBtn:GetRealRect() end)
    if not okR or not sr or not (sr.x > 1 and sr.y > 1) then return false end
    local ow = math.min(sr.x2, chat.x2) - math.max(sr.x1, chat.x1)
    local oh = math.min(sr.y2, chat.y2) - math.max(sr.y1, chat.y1)
    if ow <= 0 or oh <= 0 then return false end
    return (ow * oh) >= (sr.x * sr.y) * 0.6
end

S.InitPanelHoverDetection = function()
    if S.hoverSensorsReady then return end
    S.hoverSensorsReady = true

    local function OnTriggerPointing(params)
        local w = params and params.widget
        local sName = (params and params.sender) or (w and w.GetName and w:GetName()) or ""
        local isEnter = (params and params.active == true)
        if not isEnter and w and type(params.x) == "number" and type(params.y) == "number" then
            if sName == "TrigZone_Quest" then
                isEnter = S.QuestPointOnBarBody(params.x, params.y)
            elseif sName == "TrigZone_Left" or sName == "TrigZone_Right" then
                local key = (sName == "TrigZone_Left") and "left" or "right"
                S.sideStripUntil = S.sideStripUntil or {}
                if S.SidePointOnStrip(sName, params.x, params.y) then
                    S.sideStripUntil[key] = common.GetAbsTimeMs() + S.SIDE_STRIP_GRACE_MS
                else
                    S.sideStripUntil[key] = 0
                end
            elseif sName == "TrigZone_Emotes" then
                local okR, r = pcall(function() return w:GetRealRect() end)
                if okR and type(r) == "table" then
                    isEnter = params.x >= r.x1 and params.x <= r.x2
                        and params.y >= r.y1 and params.y <= r.y2
                end
            end
        end
        if sName == "TrigZone_Left" then
            S.leftTrigHovered = isEnter
            S.PollZonesNow()
        elseif sName == "TrigZone_Right" then
            S.rightTrigHovered = isEnter
            S.PollZonesNow()
        elseif sName == "TrigZone_Quest" then
            if params and type(params.x) == "number" and type(params.y) == "number" then
                S.lastQuestPoint = { active = params.active ~= false, x = params.x, y = params.y }
            end
            S.questTrigHovered = isEnter
            S.PollZonesNow()
        elseif sName == "TrigZone_Emotes" then
            S.emotesTrigHovered = isEnter
            S.PollZonesNow()
        elseif sName == "IF_WishHover" then
            S.wishHovered = isEnter
            S.PollZonesNow()
        end
    end

    common.RegisterReactionHandler(OnTriggerPointing, "list_over")
    common.RegisterReactionHandler(OnTriggerPointing, "checkbox_over")
    common.RegisterReactionHandler(OnTriggerPointing, "hpm_panel_hover")
end
