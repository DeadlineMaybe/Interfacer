local S = Interfacer_S

local fadedOut = setmetatable({}, { __mode = "k" })

function S.RecordButtonRestSizes(n, b)
    local cached = S.stockSizes[n]
    if cached and cached.src ~= b then
        S.stockSizes[n] = nil
        cached = nil
    end
    if not cached then
        local bw, bh, iw, ih = S.GetVisualButtonWidth(n, b), 32, 32, 32
        if b.GetWidgetDesc and mainForm then
            local ok, tmp = pcall(function() return mainForm:CreateWidgetByDesc(b:GetWidgetDesc()) end)
            if ok and tmp then
                local tp = tmp:GetPlacementPlain()
                local tInn = tmp:GetChildUnchecked("Button", false) or tmp:GetChildUnchecked("Icon", false)
                local tip = tInn and tInn:GetPlacementPlain()
                if tp and tp.sizeX and tp.sizeX > 10 then bw, bh = tp.sizeX, tp.sizeY end
                if tip and tip.sizeX and tip.sizeX > 10 then iw, ih = tip.sizeX, tip.sizeY else iw, ih = bw, bh end
                if tmp.DestroyWidget then tmp:DestroyWidget() else tmp:Show(false) end
            end
        end
        S.stockSizes[n] = { w = bw, h = bh, iw = iw, ih = ih, src = b }
    end
    return S.stockSizes[n]
end

function S.ButtonHoverEffectActive(it)
    if not it or not it.btn then return false end
    local okA, act = pcall(function() return it.btn:HasActiveEffects() end)
    if okA and act == true then return true end
    local okP, pr = pcall(function() return it.btn:GetPriority() end)
    if okP and type(pr) == "number" and pr > 20 then return true end
    return S.IsWidgetHoveredFast(it, true)
end

local SIDE_PANEL_PLACEMENT = {
    alignX = WIDGET_ALIGN_BOTH, alignY = WIDGET_ALIGN_HIGH,
    sizeY = 52 + S.TRIGGER_PAD, posX = 0, highPosX = 0, posY = 0, highPosY = 2
}

S.AlignAllButtonsToCorners = function(customOrder)
    S.InitPanelHoverDetection()
    if S.DisableSystemWidgetsOnce then S.DisableSystemWidgetsOnce() end

    local lSide, rSide = S.GetPinSides()
    if not lSide or not rSide then return end
    if S.PlacementDiffers(lSide, SIDE_PANEL_PLACEMENT) then lSide:SetPlacementPlain(SIDE_PANEL_PLACEMENT) end
    if S.PlacementDiffers(rSide, SIDE_PANEL_PLACEMENT) then rSide:SetPlacementPlain(SIDE_PANEL_PLACEMENT) end

    local leftActive, rightActive, inRight = {}, {}, false

    S.placedThisPass = {}
    local playerLevel = S.PlayerLevel()
    for _, n in ipairs(customOrder or S.order) do
        if n == S.RIGHT_HEADER_KEY then
            inRight = true
        else
            local b = S.FindPinBtn(lSide, rSide, n)
            if b then
                local inner = b:GetChildUnchecked("Button", false) or b:GetChildUnchecked("Icon", false)
                local sz = S.RecordButtonRestSizes(n, b)

                local en = true
                if S.LevelAllows(n, playerLevel) == false then en = false end
                if en then
                    local okEn, ownEnabled = pcall(function() return b:IsEnabled() end)
                    if okEn and ownEnabled == false then en = false end
                end

                if (n == "ItemMall" or n == "Bag") and S.cfg[n] ~= false and en then
                    local okV, vis = pcall(function() return b:IsVisible() end)
                    if not okV or not vis then b:Show(true) end
                end
                if S.cfg[n] == false or not en then
                    fadedOut[b] = true
                    b:SetFade(0.0)
                    local p = b:GetPlacementPlain()
                    p.alignX, p.alignY, p.posX, p.posY = WIDGET_ALIGN_LOW, WIDGET_ALIGN_LOW, -2000, 2000
                    b:SetPlacementPlain(p)
                else
                    if fadedOut[b] then
                        fadedOut[b] = nil
                        b:SetFade(1.0)
                        local okVis, vis = pcall(function() return b:IsVisible() end)
                        if not okVis or not vis then pcall(function() b:Show(true) end) end
                    end
                    local okVis2, vis2 = pcall(function() return b:IsVisible() end)
                    if okVis2 and vis2 then
                        local targetParent = inRight and rSide or lSide
                        if b.GetParent and b:GetParent() ~= targetParent then targetParent:AddChild(b) end
                        local itNow = {
                            btn = b, inner = inner,
                            baseW = sz and sz.w, baseH = sz and sz.h,
                            innerW = sz and sz.iw, innerH = sz and sz.ih
                        }
                        if not S.ButtonHoverEffectActive(itNow) then
                            local okT, tp = pcall(function() return b:GetTransparentInput() end)
                            if not okT or tp ~= false then b:SetTransparentInput(false) end
                            if inner then
                                local okI, itp = pcall(function() return inner:GetTransparentInput() end)
                                if not okI or itp ~= false then inner:SetTransparentInput(false) end
                            end
                        end
                        table.insert(inRight and rightActive or leftActive, { name = n, btn = b, inner = inner, sz = sz })

                        S.placedThisPass = S.placedThisPass or {}
                        S.placedThisPass[b] = true
                    end
                end
            end
        end
    end

    S.currentLeftWidgets, S.currentRightWidgets = {}, {}
    local curLeftX = S.EDGE_MARGIN
    for i = 1, #leftActive do
        local entry = leftActive[i]
        local n, b, inn, sz = entry.name, entry.btn, entry.inner, entry.sz
        curLeftX = curLeftX + ((n == "Bag" and 2) or 0)
        local it = { name = n, btn = b, inner = inn, baseW = sz.w, baseH = sz.h, innerW = sz.iw, innerH = sz.ih }
        if not S.ButtonHoverEffectActive(it) then
            local p = b:GetPlacementPlain()
            local want = {
                alignX = WIDGET_ALIGN_LOW, alignY = WIDGET_ALIGN_HIGH,
                posX = curLeftX, highPosX = 0, posY = 0, highPosY = 0,
                sizeX = (p.alignX == WIDGET_ALIGN_BOTH or p.sizeX == 100) and sz.w or p.sizeX,
                sizeY = (p.alignX == WIDGET_ALIGN_BOTH or p.sizeX == 100) and sz.h or p.sizeY
            }
            if S.PlacementDiffers(b, want) then b:SetPlacementPlain(want) end
        end
        table.insert(S.currentLeftWidgets, it)
        curLeftX = curLeftX + S.GetVisualButtonWidth(n, b) + 2 + ((n == "ItemMall" or n == "Bag") and 2 or 0)
    end
    S.lastLeftEndX = curLeftX
    S.lastFullLeftX = S.AlignEventNotifications(nil, S.lastLeftEndX) or curLeftX

    local curRightHighX = S.EDGE_MARGIN
    for i = #rightActive, 1, -1 do
        local entry = rightActive[i]
        local n, b, inn, sz = entry.name, entry.btn, entry.inner, entry.sz
        curRightHighX = curRightHighX + ((n == "ItemMall" or n == "Bag") and 2 or 0)
        local it = { name = n, btn = b, inner = inn, baseW = sz.w, baseH = sz.h, innerW = sz.iw, innerH = sz.ih }
        if not S.ButtonHoverEffectActive(it) then
            local p = b:GetPlacementPlain()
            local want = {
                alignX = WIDGET_ALIGN_HIGH, alignY = WIDGET_ALIGN_HIGH,
                posX = 0, highPosX = curRightHighX, posY = 0, highPosY = 0,
                sizeX = (p.alignX == WIDGET_ALIGN_BOTH or p.sizeX == 100) and sz.w or p.sizeX,
                sizeY = (p.alignX == WIDGET_ALIGN_BOTH or p.sizeX == 100) and sz.h or p.sizeY
            }
            if S.PlacementDiffers(b, want) then b:SetPlacementPlain(want) end
        end
        table.insert(S.currentRightWidgets, it)
        curRightHighX = curRightHighX + S.GetVisualButtonWidth(n, b) + 2 + ((n == "Bag" and 2) or 0)
    end
    S.lastRightWidthX = curRightHighX

    S.UpdateVisualTriggerBoxes(S.lastFullLeftX, S.lastRightWidthX)
    S.PollZonesNow()
    S.ApplyPanelsHoverFade()

    local placed = S.placedThisPass
    if placed then
        local function Sweep(w, depth)
            if not w or depth > 6 then return end
            local okCh, kids = pcall(function() return w:GetNamedChildren() end)
            if not okCh or type(kids) ~= "table" then return end
            for _, ch in pairs(kids) do
                local okV, vc = pcall(function() return ch:GetVariantCount() end)
                local okG, v = pcall(function() return ch:GetVariant() end)
                local isPin = (okV and type(vc) == "number") or (okG and type(v) == "number")
                if isPin and not placed[ch] then
                    local okP, pl = pcall(function() return ch:GetPlacementPlain() end)
                    if okP and type(pl) == "table" and type(pl.posX) == "number"
                        and not (pl.posX <= -1000 and pl.posY <= -1000) then
                        pcall(function() ch:SetFade(0.0) end)
                        pl.alignX, pl.alignY, pl.posX, pl.posY = WIDGET_ALIGN_LOW, WIDGET_ALIGN_LOW, -4000, -4000
                        pcall(function() ch:SetPlacementPlain(pl) end)
                    end
                end
                if not isPin then Sweep(ch, depth + 1) end
            end
        end
        Sweep(lSide, 0)
        Sweep(rSide, 0)
    end
end

local CARD_COLLAPSED_H = 36
local CARD_GAP = 10
local CARD_BOTTOM_PAD = 10

function S.GetGenCardH()
    local rows = 9 + ((S.genCfg and S.genCfg.dmgDisplayOn) and 5 or 0)
    return S.isGenGroupExpanded and (S.HEADER_HEIGHT + 2 + rows * S.ROW_HEIGHT + CARD_BOTTOM_PAD) or CARD_COLLAPSED_H
end

function S.GetPinHeaderY()
    return S.TOP_PAD + S.GetGenCardH() + CARD_GAP
end

S.pinVisibleCount = nil
S.evVisibleCount = nil

function S.GetPinCardH()
    local rows = S.pinVisibleCount or #S.order
    if not S.isGroupExpanded then return CARD_COLLAPSED_H end
    return S.HEADER_HEIGHT + 2 + S.SUBHEADER_HEIGHT + rows * S.ROW_HEIGHT + CARD_BOTTOM_PAD
end

function S.BaseRowY(i)
    return S.GetPinHeaderY() + S.HEADER_HEIGHT + 2 + S.SUBHEADER_HEIGHT + (i - 1) * S.ROW_HEIGHT
end

function S.GetEvHeaderY()
    return S.GetPinHeaderY() + S.GetPinCardH() + CARD_GAP
end

function S.GetEvCardH()
    local rows = S.evVisibleCount or #S.evOrder
    if not S.isEvGroupExpanded then return CARD_COLLAPSED_H end
    return S.HEADER_HEIGHT + 2 + rows * S.ROW_HEIGHT + CARD_BOTTOM_PAD
end

function S.BaseEvRowY(i)
    return S.GetEvHeaderY() + S.HEADER_HEIGHT + 2 + (i - 1) * S.ROW_HEIGHT
end

function S.VisibleEntries(list, map, visibleMap)
    local out = {}
    for _, n in ipairs(list) do
        local r = map[n]
        if r and r.panel and (not visibleMap or visibleMap[n] ~= false) then
            out[#out + 1] = n
        end
    end
    return out
end

function S.AnimateRowToY(panel, name, targetY, animate, tMap)
    if not panel or (tMap[name] == targetY and animate) then return end
    local prevY, indentX = tMap[name], S.CHILD_INDENT
    tMap[name] = targetY
    if panel.FinishMoveEffect then panel:FinishMoveEffect() end
    local pFrom, pTo = panel:GetPlacementPlain(), panel:GetPlacementPlain()
    if prevY ~= nil then pFrom.posY = prevY end
    pFrom.alignX, pFrom.alignY, pFrom.posX, pFrom.highPosX, pFrom.sizeY = WIDGET_ALIGN_BOTH, WIDGET_ALIGN_LOW, indentX, indentX, S.ROW_HEIGHT
    pTo.alignX, pTo.alignY, pTo.posX, pTo.highPosX, pTo.posY, pTo.sizeY = WIDGET_ALIGN_BOTH, WIDGET_ALIGN_LOW, indentX, indentX, targetY, S.ROW_HEIGHT
    if animate and panel.PlayMoveEffect and math.abs((pFrom.posY or targetY) - targetY) > 1 then
        panel:SetPlacementPlain(pFrom)
        panel:PlayMoveEffect(pFrom, pTo, 110, EA_MONOTONOUS_INCREASE)
    else
        panel:SetPlacementPlain(pTo)
    end
end

local PIN_TEXT_GROUPS = { "Common", "mission_common" }

local function WsToPlain(value)
    if not value then return nil end
    if type(value) == "string" then
        if string.len(value) > 0 then return value end
        return nil
    end
    if common and common.IsValuedText then
        local okV, isVt = pcall(function() return common.IsValuedText(value) end)
        if okV and isVt then
            if not (common.ExtractWStringFromVal) then return nil end
            local okX, inner = pcall(function() return common.ExtractWStringFromVal(value) end)
            if okX and inner then return WsToPlain(inner) end
            return nil
        end
    end
    if not (userMods and userMods.FromWString) then return nil end
    local ok, plain = pcall(function() return userMods.FromWString(value) end)
    if ok and type(plain) == "string" and string.len(plain) > 0 then return plain end
    return nil
end

local function ReadGroupText(groupName, key)
    if not (common and common.GetAddonRelatedTextGroup) then return nil end
    if type(key) ~= "string" or string.len(key) == 0 then return nil end
    local okGroup, group = pcall(function()
        return common.GetAddonRelatedTextGroup(groupName, true)
    end)
    if not (okGroup and group) then return nil end
    local okHas, has = pcall(function() return group:HasText(key) end)
    if not (okHas and has) then return nil end
    local okText, ws = pcall(function() return group:GetText(key) end)
    if not okText then return nil end
    return WsToPlain(ws)
end

local function ReadStateText(groupName, key)
    if not (common and common.GetStateRelatedTextGroup) then return nil end
    if type(key) ~= "string" or string.len(key) == 0 then return nil end
    local okGroup, group = pcall(function()
        return common.GetStateRelatedTextGroup(groupName, true)
    end)
    if not (okGroup and group) then return nil end
    local okHas, has = pcall(function() return group:HasText(key) end)
    if not (okHas and has) then return nil end
    local okText, ws = pcall(function() return group:GetText(key) end)
    if not okText then return nil end
    return WsToPlain(ws)
end

local TOOLTIP_CACHE_MS = 800
local tooltipCache = setmetatable({}, { __mode = "k" })

function S.TooltipTitleValueOfWidget(btn)
    if not btn then return nil end
    local nowMs = (common and common.GetAbsTimeMs and common.GetAbsTimeMs()) or 0
    local hit = tooltipCache[btn]
    if hit and (nowMs - hit.at) < TOOLTIP_CACHE_MS then
        return hit.value
    end
    local value = nil
    local ok, tip = pcall(function() return btn:GetTooltipDesc() end)
    if ok and type(tip) == "table" then
        local name = tip.name
        if name then
            local plain = WsToPlain(name)
            if plain and string.len(plain) > 0 then value = name end
        end
    end
    tooltipCache[btn] = { at = nowMs, value = value }
    return value
end

function S.TooltipTitleOfWidget(btn)
    return WsToPlain(S.TooltipTitleValueOfWidget(btn))
end

local function MenuButtonLabel(name, lSide, rSide)
    local known = S.ButtonNamesRU and S.ButtonNamesRU[name]
    if known then return S.RusWString(known) end
    for _, groupName in ipairs(PIN_TEXT_GROUPS) do
        local text = ReadStateText(groupName, name) or ReadGroupText(groupName, name)
        if text and string.len(text) > 0 then return S.RusWString(text) end
    end
    return S.RusWString(name)
end

local AVAILABILITY_PROBES = {
    FastLevelup = "IsFastLevelUpAvailable",
    Roll = "WoLEnabled",
    LoginLottery = "LoginLotteryEnabled",
    SinkLottery = "SinkLotteryEnabled",
    Medals = "MedalsEnabled",
    LFG = "LFGEnabled",
}

local ICON_TEXT_CHILDREN = {
    ["Shield"] = true,
    ["Count"] = true, ["Text"] = true, ["Label"] = true, ["Bonus"] = true,
    ["Notification"] = true, ["Notify"] = true, ["Counter"] = true,
    ["Amount"] = true, ["Number"] = true, ["Title"] = true, ["Caption"] = true
}

local function ReadProbe(name)
    return nil
end

local function IsTextWidget(w)
    if not w or not w.GetWString then return false end
    local ok, txt = pcall(function() return w:GetWString() end)
    if not ok or txt == nil then return false end
    if type(txt) == "string" then return txt ~= "" end

    return true
end

function S.ApplyEventRowText(r, n, isActive, dynWStr, origBtn, available)
    if not r or not r.lbl then return end
    if r.titleLbl then r.titleLbl:Show(false) end

    if n == S.WISH_ROW then
        r.lbl:SetVal("value", S.RusWString((S.EventNamesRU and S.EventNamesRU[n]) or "Волшебная лампа"))
        r.lbl:SetFade(available ~= false and S.evCfg[n] and isActive and 1.0 or 0.38)
        return
    end
    local raw = S.TooltipTitleValueOfWidget(origBtn)
    if raw then
        r.lbl:SetVal("value", raw)
    else
        local plain = WsToPlain(dynWStr)
        if plain and string.len(plain) > 0 then
            r.lbl:SetVal("value", S.RusWString(plain))
        else
            local fallback = (S.EventNamesRU and S.EventNamesRU[n]) or n
            r.lbl:SetVal("value", S.RusWString(fallback))
        end
    end

    local fade = 0.38
    if available ~= false and S.evCfg[n] and isActive then fade = 1.0 end
    r.lbl:SetFade(fade)
end

S.BUTTON_MIN_LEVEL = {
    BulletinBoard = 4,
    Calendar = 4,
    Guild = 4,
    ItemMall = 4,
    LFG = 8,
    LoginLottery = 10,
    Roll = 8,
    Runes = 4,
    SinkLottery = 4,
    Social = 4,
    SoulTalents = 110,
    Order = 73,
}

function S.PlayerLevel()
    local okAv, avatarApi = pcall(function() return avatar end)
    if not okAv or not avatarApi then return nil end
    local okUn, unitApi = pcall(function() return unit end)
    if not okUn or not unitApi then return nil end
    if type(avatarApi.GetId) ~= "function" then return nil end
    if type(unitApi.GetLevel) ~= "function" then return nil end
    local okId, id = pcall(avatarApi.GetId)
    if not okId or id == nil then return nil end
    local okLvl, lvl = pcall(unitApi.GetLevel, id)
    if okLvl and type(lvl) == "number" and lvl > 0 then return lvl end
    return nil
end

function S.LevelAllows(name, level)
    local need = name and S.BUTTON_MIN_LEVEL[name]
    if not need then return nil end
    if type(level) ~= "number" then return nil end
    return level >= need
end

function S.ButtonStateOf(b)
    if not b then return nil end
    local ok, st = pcall(function() return b:GetState() end)
    if not ok or st == nil then return nil end

    local okA, activeConst = pcall(function() return PIN_BUTTON_STATE_ACTIVE end)
    local okI, inactiveConst = pcall(function() return PIN_BUTTON_STATE_INACTIVE end)
    if okA and activeConst ~= nil and st == activeConst then return "ACTIVE" end
    if okI and inactiveConst ~= nil and st == inactiveConst then return "INACTIVE" end

    local plain = tostring(st)
    if string.find(plain, "INACTIVE", 1, true) then return "INACTIVE" end
    if string.find(plain, "ACTIVE", 1, true) then return "ACTIVE" end
    if string.find(plain, "HIDE", 1, true) then return "HIDE" end

    if type(st) == "number" then
        if st >= 2 then return "ACTIVE" end
        return "INACTIVE"
    end
    return nil
end

function S.ButtonAvailable(name, b, pinMenuReady, level)
    if S.LevelAllows(name, level) == false then return false end
    if not b then
        if pinMenuReady then return false end
        return nil
    end
    local state = S.ButtonStateOf(b)
    if state == "ACTIVE" then return true end
    if state == "INACTIVE" or state == "HIDE" then return false end

    local value = ReadProbe(name)
    if value == false then return false end

    local okEn, en = pcall(function() return b:IsEnabled() end)
    if okEn and en == false then return false end

    local okVis, vis = pcall(function() return b:IsVisible() end)
    if okVis and vis == false then return false end
    return nil
end

function S.ApplyRowState(r, isOn, available)
    if not r then return end

    local usable = available ~= false
    local iconFade = 0.45
    if not usable then
        iconFade = 0.25
    elseif isOn then
        iconFade = 1.0
    end
    S.SetRowIcon(r, iconFade)
    if r.icon then
        local wantIconShown = usable and r.origBtn ~= nil
        if r.lastIconShown ~= wantIconShown then
            r.lastIconShown = wantIconShown
            pcall(function() r.icon:Show(wantIconShown) end)
        end
    end
    if r.lbl then
        local wantLblFade = usable and 1.0 or 0.45
        if r.lastLblFade ~= wantLblFade then
            r.lastLblFade = wantLblFade
            pcall(function() r.lbl:SetFade(wantLblFade) end)
        end
    end

    if r.chk then
        local wantVariant = (usable and isOn) and 1 or 0
        if r.lastVariant ~= wantVariant then
            r.lastVariant = wantVariant
            pcall(function() r.chk:SetVariant(wantVariant) end)
        end
        if r.lastUsable ~= usable then
            r.lastUsable = usable
            pcall(function() r.chk:Enable(usable) end)
        end
    end
    if r.panel then
        local wantPanelFade = usable and 1.0 or 0.8
        if r.lastPanelFade ~= wantPanelFade then
            r.lastPanelFade = wantPanelFade
            pcall(function() r.panel:SetFade(wantPanelFade) end)
        end
    end
    r.available = usable

    if r.name then
        S.rowAvailable = S.rowAvailable or {}
        S.rowAvailable[r.name] = usable
    end
end

function S.RowIsUsable(name)
    if not name then return true end
    if not S.rowAvailable then return true end
    local v = S.rowAvailable[name]
    if v == nil then return true end
    return v == true
end

S.RefreshRowsLayout = function(animate)

    local lSide, rSide = S.GetPinSides()

    local pinMenuReady = (lSide ~= nil)
    if S.genHeaderRow then
        S.genHeaderRow:SetPriority(1)
        S.genHeaderRow:SetPlacementPlain({ alignX = WIDGET_ALIGN_BOTH, alignY = WIDGET_ALIGN_LOW, posX = 0, highPosX = 0, posY = S.TOP_PAD, sizeY = S.GetGenCardH() })
        S.genHeaderRow:Show(true)
    end
    if S.genHeaderLbl then S.genHeaderLbl:SetVal("value", S.RusWString("Общие настройки")) end
    local genRows = {
        { S.autoHideRow, S.autoHideLbl, S.autoHideChk, S.genCfg.autoHidePanels },
        { S.hideQuestRow, S.hideQuestLbl, S.hideQuestChk, S.genCfg.hideQuestPanel },
        { S.hideEmotesRow, S.hideEmotesLbl, S.hideEmotesChk, S.genCfg.hideEmotesPanel },
        { S.showFpsRow, S.showFpsLbl, S.showFpsChk, S.genCfg.showFpsPing },
        { S.showSparkNameRow, S.showSparkNameLbl, S.showSparkNameChk, S.genCfg.showSparkName },
    }
    for idx, entry in ipairs(genRows) do
        local row, lbl, chk, enabled = entry[1], entry[2], entry[3], entry[4]
        if row then
            row:SetPriority(10)
            row:SetPlacementPlain({
                alignX = WIDGET_ALIGN_BOTH, alignY = WIDGET_ALIGN_LOW,
                posX = S.CHILD_INDENT, highPosX = S.CHILD_INDENT,
                posY = S.TOP_PAD + S.HEADER_HEIGHT + 2 + (idx - 1) * S.ROW_HEIGHT,
                sizeY = S.ROW_HEIGHT
            })
            row:Show(S.isGenGroupExpanded)
            if lbl then lbl:SetFade(1.0) end
            if chk then chk:SetVariant(enabled and 1 or 0) end
        end
    end
    local function GenRowY(idx)
        return S.TOP_PAD + S.HEADER_HEIGHT + 2 + (idx - 1) * S.ROW_HEIGHT
    end
    local function PlaceGenRow(row, idx, visible, indent)
        if not row then return end

        local x = indent or S.CHILD_INDENT
        row:SetPriority(10)
        row:SetPlacementPlain({
            alignX = WIDGET_ALIGN_BOTH, alignY = WIDGET_ALIGN_LOW,
            posX = x, highPosX = S.CHILD_INDENT,
            posY = GenRowY(idx), sizeY = S.ROW_HEIGHT
        })
        row:Show(visible)
    end

    local SUB_INDENT = S.CHILD_INDENT + 14

    PlaceGenRow(S.hideEnemyFxRow, 6, S.isGenGroupExpanded)
    if S.hideEnemyFxLbl then S.hideEnemyFxLbl:SetFade(1.0) end
    if S.hideEnemyFxChk then S.hideEnemyFxChk:SetVariant(S.genCfg.hideEnemyFx and 1 or 0) end
    PlaceGenRow(S.bankViewRow, 7, S.isGenGroupExpanded)
    if S.bankViewVal then
        local titles = S.BankViewTitle or {}
        S.bankViewVal:SetVal("value", S.RusWString(titles[S.genCfg.bankView or "classic"] or titles["classic"] or ""))
    end
    PlaceGenRow(S.markerModeRow, 8, S.isGenGroupExpanded)
    PlaceGenRow(S.dmgDisplayRow, 9, S.isGenGroupExpanded)
    if S.dmgDisplayLbl then S.dmgDisplayLbl:SetFade(1.0) end
    if S.dmgDisplayChk then S.dmgDisplayChk:SetVariant(S.genCfg.dmgDisplayOn and 1 or 0) end
    local dmgOpen = S.isGenGroupExpanded and S.genCfg.dmgDisplayOn
    for i, sw in ipairs(S.dmgSwitchRows or {}) do
        PlaceGenRow(sw.row, 9 + i, dmgOpen, SUB_INDENT)
        if sw.val then
            local order = sw.order or {}
            local titles = sw.titles or {}
            local cur = S.genCfg[sw.key]
            sw.val:SetVal("value", S.RusWString(titles[cur] or titles[order[1]] or ""))
        end
    end
    local markerMode = S.genCfg.minimapMarkerMode or "class"

    if markerMode == "avatar" then markerMode = "class_name" end
    if S.markerModeVal then
        local titles = S.MarkerModeTitle or {}
        S.markerModeVal:SetVal("value", S.RusWString(titles[markerMode] or titles["class"] or ""))
    end

    local pinBtnByName, pinVisible = {}, {}
    local shownPins = 0
    local playerLevel = S.PlayerLevel()
    for _, n in ipairs(S.order) do
        if n == S.RIGHT_HEADER_KEY then
            pinVisible[n] = true
            shownPins = shownPins + 1
        else
            local b = S.FindPinBtn(lSide, rSide, n)
            pinBtnByName[n] = b
            pinVisible[n] = (S.ButtonAvailable(n, b, pinMenuReady, playerLevel) ~= false)
            if pinVisible[n] then shownPins = shownPins + 1 end
        end
    end
    S.pinVisibleCount = shownPins
    S.pinVisible = pinVisible

    local pinHdrY = S.GetPinHeaderY()
    if S.groupHeaderRow then
        S.groupHeaderRow:SetPriority(1)
        S.groupHeaderRow:SetPlacementPlain({ alignX = WIDGET_ALIGN_BOTH, alignY = WIDGET_ALIGN_LOW, posX = 0, highPosX = 0, posY = pinHdrY, sizeY = S.GetPinCardH() })
        S.groupHeaderRow:Show(true)
    end
    if S.groupHeaderLbl then S.groupHeaderLbl:SetVal("value", S.RusWString("Настройка кнопок меню")) end
    if S.leftSubHeaderRow then
        S.leftSubHeaderRow:SetPriority(10)
        S.leftSubHeaderRow:SetPlacementPlain({ alignX = WIDGET_ALIGN_BOTH, alignY = WIDGET_ALIGN_LOW, posX = S.CHILD_INDENT, highPosX = S.CHILD_INDENT, posY = pinHdrY + S.HEADER_HEIGHT + 2, sizeY = S.SUBHEADER_HEIGHT })
        S.leftSubHeaderRow:Show(S.isGroupExpanded)
    end

    local evCont = S.GetEventButtonsParent()
    local evBtnByName, evVisible, evState = {}, {}, {}
    local shownEvs = 0
    for _, n in ipairs(S.evOrder) do
        local b = S.FindEventBtn(lSide, evCont, n)
        evBtnByName[n] = b
        local isActive, dynWStr = S.GetLiveEventStatusAndTitle(n, b)
        evState[n] = { isActive = isActive, dynWStr = dynWStr }

        evVisible[n] = (S.ButtonAvailable(n, b, pinMenuReady, playerLevel) ~= false)
        if evVisible[n] then shownEvs = shownEvs + 1 end
    end
    S.evVisibleCount = shownEvs
    S.evVisible = evVisible

    local evHdrY = S.GetEvHeaderY()
    if S.evGroupHeaderRow then
        S.evGroupHeaderRow:SetPriority(1)
        S.evGroupHeaderRow:SetPlacementPlain({ alignX = WIDGET_ALIGN_BOTH, alignY = WIDGET_ALIGN_LOW, posX = 0, highPosX = 0, posY = evHdrY, sizeY = S.GetEvCardH() })
        S.evGroupHeaderRow:Show(true)
    end
    if S.evGroupHeaderLbl then S.evGroupHeaderLbl:SetVal("value", S.RusWString("Панель событий")) end
    if S.listCanvas then
        local totalH = evHdrY + S.GetEvCardH() + 10
        S.listCanvas:SetPlacementPlain({ alignX = WIDGET_ALIGN_BOTH, alignY = WIDGET_ALIGN_LOW, posX = 0, highPosX = 0, posY = 0, sizeY = totalH })
        if S.mainContainer and S.mainContainer.ForceReposition then S.mainContainer:ForceReposition() end
    end

    local slot = 0
    for _, n in ipairs(S.order) do
        local r = S.rowsByName[n]
        if r and r.panel then
            local shown = S.isGroupExpanded and pinVisible[n] == true
            r.panel:Show(shown)
            if shown then
                slot = slot + 1
                r.panel:SetPriority(10)
                r.panel:SetFade(1.0)
                S.AnimateRowToY(r.panel, n, S.BaseRowY(slot), animate, S.rowTargetY)
                if n == S.RIGHT_HEADER_KEY then
                    if r.lbl then r.lbl:SetVal("value", S.RusWString("Правая панель")) r.lbl:SetFade(1.0) end
                else
                    local pinBtn = pinBtnByName[n]
                    if pinBtn then r.origBtn = pinBtn end

                    S.ApplyRowState(r, S.cfg[n], true)
                    if r.lbl then
                        r.lbl:SetVal("value", MenuButtonLabel(n, lSide, rSide))
                    end
                end
            end
        end
    end

    local evSlot = 0
    for _, n in ipairs(S.evOrder) do
        local r = S.evRowsByName[n]
        if r and r.panel then
            local shown = S.isEvGroupExpanded and evVisible[n] == true
            r.panel:Show(shown)
            if shown then
                evSlot = evSlot + 1
                local origEvBtn = evBtnByName[n]
                local st = evState[n] or {}
                r.panel:SetPriority(10)
                r.panel:SetFade(1.0)
                S.AnimateRowToY(r.panel, n, S.BaseEvRowY(evSlot), animate, S.evRowTargetY)
                if origEvBtn then r.origBtn = origEvBtn end
                S.ApplyRowState(r, S.evCfg[n] and st.isActive, true)
                S.ApplyEventRowText(r, n, st.isActive, st.dynWStr, origEvBtn, true)
            end
        end
    end
end

function S.RowSlot(list, visibleMap, name)
    local slot = 0
    for _, n in ipairs(list) do
        local shown = (not visibleMap) or visibleMap[n] ~= false
        if shown then
            slot = slot + 1
            if n == name then return slot end
        end
    end
    return nil
end

function S.UpdateLiveDragSpread()
    if not S.wasDraggingRow then return end
    if not S.draggedName then
        local function CheckList(list, map, targetMap, baseFn, kind, visibleMap)
            for _, n in ipairs(list) do
                local r = map[n]
                local slot = S.RowSlot(list, visibleMap, n)
                if r and r.panel and slot then
                    local p = r.panel:GetPlacementPlain()
                    local expY = targetMap[n] or baseFn(slot)
                    local expX = S.CHILD_INDENT
                    if math.abs((p.posY or 0) - expY) > 2 or math.abs((p.posX or expX) - expX) > 2 then
                        S.draggedName, S.draggedKind = n, kind
                        if r.panel.FinishMoveEffect then r.panel:FinishMoveEffect() end
                        r.panel:SetPriority(250)
                        r.panel:SetFade(0.92)
                        return true
                    end
                end
            end
        end
        if S.isGroupExpanded then CheckList(S.order, S.rowsByName, S.rowTargetY, S.BaseRowY, "pin", S.pinVisible) end
        if not S.draggedName and S.isEvGroupExpanded then CheckList(S.evOrder, S.evRowsByName, S.evRowTargetY, S.BaseEvRowY, "ev", S.evVisible) end
    end
    if not S.draggedName then return end
    local isPin = (S.draggedKind == "pin")
    local curMap = isPin and S.rowsByName or S.evRowsByName
    local curOrder = isPin and S.order or S.evOrder
    local curVisible = isPin and S.pinVisible or S.evVisible
    local dRow = curMap[S.draggedName]
    if not dRow or not dRow.panel then return end
    local p = dRow.panel:GetPlacementPlain()
    local curY = p.posY or 0

    local targetSlot = nil
    local slot = 0
    for _, n in ipairs(curOrder) do
        if (not curVisible) or curVisible[n] ~= false then
            slot = slot + 1
            local expY = (isPin and S.BaseRowY(slot)) or S.BaseEvRowY(slot)
            if curY < expY + S.ROW_HEIGHT * 0.5 then
                targetSlot = slot
                break
            end
        end
    end
    if not targetSlot then targetSlot = slot end
    if S.lastTargetSlot ~= targetSlot then
        S.lastTargetSlot = targetSlot
        local preview = {}
        for _, n in ipairs(curOrder) do
            if n ~= S.draggedName then table.insert(preview, n) end
        end
        local ins = false
        for idx, n in ipairs(preview) do
            if idx == targetSlot then
                table.insert(preview, idx, S.draggedName)
                ins = true
                break
            end
        end
        if not ins then table.insert(preview, S.draggedName) end
        if isPin then
            S.AlignAllButtonsToCorners(preview)
        else
            S.lastFullLeftX = S.AlignEventNotifications(preview, S.lastLeftEndX) or S.lastLeftEndX
            S.UpdateVisualTriggerBoxes(S.lastFullLeftX, S.lastRightWidthX)
            S.ApplyPanelsHoverFade()
        end
    end
end

function S.FinishDragAndSave()
    if S.draggedName and S.lastTargetSlot then
        local isPin = (S.draggedKind == "pin")
        local curOrder = isPin and S.order or S.evOrder
        local others = {}
        for _, n in ipairs(curOrder) do
            if n ~= S.draggedName then table.insert(others, n) end
        end
        local newList = {}
        local ins = false
        for idx, n in ipairs(others) do
            if idx == S.lastTargetSlot then
                table.insert(newList, S.draggedName)
                ins = true
            end
            table.insert(newList, n)
        end
        if not ins then table.insert(newList, S.draggedName) end
        if isPin then
            S.order = newList
            S.rowTargetY = {}
            S.AlignAllButtonsToCorners(S.order)
        else
            S.evOrder = newList
            S.evRowTargetY = {}
            S.lastFullLeftX = S.AlignEventNotifications(S.evOrder, S.lastLeftEndX) or S.lastLeftEndX
            S.UpdateVisualTriggerBoxes(S.lastFullLeftX, S.lastRightWidthX)
            S.ApplyPanelsHoverFade()
        end
        S.SaveCfg()
        S.RefreshRowsLayout(false)
    end
    S.wasDraggingRow, S.draggedName, S.draggedKind, S.lastTargetSlot = false, nil, nil, nil
end

function S.TintWidgetSandLeather(w)
    if not w or not w.SetBackgroundColor then return end
    pcall(function() w:SetBackgroundColor({ r = 0.42, g = 0.08, b = 0.04, a = 0.95 }) end)
end

function S.HideClonedDecor(iconW, depth)
    if not iconW then return end
    local d = (depth or 0) + 1
    if d > 6 then return end
    if not iconW.GetNamedChildren then return end
    local ok, chs = pcall(function() return iconW:GetNamedChildren() end)
    if not (ok and type(chs) == "table") then return end
    for _, ch in pairs(chs) do
        local cn = (ch.GetName and ch:GetName()) or ""
        local okTex, tex = pcall(function() return ch:GetBackgroundTexture() end)
        local hasTexture = okTex and tex ~= nil
        local okKids, kids = pcall(function() return ch:GetNamedChildren() end)
        local kidCount = (okKids and type(kids) == "table") and #kids or 0
        local fadeIt = ICON_TEXT_CHILDREN[cn] == true or IsTextWidget(ch)
            or (not hasTexture and kidCount == 0)
        if fadeIt then
            local okF, cur = pcall(function() return ch:GetFade() end)
            if not (okF and type(cur) == "number" and cur == 0) then
                pcall(function() ch:SetFade(0.0) end)
            end
        end
        if kidCount > 0 then S.HideClonedDecor(ch, d) end
    end
end

function S.VariantOf(b)
    if not b or not b.GetVariant then return nil end

    if b.GetVariantCount then
        local okC, n = pcall(function() return b:GetVariantCount() end)
        if okC and type(n) == "number" and n < 2 then return nil end
    end
    local ok, v = pcall(function() return b:GetVariant() end)
    if ok and type(v) == "number" then return v end
    return nil
end

local function MakeRowIcon(r, preferClean)
    if not r or not r.panel then return nil end
    if not mainForm then return nil end

    if r.icon and not r.iconFromClone and r.origBtn then
        pcall(function() r.icon:DestroyWidget() end)
        r.icon = nil
    end

    if r.icon and r.iconFromClone and r.origBtn and r.iconSrcBtn ~= r.origBtn then
        pcall(function() r.icon:DestroyWidget() end)
        r.icon = nil
        r.iconSrcBtn = nil
        r.iconVariant = nil
    end

    if r.icon and r.iconFromClone and r.origBtn == nil then
        pcall(function() r.icon:DestroyWidget() end)
        r.icon = nil
        r.iconSrcBtn = nil
        r.iconVariant = nil
    end
    if r.icon then return r.icon end
    local w, fromClone = nil, false
    if preferClean then
        local cleanDesc = S.GetAddonWidget("MinimapWidgets", "InterfacerMarkerIcon")
        if cleanDesc then
            local okClean, clean = pcall(function() return mainForm:CreateWidgetByDesc(cleanDesc) end)
            if okClean and clean then w = clean end
        end
    end
    if not w and r.origBtn and r.origBtn.GetWidgetDesc then
        if r.name == S.WISH_ROW then
            local cleanDesc = S.GetAddonWidget("MinimapWidgets", "InterfacerMarkerIcon")
            if cleanDesc then
                local okClean, clean = pcall(function() return mainForm:CreateWidgetByDesc(cleanDesc) end)
                if okClean and clean then w = clean end
            end
        end
    end
    if not w and r.origBtn and r.origBtn.GetWidgetDesc then
        local okClone, cloned = pcall(function() return mainForm:CreateWidgetByDesc(r.origBtn:GetWidgetDesc()) end)
        if okClone and cloned then w, fromClone = cloned, true end
    end
    if not w and not preferClean then
        local cleanDesc = S.GetAddonWidget("MinimapWidgets", "InterfacerMarkerIcon")
        if cleanDesc then
            local okClean, clean = pcall(function() return mainForm:CreateWidgetByDesc(cleanDesc) end)
            if okClean and clean then w = clean end
        end
    end
    if not w then return nil end
    pcall(function() r.panel:AddChild(w) end)
    pcall(function() w:SetName((r.prefix or "") .. "Icon_" .. tostring(r.name)) end)
    pcall(function()
        w:SetPlacementPlain({ alignX = WIDGET_ALIGN_LOW, alignY = WIDGET_ALIGN_CENTER, sizeX = 26, sizeY = 26, posX = 10, posY = 0 })
    end)
    pcall(function() w:SetPriority(20) end)
    pcall(function() w:SetTransparentInput(true) end)
    pcall(function() w:SetClipContent(false) end)
    pcall(function() w:SetFade(1.0) end)
    if fromClone then
        pcall(function() w:SetTransparentInput(true) end)

        r.iconVariant = S.VariantOf(r.origBtn)
        if r.iconVariant ~= nil then pcall(function() w:SetVariant(r.iconVariant) end) end
        S.HideClonedDecor(w, 0)
    end
    pcall(function() w:Show(true) end)
    r.icon = w
    r.iconFromClone = fromClone
    if fromClone then r.iconSrcBtn = r.origBtn end
    return w
end

function S.SetRowIcon(r, fade, preferClean)
    if not r then return end
    local icon = MakeRowIcon(r, preferClean)
    if not icon then return end
    if r.iconFromClone then
        local want = S.VariantOf(r.origBtn)
        if want ~= nil and want ~= r.iconVariant then
            r.iconVariant = want
            pcall(function() icon:SetVariant(want) end)
        end
        S.HideClonedDecor(icon, 0)
    else
        local tex = r.origBtn and S.FindIconTexture(r.origBtn)

        if r.name == S.WISH_ROW and not tex then
            local okCh, chs = pcall(function() return r.origBtn:GetNamedChildren() end)
            if okCh and type(chs) == "table" then
                for _, ch in pairs(chs) do
                    local cn = string.lower((ch.GetName and ch:GetName()) or "")
                    if cn == "image" or cn == "wtimage" then
                        tex = S.FindIconTexture(ch, 0)
                        if tex then break end
                    end
                end
            end
        end
        if tex and r.lastTex ~= tex then
            r.lastTex = tex
            S.ApplyTextureToClone(icon, tex, 0)
        end
    end
    if fade ~= nil then
        if r.lastIconFade ~= fade then
            r.lastIconFade = fade
            pcall(function() icon:SetFade(fade) end)
        end
    end
end

function S.CreateRowWidget(n, chkDesc, origBtn, prefix, mapTable)
    if mapTable[n] then return end
    local rowPanel = mainForm:CreateWidgetByDesc(chkDesc)
    if not rowPanel then return end
    S.listCanvas:AddChild(rowPanel)
    rowPanel:SetName(prefix .. "Row_" .. n)
    rowPanel:SetPriority(10)
    pcall(function() rowPanel:SetBackgroundColor({ r = 1, g = 1, b = 1, a = 1 }) end)
    local lbl = rowPanel:GetChildUnchecked("Label", false)
    local btn = rowPanel:GetChildUnchecked("Button", false)
    if lbl then
        local lp = lbl:GetPlacementPlain()
        lp.posX = 44
        lp.highPosX = 48
        lbl:SetPlacementPlain(lp)
    end
    if btn then
        btn:SetName(prefix .. "Chk_" .. n)
        btn:SetTransparentInput(false)
        local dragBtn = mainForm:CreateWidgetByDesc(btn:GetWidgetDesc())
        if dragBtn then
            rowPanel:AddChild(dragBtn)
            dragBtn:SetName(prefix .. "Drag_" .. n)
            dragBtn:SetPlacementPlain({ alignX = WIDGET_ALIGN_BOTH, alignY = WIDGET_ALIGN_BOTH, posX = 0, highPosX = 60, posY = 0, highPosY = 0 })
            dragBtn:SetFade(0.01)
            dragBtn:Show(true)
            if DnD and DnD.Init then DnD.Init(rowPanel, dragBtn, false, true) end
        end
    end
    local rec = { panel = rowPanel, lbl = lbl, chk = btn, icon = nil,
                  name = n, prefix = prefix, origBtn = origBtn }
    mapTable[n] = rec
    S.SetRowIcon(rec, 1.0)
    rowPanel:Show(true)
    return rec
end
