local S = Interfacer_S

S.DisableSystemWidgetsOnce = function()
    if S.systemWidgetsCleaned then return end
    S.systemWidgetsCleaned = true

    if common and common.StateUnloadManagedAddon then
        for _, name in ipairs({ "ContextBonusPools", "BonusPools", "ContextLagMeter", "LagMeter" }) do
            pcall(function() common.StateUnloadManagedAddon(name) end)
        end
        if common.GetStateManagedAddons then
            local ok, list = pcall(common.GetStateManagedAddons)
            if ok and type(list) == "table" then
                for _, ad in ipairs(list) do
                    if ad and type(ad.name) == "string" and string.find(string.lower(ad.name), "lagmeter", 1, true) then
                        pcall(function() common.StateUnloadManagedAddon(ad.name) end)
                    end
                end
            end
        end
    end

    if stateMainForm then
        local cab = stateMainForm:GetChildUnchecked("ContextActionbar", false)
        local btm = cab and cab:GetChildUnchecked("Bottom", false)
        if btm and btm:IsVisible() then btm:Show(false) end

        local bp = stateMainForm:GetChildUnchecked("BonusPools", false)
                or stateMainForm:GetChildUnchecked("ContextBonusPools", false)
        if bp and bp:IsVisible() then bp:Show(false) end

        local lm = stateMainForm:GetChildUnchecked("LagMeter", false)
                or stateMainForm:GetChildUnchecked("ContextLagMeter", false)
                or stateMainForm:GetChildUnchecked("LagMeter", true)
        if lm and lm:IsVisible() then lm:Show(false) end
    end
end

S.InitPingTracker = function()
    local function RecordActionAttempt()
        if common and common.GetAbsTimeMs then S.lastPingSentMs = common.GetAbsTimeMs() end
    end
    local function RecordServerReply()
        if S.lastPingSentMs > 0 and common and common.GetAbsTimeMs then
            local diff = common.GetAbsTimeMs() - S.lastPingSentMs
            if diff >= 1 and diff <= 450 then
                if S.lastMeasuredPingMs > 0 then
                    S.lastMeasuredPingMs = math.floor(S.lastMeasuredPingMs * 0.6 + diff * 0.4 + 0.5)
                else
                    S.lastMeasuredPingMs = math.floor(diff + 0.5)
                end
            end
            S.lastPingSentMs = 0
        end
    end
    common.RegisterEventHandler(RecordServerReply, "EVENT_ACTION_PROGRESS_START")
    common.RegisterEventHandler(RecordServerReply, "EVENT_GLOBAL_COOLDOWN")
    common.RegisterEventHandler(RecordServerReply, "EVENT_ACTION_FAILED_SPELL")
    common.RegisterEventHandler(RecordServerReply, "EVENT_ACTION_FAILED_OTHER")
    common.RegisterEventHandler(RecordActionAttempt, "EVENT_AVATAR_TARGET_CHANGED")
    common.RegisterEventHandler(RecordActionAttempt, "EVENT_AVATAR_POS_CHANGED")
end

S.UpdateFpsDisplay = function()
    if not mainForm then return end
    S.DisableSystemWidgetsOnce()

    if common and common.GetAbsTimeMs then
        local nowMs = common.GetAbsTimeMs()
        if S.lastFpsCalcMs > 0 then
            local elapsed = nowMs - S.lastFpsCalcMs
            if elapsed >= 250 then
                S.currentFps = math.max(1, math.floor((S.frameCount * 1000) / elapsed + 0.5))
                S.frameCount = 0
                S.lastFpsCalcMs = nowMs
            end
        else
            S.lastFpsCalcMs = nowMs
            S.frameCount = 0
        end
        if S.lastTickAbsMs > 0 then
            local delta = math.abs((nowMs - S.lastTickAbsMs) - 1000)
            if S.lastMeasuredPingMs == 0 and delta >= 1 and delta < 250 then
                S.lastMeasuredPingMs = math.max(1, math.floor(delta + 0.5))
            end
        end
        S.lastTickAbsMs = nowMs
    end

    if not S.genCfg.showFpsPing then
        if S.myFpsTextWidget and S.myFpsTextWidget:IsVisible() then S.myFpsTextWidget:Show(false) end
        return
    end

    if not S.myFpsTextWidget and mainForm then
        local sldDesc = S.GetAddonWidget("LibGUI_Main", "ControlSlider") or S.GetAddonWidget("LibGUI_Main", "ControlCheckBox")
        local sampleRow = sldDesc and mainForm:CreateWidgetByDesc(sldDesc)
        local labelRef = sampleRow and (sampleRow:GetChildUnchecked("Value", false) or sampleRow:GetChildUnchecked("Label", false))
        if labelRef and labelRef.GetWidgetDesc then
            local ok, label = pcall(function() return mainForm:CreateWidgetByDesc(labelRef:GetWidgetDesc()) end)
            if ok and label then
                mainForm:AddChild(label)
                label:SetName("MyFpsPingText")
                label:SetPlacementPlain({
                    alignX = WIDGET_ALIGN_HIGH, alignY = WIDGET_ALIGN_LOW,
                    sizeX = 220, sizeY = 22,
                    posX = 0, highPosX = 4, posY = 2, highPosY = 0
                })
                label:SetPriority(9999)
                label:SetTransparentInput(true)
                if label.SetClassVal then pcall(function() label:SetClassVal("value", "tip_white") end) end
                S.myFpsTextWidget = label
            end
        end
        if sampleRow and sampleRow.DestroyWidget then sampleRow:DestroyWidget() end
    end

    if S.myFpsTextWidget then
        if not S.myFpsTextWidget:IsVisible() then S.myFpsTextWidget:Show(true) end
        local fpsVal = "--"
        if common and common.GetFPSData then
            local ok, fpsData = pcall(common.GetFPSData)
            if ok and type(fpsData) == "table" then
                local f = fpsData.avg or fpsData.instant
                if type(f) == "number" and f > 0 then
                    fpsVal = tostring(math.floor(f + 0.5))
                end
            elseif ok and type(fpsData) == "number" and fpsData > 0 then
                fpsVal = tostring(math.floor(fpsData + 0.5))
            end
        end
        if fpsVal == "--" and S.currentFps and S.currentFps > 0 then
            fpsVal = tostring(S.currentFps)
        end
        local pingStr = (S.lastMeasuredPingMs and S.lastMeasuredPingMs > 0) and tostring(S.lastMeasuredPingMs) or "--"
        local displayStr = string.format("FPS: %s | PING: %s", fpsVal, pingStr)
        if S.lastFpsDisplay ~= displayStr then
            S.lastFpsDisplay = displayStr
            pcall(function() S.myFpsTextWidget:SetVal("value", S.RusWString(displayStr)) end)
        end
    end
end
