local S = Interfacer_S

local fadedOut = setmetatable({}, { __mode = "k" })

local innerCache = setmetatable({}, { __mode = "k" })

local function InnerOf(b)
    local cached = innerCache[b]
    if cached then
        local ok, valid = pcall(function() return cached:IsValid() end)
        if ok and valid == true then return cached end
        innerCache[b] = nil
    end
    local inner = b:GetChildUnchecked("Button", false) or b:GetChildUnchecked("Icon", false)
    if inner then innerCache[b] = inner end
    return inner
end

S.InnerOf = InnerOf

local transparentPrev = setmetatable({}, { __mode = "k" })

local function SetTransparentDeep(w, transparent, depth)
    if not w then return end
    if (depth or 0) > 4 then return end
    if transparent then
        if transparentPrev[w] == nil then
            local ok, cur = pcall(function() return w:GetTransparentInput() end)
            transparentPrev[w] = (ok and cur) or false
        end
        local okC, curNow = pcall(function() return w:GetTransparentInput() end)
        if not (okC and curNow == true) then
            pcall(function() w:SetTransparentInput(true) end)
        end
    else
        local prev = transparentPrev[w]
        if prev ~= nil then
            transparentPrev[w] = nil
            local okC, curNow = pcall(function() return w:GetTransparentInput() end)
            if not (okC and curNow == prev) then
                pcall(function() w:SetTransparentInput(prev) end)
            end
        end
    end
    if w.GetNamedChildren then
        local okC, chs = pcall(function() return w:GetNamedChildren() end)
        if okC and type(chs) == "table" then
            for _, ch in pairs(chs) do
                SetTransparentDeep(ch, transparent, (depth or 0) + 1)
            end
        end
    end
end
S.SetTransparentDeep = SetTransparentDeep

local SWEEP_EVERY = 10
local SWEEP_CALLS = 0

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
        local MAX_W = 64
        local MAX_H = 64
        if type(bw) ~= "number" or bw <= 0 or bw > MAX_W then bw = 32 end
        if type(bh) ~= "number" or bh <= 0 or bh > MAX_H then bh = 32 end
        if type(iw) ~= "number" or iw <= 0 or iw > MAX_W then iw = bw end
        if type(ih) ~= "number" or ih <= 0 or ih > MAX_H then ih = bh end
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
            local okBtn, errBtn = pcall(function()
            local b = S.FindPinBtn(lSide, rSide, n)
            if b then
                S.placedThisPass = S.placedThisPass or {}
                S.placedThisPass[b] = true

                local inner = InnerOf(b)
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
                    if not fadedOut[b] then
                        fadedOut[b] = true
                        local okF, curFade = pcall(function() return b:GetFade() end)
                        if not (okF and type(curFade) == "number" and curFade == 0) then
                            pcall(function() b:SetFade(0.0) end)
                        end
                        SetTransparentDeep(b, true, 0)
                        pcall(function() b:Show(false) end)
                    else
                        local okF, curFade = pcall(function() return b:GetFade() end)
                        if okF and type(curFade) == "number" and curFade ~= 0 then
                            pcall(function() b:SetFade(0.0) end)
                        end
                        SetTransparentDeep(b, true, 0)
                        local okV, visNow = pcall(function() return b:IsVisible() end)
                        if okV and visNow then pcall(function() b:Show(false) end) end
                    end
                else
                    if fadedOut[b] then
                        fadedOut[b] = nil
                        pcall(function() b:SetFade(1.0) end)
                        SetTransparentDeep(b, false, 0)
                        pcall(function() b:Show(true) end)
                    end
                    local okVis2, vis2 = pcall(function() return b:IsVisible() end)
                    if okVis2 and vis2 then
                        local targetParent = inRight and rSide or lSide
                        if b.GetParent and S.LooksLikePinButton and S.LooksLikePinButton(b) then
                            if b:GetParent() ~= targetParent then targetParent:AddChild(b) end
                        end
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
            end)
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
            if S.PlacementTableDiffers(p, want) then b:SetPlacementPlain(want) end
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
            if S.PlacementTableDiffers(p, want) then b:SetPlacementPlain(want) end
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
        local keyParts = {}
        for i = 1, #leftActive do keyParts[#keyParts + 1] = leftActive[i].name end
        keyParts[#keyParts + 1] = "|"
        for i = 1, #rightActive do keyParts[#keyParts + 1] = rightActive[i].name end
        local placedKey = table.concat(keyParts, ",")

        SWEEP_CALLS = SWEEP_CALLS + 1
        local needSweep = (S.sweepKey ~= placedKey) or (SWEEP_CALLS >= SWEEP_EVERY)
        if needSweep then
            SWEEP_CALLS = 0
            S.sweepKey = placedKey

            local SWEEP_SKIP_NAMES = {
                TrigZone_Left = true, TrigZone_Right = true,
                TrigZone_Quest = true, TrigZone_Emotes = true,
                FastLevelup = true, Guild = true,
            }

            local function SweepSkip(w)
                local okN, nm = pcall(function() return w:GetName() end)
                if okN and type(nm) == "string" and SWEEP_SKIP_NAMES[nm] then return true end
                local okT, tp = pcall(function() return w:GetTransparentInput() end)
                if okT and tp == true then
                    local okP, pr = pcall(function() return w:GetPriority() end)
                    if okP and type(pr) == "number" and pr <= 0 then return true end
                end
                return false
            end

            local function Sweep(w, depth)
                if not w or depth > 6 then return end
                local okCh, kids = pcall(function() return w:GetNamedChildren() end)
                if not okCh or type(kids) ~= "table" then return end
                for _, ch in pairs(kids) do
                    if SweepSkip(ch) then
                    else
                        local okV, vc = pcall(function() return ch:GetVariantCount() end)
                        local okG, v = pcall(function() return ch:GetVariant() end)
                        local isPin = (okV and type(vc) == "number") or (okG and type(v) == "number")
                        if isPin and not placed[ch] then
                            local okP, pl = pcall(function() return ch:GetPlacementPlain() end)
                            if okP and type(pl) == "table" and type(pl.posX) == "number"
                                and not (pl.posX <= -1000 and pl.posY <= -1000) then
                                pcall(function() ch:SetFade(0.0) end)
                                pcall(function() ch:Show(false) end)
                            end
                        end
                        if not isPin then Sweep(ch, depth + 1) end
                    end
                end
            end
            Sweep(lSide, 0)
            Sweep(rSide, 0)
        end
    end
end

local CARD_COLLAPSED_H = 36
local CARD_GAP = 10
local CARD_BOTTOM_PAD = 10

function S.GetGenCardH()
    local rows = 10 + ((S.genCfg and S.genCfg.dmgDisplayOn) and 5 or 0)
    return S.isGenGroupExpanded and (S.HEADER_HEIGHT + 2 + rows * S.ROW_HEIGHT + CARD_BOTTOM_PAD) or CARD_COLLAPSED_H
end

function S.GetPnlCardH()
    return S.isPnlGroupExpanded and (S.HEADER_HEIGHT + 2 + 4 * S.ROW_HEIGHT + CARD_BOTTOM_PAD) or CARD_COLLAPSED_H
end

function S.GetPnlHeaderY()
    return S.TOP_PAD + S.GetGenCardH() + CARD_GAP
end

function S.GetPinHeaderY()
    return S.GetPnlHeaderY() + S.GetPnlCardH() + CARD_GAP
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
    if not panel then return end
    if tMap[name] == targetY then return end
    local prevY, indentX = tMap[name], S.CHILD_INDENT
    tMap[name] = targetY
    if panel.FinishMoveEffect then panel:FinishMoveEffect() end
    local pFrom = panel:GetPlacementPlain()
    if prevY ~= nil then pFrom.posY = prevY end
    pFrom.alignX, pFrom.alignY, pFrom.posX, pFrom.highPosX, pFrom.sizeY = WIDGET_ALIGN_BOTH, WIDGET_ALIGN_LOW, indentX, indentX, S.ROW_HEIGHT
    if animate and panel.PlayMoveEffect and math.abs((prevY or targetY) - targetY) > 1 then
        local pTo = {}
        for k, v in pairs(pFrom) do pTo[k] = v end
        pTo.posY = targetY
        panel:SetPlacementPlain(pFrom)
        panel:PlayMoveEffect(pFrom, pTo, 110, EA_MONOTONOUS_INCREASE)
    else
        pFrom.posY = targetY
        panel:SetPlacementPlain(pFrom)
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
    ["Amount"] = true, ["Number"] = true, ["Title"] = true, ["Caption"] = true,
    ["Name"] = true, ["Value"] = true, ["Desc"] = true, ["Description"] = true,
    ["State"] = true, ["Status"] = true, ["Info"] = true, ["Message"] = true,
    ["Note"] = true, ["Hint"] = true, ["SubText"] = true, ["SubLabel"] = true,
}

local ICON_TEXT_NAME_HINTS = {
    "text", "label", "caption", "title", "desc", "value", "name",
    "message", "hint", "status", "state", "note", "tooltip",
}

local function NameLooksTextual(cn)
    if type(cn) ~= "string" or cn == "" then return false end
    local low = string.lower(cn)
    for i = 1, #ICON_TEXT_NAME_HINTS do
        if string.find(low, ICON_TEXT_NAME_HINTS[i], 1, true) then return true end
    end
    return false
end

local function ReadProbe(name)
    local fnName = AVAILABILITY_PROBES[name]
    if not fnName then return nil end

    local function Try(lib)
        if not lib then return nil end
        local fn = lib[fnName]
        if type(fn) ~= "function" then return nil end
        local ok, v = pcall(fn)
        if ok and type(v) == "boolean" then return v end
        return nil
    end

    local v = Try(avatar)
    if v ~= nil then return v end
    return Try(common)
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

    local setDone = false
    if dynWStr then
        setDone = pcall(function() r.lbl:SetVal("value", dynWStr) end)
    end

    if not setDone then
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

    local probe = ReadProbe(name)
    if probe == true then return true end
    if probe == false then return false end

    local state = S.ButtonStateOf(b)
    if state == "ACTIVE" then return true end
    if state == "INACTIVE" or state == "HIDE" then return false end

    local okEn, en = pcall(function() return b:IsEnabled() end)
    if okEn and en == false then return false end

    local okVis, vis = pcall(function() return b:IsVisible() end)
    if okVis and vis == false and not fadedOut[b]
        and not (S.evFadedOut and S.evFadedOut[b]) then
        return false
    end
    return nil
end

function S.ApplyRowState(r, isOn, available, preferClean)
    if not r then return end

    local usable = available ~= false
    local iconFade = 0.45
    if not usable then
        iconFade = 0.25
    elseif isOn then
        iconFade = 1.0
    end
    S.SetRowIcon(r, iconFade, preferClean)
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

function S.ResetButtonCaches(reason)
    if S.ResetPinCache then S.ResetPinCache() end

    S.stockSizes = {}

    do
        local kept = {}
        for _, n in ipairs({ "Event01", "Event02", "Event03", "Event04", "Event05", "WishLamp" }) do
            if S.evStockSizes and S.evStockSizes[n] then kept[n] = S.evStockSizes[n] end
        end
        S.evStockSizes = kept
    end

    S.rowAvailable = {}

    S.sweepKey = nil

    S._rowWidgetState = setmetatable({}, { __mode = "k" })

    local function ResetRow(r)
        if not r then return end
        if r.icon then
            pcall(function() r.icon:DestroyWidget() end)
            r.icon = nil
        end
        r.iconFromClone = nil
        r.iconSrcBtn = nil
        r.iconVariant = nil
        r.decorVariant = nil
        r.lastTex = nil
        r.lastApiTex = nil
        r.lastIconFade = nil
        r.lastLblFade = nil
        r.lastVariant = nil
        r.lastUsable = nil
        r.lastPanelFade = nil
        r.lastShown = nil
        r.lastPriority = nil
        r.lastLblVal = nil
        r.available = nil
    end

    if S.rowsByName then
        for _, r in pairs(S.rowsByName) do ResetRow(r) end
    end
    if S.evRowsByName then
        for _, r in pairs(S.evRowsByName) do ResetRow(r) end
    end

    S.buttonCacheResetReason = reason
    S.buttonCacheResetMs = (common and common.GetAbsTimeMs and common.GetAbsTimeMs()) or 0
end

S.RefreshRowsLayout = function(animate)

    local lSide, rSide = S.GetPinSides()

    local pinMenuReady = (lSide ~= nil)
    local wState = S._rowWidgetState
    if not wState then
        wState = setmetatable({}, { __mode = "k" })
        S._rowWidgetState = wState
    end
    local function WS(w)
        local s = wState[w]
        if not s then s = {} wState[w] = s end
        return s
    end
    local function HeaderWidget(row, priority, placement, visible)
        if not row then return end
        local s = WS(row)
        if s.lastPriority ~= priority then
            s.lastPriority = priority
            row:SetPriority(priority)
        end
        if s.lastPlacement == nil or S.PlacementTableDiffers(s.lastPlacement, placement) then
            s.lastPlacement = placement
            row:SetPlacementPlain(placement)
        end
        if s.lastShown ~= visible then
            s.lastShown = visible
            row:Show(visible)
        end
    end
    local function HeaderLabel(lbl, text)
        if not lbl then return end
        local want = S.RusWString(text)
        local s = WS(lbl)
        if s.lastVal ~= want then
            s.lastVal = want
            lbl:SetVal("value", want)
        end
    end
    HeaderWidget(S.genHeaderRow, 1, { alignX = WIDGET_ALIGN_BOTH, alignY = WIDGET_ALIGN_LOW, posX = 0, highPosX = 0, posY = S.TOP_PAD, sizeY = S.GetGenCardH() }, true)
    HeaderLabel(S.genHeaderLbl, "Общие настройки")
    local genRows = {
        { S.autoHideRow, S.autoHideLbl, S.autoHideChk, S.genCfg.autoHidePanels },
        { S.hideQuestRow, S.hideQuestLbl, S.hideQuestChk, S.genCfg.hideQuestPanel },
        { S.hideEmotesRow, S.hideEmotesLbl, S.hideEmotesChk, S.genCfg.hideEmotesPanel },
        { S.hideRaidRow, S.hideRaidLbl, S.hideRaidChk, S.genCfg.hideRaidPanel },
        { S.showFpsRow, S.showFpsLbl, S.showFpsChk, S.genCfg.showFpsPing },
        { S.showSparkNameRow, S.showSparkNameLbl, S.showSparkNameChk, S.genCfg.showSparkName },
    }
    for idx, entry in ipairs(genRows) do
        local row, lbl, chk, enabled = entry[1], entry[2], entry[3], entry[4]
        if row then
            HeaderWidget(row, 10, {
                alignX = WIDGET_ALIGN_BOTH, alignY = WIDGET_ALIGN_LOW,
                posX = S.CHILD_INDENT, highPosX = S.CHILD_INDENT,
                posY = S.TOP_PAD + S.HEADER_HEIGHT + 2 + (idx - 1) * S.ROW_HEIGHT,
                sizeY = S.ROW_HEIGHT
            }, S.isGenGroupExpanded)
            if lbl then
                local ls = WS(lbl)
                if ls.lastFade ~= 1.0 then
                    ls.lastFade = 1.0
                    lbl:SetFade(1.0)
                end
            end
            if chk then
                local v = enabled and 1 or 0
                local cs = WS(chk)
                if cs.lastVariant ~= v then
                    cs.lastVariant = v
                    chk:SetVariant(v)
                end
            end
        end
    end
    local function GenRowY(idx)
        return S.TOP_PAD + S.HEADER_HEIGHT + 2 + (idx - 1) * S.ROW_HEIGHT
    end
    local function PlaceGenRow(row, idx, visible, indent)
        if not row then return end

        local x = indent or S.CHILD_INDENT
        HeaderWidget(row, 10, {
            alignX = WIDGET_ALIGN_BOTH, alignY = WIDGET_ALIGN_LOW,
            posX = x, highPosX = S.CHILD_INDENT,
            posY = GenRowY(idx), sizeY = S.ROW_HEIGHT
        }, visible)
    end

    local SUB_INDENT = S.CHILD_INDENT + 14

    PlaceGenRow(S.hideEnemyFxRow, 7, S.isGenGroupExpanded)
    if S.hideEnemyFxLbl then S.hideEnemyFxLbl:SetFade(1.0) end
    if S.hideEnemyFxChk then S.hideEnemyFxChk:SetVariant(S.genCfg.hideEnemyFx and 1 or 0) end
    PlaceGenRow(S.bankViewRow, 8, S.isGenGroupExpanded)
    if S.bankViewVal then
        local titles = S.BankViewTitle or {}
        S.bankViewVal:SetVal("value", S.RusWString(titles[S.genCfg.bankView or "classic"] or titles["classic"] or ""))
    end
    PlaceGenRow(S.markerModeRow, 9, S.isGenGroupExpanded)
    PlaceGenRow(S.dmgDisplayRow, 10, S.isGenGroupExpanded)
    if S.dmgDisplayLbl then S.dmgDisplayLbl:SetFade(1.0) end
    if S.dmgDisplayChk then S.dmgDisplayChk:SetVariant(S.genCfg.dmgDisplayOn and 1 or 0) end
    local dmgOpen = S.isGenGroupExpanded and S.genCfg.dmgDisplayOn
    for i, sw in ipairs(S.dmgSwitchRows or {}) do
        PlaceGenRow(sw.row, 10 + i, dmgOpen, SUB_INDENT)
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

    local pnlHdrY = S.GetPnlHeaderY()
    HeaderWidget(S.pnlHeaderRow, 1, { alignX = WIDGET_ALIGN_BOTH, alignY = WIDGET_ALIGN_LOW, posX = 0, highPosX = 0, posY = pnlHdrY, sizeY = S.GetPnlCardH() }, true)
    HeaderLabel(S.pnlHeaderLbl, "Панель умений")
    local function PnlRowY(idx)
        return pnlHdrY + S.HEADER_HEIGHT + 2 + (idx - 1) * S.ROW_HEIGHT
    end
    local function PlacePnlRow(row, idx, visible)
        if not row then return end
        HeaderWidget(row, 10, {
            alignX = WIDGET_ALIGN_BOTH, alignY = WIDGET_ALIGN_LOW,
            posX = S.CHILD_INDENT, highPosX = S.CHILD_INDENT,
            posY = PnlRowY(idx), sizeY = S.ROW_HEIGHT
        }, visible)
    end

    local pnlOpen = S.isPnlGroupExpanded
    PlacePnlRow(S.classModeRow, 1, pnlOpen)
    if S.classModeVal then
        local titles = S.ClassPanelTitle or {}
        local cur = S.genCfg.classPanelMode or "classic"
        S.classModeVal:SetVal("value", S.RusWString(titles[cur] or titles["classic"] or ""))
    end
    PlacePnlRow(S.spellModeRow, 2, pnlOpen)
    if S.spellModeVal then
        local titles = S.SpellPanelTitle or {}
        local cur = S.genCfg.spellPanelMode or "classic"
        S.spellModeVal:SetVal("value", S.RusWString(titles[cur] or titles["classic"] or ""))
    end
    PlacePnlRow(S.hideSoulExpRow, 3, pnlOpen)
    if S.hideSoulExpLbl then S.hideSoulExpLbl:SetFade(1.0) end
    if S.hideSoulExpChk then S.hideSoulExpChk:SetVariant(S.genCfg.hideSoulExpPanel and 1 or 0) end
    PlacePnlRow(S.hideCharExpRow, 4, pnlOpen)
    if S.hideCharExpLbl then S.hideCharExpLbl:SetFade(1.0) end
    if S.hideCharExpChk then S.hideCharExpChk:SetVariant(S.genCfg.hideCharExpPanel and 1 or 0) end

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
    HeaderWidget(S.groupHeaderRow, 1, { alignX = WIDGET_ALIGN_BOTH, alignY = WIDGET_ALIGN_LOW, posX = 0, highPosX = 0, posY = pinHdrY, sizeY = S.GetPinCardH() }, true)
    HeaderLabel(S.groupHeaderLbl, "Настройка кнопок меню")
    if S.leftSubHeaderRow then
        HeaderWidget(S.leftSubHeaderRow, 10, { alignX = WIDGET_ALIGN_BOTH, alignY = WIDGET_ALIGN_LOW, posX = S.CHILD_INDENT, highPosX = S.CHILD_INDENT, posY = pinHdrY + S.HEADER_HEIGHT + 2, sizeY = S.SUBHEADER_HEIGHT }, S.isGroupExpanded)
    end

    local evCont = S.GetEventButtonsParent()
    local evBtnByName, evVisible, evState = {}, {}, {}
    local shownEvs = 0
    for _, n in ipairs(S.evOrder) do
        local b = S.FindEventBtn(lSide, evCont, n)
        evBtnByName[n] = b
        local isActive, dynWStr = S.GetLiveEventStatusAndTitle(n, b)
        evState[n] = { isActive = isActive, dynWStr = dynWStr }

        local gameActive = isActive == true
        evVisible[n] = gameActive
        if evVisible[n] then shownEvs = shownEvs + 1 end
    end
    S.evVisibleCount = shownEvs
    S.evVisible = evVisible

    local evHdrY = S.GetEvHeaderY()
    HeaderWidget(S.evGroupHeaderRow, 1, { alignX = WIDGET_ALIGN_BOTH, alignY = WIDGET_ALIGN_LOW, posX = 0, highPosX = 0, posY = evHdrY, sizeY = S.GetEvCardH() }, true)
    HeaderLabel(S.evGroupHeaderLbl, "Панель событий")
    if S.listCanvas then
        local totalH = evHdrY + S.GetEvCardH() + 10
        if S.lastListTotalH ~= totalH then
            S.lastListTotalH = totalH
            S.listCanvas:SetPlacementPlain({ alignX = WIDGET_ALIGN_BOTH, alignY = WIDGET_ALIGN_LOW, posX = 0, highPosX = 0, posY = 0, sizeY = totalH })
            if S.mainContainer and S.mainContainer.ForceReposition then S.mainContainer:ForceReposition() end
        end
    end

    local slot = 0
    for _, n in ipairs(S.order) do
        local r = S.rowsByName[n]
        if r and r.panel then
            local shown = S.isGroupExpanded and pinVisible[n] == true
            if r.lastShown ~= shown then
                r.lastShown = shown
                r.panel:Show(shown)
            end
            if shown then
                slot = slot + 1
                if r.lastPriority ~= 10 then
                    r.lastPriority = 10
                    r.panel:SetPriority(10)
                end
                S.AnimateRowToY(r.panel, n, S.BaseRowY(slot), animate, S.rowTargetY)
                if n == S.RIGHT_HEADER_KEY then
                    if r.lbl then
                        local want = S.RusWString("Правая панель")
                        if r.lastLblVal ~= want then
                            r.lastLblVal = want
                            r.lbl:SetVal("value", want)
                        end
                        if r.lastLblFade ~= 1.0 then
                            r.lastLblFade = 1.0
                            r.lbl:SetFade(1.0)
                        end
                    end
                else
                    local pinBtn = pinBtnByName[n]
                    if pinBtn then r.origBtn = pinBtn end

                    S.ApplyRowState(r, S.cfg[n], true)
                    if r.lbl then
                        local want = MenuButtonLabel(n, lSide, rSide)
                        if r.lastLblVal ~= want then
                            r.lastLblVal = want
                            r.lbl:SetVal("value", want)
                        end
                    end
                end
            end
        end
    end

    local evSlot = 0
    for _, n in ipairs(S.evOrder) do
        local r = S.evRowsByName[n]
        if r and r.panel then
            local shown = S.isEvGroupExpanded == true and evVisible[n] == true
            if r.lastShown ~= shown then
                r.lastShown = shown
                r.panel:Show(shown)
            end
            if shown then
                evSlot = evSlot + 1
                local origEvBtn = evBtnByName[n]
                local st = evState[n] or {}
                if r.lastPriority ~= 10 then
                    r.lastPriority = 10
                    r.panel:SetPriority(10)
                end
                S.AnimateRowToY(r.panel, n, S.BaseEvRowY(evSlot), animate, S.evRowTargetY)
                if origEvBtn then r.origBtn = origEvBtn end
                S.ApplyRowState(r, S.evCfg[n] and st.isActive, true, true)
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
        local fadeIt = ICON_TEXT_CHILDREN[cn] == true or NameLooksTextual(cn)
            or IsTextWidget(ch)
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
        r.lastTex = nil
        r.lastApiTex = nil
    end

    if r.icon and r.iconFromClone and r.origBtn and r.iconSrcBtn ~= r.origBtn then
        pcall(function() r.icon:DestroyWidget() end)
        r.icon = nil
        r.lastTex = nil
        r.lastApiTex = nil
        r.iconSrcBtn = nil
        r.iconVariant = nil
        r.decorVariant = nil
    end

    if r.icon and r.iconFromClone and r.origBtn == nil then
        pcall(function() r.icon:DestroyWidget() end)
        r.icon = nil
        r.lastTex = nil
        r.lastApiTex = nil
        r.iconSrcBtn = nil
        r.iconVariant = nil
        r.decorVariant = nil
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
        if r.decorVariant ~= r.iconVariant then
            r.decorVariant = r.iconVariant
            S.HideClonedDecor(icon, 0)
        end

        if r.name and r.prefix == "Ev" then
            local apiTex = nil
            if S.EventButtonTexture then
                local okT, t = pcall(function() return S.EventButtonTexture(r.origBtn) end)
                if okT then apiTex = t end
            end
            if apiTex and r.lastApiTex ~= apiTex then
                r.lastApiTex = apiTex
                S.ApplyTextureToClone(icon, apiTex, 0)
            end
        end
    else
        local tex = nil
        if r.name and (r.prefix == "Ev" or r.isEv) and S.EventButtonTexture then
            local okT, t = pcall(function() return S.EventButtonTexture(r.origBtn) end)
            if okT then tex = t end
        end
        if not tex and r.origBtn then tex = S.FindIconTexture(r.origBtn) end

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
    S.SetRowIcon(rec, 1.0, prefix == "Ev")
    rowPanel:Show(true)
    return rec
end
