--[[-------------------------------------------------------------------------
    AggroYell - WoW 3.3.5a (WotLK)

    Watches your threat against whatever you are fighting and warns you once
    you climb into pull range. The warning escalates as you get closer to 100%:
    the text grows and reddens, and the sound repeats faster.

    Threat percentages here are "scaled" percentages, the same ones Omen shows.
    100% means you are at the pull threshold for your range - melee pull at
    100%, ranged pull at 130% of the tank's threat, and the API already
    accounts for that.

    /ay for commands and options.
---------------------------------------------------------------------------]]

local ADDON = "AggroYell"

-------------------------------------------------------------------------
-- Defaults
-------------------------------------------------------------------------

local defaults = {
    point       = "CENTER",
    x           = 0,
    y           = 160,

    enabled     = true,
    threshold   = 90,      -- start warning at this scaled threat %
    onlyGroup   = true,    -- only warn when in a party or raid
    onlyCombat  = true,
    ignoreTank  = false,   -- stay quiet if you are the one tanking on purpose

    sound       = true,
    soundName   = "Raid Warning",
    minInterval = 0.40,    -- fastest repeat, at 100%
    maxInterval = 1.30,    -- slowest repeat, at the threshold

    showText    = true,
    showBar     = true,
    raidWarn    = true,    -- also push it through the big raid warning frame
    fontSize    = 28,
    barWidth    = 220,

    locked      = true,
}

-- Sound files that ship with the 3.3.5a client.
local SOUNDS = {
    ["Raid Warning"]  = "Sound\\Interface\\RaidWarning.wav",
    ["Alarm"]         = "Sound\\Interface\\AlarmClockWarning3.wav",
    ["PvP Flag"]      = "Sound\\Spells\\PVPFlagTaken.wav",
    ["Bell"]          = "Sound\\Interface\\AuctionWindowOpen.wav",
    ["Error"]         = "Sound\\Interface\\Error.wav",
}
local SOUND_ORDER = { "Raid Warning", "Alarm", "PvP Flag", "Bell", "Error" }

-------------------------------------------------------------------------
-- State
-------------------------------------------------------------------------

local db
local lastSound  = 0
local lastPoll   = 0
local lastPct    = 0
local wasTanking = false

-------------------------------------------------------------------------
-- Display frame
-------------------------------------------------------------------------

local root = CreateFrame("Frame", "AggroYellFrame", UIParent)
root:SetWidth(300)
root:SetHeight(70)
root:SetMovable(true)
root:EnableMouse(false)
root:SetClampedToScreen(true)
root:SetFrameStrata("HIGH")

local warnText = root:CreateFontString(nil, "OVERLAY")
warnText:SetPoint("TOP", root, "TOP", 0, 0)
warnText:SetJustifyH("CENTER")

local barBG = CreateFrame("Frame", nil, root)
barBG:SetPoint("TOP", warnText, "BOTTOM", 0, -6)
local barBGTex = barBG:CreateTexture(nil, "BACKGROUND")
barBGTex:SetAllPoints(barBG)
barBGTex:SetTexture(0, 0, 0, 0.6)

local bar = barBG:CreateTexture(nil, "ARTWORK")
bar:SetPoint("LEFT", barBG, "LEFT", 0, 0)

-- marker showing where the warning threshold sits on the bar
local mark = barBG:CreateTexture(nil, "OVERLAY")
mark:SetTexture(1, 1, 1, 0.7)
mark:SetWidth(1)

local function LayoutDisplay()
    warnText:SetFont(STANDARD_TEXT_FONT, db.fontSize, "OUTLINE")
    barBG:SetWidth(db.barWidth)
    barBG:SetHeight(10)
    bar:SetHeight(10)
    mark:SetHeight(10)
    mark:ClearAllPoints()
    mark:SetPoint("LEFT", barBG, "LEFT", db.barWidth * (db.threshold / 110), 0)
    root:SetWidth(math.max(300, db.barWidth + 20))
end

local function HideWarning()
    warnText:SetText("")
    bar:Hide(); barBG:Hide(); mark:Hide()
end

-------------------------------------------------------------------------
-- Helpers
-------------------------------------------------------------------------

local function InGroup()
    return (GetNumRaidMembers() or 0) > 0 or (GetNumPartyMembers() or 0) > 0
end

local function PlayWarn(pct)
    if not db.sound then return end

    local now = GetTime()
    -- repeat faster the closer you get to pulling
    local span = 100 - db.threshold
    local t = span > 0 and math.min(1, (pct - db.threshold) / span) or 1
    local interval = db.maxInterval - (db.maxInterval - db.minInterval) * t
    if pct >= 100 then interval = db.minInterval end

    if now - lastSound < interval then return end
    lastSound = now

    local file = SOUNDS[db.soundName] or SOUNDS["Raid Warning"]
    if not PlaySoundFile(file) then
        PlaySound("RaidWarning")
    end
end

local function RaidWarn(msg)
    if not db.raidWarn then return end
    if RaidNotice_AddMessage and RaidWarningFrame then
        RaidNotice_AddMessage(RaidWarningFrame, msg, ChatTypeInfo["RAID_WARNING"])
    end
end

-- Colour ramp: yellow at the threshold through orange to red at 100.
local function ThreatColor(pct)
    if pct >= 100 then return 1, 0.1, 0.1 end
    local span = 100 - db.threshold
    local t = span > 0 and math.min(1, math.max(0, (pct - db.threshold) / span)) or 1
    return 1, 0.85 - 0.75 * t, 0.1
end

-------------------------------------------------------------------------
-- Threat scan
-------------------------------------------------------------------------

-- 3.3.5a has no boss1..boss4 units, so check the handful we can reach.
local WATCH = { "target", "focus", "targettarget" }

local function ScanThreat()
    local bestPct, bestTanking, bestName = 0, false, nil

    for _, unit in ipairs(WATCH) do
        if UnitExists(unit) and UnitCanAttack("player", unit)
           and not UnitIsDeadOrGhost(unit) then
            local isTanking, status, scaled = UnitDetailedThreatSituation("player", unit)
            if scaled and scaled > bestPct then
                bestPct     = scaled
                bestTanking = isTanking and true or false
                bestName    = UnitName(unit)
            end
        end
    end

    return bestPct, bestTanking, bestName
end

-------------------------------------------------------------------------
-- Main loop
-------------------------------------------------------------------------

root:SetScript("OnUpdate", function(self, elapsed)
    if not db or not db.enabled then return end

    lastPoll = lastPoll + elapsed
    if lastPoll < 0.10 then return end
    lastPoll = 0

    if db.onlyCombat and not UnitAffectingCombat("player") then
        HideWarning(); wasTanking = false; return
    end
    if db.onlyGroup and not InGroup() then
        HideWarning(); wasTanking = false; return
    end

    local pct, isTanking, mobName = ScanThreat()

    if db.ignoreTank and isTanking then
        HideWarning(); return
    end

    if pct < db.threshold then
        HideWarning()
        wasTanking = false
        lastPct = pct
        return
    end

    -- we are in the danger zone
    local r, g, b = ThreatColor(pct)

    if db.showText then
        if isTanking or pct >= 100 then
            warnText:SetText("!!! AGGRO !!!")
        else
            warnText:SetText(string.format("THREAT  %d%%", math.floor(pct)))
        end
        -- grow the text as it climbs
        local span = 100 - db.threshold
        local t = span > 0 and math.min(1, (pct - db.threshold) / span) or 1
        warnText:SetFont(STANDARD_TEXT_FONT, db.fontSize + 10 * t, "OUTLINE")
        warnText:SetTextColor(r, g, b)
    else
        warnText:SetText("")
    end

    if db.showBar then
        barBG:Show(); bar:Show(); mark:Show()
        local frac = math.min(1, pct / 110)
        bar:SetWidth(math.max(1, db.barWidth * frac))
        bar:SetTexture(r, g, b, 0.9)
    else
        barBG:Hide(); bar:Hide(); mark:Hide()
    end

    PlayWarn(pct)

    -- one-shot raid warning the moment you actually take it
    if isTanking and not wasTanking then
        RaidWarn("AGGRO" .. (mobName and (" - " .. mobName) or ""))
    end
    wasTanking = isTanking
    lastPct = pct
end)

-------------------------------------------------------------------------
-- Moving
-------------------------------------------------------------------------

local function ApplyLock()
    if db.locked then
        root:EnableMouse(false)
        root:SetBackdrop(nil)
    else
        root:EnableMouse(true)
        root:SetBackdrop({
            bgFile   = "Interface\\Tooltips\\UI-Tooltip-Background",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            tile = true, tileSize = 16, edgeSize = 12,
            insets = { left = 3, right = 3, top = 3, bottom = 3 },
        })
        root:SetBackdropColor(0, 0.6, 1, 0.35)
    end
end

root:RegisterForDrag("LeftButton")
root:SetScript("OnDragStart", function(self)
    if not db.locked then self:StartMoving() end
end)
root:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local point, _, _, x, y = self:GetPoint()
    db.point, db.x, db.y = point, x, y
end)

local function Reposition()
    root:ClearAllPoints()
    root:SetPoint(db.point, UIParent, db.point, db.x, db.y)
end

local function RefreshAll()
    LayoutDisplay()
    ApplyLock()
    Reposition()
end

-------------------------------------------------------------------------
-- Test / preview
-------------------------------------------------------------------------

local testUntil = 0
local testFrame = CreateFrame("Frame")
testFrame:SetScript("OnUpdate", function(self, elapsed)
    if GetTime() > testUntil then
        self:Hide()
        HideWarning()
        return
    end
    local pct = db.threshold + (100 - db.threshold)
                * math.min(1, 1 - (testUntil - GetTime()) / 5)
    local r, g, b = ThreatColor(pct)
    warnText:SetFont(STANDARD_TEXT_FONT, db.fontSize + 10 * ((pct - db.threshold) / math.max(1, 100 - db.threshold)), "OUTLINE")
    warnText:SetText(pct >= 100 and "!!! AGGRO !!!" or string.format("THREAT  %d%%", math.floor(pct)))
    warnText:SetTextColor(r, g, b)
    barBG:Show(); bar:Show(); mark:Show()
    bar:SetWidth(math.max(1, db.barWidth * math.min(1, pct / 110)))
    bar:SetTexture(r, g, b, 0.9)
    PlayWarn(pct)
end)
testFrame:Hide()

local function RunTest()
    testUntil = GetTime() + 5
    testFrame:Show()
end

-------------------------------------------------------------------------
-- Options panel
-------------------------------------------------------------------------

local panel = CreateFrame("Frame", "AggroYellOptions", UIParent)
panel.name = "AggroYell"

local controls, uid = {}, 0
local function NextName(p) uid = uid + 1 return "AggroYell" .. p .. uid end

local function MakeSlider(label, minV, maxV, step, y, get, set)
    local s = CreateFrame("Slider", NextName("Slider"), panel, "OptionsSliderTemplate")
    s:SetPoint("TOPLEFT", 24, y)
    s:SetWidth(250)
    s:SetMinMaxValues(minV, maxV)
    s:SetValueStep(step)
    _G[s:GetName() .. "Low"]:SetText(tostring(minV))
    _G[s:GetName() .. "High"]:SetText(tostring(maxV))
    local title = _G[s:GetName() .. "Text"]
    local function refresh(v)
        title:SetText(label .. ": " .. (step < 1 and string.format("%.2f", v) or math.floor(v + 0.5)))
    end
    s:SetScript("OnValueChanged", function(self, v) refresh(v); set(v); RefreshAll() end)
    s.Init = function() s:SetValue(get()); refresh(get()) end
    table.insert(controls, s)
    return s
end

local function MakeCheck(label, y, get, set)
    local c = CreateFrame("CheckButton", NextName("Check"), panel, "InterfaceOptionsCheckButtonTemplate")
    c:SetPoint("TOPLEFT", 24, y)
    _G[c:GetName() .. "Text"]:SetText(label)
    c:SetScript("OnClick", function(self) set(self:GetChecked() and true or false); RefreshAll() end)
    c.Init = function() c:SetChecked(get()) end
    table.insert(controls, c)
    return c
end

local function BuildPanel()
    local t = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    t:SetPoint("TOPLEFT", 16, -16)
    t:SetText("AggroYell")

    local d = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    d:SetPoint("TOPLEFT", 16, -40)
    d:SetText("Warns when your threat reaches pull range. /ay unlock to move it.")

    MakeCheck("Enabled", -66, function() return db.enabled end, function(v) db.enabled = v end)
    MakeSlider("Warn at threat %", 50, 100, 1, -105,
        function() return db.threshold end, function(v) db.threshold = math.floor(v + 0.5) end)
    MakeCheck("Only while in a group", -140, function() return db.onlyGroup end, function(v) db.onlyGroup = v end)
    MakeCheck("Only while in combat", -170, function() return db.onlyCombat end, function(v) db.onlyCombat = v end)
    MakeCheck("Stay quiet if I am tanking", -200, function() return db.ignoreTank end, function(v) db.ignoreTank = v end)

    MakeCheck("Play sound", -240, function() return db.sound end, function(v) db.sound = v end)
    MakeSlider("Fastest repeat (sec)", 0.2, 2.0, 0.1, -280,
        function() return db.minInterval end, function(v) db.minInterval = v end)
    MakeSlider("Slowest repeat (sec)", 0.5, 4.0, 0.1, -325,
        function() return db.maxInterval end, function(v) db.maxInterval = v end)

    MakeCheck("Show warning text", -365, function() return db.showText end, function(v) db.showText = v end)
    MakeCheck("Show threat bar", -395, function() return db.showBar end, function(v) db.showBar = v end)
    MakeCheck("Also use raid warning frame", -425, function() return db.raidWarn end, function(v) db.raidWarn = v end)

    MakeSlider("Font size", 12, 60, 1, -465,
        function() return db.fontSize end, function(v) db.fontSize = math.floor(v + 0.5) end)
    MakeSlider("Bar width", 100, 500, 10, -510,
        function() return db.barWidth end, function(v) db.barWidth = math.floor(v + 0.5) end)

    -- sound picker
    local sl = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    sl:SetPoint("TOPLEFT", 28, -540)
    sl:SetText("Sound")

    local dd = CreateFrame("Frame", NextName("DD"), panel, "UIDropDownMenuTemplate")
    dd:SetPoint("TOPLEFT", 12, -556)
    UIDropDownMenu_Initialize(dd, function()
        for _, n in ipairs(SOUND_ORDER) do
            local info = UIDropDownMenu_CreateInfo()
            info.text = n
            info.func = function()
                db.soundName = n
                UIDropDownMenu_SetText(dd, n)
                lastSound = 0
                PlaySoundFile(SOUNDS[n])
            end
            UIDropDownMenu_AddButton(info)
        end
    end)
    UIDropDownMenu_SetWidth(dd, 140)
    dd.Init = function() UIDropDownMenu_SetText(dd, db.soundName) end
    table.insert(controls, dd)

    local test = CreateFrame("Button", NextName("Btn"), panel, "UIPanelButtonTemplate")
    test:SetPoint("TOPLEFT", 24, -600)
    test:SetWidth(140); test:SetHeight(24)
    test:SetText("Test Warning")
    test:SetScript("OnClick", RunTest)

    local reset = CreateFrame("Button", NextName("Btn"), panel, "UIPanelButtonTemplate")
    reset:SetPoint("LEFT", test, "RIGHT", 10, 0)
    reset:SetWidth(140); reset:SetHeight(24)
    reset:SetText("Reset Position")
    reset:SetScript("OnClick", function()
        db.point, db.x, db.y = "CENTER", 0, 160
        Reposition()
    end)

    panel.refresh = function()
        for _, c in ipairs(controls) do if c.Init then c.Init() end end
    end

    InterfaceOptions_AddCategory(panel)
end

local function OpenConfig()
    InterfaceOptionsFrame_OpenToCategory(panel)
    InterfaceOptionsFrame_OpenToCategory(panel)  -- Blizzard quirk, needs twice
end

-------------------------------------------------------------------------
-- Slash
-------------------------------------------------------------------------

SLASH_AGGROYELL1 = "/ay"
SLASH_AGGROYELL2 = "/aggroyell"

local function Print(m) print("|cffff5555AggroYell|r: " .. m) end

SlashCmdList["AGGROYELL"] = function(msg)
    local cmd, arg = msg:match("^(%S*)%s*(.-)$")
    cmd = (cmd or ""):lower()
    local num = tonumber(arg)

    if cmd == "" or cmd == "config" then
        OpenConfig()
    elseif cmd == "on" then
        db.enabled = true; Print("enabled.")
    elseif cmd == "off" then
        db.enabled = false; HideWarning(); Print("disabled.")
    elseif cmd == "toggle" then
        db.enabled = not db.enabled
        if not db.enabled then HideWarning() end
        Print(db.enabled and "enabled." or "disabled.")
    elseif cmd == "unlock" then
        db.locked = false; ApplyLock(); RunTest()
        Print("unlocked - drag it, then /ay lock")
    elseif cmd == "lock" then
        db.locked = true; ApplyLock(); Print("locked.")
    elseif cmd == "test" then
        RunTest()
    elseif cmd == "threshold" and num then
        db.threshold = math.max(50, math.min(100, math.floor(num)))
        LayoutDisplay(); Print("warning at " .. db.threshold .. "%")
    elseif cmd == "solo" then
        db.onlyGroup = not db.onlyGroup
        Print("group-only " .. (db.onlyGroup and "ON" or "OFF"))
    elseif cmd == "sound" then
        db.sound = not db.sound
        Print("sound " .. (db.sound and "ON" or "OFF"))
    elseif cmd == "reset" then
        for k, v in pairs(defaults) do db[k] = v end
        RefreshAll(); Print("reset to defaults.")
    else
        Print("commands:")
        print("  /ay                - options panel")
        print("  /ay on | off | toggle")
        print("  /ay unlock | lock  - move the warning")
        print("  /ay test           - preview the warning")
        print("  /ay threshold 90   - warn at this threat percent")
        print("  /ay solo           - toggle the group-only requirement")
        print("  /ay sound          - toggle audio")
        print("  /ay reset")
    end
end

-------------------------------------------------------------------------
-- Events
-------------------------------------------------------------------------

local ev = CreateFrame("Frame")
ev:RegisterEvent("ADDON_LOADED")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("PLAYER_REGEN_ENABLED")

ev:SetScript("OnEvent", function(self, event, ...)
    if event == "ADDON_LOADED" then
        if ... ~= ADDON then return end
        AggroYellDB = AggroYellDB or {}
        db = AggroYellDB
        for k, v in pairs(defaults) do
            if db[k] == nil then db[k] = v end
        end
        BuildPanel()

    elseif event == "PLAYER_LOGIN" then
        RefreshAll()
        HideWarning()

    elseif event == "PLAYER_REGEN_ENABLED" then
        HideWarning()
        wasTanking = false
    end
end)
