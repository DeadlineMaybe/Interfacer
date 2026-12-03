local S = Interfacer_S

local cachedPinMenu = nil
local cachedLeftSide = nil
local cachedRightSide = nil
local cachedEventRoot = nil
local cachedEventParent = nil
local cachedPinBtns = {}
local cachedEventBtns = {}
local cachedApiEventItems = nil
local cachedApiEventScanMs = 0

S.evFadedOut = S.evFadedOut or setmetatable({}, { __mode = "k" })

local function IsWidgetValid(w)
    if not w then return false end
    if not w.IsValid then return true end
    local ok, res = pcall(function() return w:IsValid() end)
    return ok and res == true
end

function S.GetPinSides()
    if not stateMainForm then return nil, nil end
    if not IsWidgetValid(cachedPinMenu) then
        cachedPinMenu = stateMainForm:GetChildUnchecked("PinMenu", false)
                     or stateMainForm:GetChildUnchecked("ContextButtons", false)
        cachedLeftSide, cachedRightSide = nil, nil
    end
    if not cachedPinMenu then return nil, nil end
    local want = { alignX = WIDGET_ALIGN_BOTH, alignY = WIDGET_ALIGN_BOTH, posX = 0, highPosX = 0, posY = 0, highPosY = 0 }
    if S.PlacementDiffers(cachedPinMenu, want) then cachedPinMenu:SetPlacementPlain(want) end
    if not IsWidgetValid(cachedLeftSide) then
        cachedLeftSide = cachedPinMenu:GetChildUnchecked("Left", false)
    end
    if not IsWidgetValid(cachedRightSide) then
        cachedRightSide = cachedPinMenu:GetChildUnchecked("Right", false)
    end
    return cachedLeftSide, cachedRightSide
end

local function IsNameContainer(w)
    if not w then return false end
    local okCh, chs = pcall(function() return w:GetNamedChildren() end)
    if not okCh or type(chs) ~= "table" then return false end

    local named = 0
    for _, ch in pairs(chs) do
        local okN, cn = pcall(function() return ch:GetName() end)
        if okN and type(cn) == "string" and cn ~= "" then named = named + 1 end
    end
    return named >= 3
end

local function CollectNamed(w, name, out, depth)
    if not w then return end
    if (depth or 0) > 8 then return end
    local okCh, chs = pcall(function() return w:GetNamedChildren() end)
    if not okCh or type(chs) ~= "table" then return end
    for _, ch in pairs(chs) do
        local okN, cn = pcall(function() return ch:GetName() end)
        if okN and cn == name then out[#out + 1] = ch end
        CollectNamed(ch, name, out, (depth or 0) + 1)
    end
end

local function ResolvePinWidget(lSide, rSide, b, name)
    if not b or not IsNameContainer(b) then return b end
    local all = {}
    CollectNamed(lSide, name, all, 0)
    CollectNamed(rSide, name, all, 0)
    for _, w in ipairs(all) do
        if not IsNameContainer(w) then return w end
    end
    return b
end

function S.FindPinBtn(lSide, rSide, name)
    local b = cachedPinBtns[name]
    if not IsWidgetValid(b) then
        b = (lSide and lSide:GetChildUnchecked(name, false))
         or (rSide and rSide:GetChildUnchecked(name, false))

        if not b and lSide then
            local okL, found = pcall(function() return lSide:GetChildUnchecked(name, true) end)
            if okL and IsWidgetValid(found) then b = found end
        end
        if not b and rSide then
            local okR, found = pcall(function() return rSide:GetChildUnchecked(name, true) end)
            if okR and IsWidgetValid(found) then b = found end
        end
        if not b and stateMainForm then
            b = stateMainForm:GetChildUnchecked(name, true)
            if b then ((name == "Bag" and rSide) or lSide):AddChild(b) end
        end

        if b then cachedPinBtns[name] = b end
    end

    b = ResolvePinWidget(lSide, rSide, b, name)

    if b and not IsNameContainer(b) then
        cachedPinBtns[name] = b
    else
        cachedPinBtns[name] = nil
    end
    return b
end

function S.GetEventRootAndParent()
    if not stateMainForm then return nil, nil end
    if IsWidgetValid(cachedEventRoot) and IsWidgetValid(cachedEventParent) then
        return cachedEventRoot, cachedEventParent
    end
    local en = stateMainForm:GetChildUnchecked("EventNotification", false)
            or stateMainForm:GetChildUnchecked("ContextEventNotification", false)
    if not en then
        cachedEventRoot, cachedEventParent = nil, nil
        return nil, nil
    end
    cachedEventRoot = en
    local b1 = en:GetChildUnchecked("Event01", true)
    cachedEventParent = (b1 and b1.GetParent and b1:GetParent()) or en
    return cachedEventRoot, cachedEventParent
end

function S.GetEventButtonsParent()
    local _, cont = S.GetEventRootAndParent()
    return cont
end

S.WISH_ROW = "WishLamp"

function S.FindEventBtn(lSide, evCont, name)
    if name == S.WISH_ROW then
        local list = S.FindWishButtons()
        return list and list[1] or nil
    end
    local b = cachedEventBtns[name]
    if not IsWidgetValid(b) then
        b = (lSide and lSide:GetChildUnchecked(name, false))
         or (evCont and evCont:GetChildUnchecked(name, false))
        if not b and stateMainForm then
            b = stateMainForm:GetChildUnchecked(name, true)
        end
        cachedEventBtns[name] = b
    end
    return b
end

local WISH_ADDON = "billingbonus"
local WISH_SCAN_BUDGET = 20000
local WISH_SCAN_DEPTH = 7

local WISH_RETRY_MS = 5000

local cachedWishBtns = nil
local lastFruitlessScanMs = -100000

local function WishAddonOf(w)
    if not w or not w.GetAddonName then return "" end
    local ok, n = pcall(function() return w:GetAddonName() end)
    if ok and n then return string.lower(tostring(n)) end
    return ""
end

local function WishScan(w, depth, found, budget)
    if not w or depth > WISH_SCAN_DEPTH or budget.n <= 0 then return end
    local ok, chs = pcall(function() return w:GetNamedChildren() end)
    if not ok or type(chs) ~= "table" then return end
    for _, ch in pairs(chs) do
        if budget.n <= 0 then return end
        budget.n = budget.n - 1
        if ch then
            if string.find(WishAddonOf(ch), WISH_ADDON, 1, true) then
                found[#found + 1] = ch
            end
            WishScan(ch, depth + 1, found, budget)
        end
    end
end

function S.FindWishButtons()
    if cachedWishBtns then
        local alive = true
        for _, b in ipairs(cachedWishBtns) do
            if not IsWidgetValid(b) then
                alive = false
                break
            end
        end
        if alive then return cachedWishBtns end
    end
    cachedWishBtns = nil
    if not stateMainForm then return nil end

    local nowMs = (common and common.GetAbsTimeMs and common.GetAbsTimeMs()) or 0
    if (nowMs - lastFruitlessScanMs) < WISH_RETRY_MS then return nil end

    local found = {}
    WishScan(stateMainForm, 0, found, { n = WISH_SCAN_BUDGET })
    if #found == 0 then
        lastFruitlessScanMs = nowMs
        return nil
    end

    local IMAGE_NAMES = { "Image", "wtImage" }
    local LABEL_NAMES = { "Label", "wtLabel" }

    local function ChildNames(w)
        local out = {}
        local ok, chs = pcall(function() return w:GetNamedChildren() end)
        if ok and type(chs) == "table" then
            for _, ch in pairs(chs) do
                local cn = (ch.GetName and ch:GetName()) or ""
                if cn ~= "" then out[cn] = true end
            end
        end
        return out
    end

    local function DepthFromForm(w)
        local depth = 0
        local cur = w
        for _ = 1, 12 do
            local ok, p = pcall(function() return cur:GetParent() end)
            if not ok or not p then return depth end
            depth = depth + 1
            if p == stateMainForm then return depth end
            cur = p
        end
        return depth
    end

    local entries = {}
    for _, w in ipairs(found) do
        local okParent, parent = pcall(function() return w:GetParent() end)
        local isForm = okParent and parent == stateMainForm
        if not isForm then
            local kids = ChildNames(w)
            local hasImage, hasLabel = false, false
            for _, nm in ipairs(IMAGE_NAMES) do
                if kids[nm] then hasImage = true break end
            end
            for _, nm in ipairs(LABEL_NAMES) do
                if kids[nm] then hasLabel = true break end
            end
            if hasImage and hasLabel then
                entries[#entries + 1] = w
            end
        end
    end

    if #entries == 0 then
        local bestDepth = nil
        local candidates = {}
        for _, w in ipairs(found) do
            local okParent, parent = pcall(function() return w:GetParent() end)
            local skip = (okParent and parent == stateMainForm)
            if not skip then
                local d = DepthFromForm(w)
                if d >= 2 then
                    candidates[#candidates + 1] = { w = w, d = d }
                    if not bestDepth or d < bestDepth then bestDepth = d end
                end
            end
        end
        if bestDepth then
            for _, c in ipairs(candidates) do
                if c.d == bestDepth then entries[#entries + 1] = c.w end
            end
        end
    end

    if #entries == 0 then
        lastFruitlessScanMs = nowMs
        return nil
    end

    table.sort(entries, function(a, b)
        local an = (a.GetName and a:GetName()) or ""
        local bn = (b.GetName and b:GetName()) or ""
        if an == bn then
            return (a.GetId and a:GetId() or 0) < (b.GetId and b:GetId() or 0)
        end
        return an < bn
    end)
    cachedWishBtns = entries
    return entries
end

function S.GetVisualButtonWidth(name, b)
    if S.stockSizes[name] and S.stockSizes[name].w then
        return (name == "ItemMall" or name == "Bag") and (S.stockSizes[name].w - 4) or S.stockSizes[name].w
    end
    local p = b and b:GetPlacementPlain()
    if p and p.sizeX and p.sizeX > 10 then return p.sizeX end
    if name == "ItemMall" then return 44 end
    if name == "Bag" then return 40 end
    if name == "LFG" then return 38 end
    if name == "FastLevelup" then return 34 end
    return 32
end

function S.ExtractWidgetTexture(w, depth)
    if not w or (depth and depth > 4) then return nil end
    local d = (depth or 0) + 1
    if w.GetBackgroundTexture then
        local ok, tex = pcall(function() return w:GetBackgroundTexture() end)
        if ok and tex then return tex end
    end
    if w.GetNamedChildren then
        local okC, chs = pcall(function() return w:GetNamedChildren() end)
        if okC and type(chs) == "table" then
            for _, ch in pairs(chs) do
                local cn = ch.GetName and ch:GetName() or ""
                if cn ~= "Highlight" and cn ~= "Over" and cn ~= "Glow" then
                    local subTex = S.ExtractWidgetTexture(ch, d)
                    if subTex then return subTex end
                end
            end
        end
    end
    return nil
end

local ICON_NAME_HINTS = { "icon", "pic", "image", "logo", "art" }
local NOISE_CHILD_NAMES = {
    ["highlight"] = true, ["over"] = true, ["glow"] = true, ["pressed"] = true,
    ["normal"] = true, ["disabled"] = true, ["shield"] = true, ["frame"] = true,
    ["background"] = true, ["back"] = true, ["border"] = true, ["selected"] = true
}

local function IsIconishName(low)
    for _, hint in ipairs(ICON_NAME_HINTS) do
        if string.find(low, hint, 1, true) then return true end
    end
    return false
end

local function TextureOf(w)
    if not w then return nil end
    if w.GetBackgroundTexture then
        local ok, tex = pcall(function() return w:GetBackgroundTexture() end)
        if ok and tex then return tex end
    end
    if w.GetForegroundTexture then
        local ok, tex = pcall(function() return w:GetForegroundTexture() end)
        if ok and tex then return tex end
    end
    return nil
end

function S.FindIconTexture(w, depth)
    if not w or (depth and depth > 4) then return nil end
    local d = (depth or 0) + 1
    if w.GetNamedChildren then
        local okC, chs = pcall(function() return w:GetNamedChildren() end)
        if okC and type(chs) == "table" then
            local weak = nil
            for _, ch in pairs(chs) do
                local low = string.lower((ch.GetName and ch:GetName()) or "")
                if not NOISE_CHILD_NAMES[low] then
                    if IsIconishName(low) then
                        local tex = TextureOf(ch) or S.FindIconTexture(ch, d)
                        if tex then return tex end
                    elseif not weak then
                        weak = ch
                    end
                end
            end
            if weak then
                local tex = TextureOf(weak) or S.FindIconTexture(weak, d)
                if tex then return tex end
            end
        end
    end

    if d == 1 then
        local tex = TextureOf(w)
        if tex then return tex end
    end
    return nil
end

function S.ApplyTextureToClone(iconW, tex, depth)
    if not iconW or not tex or (depth and depth > 4) then return false end
    local d = (depth or 0) + 1
    local applied = false
    if iconW.SetBackgroundTexture then
        local ok = pcall(function() iconW:SetBackgroundTexture(tex) end)
        if ok then applied = true end
    end
    if iconW.GetNamedChildren then
        local okC, chs = pcall(function() return iconW:GetNamedChildren() end)
        if okC and type(chs) == "table" then
            for _, ch in pairs(chs) do
                local cn = ch.GetName and ch:GetName() or ""
                if cn == "Icon" or cn == "Button" or cn == "Picture" or cn == "Image" or d == 1 then
                    if S.ApplyTextureToClone(ch, tex, d) then applied = true end
                end
            end
        end
    end
    return applied
end

function S.ExtractValidWStr(val)
    if not val then return nil end
    if common.IsWString and common.IsWString(val) then
        if not common.IsEmptyWString(val) then return val end
        return nil
    end
    if common.ExtractWStringFromVal then
        local ok, w = pcall(common.ExtractWStringFromVal, val)
        if ok and w and not common.IsEmptyWString(w) then return w end
    end
    if type(val) == "string" and val ~= "" then return S.RusWString(val) end
    return nil
end

local function CollectLiveEventApiItems()
    local nowMs = (common and common.GetAbsTimeMs and common.GetAbsTimeMs()) or 0
    if cachedApiEventItems and (nowMs - cachedApiEventScanMs) < 900 then
        return cachedApiEventItems
    end
    cachedApiEventScanMs = nowMs

    local apiItems = {}
    local function AddInfo(info)
        if type(info) ~= "table" then return end
        local wName = S.ExtractValidWStr(info.name or info.title or info.header or info.text or info.label or info.description)
        if wName then
            table.insert(apiItems, {
                wstr = wName,
                tex = info.image or info.icon or info.textureId or info.texture or info.buttonImage
            })
        end
    end

    local function ScanAPI(tbl, listFn, infoFn)
        if not tbl then return end
        if listFn and tbl[listFn] then
            local ok, list = pcall(tbl[listFn])
            if ok and type(list) == "table" then
                for _, v in pairs(list) do
                    if type(v) == "table" then
                        AddInfo(v)
                    elseif infoFn and tbl[infoFn] then
                        local ok2, inf = pcall(tbl[infoFn], v)
                        if ok2 and type(inf) == "table" then AddInfo(inf) end
                    end
                end
            end
        elseif infoFn and tbl[infoFn] then
            for i = 0, 6 do
                local ok2, inf = pcall(tbl[infoFn], i)
                if ok2 and type(inf) == "table" then AddInfo(inf) end
            end
        end
    end

    ScanAPI(rawget(_G, "bonus"), "GetActions", "GetActionInfo")
    ScanAPI(rawget(_G, "bonus"), "GetEventBonusList", "GetEventBonusInfo")
    ScanAPI(rawget(_G, "eventNotification"), "GetNotifications", "GetNotificationInfo")
    ScanAPI(rawget(_G, "avatar"), "GetEventNotifications", "GetEventNotificationInfo")
    ScanAPI(rawget(_G, "calendar"), "GetEvents", "GetEventInfo")

    cachedApiEventItems = apiItems
    return apiItems
end

function S.GetLiveEventStatusAndTitle(evName, origBtn)
    if evName == S.WISH_ROW then
        local isActive = false
        if origBtn then
            local okVis, vis = pcall(function() return origBtn:IsVisible() end)
            isActive = okVis and vis == true
        end
        return isActive, nil, (origBtn and S.FindIconTexture(origBtn, 0) or nil)
    end
    local idx = tonumber(string.match(evName, "%d+")) or 1
    local isActive = origBtn and origBtn.IsVisible and origBtn:IsVisible() or false

    local liveTex = S.FindIconTexture(origBtn, 0)
    local dynWStr, apiTex = S.cachedLiveWStrings[evName], nil
    local apiItems = CollectLiveEventApiItems()

    if liveTex then
        for _, it in ipairs(apiItems) do
            if it.tex and tostring(it.tex) == tostring(liveTex) then
                dynWStr, apiTex = it.wstr, it.tex
                break
            end
        end
    end
    if not dynWStr and apiItems[idx] then
        dynWStr = apiItems[idx].wstr
        apiTex = apiTex or apiItems[idx].tex
    end
    if dynWStr then S.cachedLiveWStrings[evName] = dynWStr end
    return isActive, dynWStr, (liveTex or apiTex)
end

function S.UpdateEmeraldSeparator(lSide, posX, showSep)
    if not lSide or not mainForm then return end
    if not S.emeraldSepBack then
        local grpDesc = GetAddonWidget("LibGUI_Main", "ContainerGroup") or GetAddonWidget("LibGUI_Main", "ControlCheckBox")
        if grpDesc then
            S.emeraldSepBack = mainForm:CreateWidgetByDesc(grpDesc)
            S.emeraldSepCore = mainForm:CreateWidgetByDesc(grpDesc)
            if S.emeraldSepBack and S.emeraldSepCore then
                lSide:AddChild(S.emeraldSepBack)
                lSide:AddChild(S.emeraldSepCore)
                S.emeraldSepBack:SetName("EmeraldSepBack")
                S.emeraldSepCore:SetName("EmeraldSepCore")
                for _, w in ipairs({ S.emeraldSepBack, S.emeraldSepCore }) do
                    local l = w:GetChildUnchecked("HeaderText", true) or w:GetChildUnchecked("Label", true)
                    local b = w:GetChildUnchecked("Button", false)
                    if l then l:Show(false) end
                    if b then b:Show(false) end
                    w:SetTransparentInput(true)
                end
                pcall(function() S.emeraldSepBack:SetBackgroundColor({ r = 0.0, g = 0.55, b = 0.38, a = 0.25 }) end)
                pcall(function() S.emeraldSepCore:SetBackgroundColor({ r = 0.15, g = 0.98, b = 0.68, a = 0.45 }) end)
                S.emeraldSepBack:SetFade(0.35)
                S.emeraldSepCore:SetFade(0.50)
                S.emeraldSepBack:SetPriority(200)
                S.emeraldSepCore:SetPriority(205)
            end
        end
    end
    if S.emeraldSepBack and S.emeraldSepCore then
        if showSep then
            local backWant = { alignX = WIDGET_ALIGN_LOW, alignY = WIDGET_ALIGN_HIGH, posX = posX, highPosY = 2, sizeX = 4, sizeY = 28 }
            local coreWant = { alignX = WIDGET_ALIGN_LOW, alignY = WIDGET_ALIGN_HIGH, posX = posX + 1, highPosY = 4, sizeX = 2, sizeY = 24 }
            if S.PlacementDiffers(S.emeraldSepBack, backWant) then S.emeraldSepBack:SetPlacementPlain(backWant) end
            if S.PlacementDiffers(S.emeraldSepCore, coreWant) then S.emeraldSepCore:SetPlacementPlain(coreWant) end
            if not S.emeraldSepBack:IsVisible() then S.emeraldSepBack:Show(true) end
            if not S.emeraldSepCore:IsVisible() then S.emeraldSepCore:Show(true) end
        else
            if S.emeraldSepBack:IsVisible() then S.emeraldSepBack:Show(false) end
            if S.emeraldSepCore:IsVisible() then S.emeraldSepCore:Show(false) end
        end
    end
end

local FILL_PARENT_PLACEMENT = { alignX = WIDGET_ALIGN_BOTH, alignY = WIDGET_ALIGN_BOTH, posX = 0, highPosX = 0, posY = 0, highPosY = 0 }

function S.EnsureWishHoverSensor(b)
    if not b or not mainForm then return nil end
    if S.wishHoverSensor and IsWidgetValid(S.wishHoverSensor) then return S.wishHoverSensor end
    local desc = S.GetAddonWidget("LibGUI_Main", "HoverSensor")
    if not desc then return nil end
    local ok, sens = pcall(function() return mainForm:CreateWidgetByDesc(desc) end)
    if not ok or not sens then return nil end
    if not pcall(function() b:AddChild(sens) end) then
        pcall(function() sens:DestroyWidget() end)
        return nil
    end
    pcall(function() sens:SetName("IF_WishHover") end)
    pcall(function() sens:SetPlacementPlain(FILL_PARENT_PLACEMENT) end)

    pcall(function() sens:SetPriority(-5) end)
    pcall(function() sens:SetFade(1.0) end)
    pcall(function() sens:SetTransparentInput(true) end)
    pcall(function() sens:Show(true) end)
    S.wishHoverSensor = sens
    return sens
end

S.AlignEventNotifications = function(customEvOrder, startLeftX)
    local enRoot, cont = S.GetEventRootAndParent()
    local lSide = S.GetPinSides()
    if not lSide or not cont then
        S.UpdateEmeraldSeparator(lSide, 0, false)
        return startLeftX or S.lastLeftEndX
    end
    if cont ~= enRoot and S.PlacementDiffers(cont, FILL_PARENT_PLACEMENT) then
        cont:SetPlacementPlain(FILL_PARENT_PLACEMENT)
    end

    local baseX = startLeftX or S.lastLeftEndX or S.EDGE_MARGIN
    local sepX = baseX + 3
    local curX = sepX + 9
    local visibleCount = 0

    for idx = #S.currentLeftWidgets, 1, -1 do
        if S.currentLeftWidgets[idx].isEv then
            table.remove(S.currentLeftWidgets, idx)
        end
    end

    for _, n in ipairs(customEvOrder or S.evOrder) do
        local b = S.FindEventBtn(lSide, cont, n)
        if b then
            if not S.evStockSizes[n] then
                if n == S.WISH_ROW then
                    local tw, th = nil, nil
                    for _, other in ipairs(customEvOrder or S.evOrder) do
                        if other ~= S.WISH_ROW and S.evStockSizes[other] then
                            tw, th = S.evStockSizes[other].w, S.evStockSizes[other].h
                            break
                        end
                    end
                    if not tw or not th then
                        local lp = b:GetPlacementPlain()
                        local lw = tonumber(lp and lp.sizeX) or 0
                        local lh = tonumber(lp and lp.sizeY) or 0
                        if lw < 4 or lh < 4 then lw, lh = 62, 47 end
                        tw = math.max(22, math.floor(lw * 0.65 + 0.5))
                        th = math.max(22, math.floor(lh * 0.65 + 0.5))
                    end
                    S.evStockSizes[n] = { w = tw, h = th }
                else
                    local sample = mainForm:CreateWidgetByDesc(b:GetWidgetDesc())
                    local bp = sample:GetPlacementPlain()
                    sample:DestroyWidget()
                    local sw = (bp and bp.sizeX and bp.sizeX > 22) and bp.sizeX or 36
                    local sh = (bp and bp.sizeY and bp.sizeY > 22) and bp.sizeY or 36
                    S.evStockSizes[n] = { w = math.max(22, math.floor(sw * 0.65 + 0.5)), h = math.max(22, math.floor(sh * 0.65 + 0.5)) }
                end
            end
            local inner = b:GetChildUnchecked("Button", false) or b:GetChildUnchecked("Icon", false)

            local innerRestW, innerRestH = nil, nil
            if not inner and n == S.WISH_ROW then
                local okCh, chs = pcall(function() return b:GetNamedChildren() end)
                if okCh and type(chs) == "table" then
                    for _, ch in pairs(chs) do
                        local cn = string.lower((ch.GetName and ch:GetName()) or "")
                        if cn == "label" or cn == "wtlabel" then
                            local okCh2, chs2 = pcall(function() return ch:GetNamedChildren() end)
                            if okCh2 and type(chs2) == "table" then
                                for _, ch2 in pairs(chs2) do
                                    local cn2 = string.lower((ch2.GetName and ch2:GetName()) or "")
                                    if cn2 == "icon" or cn2 == "wticon" then
                                        inner = ch2
                                        break
                                    end
                                end
                            end
                        end
                        if inner then break end
                    end
                end

                if inner then
                    if S.evStockSizes[n] and S.evStockSizes[n].iw then
                        innerRestW, innerRestH = S.evStockSizes[n].iw, S.evStockSizes[n].ih
                    else
                        local ip = inner:GetPlacementPlain()
                        innerRestW = tonumber(ip and ip.sizeX) or S.evStockSizes[n].w
                        innerRestH = tonumber(ip and ip.sizeY) or S.evStockSizes[n].h
                        S.evStockSizes[n].iw, S.evStockSizes[n].ih = innerRestW, innerRestH
                    end
                end
            end
            local en = true

            if n == S.WISH_ROW then
                local okVis, vis = pcall(function() return b:IsVisible() end)
                if okVis and vis == false then en = false end
            elseif inner and inner.IsEnabled then
                local ok, r = pcall(function() return inner:IsEnabled() end)
                if ok and r == false then en = false end
            end
            if S.evCfg[n] == false or not en then
                S.evFadedOut[b] = true
                b:SetFade(0.0)
                local p = b:GetPlacementPlain()
                p.alignX, p.alignY, p.posX, p.posY = WIDGET_ALIGN_LOW, WIDGET_ALIGN_LOW, -2000, 2000
                b:SetPlacementPlain(p)
            else
                if S.evFadedOut[b] then
                    S.evFadedOut[b] = nil
                    b:SetFade(1.0)
                end
                if b:IsVisible() then
                    visibleCount = visibleCount + 1
                    if b.GetParent and b:GetParent() ~= lSide then
                        pcall(function() lSide:AddChild(b) end)
                    end

                    if n == S.WISH_ROW then
                        S.EnsureWishHoverSensor(b)
                    end
                    local okPr, pr = pcall(function() return b:GetPriority() end)
                    if not okPr or pr ~= 25 then b:SetPriority(25) end
                    local okTp, tp = pcall(function() return b:GetTransparentInput() end)
                    if not okTp or tp ~= false then b:SetTransparentInput(false) end
                    local targetW, targetH = S.evStockSizes[n].w, S.evStockSizes[n].h

                    if n ~= S.WISH_ROW and b.GetNamedChildren then
                        local okCh, chs = pcall(function() return b:GetNamedChildren() end)
                        if okCh and type(chs) == "table" then
                            for _, ch in pairs(chs) do
                                local cn = ch.GetName and ch:GetName() or ""
                                if cn == "Button" or cn == "Icon" or cn == "Picture" or cn == "Image" then
                                    local okI, itp = pcall(function() return ch:GetTransparentInput() end)
                                    if not okI or itp ~= false then ch:SetTransparentInput(false) end
                                end
                                if cn ~= "Count" and cn ~= "Text" and cn ~= "Label" and ch.SetPlacementPlain then
                                    if S.PlacementDiffers(ch, FILL_PARENT_PLACEMENT) then
                                        pcall(function() ch:SetPlacementPlain(FILL_PARENT_PLACEMENT) end)
                                    end
                                end
                            end
                        end
                    end
                    local want = { alignX = WIDGET_ALIGN_LOW, alignY = WIDGET_ALIGN_HIGH, posX = curX, highPosX = 0, posY = 0, highPosY = 2, sizeX = targetW, sizeY = targetH }
                    if S.PlacementDiffers(b, want) then
                        local p = b:GetPlacementPlain()
                        p.sizeX, p.sizeY = targetW, targetH
                        p.alignX, p.alignY, p.posX, p.highPosX, p.posY, p.highPosY = WIDGET_ALIGN_LOW, WIDGET_ALIGN_HIGH, curX, 0, 0, 2
                        b:SetPlacementPlain(p)
                    end
                    curX = curX + targetW + 4

                    local regInnerW = innerRestW or targetW
                    local regInnerH = innerRestH or targetH
                    table.insert(S.currentLeftWidgets, { name = n, btn = b, inner = inner, isEv = true, baseW = targetW, baseH = targetH, innerW = regInnerW, innerH = regInnerH })
                    S.placedThisPass = S.placedThisPass or {}
                    S.placedThisPass[b] = true
                end
            end
        end
    end

    S.UpdateEmeraldSeparator(lSide, sepX, visibleCount > 0)
    return (visibleCount > 0) and curX or baseX
end

function S.GetTriggerButtonDesc()
    if not mainForm then return nil end
    local chkDesc = S.GetAddonWidget("LibGUI_Main", "ControlCheckBox")
    if chkDesc then
        local ok, tmp = pcall(function() return mainForm:CreateWidgetByDesc(chkDesc) end)
        if ok and tmp then
            local bRef = tmp:GetChildUnchecked("Button", false) or tmp:GetChildUnchecked("Button", true)
            local d = bRef and bRef.GetWidgetDesc and bRef:GetWidgetDesc()
            if tmp.DestroyWidget then tmp:DestroyWidget() else tmp:Show(false) end
            if d then return d end
        end
    end
    return nil
end
