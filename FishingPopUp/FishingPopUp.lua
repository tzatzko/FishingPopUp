local addonName, ns = ...

local defaults = {
    enabled = true,
    requirePole = true,
    window = 0.35,      -- Max seconds between right-click 1 and right-click 2
    maxHold = 0.25,     -- Max seconds right-click 1 can be held down
    maxMove = 12,       -- Max cursor drift in UI-scaled units
    maxTurn = 0.02,     -- Max facing change in radians (blocks quick camera flicks)
    debug = false,
}

local db
local fishingSpellName = "Fishing"

local isArmed = false
local pendingClear = false
local pendingConfig = false
local armExpireTime = 0
local cooldownUntil = 0

local downValid = false
local downTime = 0
local downX, downY = 0, 0
local downFacing = nil

local FISHING_POLE_CLASS = (Enum and Enum.ItemClass and Enum.ItemClass.Weapon) or 2
local FISHING_POLE_SUBCLASS = (Enum and Enum.ItemWeaponSubclass and Enum.ItemWeaponSubclass.Fishingpole) or 20
local FISHING_PROF_CLASS = Enum and Enum.ItemClass and Enum.ItemClass.Profession
local FISHING_PROF_SUBCLASS = Enum and Enum.ItemProfessionSubclass and Enum.ItemProfessionSubclass.Fishing

local eventFrame = CreateFrame("Frame")
local timerFrame = CreateFrame("Frame")
timerFrame:Hide()

local fishBtn = CreateFrame("Button", "FishingPopUpButton", UIParent, "SecureActionButtonTemplate")
fishBtn:SetWidth(1)
fishBtn:SetHeight(1)
fishBtn:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", -100, -100)
fishBtn:SetAlpha(0)
fishBtn:EnableMouse(false)
fishBtn:SetAttribute("type", "spell")
fishBtn:SetAttribute("spell", fishingSpellName)

local BLOCKED_FRAMES = {
    "LootFrame",
    "MerchantFrame",
    "GossipFrame",
    "MailFrame",
    "BankFrame",
    "GuildBankFrame",
    "QuestFrame",
    "TradeFrame",
    "AuctionFrame",
    "AuctionHouseFrame",
    "ClassTrainerFrame",
    "ItemTextFrame",
}

local function PrintMsg(text)
    if DEFAULT_CHAT_FRAME then
        DEFAULT_CHAT_FRAME:AddMessage("|cff33ff99FishingPopUp|r: " .. text)
    end
end

local function Debug(text)
    if db and db.debug then
        PrintMsg("|cffaaaaaa[debug]|r " .. text)
    end
end

local function InLockdown()
    return InCombatLockdown and InCombatLockdown() or false
end

local function ConfigureClickRegistration()
    if InLockdown() then
        pendingConfig = true
        return
    end
    pendingConfig = false
    local useDown = (GetCVarBool and GetCVarBool("ActionButtonUseKeyDown")) and true or false
    fishBtn:SetAttribute("useOnKeyDown", useDown)
    if useDown then
        fishBtn:RegisterForClicks("LeftButtonDown")
    else
        fishBtn:RegisterForClicks("LeftButtonUp")
    end
    Debug("Click mode: " .. (useDown and "LeftButtonDown" or "LeftButtonUp"))
end

local function ResolveFishingSpellName()
    local name
    if C_Spell and C_Spell.GetSpellName then
        name = C_Spell.GetSpellName(131474) or C_Spell.GetSpellName(7620)
    elseif C_Spell and C_Spell.GetSpellInfo then
        local info = C_Spell.GetSpellInfo(131474) or C_Spell.GetSpellInfo(7620)
        name = info and info.name
    elseif GetSpellInfo then
        name = (GetSpellInfo(131474)) or (GetSpellInfo(7620))
    end

    if name and name ~= "" then
        fishingSpellName = name
        if not InLockdown() then
            fishBtn:SetAttribute("spell", fishingSpellName)
        end
    end
end

local function GetLocalizedFishingPoleSubType()
    if GetItemSubClassInfo then
        local name = GetItemSubClassInfo(FISHING_POLE_CLASS, FISHING_POLE_SUBCLASS)
        if name and name ~= "" then
            return name
        end
    end
    if GetItemInfo then
        local _, _, _, _, _, _, subType = GetItemInfo(6256)
        if subType and subType ~= "" then
            return subType
        end
    end
    return "Fishing Poles"
end

local function IsItemFishingPole(link)
    if not link then return false end
    local getInstant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    if getInstant then
        local _, _, _, _, _, classID, subclassID = getInstant(link)
        if classID == FISHING_POLE_CLASS and subclassID == FISHING_POLE_SUBCLASS then
            return true
        end
        if FISHING_PROF_CLASS and FISHING_PROF_SUBCLASS
            and classID == FISHING_PROF_CLASS and subclassID == FISHING_PROF_SUBCLASS then
            return true
        end
        return false
    end

    if GetItemInfo then
        local _, _, _, _, _, _, subType = GetItemInfo(link)
        if subType and subType == GetLocalizedFishingPoleSubType() then
            return true
        end
    end
    return false
end

local function IsFishingPoleEquipped()
    if GetInventoryItemLink then
        if IsItemFishingPole(GetInventoryItemLink("player", 16)) then
            return true
        end
        -- Retail 10.0+ Profession Tool slot for Fishing (28)
        if Enum and Enum.Profession and Enum.Profession.Fishing then
            local ok, profLink = pcall(GetInventoryItemLink, "player", 28)
            if ok and IsItemFishingPole(profLink) then
                return true
            end
        end
    end
    if IsEquippedItemType then
        return IsEquippedItemType(GetLocalizedFishingPoleSubType()) and true or false
    end
    return false
end

local function IsMouseOverWorldFrame()
    if GetMouseFoci then
        local foci = GetMouseFoci()
        return not foci or not foci[1] or foci[1] == WorldFrame
    elseif GetMouseFocus then
        local focus = GetMouseFocus()
        return not focus or focus == WorldFrame
    end
    return true
end

local function IsBlockedFrameShown()
    for _, name in ipairs(BLOCKED_FRAMES) do
        local frame = _G[name]
        if frame and frame.IsShown and frame:IsShown() then
            return name
        end
    end
    return nil
end

local function IsHoveringWorldTooltip()
    if GameTooltip and GameTooltip:IsShown() and GameTooltip:GetAlpha() > 0.8 then
        local owner = GameTooltip:GetOwner()
        local text = GameTooltipTextLeft1 and GameTooltipTextLeft1:GetText()
        if text and text ~= "" and (owner == UIParent or owner == WorldFrame) then
            return true
        end
    end
    return false
end

local function IsCastingOtherSpell()
    if UnitCastingInfo and UnitCastingInfo("player") then
        return true
    end
    if UnitChannelInfo then
        local chanName = UnitChannelInfo("player")
        if chanName and chanName ~= fishingSpellName then
            return true
        end
    end
    return false
end

local function CanArmFishing()
    if not db or not db.enabled then return false, "disabled" end
    if InLockdown() or (UnitAffectingCombat and UnitAffectingCombat("player")) then
        return false, "in combat"
    end
    if IsModifierKeyDown and IsModifierKeyDown() then return false, "modifier held" end
    if SpellIsTargeting and SpellIsTargeting() then return false, "spell targeting" end
    if GetCursorInfo and GetCursorInfo() then return false, "cursor busy" end
    if not IsMouseOverWorldFrame() then return false, "over UI frame" end
    if UnitIsDeadOrGhost and UnitIsDeadOrGhost("player") then return false, "dead/ghost" end
    if IsMounted and IsMounted() then return false, "mounted" end
    if IsSwimming and IsSwimming() then return false, "swimming" end
    if IsFlying and IsFlying() then return false, "flying" end
    if IsFalling and IsFalling() then return false, "falling" end

    local blocked = IsBlockedFrameShown()
    if blocked then return false, "blocked frame: " .. blocked end

    if UnitExists and UnitExists("mouseover") then return false, "mouseover unit" end
    if IsHoveringWorldTooltip() then return false, "world tooltip active" end
    if IsCastingOtherSpell() then return false, "casting/channeling other spell" end
    if db.requirePole and not IsFishingPoleEquipped() then return false, "no fishing pole equipped" end

    return true
end

local function Disarm()
    if not isArmed then return end
    isArmed = false
    timerFrame:Hide()
    if InLockdown() then
        pendingClear = true
        Debug("disarm deferred (combat lockdown)")
    else
        ClearOverrideBindings(fishBtn)
        pendingClear = false
        Debug("disarmed")
    end
end

ns.Disarm = Disarm

local function Arm()
    if InLockdown() or (UnitAffectingCombat and UnitAffectingCombat("player")) then
        return
    end
    isArmed = true
    armExpireTime = GetTime() + (db.window or 0.35)
    SetOverrideBindingClick(fishBtn, true, "BUTTON2", fishBtn:GetName(), "LeftButton")
    timerFrame:Show()
    Debug(string.format("armed for %.2fs", db.window or 0.35))
end

fishBtn:SetScript("PostClick", function()
    Debug("cast triggered: " .. fishingSpellName)
    cooldownUntil = GetTime() + 0.35
    Disarm()
end)

timerFrame:SetScript("OnUpdate", function()
    if not isArmed then
        timerFrame:Hide()
        return
    end
    if GetTime() >= armExpireTime then
        Debug("window expired")
        Disarm()
    end
end)

WorldFrame:HookScript("OnMouseDown", function(_, button)
    if button ~= "RightButton" or isArmed or not db then return end

    local ok, reason = CanArmFishing()
    if not ok then
        downValid = false
        downTime = 0
        if reason ~= "disabled" and reason ~= "no fishing pole equipped" then
            Debug("down blocked: " .. reason)
        end
        return
    end

    downValid = true
    downTime = GetTime()
    downX, downY = GetCursorPosition()
    downFacing = GetPlayerFacing and GetPlayerFacing() or nil
end)

WorldFrame:HookScript("OnMouseUp", function(_, button)
    if button ~= "RightButton" then return end

    local wasValid = downValid
    local startTime = downTime
    local startX, startY = downX, downY
    local startFacing = downFacing

    downValid = false
    downTime = 0
    downFacing = nil

    if isArmed or not wasValid or startTime == 0 or not db then return end

    local now = GetTime()
    if now < cooldownUntil then
        Debug("up blocked: cooldown")
        return
    end

    local holdTime = now - startTime
    if holdTime > (db.maxHold or 0.25) then
        Debug(string.format("up blocked: held %.2fs", holdTime))
        return
    end

    local upX, upY = GetCursorPosition()
    local scale = (UIParent and UIParent.GetEffectiveScale and UIParent:GetEffectiveScale()) or 1
    if scale <= 0 then scale = 1 end
    local dx = (upX - startX) / scale
    local dy = (upY - startY) / scale
    local maxMove = db.maxMove or 12
    if (dx * dx + dy * dy) > (maxMove * maxMove) then
        Debug("up blocked: cursor moved")
        return
    end

    if startFacing and GetPlayerFacing then
        local upFacing = GetPlayerFacing()
        if upFacing then
            local diff = math.abs(upFacing - startFacing)
            if diff > math.pi then
                diff = (2 * math.pi) - diff
            end
            if diff > (db.maxTurn or 0.02) then
                Debug("up blocked: camera/player turned")
                return
            end
        end
    end

    local ok, reason = CanArmFishing()
    if ok then
        Arm()
    else
        Debug("up blocked: " .. reason)
    end
end)

eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:RegisterEvent("PLAYER_LOGIN")
eventFrame:RegisterEvent("PLAYER_REGEN_DISABLED")
eventFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
eventFrame:RegisterEvent("CVAR_UPDATE")

eventFrame:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" and arg1 == addonName then
        if type(FishingPopUpDB) ~= "table" then
            FishingPopUpDB = {}
        end
        for k, v in pairs(defaults) do
            if FishingPopUpDB[k] == nil then
                FishingPopUpDB[k] = v
            end
        end
        db = FishingPopUpDB
        ResolveFishingSpellName()
    elseif event == "PLAYER_LOGIN" then
        ConfigureClickRegistration()
        ResolveFishingSpellName()
        PrintMsg("v1.2.0 loaded. Type /fpu help for commands.")
    elseif event == "CVAR_UPDATE" then
        if type(arg1) == "string" and arg1:lower() == "actionbuttonusekeydown" then
            ConfigureClickRegistration()
        end
    elseif event == "PLAYER_REGEN_DISABLED" then
        downValid = false
        downTime = 0
        downFacing = nil
        Disarm()
    elseif event == "PLAYER_REGEN_ENABLED" then
        if pendingClear and not InLockdown() then
            ClearOverrideBindings(fishBtn)
            pendingClear = false
        end
        if pendingConfig then
            ConfigureClickRegistration()
        end
    end
end)

local function PrintHelp()
    local autoPopup = (FishingPopUpDB == nil or FishingPopUpDB.popup == nil or FishingPopUpDB.popup.autoPopup ~= false)
    PrintMsg(string.format(
        "enabled=%s | requirePole=%s | window=%.2fs | autoPopup=%s | debug=%s",
        tostring(db.enabled),
        tostring(db.requirePole),
        db.window,
        tostring(autoPopup),
        tostring(db.debug)
    ))
    PrintMsg("Commands: /fpu (toggle popup) | show | hide | auto | reset | toggle | pole | window <sec> | debug | status | help")
end

SLASH_FISHINGPOPUP1 = "/fpu"
SlashCmdList["FISHINGPOPUP"] = function(msg)
    if not db then return end
    local cmd, arg = (msg or ""):match("^%s*(%S*)%s*(.-)%s*$")
    cmd = (cmd or ""):lower()

    if cmd == "" or cmd == "ui" then
        if ns.TogglePopup then
            ns.TogglePopup()
        else
            PrintHelp()
        end
    elseif cmd == "show" then
        if ns.ShowPopup then ns.ShowPopup() end
    elseif cmd == "hide" then
        if ns.HidePopup then ns.HidePopup() end
    elseif cmd == "auto" then
        if ns.ToggleAutoPopup then ns.ToggleAutoPopup() end
    elseif cmd == "reset" then
        if ns.ResetPopupPos then ns.ResetPopupPos() end
    elseif cmd == "toggle" then
        db.enabled = not db.enabled
        if not db.enabled then Disarm() end
        if ns.UpdateToggle then ns.UpdateToggle() end
        PrintMsg("Double right-click fishing enabled: " .. tostring(db.enabled))
    elseif cmd == "pole" then
        db.requirePole = not db.requirePole
        PrintMsg("Require fishing pole: " .. tostring(db.requirePole))
    elseif cmd == "debug" then
        db.debug = not db.debug
        PrintMsg("Debug: " .. tostring(db.debug))
    elseif cmd == "window" then
        local num = tonumber(arg)
        if num and num >= 0.15 and num <= 0.80 then
            db.window = num
            PrintMsg(string.format("Double-click window set to %.2fs", db.window))
        else
            PrintMsg("Usage: /fpu window 0.15 to 0.80")
        end
    elseif cmd == "status" or cmd == "help" then
        PrintHelp()
    else
        PrintMsg("Unknown command '" .. cmd .. "'.")
        PrintHelp()
    end
end
