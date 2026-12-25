local S = Interfacer_S

local FX = {
    optionId = nil,
    prevIndex = nil,
    applied = false,
    tries = 0
}

local ID_CANDIDATES = { "gfx_enemy_fx_transparency", "enemy_fx_transparency" }

local TYPE_MARK = "enemy_fx_transparency"

local function AsCp1251(str)
    local out, i, len = {}, 1, string.len(str)
    while i <= len do
        local b1 = string.byte(str, i)
        if b1 == 208 and i < len then
            local b2 = string.byte(str, i + 1)
            if b2 == 129 then out[#out + 1] = string.char(168)
            elseif b2 >= 144 and b2 <= 191 then out[#out + 1] = string.char(b2 + 48) end
            i = i + 2
        elseif b1 == 209 and i < len then
            local b2 = string.byte(str, i + 1)
            if b2 == 145 then out[#out + 1] = string.char(184)
            elseif b2 >= 128 and b2 <= 143 then out[#out + 1] = string.char(b2 + 112) end
            i = i + 2
        else
            out[#out + 1] = string.char(b1)
            i = i + 1
        end
    end
    return table.concat(out)
end

local NAME_UTF8 = "Непрозрачность чужих эффектов"
local NAME_CP1251 = AsCp1251(NAME_UTF8)

local function Lib()
    local ok, lib = pcall(function() return options end)
    if ok and type(lib) == "table" then return lib end
    return nil
end

local function Call(lib, method, ...)
    local fn = lib[method]
    if type(fn) ~= "function" then return nil end
    local ok, res = pcall(fn, ...)
    if not ok then return nil end
    return res
end

local function Span(t)
    if type(t) ~= "table" then return 1, 0 end
    if t[0] ~= nil then
        local n = 0
        while t[n] ~= nil do n = n + 1 end
        return 0, n
    end
    local n = 0
    while t[n + 1] ~= nil do n = n + 1 end
    return 1, n
end

local function PlainText(v)
    local s
    if type(v) == "string" then
        s = v
    elseif userMods and type(userMods.FromWString) == "function" then
        local ok, plain = pcall(userMods.FromWString, v)
        if ok and type(plain) == "string" then s = plain end
    end
    if type(s) ~= "string" then return nil end
    s = s:gsub("%z", "")
    s = s:gsub("^%s+", ""):gsub("%s+$", "")
    if s == "" then return nil end
    return s
end

local function Refresh(lib)
    pcall(function() lib.Update() end)
end

local function ClearIndex(info)
    local first, count = Span(info["values"])
    if count > 0 then return first end
    return 0
end

local function MatchesTarget(info)
    local ctype = PlainText(info.sysCustomType)
    if ctype and ctype == TYPE_MARK then return true end
    local name = PlainText(info.name)
    if not name then return false end
    return name == NAME_CP1251 or name == NAME_UTF8
end

local function FindInTree(lib)
    local pages = Call(lib, "GetPageIds")
    local pageFirst, pageCount = Span(pages)
    if pageCount == 0 then return nil, false end
    for pi = pageFirst, pageFirst + pageCount - 1 do
        local groups = Call(lib, "GetGroupIds", pages[pi])
        local groupFirst, groupCount = Span(groups)
        for gi = groupFirst, groupFirst + groupCount - 1 do
            local blocks = Call(lib, "GetBlockIds", groups[gi])
            local blockFirst, blockCount = Span(blocks)
            for bi = blockFirst, blockFirst + blockCount - 1 do
                local opts = Call(lib, "GetOptionIds", blocks[bi])
                local optFirst, optCount = Span(opts)
                for oi = optFirst, optFirst + optCount - 1 do
                    local info = Call(lib, "GetOptionInfo", opts[oi])
                    if type(info) == "table" and MatchesTarget(info) then
                        return opts[oi], true
                    end
                end
            end
        end
    end
    return nil, true
end

local function Resolve(lib)
    if FX.optionId ~= nil then return FX.optionId or nil end
    Refresh(lib)
    for _, customId in ipairs(ID_CANDIDATES) do
        local id = Call(lib, "GetOptionByCustomId", customId)
        if id ~= nil then
            FX.optionId = id
            return id
        end
    end

    local byType = Call(lib, "GetOptionsByCustomType", TYPE_MARK)
    local typeFirst, typeCount = Span(byType)
    if typeCount > 0 then
        local id = byType[typeFirst]
        FX.optionId = id
        return id
    end
    local id, ready = FindInTree(lib)

    if ready then FX.optionId = id or false end
    return id
end

local function Info(lib, id)
    local info = Call(lib, "GetOptionInfo", id)
    if type(info) ~= "table" then return nil end
    return info
end

local function SetIndex(lib, id, index)
    local fn = lib.SetOptionCurrentIndex
    if type(fn) ~= "function" then return false end
    if not pcall(fn, id, index) then return false end
    pcall(function() lib.Apply(id) end)
    return true
end

local function SetAndVerify(lib, id, index)
    if not SetIndex(lib, id, index) then return false end
    Refresh(lib)
    local info = Info(lib, id)
    if not info then return true end
    local current = info.currentIndex
    if type(current) ~= "number" then return true end
    return current == index
end

S.FX_Set = function(enabled)
    local lib = Lib()
    if not lib then return false end
    local id = Resolve(lib)
    if not id then return false end
    local info = Info(lib, id)
    if not info then return false end

    if enabled then
        if FX.prevIndex == nil then
            local stored = S.genCfg.enemyFxPrevIndex
            if type(stored) == "number" and stored >= 0 then
                FX.prevIndex = stored
            else
                FX.prevIndex = type(info.currentIndex) == "number" and info.currentIndex or 0
                S.genCfg.enemyFxPrevIndex = FX.prevIndex
                S.SaveCfg()
            end
        end

        local clear = ClearIndex(info)
        if SetAndVerify(lib, id, clear - 1) then return true end
        return SetIndex(lib, id, clear)
    end

    local restore = FX.prevIndex
    if restore == nil then
        local stored = S.genCfg.enemyFxPrevIndex

        if type(stored) ~= "number" or stored < 0 then return true end
        restore = stored
    end
    FX.prevIndex = nil
    return SetIndex(lib, id, restore)
end

S.FX_Tick = function()
    if not S.genCfg or not S.genCfg.hideEnemyFx or FX.applied then return end
    FX.tries = FX.tries + 1
    if FX.tries < 2 then return end
    if S.FX_Set(true) or FX.tries > 20 then FX.applied = true end
end
