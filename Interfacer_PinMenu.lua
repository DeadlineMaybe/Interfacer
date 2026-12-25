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

S.evGameActive = S.evGameActive or {}

function S.EventGameActive(evName, b)
    if not b then
        S.evGameActive[evName] = false
        return false
    end
    if evName == S.WISH_ROW then
        if S.evFadedOut[b] and S.evGameActive[evName] ~= nil then
            return S.evGameActive[evName] == true
        end
        local okVis, vis = pcall(function() return b:IsVisible() end)
        local res = okVis and vis == true
        S.evGameActive[evName] = res
        return res
    end
    local slotIdx = tonumber(string.match(evName or "", "%d+"))
    if slotIdx then
        local tex = nil
        if S.EventButtonTexture then
            local okT, got = pcall(S.EventButtonTexture, b)
            if okT then tex = got end
        end
        if tex ~= nil then
            S.evGameActive[evName] = true
            return true
        end
        local ws, plain = S.EventButtonText(b)
        if plain and (string.find(plain, "Бонус", 1, true)
            or string.find(plain, "\193\238\237\243\241", 1, true)) then
            S.evGameActive[evName] = false
            return false
        end
        local evList = S.ActiveEventsForLevel()
        if type(evList) ~= "table" or #evList == 0 then
            return nil
        end
        local res = (evList[slotIdx] ~= nil)
        S.evGameActive[evName] = res
        return res
    end

    if S.evFadedOut[b] and S.evGameActive[evName] ~= nil then
        return S.evGameActive[evName] == true
    end
    S.evGameActive[evName] = true
    return true
end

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

function S.ResetPinCache()
    cachedPinBtns = {}
    cachedPinMenu = nil
    cachedLeftSide = nil
    cachedRightSide = nil
    cachedEventRoot = nil
    cachedEventParent = nil
    cachedApiEventItems = nil
    cachedApiEventScanMs = 0
    cachedWishBtns = nil
    if S.ResetWishCrystalBase then S.ResetWishCrystalBase() end
    if S.ResetIconTextureCache then S.ResetIconTextureCache() end
    if S.ResetEventChildrenCache then S.ResetEventChildrenCache() end
    if S.ResetActiveEventsCache then S.ResetActiveEventsCache() end
end

local function LooksLikePinButton(w)
    if not w then return false end
    if type(w.GetVariantCount) ~= "function" then return false end
    local ok, vc = pcall(function() return w:GetVariantCount() end)
    if not ok or type(vc) ~= "number" then return false end
    return true
end
S.LooksLikePinButton = LooksLikePinButton

function S.FindPinBtn(lSide, rSide, name)
    local b = cachedPinBtns[name]
    if b and IsWidgetValid(b) then
        return b
    end
    if b then cachedPinBtns[name] = nil end

    local function TryName(nm)
        local w = (lSide and lSide:GetChildUnchecked(nm, false))
               or (rSide and rSide:GetChildUnchecked(nm, false))
        if not w then
            local okL, f1 = pcall(function() return lSide:GetChildUnchecked(nm, true) end)
            if okL and IsWidgetValid(f1) then w = f1 end
        end
        if not w then
            local okR, f2 = pcall(function() return rSide:GetChildUnchecked(nm, true) end)
            if okR and IsWidgetValid(f2) then w = f2 end
        end
        if w and IsWidgetValid(w) and LooksLikePinButton(w) then return w end
        return nil
    end

    b = TryName("button" .. name)
    if b then
        cachedPinBtns[name] = b
        return b
    end

    b = TryName(name)
    if b then cachedPinBtns[name] = b end
    return b
end

local cachedEvChildren = nil
local cachedEvChildrenMs = -100000
local EV_CHILDREN_TTL_MS = 500

local function EvChildrenFresh(nowMs)
    return cachedEvChildren ~= nil and (nowMs - cachedEvChildrenMs) < EV_CHILDREN_TTL_MS
end

function S.ResetEventChildrenCache()
    cachedEvChildren = nil
    cachedEvChildrenMs = -100000
end

local EV_LEVEL_OFFSET = 5
local activeEvCache = nil
local activeEvCacheMs = -100000

function S.ResetActiveEventsCache()
    activeEvCache = nil
    activeEvCacheMs = -100000
end

function S.ActiveEventsForLevel()
    local nowMs = (common and common.GetAbsTimeMs and common.GetAbsTimeMs()) or 0
    if activeEvCache and (nowMs - activeEvCacheMs) < 1000 then return activeEvCache end
    activeEvCacheMs = nowMs

    local out = {}
    local rulesApi = rawget(_G, "rules")
    if not rulesApi or type(rulesApi.GetEvents) ~= "function" then
        activeEvCache = out
        return out
    end

    local playerLevel = nil
    if S.PlayerLevel then
        local okL, lvl = pcall(S.PlayerLevel)
        if okL and type(lvl) == "number" and lvl > 0 then playerLevel = lvl end
    end
    local maxLevel = playerLevel and (playerLevel + EV_LEVEL_OFFSET) or nil

    local okIds, ids = pcall(rulesApi.GetEvents)
    if not okIds or type(ids) ~= "table" then
        activeEvCache = out
        return out
    end

    local seen = {}
    local function AddId(id)
        if id == nil or seen[id] then return end
        seen[id] = true

        local notif = nil
        if type(rulesApi.GetNotificationInfo) == "function" then
            local okN, n = pcall(rulesApi.GetNotificationInfo, id)
            if okN and type(n) == "table" then notif = n end
        end
        if not notif then return end

        local okI, info = pcall(rulesApi.GetEventInfo, id)
        if not okI or type(info) ~= "table" then return end

        local lvl = tonumber(info.level) or 0
        if maxLevel and lvl > maxLevel then return end

        local wstr = S.ExtractValidWStr(info.name)
        if not wstr then wstr = S.ExtractValidWStr(notif.text) end

        out[#out + 1] = {
            id = info.id or id,
            sysName = info.sysName,
            level = lvl,
            name = wstr,
            sortName = (function()
                if userMods and userMods.FromWString and wstr then
                    local ok, s = pcall(userMods.FromWString, wstr)
                    if ok and type(s) == "string" then return s end
                end
                return tostring(info.sysName or id)
            end)(),
            image = notif.image,
            text = notif.text,
            sysType = notif.sysType,
        }
    end

    for _, v in ipairs(ids) do AddId(v) end
    for k, v in pairs(ids) do
        if type(k) == "number" and k <= 0 then AddId(v) end
    end

    local imap = rawget(_G, "imap")
    local ENUM_ORDER = {
        ENUM_RuleNotificationType_Chest = 1,
        ENUM_RuleNotificationType_Box = 2,
        ENUM_RuleNotificationType_CrystalSale = 3,
        ENUM_RuleNotificationType_New = 4,
        ENUM_RuleNotificationType_PriceChanging = 5,
        ENUM_RuleNotificationType_Default = 6,
    }
    local function rankOf(it)
        local st = it.sysType
        if st == nil then return 999 end
        if imap and imap[st] ~= nil then return tonumber(imap[st]) or 999 end
        return ENUM_ORDER[st] or 999
    end

    table.sort(out, function(a, b)
        local ar, br = rankOf(a), rankOf(b)
        if ar ~= br then return ar < br end
        return tostring(a.sortName or "") < tostring(b.sortName or "")

    end)

    activeEvCache = out
    return out
end

function S.EventChildren()
    local nowMs = (common and common.GetAbsTimeMs and common.GetAbsTimeMs()) or 0
    if EvChildrenFresh(nowMs) then return cachedEvChildren end
    cachedEvChildrenMs = nowMs

    local out = {}
    if not stateMainForm then
        cachedEvChildren = out
        return out
    end

    local list = {}
    for i = 1, 8 do
        local nm = string.format("Event%02d", i)
        local okW, w = pcall(function() return stateMainForm:GetChildUnchecked(nm, true) end)
        if okW and w and IsWidgetValid(w) then
            local okP, pl = pcall(function() return w:GetPlacementPlain() end)
            local x = 0
            if okP and type(pl) == "table" and type(pl.posX) == "number" then x = pl.posX end
            list[#list + 1] = { w = w, x = x, n = i }
        end
    end
    table.sort(list, function(a, b)
        if a.x ~= b.x then return a.x < b.x end
        return a.n < b.n
    end)
    for i = 1, #list do out[i] = list[i].w end
    return out
end

local function LabelPlain(lbl)
    if not lbl then return nil end
    local tries = { "GetVal", "GetDefaultText", "GetText", "GetWString" }
    for _, fn in ipairs(tries) do
        if type(lbl[fn]) == "function" then
            local ok, v = pcall(function() return lbl[fn](lbl, "value") end)
            if not ok then ok, v = pcall(lbl[fn], lbl) end
            if ok and v ~= nil then
                if type(v) == "string" and string.len(v) > 0 then return v, v end
                local plain = nil
                if userMods and userMods.FromWString then
                    local okP, p = pcall(userMods.FromWString, v)
                    if okP and type(p) == "string" then plain = p end
                end
                if plain and string.len(plain) > 0 then return v, plain end
            end
        end
    end
    return nil
end

function S.EventButtonText(child)
    if not child then return nil end

    local cand = {}
    if child.GetChildUnchecked then
        for _, nm in ipairs({ "wtLabel", "Label", "Text", "wtText", "HeaderText" }) do
            local ok, w = pcall(function() return child:GetChildUnchecked(nm, true) end)
            if ok and w then cand[#cand + 1] = w end
        end
    end

    if child.GetNamedChildren then
        local okC, kids = pcall(function() return child:GetNamedChildren() end)
        if okC and type(kids) == "table" then
            for _, ch in pairs(kids) do
                local cn = string.lower((ch.GetName and ch:GetName()) or "")
                if string.find(cn, "label", 1, true) or string.find(cn, "text", 1, true)
                    or string.find(cn, "name", 1, true) then
                    cand[#cand + 1] = ch
                end
            end
        end
    end

    cand[#cand + 1] = child

    for _, w in ipairs(cand) do
        local ws, plain = LabelPlain(w)
        if plain and string.len(plain) > 0 then return ws, plain end
    end

    local function deepScan(w, depth)
        if not w or depth > 3 then return nil end
        local okC, kids = pcall(function() return w:GetNamedChildren() end)
        if not okC or type(kids) ~= "table" then return nil end
        for _, ch in pairs(kids) do
            local ws, plain = LabelPlain(ch)
            if plain and string.len(plain) > 0 then return ws, plain end
            local rws, rplain = deepScan(ch, depth + 1)
            if rplain then return rws, rplain end
        end
        return nil
    end
    return deepScan(child, 1)
end

function S.EventButtonTexture(child)
    if not child then return nil end

    if child.GetChildUnchecked then
        local ok, w = pcall(function() return child:GetChildUnchecked("Highlight", true) end)
        if ok and w then
            local okT, tex = pcall(function() return w:GetBackgroundTexture() end)
            if okT and tex then return tex end
        end
    end

    if child.GetChildUnchecked then
        local ok, w = pcall(function() return child:GetChildUnchecked("image", true) end)
        if ok and w then
            local okT, tex = pcall(function() return w:GetBackgroundTexture() end)
            if okT and tex then return tex end
        end
    end

    local okSelf, selfTex = pcall(function() return child:GetBackgroundTexture() end)
    if okSelf and selfTex then return selfTex end

    local okC, kids = pcall(function() return child:GetNamedChildren() end)
    if okC and type(kids) == "table" then
        for _, ch in pairs(kids) do
            local cn = string.lower((ch.GetName and ch:GetName()) or "")
            if string.find(cn, "highlight", 1, true) or string.find(cn, "image", 1, true)
                or string.find(cn, "picture", 1, true) or string.find(cn, "icon", 1, true) then
                local okT, tex = pcall(function() return ch:GetBackgroundTexture() end)
                if okT and tex then return tex end
            end
        end
    end
    return nil
end

function S.EventButtonObjectId(child)
    if not child then return nil end

    local function pick(t)
        if t == nil then return nil end
        local ok, id = pcall(function() return t.objectId end)
        if ok and id ~= nil then return id end
        return nil
    end

    if child.GetRaw then
        local okR, raw = pcall(function() return child:GetRaw() end)
        if okR and raw ~= nil then
            local id = pick(raw)
            if id ~= nil then return id end
            local okObj, obj = pcall(function() return raw.object end)
            if okObj and obj ~= nil then
                id = pick(obj)
                if id ~= nil then return id end
            end
        end
    end

    local id = pick(child)
    if id ~= nil then return id end

    if child.GetChildUnchecked then
        local okC, hl = pcall(function() return child:GetChildUnchecked("Highlight", true) end)
        if okC and hl then
            id = pick(hl)
            if id ~= nil then return id end
        end
    end

    return nil
end

function S.GetEventRootAndParent()
    if not stateMainForm then return nil, nil end
    if IsWidgetValid(cachedEventRoot) and IsWidgetValid(cachedEventParent) then
        return cachedEventRoot, cachedEventParent
    end
    local en = stateMainForm:GetChildUnchecked("wtEvents", false)
            or stateMainForm:GetChildUnchecked("EventNotification", false)
            or stateMainForm:GetChildUnchecked("ContextEventNotification", false)
    if not en then
        cachedEventRoot, cachedEventParent = nil, nil
        return nil, nil
    end
    cachedEventRoot = en
    cachedEventParent = (en.GetParent and en:GetParent()) or en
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
    if b and IsWidgetValid(b) then return b end
    cachedEventBtns[name] = nil

    if evCont and evCont.GetChildUnchecked then
        local okC, c = pcall(evCont.GetChildUnchecked, evCont, name, false)
        if okC and c and IsWidgetValid(c) then
            cachedEventBtns[name] = c
            return c
        end
    end
    if lSide and lSide.GetChildUnchecked then
        local okL, l = pcall(lSide.GetChildUnchecked, lSide, name, false)
        if okL and l and IsWidgetValid(l) then
            cachedEventBtns[name] = l
            return l
        end
    end

    local okW, w = pcall(stateMainForm.GetChildUnchecked, stateMainForm, name, true)
    if okW and w and IsWidgetValid(w) then
        cachedEventBtns[name] = w
        return w
    end
    return nil
end

local WISH_ADDON = "billingbonus"
local WISH_SCAN_BUDGET = 20000
local WISH_SCAN_DEPTH = 7
local WISH_FALLBACK_RETRY_MS = 30000

local cachedWishBtns = nil
local lastFruitlessScanMs = -100000
local lastWishDirectMs = -100000
local WISH_DIRECT_RETRY_MS = 3000

local function WishAddonOf(w)
    if not w or not w.GetAddonName then return "" end
    if w.IsValid then
        local okV, valid = pcall(function() return w:IsValid() end)
        if not okV or valid ~= true then return "" end
    end
    local ok, n = pcall(w.GetAddonName, w)
    if ok and n then return string.lower(tostring(n)) end
    return ""
end

local function WishScan(w, depth, found, budget)
    if not w or depth > WISH_SCAN_DEPTH or budget.n <= 0 then return end
    if w.IsValid then
        local okV, valid = pcall(function() return w:IsValid() end)
        if not okV or valid ~= true then return end
    end
    local ok, chs = pcall(w.GetNamedChildren, w)
    if not ok or type(chs) ~= "table" then return end
    for _, ch in pairs(chs) do
        if budget.n <= 0 then return end
        budget.n = budget.n - 1
        if ch then
            local an = WishAddonOf(ch)
            if an ~= "" and string.find(an, WISH_ADDON, 1, true) then
                found[#found + 1] = ch
            end
            WishScan(ch, depth + 1, found, budget)
        end
    end
end

local function WishChildNamed(w, name)
    if not w then return nil end
    if w.GetChildUnchecked then
        local ok, res = pcall(function() return w:GetChildUnchecked(name, false) end)
        if ok and res then return res end
    end
    if w.GetNamedChildren then
        local ok2, chs = pcall(function() return w:GetNamedChildren() end)
        if ok2 and type(chs) == "table" then
            for _, ch in pairs(chs) do
                local cn = (ch.GetName and ch:GetName()) or ""
                if cn == name then return ch end
            end
        end
    end
    return nil
end

local function FindWishDirect()
    if not stateMainForm then return nil end
    local form = WishChildNamed(stateMainForm, "BillingBonuses")
    if not form then return nil end
    local list = WishChildNamed(form, "BillingBonuses")
    if not list then return nil end
    local ok, kids = pcall(list.GetNamedChildren, list)
    if not ok or type(kids) ~= "table" then return nil end
    local out = {}
    for _, ch in pairs(kids) do
        local cn = ""
        if ch and ch.GetName then
            local okN, n = pcall(ch.GetName, ch)
            if okN and type(n) == "string" then cn = n end
        end
        if cn == "Bonus" and string.find(WishAddonOf(ch), WISH_ADDON, 1, true) then
            out[#out + 1] = ch
        end
    end
    if #out == 0 then return nil end
    table.sort(out, function(a, b)
        local an = (a.GetName and a:GetName()) or ""
        local bn = (b.GetName and b:GetName()) or ""
        if an == bn then
            return (a.GetId and a:GetId() or 0) < (b.GetId and b:GetId() or 0)
        end
        return an < bn
    end)
    return out
end

local WISH_SCAN_CHUNK = 400
local wishScanState = nil

local function WishScanReset()
    wishScanState = nil
end

local function WishScanChunked()
    if not stateMainForm then return nil end
    if not wishScanState then
        wishScanState = { stack = { { w = stateMainForm, d = 0 } }, found = {}, budget = WISH_SCAN_BUDGET }
    end
    local st = wishScanState
    local processed = 0
    local stack = st.stack
    while #stack > 0 and processed < WISH_SCAN_CHUNK and st.budget > 0 do
        local item = table.remove(stack)
        st.budget = st.budget - 1
        processed = processed + 1
        if item.d <= WISH_SCAN_DEPTH then
            local alive = true
            if item.w.IsValid then
                local okV, valid = pcall(function() return item.w:IsValid() end)
                alive = okV and valid == true
            end
            if alive then
                local ok, chs = pcall(item.w.GetNamedChildren, item.w)
                if ok and type(chs) == "table" then
                    for _, ch in pairs(chs) do
                        if ch then
                            local an = WishAddonOf(ch)
                            if an ~= "" and string.find(an, WISH_ADDON, 1, true) then
                                st.found[#st.found + 1] = ch
                            end
                            stack[#stack + 1] = { w = ch, d = item.d + 1 }
                        end
                    end
                end
            end
        end
    end
    if #stack == 0 or st.budget <= 0 then
        local out = st.found
        wishScanState = nil
        return out
    end
    return nil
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
        if alive then
            return cachedWishBtns
        end
    end
    cachedWishBtns = nil
    if not stateMainForm then
        return nil
    end

    local nowMs = (common and common.GetAbsTimeMs and common.GetAbsTimeMs()) or 0
    if (nowMs - lastWishDirectMs) < WISH_DIRECT_RETRY_MS then
        return nil
    end

    local direct = FindWishDirect()
    lastWishDirectMs = nowMs
    if direct then
        cachedWishBtns = direct
        return direct
    end

    if not wishScanState then
        if (nowMs - lastFruitlessScanMs) < WISH_FALLBACK_RETRY_MS then
            return nil
        end
        lastFruitlessScanMs = nowMs
    end
    local found = WishScanChunked()
    if not found then
        return nil
    end
    if #found == 0 then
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

local iconTextureCache = setmetatable({}, { __mode = "k" })

function S.FindIconTexture(w, depth)
    if not w or (depth and depth > 4) then return nil end
    local top = (depth == nil or depth == 0)
    if top then
        local cached = iconTextureCache[w]
        if cached ~= nil then return cached or nil end
    end
    local d = (depth or 0) + 1
    local result = nil
    if w.GetNamedChildren then
        local okC, chs = pcall(function() return w:GetNamedChildren() end)
        if okC and type(chs) == "table" then
            local weak = nil
            for _, ch in pairs(chs) do
                local low = string.lower((ch.GetName and ch:GetName()) or "")
                if not NOISE_CHILD_NAMES[low] then
                    if IsIconishName(low) then
                        local tex = TextureOf(ch) or S.FindIconTexture(ch, d)
                        if tex then result = tex break end
                    elseif not weak then
                        weak = ch
                    end
                end
            end
            if not result and weak then
                local tex = TextureOf(weak) or S.FindIconTexture(weak, d)
                if tex then result = tex end
            end
        end
    end

    if not result and d == 1 then
        local tex = TextureOf(w)
        if tex then result = tex end
    end

    if top then
        iconTextureCache[w] = result or false
    end
    return result
end

function S.ResetIconTextureCache()
    iconTextureCache = setmetatable({}, { __mode = "k" })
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
        local isActive = S.EventGameActive(evName, origBtn)
        return isActive, nil, (origBtn and S.FindIconTexture(origBtn, 0) or nil)
    end
    local isActive = S.EventGameActive(evName, origBtn)

    local liveTex = nil
    if origBtn then
        local okT, t = pcall(function() return S.EventButtonTexture(origBtn) end)
        if okT and t then liveTex = t end
        if not liveTex then
            local okF, t2 = pcall(function() return S.FindIconTexture(origBtn, 0) end)
            if okF then liveTex = t2 end
        end
    end

    local nameWs = nil
    local evList = S.ActiveEventsForLevel()

    if liveTex then
        local want = tostring(liveTex)
        for _, it in ipairs(evList) do
            if it.image and tostring(it.image) == want then
                nameWs = it.name or S.ExtractValidWStr(it.text)
                break
            end
        end
    end

    if not nameWs and liveTex then
        local rulesApi = rawget(_G, "rules")
        if rulesApi and type(rulesApi.GetNotificationInfo) == "function"
            and type(rulesApi.GetEvents) == "function" then
            local okIds, ids = pcall(rulesApi.GetEvents)
            if okIds and type(ids) == "table" then
                local want = tostring(liveTex)
                local function try(id)
                    local okN, nf = pcall(rulesApi.GetNotificationInfo, id)
                    if not okN or type(nf) ~= "table" then return false end
                    if nf.image and tostring(nf.image) == want then
                        local okI, inf = pcall(rulesApi.GetEventInfo, id)
                        if okI and type(inf) == "table" then
                            nameWs = S.ExtractValidWStr(inf.name)
                            if not nameWs then nameWs = S.ExtractValidWStr(nf.text) end
                            return nameWs ~= nil
                        end
                    end
                    return false
                end
                for _, v in ipairs(ids) do if try(v) then break end end
                if not nameWs then
                    for k, v in pairs(ids) do
                        if type(k) == "number" and k <= 0 then if try(v) then break end end
                    end
                end
            end
        end
    end

    if not nameWs then
        local slotIdx = tonumber(string.match(evName or "", "%d+"))
        local it = slotIdx and evList[slotIdx] or nil
        if it then nameWs = it.name or S.ExtractValidWStr(it.text) end
    end
    if nameWs then S.cachedLiveWStrings[evName] = nameWs end

    return isActive, nameWs, liveTex
end
function S.UpdateEmeraldSeparator(lSide, posX, showSep)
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

local WISH_CRYSTAL_SCALE = 0.7
local WISH_LIFT_PX = 10
local wishCrystalBase = nil
local wishLabelBaseY = nil
local wishBtnBaseW = nil
local wishBtnBaseH = nil
local wishLiftDisabled = false

function S.ResetWishCrystalBase()
    wishCrystalBase = nil
    wishLabelBaseY = nil
    wishBtnBaseW = nil
    wishBtnBaseH = nil
    wishLiftDisabled = false
end

local function WishPart(parent, name)
    if not (parent and parent.GetChildUnchecked) then return nil end
    local ok, w = pcall(function() return parent:GetChildUnchecked(name, false) end)
    if ok and w then return w end
    return nil
end

local function WishSetPlacement(w, want)
    if not (w and w.GetPlacementPlain and w.SetPlacementPlain) then return end
    local okP, pl = pcall(function() return w:GetPlacementPlain() end)
    if not okP or type(pl) ~= "table" then return end
    local differs = false
    for k, v in pairs(want) do
        local cur = pl[k]
        if type(v) == "number" and (type(cur) ~= "number" or math.abs(cur - v) > 0.01) then
            differs = true
            break
        end
    end
    if not differs then return end
    local p = {}
    for k, v in pairs(pl) do p[k] = v end
    for k, v in pairs(want) do p[k] = v end
    pcall(function() w:SetPlacementPlain(p) end)
end

function S.WishCrystalTick()
    local list = S.FindWishButtons and S.FindWishButtons()
    local b = list and list[1]
    if not (b and IsWidgetValid(b)) then return end

    local uiScale = 1.2
    if S.MM_UiScale then
        local okU, v = pcall(S.MM_UiScale)
        if okU and type(v) == "number" and v > 0 then uiScale = v end
    end

    if not wishBtnBaseW then
        local okBR0, br0 = pcall(function() return b:GetRealRect() end)
        if okBR0 and type(br0) == "table" and type(br0.x1) == "number" then
            wishBtnBaseW = br0.x2 - br0.x1
            wishBtnBaseH = br0.y2 - br0.y1
        end
    end

    local lbl = WishPart(b, "Label")
    if not lbl then return end

    local okLP, lp = pcall(function() return lbl:GetPlacementPlain() end)
    if okLP and type(lp) == "table" and type(lp.posY) == "number" then
        if wishLabelBaseY == nil then wishLabelBaseY = lp.posY end
        if wishLiftDisabled then
            WishSetPlacement(lbl, { posY = wishLabelBaseY })
        else
            WishSetPlacement(lbl, { posY = wishLabelBaseY - WISH_LIFT_PX / uiScale })
        end
    end

    local icon = WishPart(lbl, "Icon")
    if not icon then return end

    if not wishCrystalBase then
        local okIP, ip = pcall(function() return icon:GetPlacementPlain() end)
        if okIP and type(ip) == "table" and type(ip.sizeX) == "number" and type(ip.sizeY) == "number" then
            wishCrystalBase = { sizeX = ip.sizeX, sizeY = ip.sizeY }
        end
    end
    if wishCrystalBase then
        WishSetPlacement(icon, {
            sizeX = wishCrystalBase.sizeX * WISH_CRYSTAL_SCALE,
            sizeY = wishCrystalBase.sizeY * WISH_CRYSTAL_SCALE,
        })
    end

    if wishBtnBaseW and not wishLiftDisabled then
        local okBR, br = pcall(function() return b:GetRealRect() end)
        if okBR and type(br) == "table" and type(br.x1) == "number" then
            local bw, bh = br.x2 - br.x1, br.y2 - br.y1
            if bw > wishBtnBaseW * 1.2 or bh > wishBtnBaseH * 1.2 then
                wishLiftDisabled = true
                if wishLabelBaseY ~= nil then
                    WishSetPlacement(lbl, { posY = wishLabelBaseY })
                end
            end
        end
    end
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
        if not b then
        end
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
                    S.evStockBase = S.evStockBase or {}
                    local base = S.evStockBase[n]
                    if not base then
                        local bw, bh = nil, nil
                        if mainForm and b.GetWidgetDesc then
                            local okS, sample = pcall(function()
                                return mainForm:CreateWidgetByDesc(b:GetWidgetDesc())
                            end)
                            if okS and sample then
                                local okP, bp = pcall(function() return sample:GetPlacementPlain() end)
                                if okP and type(bp) == "table" then
                                    bw = tonumber(bp.sizeX)
                                    bh = tonumber(bp.sizeY)
                                end
                                pcall(function() sample:DestroyWidget() end)
                            end
                        end
                        if not bw or bw <= 22 then bw = 36 end
                        if not bh or bh <= 22 then bh = 36 end
                        base = { w = bw, h = bh }
                        S.evStockBase[n] = base
                    end
                    S.evStockSizes[n] = {
                        w = math.max(22, math.floor(base.w * 0.65 + 0.5)),
                        h = math.max(22, math.floor(base.h * 0.65 + 0.5)),
                    }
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
            local en = S.EventGameActive(n, b)
            if en == nil then
                en = true
                local enBtn = b:GetChildUnchecked("Button", false) or inner
                if enBtn and enBtn.IsEnabled then
                    local okE, rE = pcall(enBtn.IsEnabled, enBtn)
                    if okE and rE == false then en = false end
                end
            end
            if S.evCfg[n] == false or not en then
                S.evFadedOut[b] = true
                local okF, curFade = pcall(function() return b:GetFade() end)
                if not (okF and type(curFade) == "number" and curFade == 0) then
                    pcall(function() b:SetFade(0.0) end)
                end
                if S.SetTransparentDeep then S.SetTransparentDeep(b, true, 0) end
                local okV, visNow = pcall(function() return b:IsVisible() end)
                if okV and visNow then pcall(function() b:Show(false) end) end
            else
                if S.evFadedOut[b] then
                    S.evFadedOut[b] = nil
                    pcall(function() b:SetFade(1.0) end)
                    if S.SetTransparentDeep then S.SetTransparentDeep(b, false, 0) end
                    pcall(function() b:Show(true) end)
                end
                local okV2, vis2 = pcall(function() return b:IsVisible() end)
                if okV2 and not vis2 then pcall(function() b:Show(true) end) end
                if b:IsVisible() then
                    visibleCount = visibleCount + 1
                    if b.GetParent and b:GetParent() ~= lSide then
                        pcall(function() lSide:AddChild(b) end)
                    end

                    if n == S.WISH_ROW then
                        S.EnsureWishHoverSensor(b)
                        if S.WishCrystalTick then pcall(S.WishCrystalTick) end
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

local cachedTriggerBtnDesc = nil

function S.GetTriggerButtonDesc()
    if cachedTriggerBtnDesc ~= nil then return cachedTriggerBtnDesc or nil end
    if not mainForm then return nil end
    local chkDesc = S.GetAddonWidget("LibGUI_Main", "ControlCheckBox")
    if chkDesc then
        local ok, tmp = pcall(function() return mainForm:CreateWidgetByDesc(chkDesc) end)
        if ok and tmp then
            local bRef = tmp:GetChildUnchecked("Button", false) or tmp:GetChildUnchecked("Button", true)
            local d = bRef and bRef.GetWidgetDesc and bRef:GetWidgetDesc()
            if tmp.DestroyWidget then tmp:DestroyWidget() else tmp:Show(false) end
            if d then
                cachedTriggerBtnDesc = d
                return d
            end
        end
    end
    cachedTriggerBtnDesc = false
    return nil
end
