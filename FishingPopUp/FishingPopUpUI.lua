local addonName, ns = ...

local POPUP_WIDTH = 294
local PAD = 12
local ICON_SIZE = 38
local ICON_GAP = 6
local ICONS_PER_ROW = 6
local POLE_ICON_SIZE = 44

local COLOR_BG          = { 0.04, 0.06, 0.09, 0.93 }
local COLOR_CARD        = { 0.08, 0.11, 0.16, 0.92 }
local COLOR_BORDER      = { 0.20, 0.48, 0.62, 0.85 }
local COLOR_BORDER_DIM  = { 0.18, 0.22, 0.28, 0.70 }
local COLOR_ACCENT      = { 0.18, 0.78, 0.95, 1.00 }
local COLOR_GOLD        = { 1.00, 0.80, 0.20, 1.00 }
local COLOR_GREEN       = { 0.25, 0.92, 0.55, 1.00 }
local COLOR_MUTED       = { 0.58, 0.64, 0.72, 1.00 }
local COLOR_SUBTEXT     = { 0.76, 0.84, 0.92, 1.00 }
local COLOR_BANK        = { 0.98, 0.74, 0.28, 1.00 }

local BACKDROP_TEMPLATE = BackdropTemplateMixin and "BackdropTemplate" or nil
local WHITE_TEX = "Interface\\Buttons\\WHITE8x8"

-- =========================================================================
-- Curated Item Catalogs (minExp: 0=Classic, 1=TBC, 2=WotLK)
-- Add any custom WoW Forever item IDs directly to these tables!
-- =========================================================================
local LURE_CATALOG = {
    { id = 6529,  bonus = 25,  dur = "10m", source = "Vendor: Fishing Supplies",       minExp = 0 }, -- Shiny Bauble
    { id = 6530,  bonus = 50,  dur = "10m", source = "Vendor: Fishing Supplies",       minExp = 0 }, -- Nightcrawlers
    { id = 6532,  bonus = 75,  dur = "10m", source = "Vendor: Fishing Supplies",       minExp = 0 }, -- Bright Baubles
    { id = 6533,  bonus = 100, dur = "5m",  source = "Engineering / Auction House",    minExp = 0 }, -- Aquadynamic Fish Attractor
    { id = 6811,  bonus = 50,  dur = "10m", source = "Drop / Crate / Auction House",   minExp = 0 }, -- Aquadynamic Fish Lens
    { id = 7307,  bonus = 75,  dur = "10m", source = "World Drop / Mob Loot",          minExp = 0 }, -- Flesh Eating Worm
    { id = 34861, bonus = 100, dur = "10m", source = "TBC Fishing Daily Bag",          minExp = 1 }, -- Sharpened Fish Hook
    { id = 46006, bonus = 100, dur = "1h",  source = "Vendor: Marcia Chase (Dalaran)", minExp = 2 }, -- Glow Worm
}

local EXTRAVAGANZA_CATALOG = {
    { id = 19970, bonus = 35, source = "Stranglethorn Extravaganza: Grand Prize (40x Speckled Tastyfish)", minExp = 0 },
    { id = 19972, bonus = 5,  source = "Stranglethorn Extravaganza: Keefer's Angelfish turn-in",           minExp = 0 },
    { id = 19969, bonus = 5,  source = "Stranglethorn Extravaganza: Brownell's Blue Striped Racer",        minExp = 0 },
    { id = 19971, bonus = 5,  source = "Stranglethorn Extravaganza: Dezian Queenfish turn-in (Pole Enchant)",
      minExp = 0, isEnchant = true, enchantPatterns = { "eternium", "%+5 fishing" } },
}

local QUEST_BONUS_CATALOG = {
    { id = 12225, bonus = 3,  source = "Quest: The Family and the Fishing Pole (Desolace)",           minExp = 0 },
    { id = 19022, bonus = 25, source = "Quest: Snapjaws, Mon! (Hinterlands - Horde)",                 minExp = 0 },
    { id = 6367,  bonus = 20, source = "Desolace: Shellfish Traps (rare fishing pole)",               minExp = 0 },
    { id = 6366,  bonus = 15, source = "Rare Limited Vendor / World Drop",                            minExp = 0 },
    { id = 6365,  bonus = 5,  source = "Vendor: Fishing Supplies",                                    minExp = 0 },
    { id = 25978, bonus = 20, source = "Quest: Rather Be Fishin' (Shattrath City)",                   minExp = 1 },
    { id = 33820, bonus = 5,  source = "TBC Fishing Daily Bag (+5 equip, Use: +75 lure 10m)",
      minExp = 1, useWhenEquipped = true },
    { id = 34836, bonus = 3,  source = "TBC Fishing Daily Bag (Pole Enchant)",
      minExp = 1, isEnchant = true, enchantPatterns = { "truesilver", "%+3 fishing" } },
    { id = 34832, bonus = 10, source = "TBC Fishing Daily Bag (Drink: +10 Fishing for 3m)",
      minExp = 1, isConsumable = true },
    { id = 44050, bonus = 30, source = "Kalu'ak Exalted Quartermaster (Northrend)",                   minExp = 2 },
    { id = 45991, bonus = 30, source = "Dalaran Fishing Daily Bag",                                   minExp = 2 },
    { id = 45992, bonus = 30, source = "Dalaran Fishing Daily Bag",                                   minExp = 2 },
}

local LURE_BY_ID = {}
for _, info in ipairs(LURE_CATALOG) do LURE_BY_ID[info.id] = info end

local BONUS_BY_ID = {}
for _, info in ipairs(EXTRAVAGANZA_CATALOG) do BONUS_BY_ID[info.id] = info end
for _, info in ipairs(QUEST_BONUS_CATALOG) do BONUS_BY_ID[info.id] = info end

-- =========================================================================
-- State & Caches
-- =========================================================================
local state = {
    pdb = nil,
    selectedLureID = nil,
    poleSlot = nil,
    poleLink = nil,
    wasPoleEquipped = false,
    userDismissed = false,
    pendingRefresh = false,
    pendingToggle = nil,
    hintFlashUntil = 0,
    lastTimerTick = 0,
    lastItemRefresh = 0,
    lastEnabledState = nil,
    refreshQueued = false,
    nonLureCache = {},
    customLureCache = {},
    itemNameCache = {},
}

local ui = {
    frame = nil,
    poleBtn = nil,
    lureButtons = {},
    bbButtons = {},
    questButtons = {},
    customLures = {},
}

local FISHING_POLE_CLASS = (Enum and Enum.ItemClass and Enum.ItemClass.Weapon) or 2
local FISHING_POLE_SUBCLASS = (Enum and Enum.ItemWeaponSubclass and Enum.ItemWeaponSubclass.Fishingpole) or 20
local FISHING_PROF_CLASS = Enum and Enum.ItemClass and Enum.ItemClass.Profession
local FISHING_PROF_SUBCLASS = Enum and Enum.ItemProfessionSubclass and Enum.ItemProfessionSubclass.Fishing

local scanTooltip = CreateFrame("GameTooltip", "FishingPopUpScanTip", WorldFrame, "GameTooltipTemplate")
scanTooltip:SetOwner(WorldFrame, "ANCHOR_NONE")

-- =========================================================================
-- Compatibility Helpers (Classic Era / TBC / WotLK / Retail)
-- =========================================================================
local function InLockdown()
    return InCombatLockdown and InCombatLockdown() or false
end

local function SetSolidColor(tex, r, g, b, a)
    if tex.SetColorTexture then
        tex:SetColorTexture(r, g, b, a)
    else
        tex:SetTexture(r, g, b, a)
    end
end

local function ApplyCardBackdrop(frame, bg, border, edgeSize)
    if not frame.SetBackdrop then return end
    frame:SetBackdrop({
        bgFile = WHITE_TEX,
        edgeFile = WHITE_TEX,
        edgeSize = edgeSize or 1,
        insets = { left = 1, right = 1, top = 1, bottom = 1 },
    })
    frame:SetBackdropColor(bg[1], bg[2], bg[3], bg[4])
    frame:SetBackdropBorderColor(border[1], border[2], border[3], border[4])
end

local function CreateStyledFrame(frameType, name, parent, extraTemplate)
    local template = extraTemplate
    if BACKDROP_TEMPLATE then
        template = template and (template .. ", " .. BACKDROP_TEMPLATE) or BACKDROP_TEMPLATE
    end
    return CreateFrame(frameType, name, parent, template)
end

local delayQueue = {}
local delayFrame = CreateFrame("Frame")
delayFrame:Hide()
delayFrame:SetScript("OnUpdate", function(_, elapsed)
    for i = #delayQueue, 1, -1 do
        local entry = delayQueue[i]
        entry.remaining = entry.remaining - elapsed
        if entry.remaining <= 0 then
            table.remove(delayQueue, i)
            entry.fn()
        end
    end
    if #delayQueue == 0 then delayFrame:Hide() end
end)

local function RunAfter(seconds, fn)
    if C_Timer and C_Timer.After then
        C_Timer.After(seconds, fn)
    else
        table.insert(delayQueue, { remaining = seconds, fn = fn })
        delayFrame:Show()
    end
end

local function PrintUI(msg)
    if DEFAULT_CHAT_FRAME then
        DEFAULT_CHAT_FRAME:AddMessage("|cff2ec7f2FishingPopUp|r: " .. msg)
    end
end

local function GetClientExpansion()
    if GetExpansionLevel then
        return GetExpansionLevel() or 0
    end
    local toc = select(4, GetBuildInfo()) or 0
    if toc >= 40000 then return 3 end
    if toc >= 30000 then return 2 end
    if toc >= 20000 then return 1 end
    return 0
end

local function UseItemIDMacroSyntax()
    local toc = select(4, GetBuildInfo()) or 0
    return toc >= 30000 or C_Container ~= nil
end

local function GetItemInfoSafe(itemRef)
    if C_Item and C_Item.GetItemInfo then
        return C_Item.GetItemInfo(itemRef)
    elseif GetItemInfo then
        return GetItemInfo(itemRef)
    end
    return nil
end

local function GetItemInfoInstantSafe(itemRef)
    if C_Item and C_Item.GetItemInfoInstant then
        return C_Item.GetItemInfoInstant(itemRef)
    elseif GetItemInfoInstant then
        return GetItemInfoInstant(itemRef)
    end
    return nil
end

local function GetItemIconSafe(itemID)
    if not itemID then return nil end
    if C_Item and C_Item.GetItemIconByID then
        local tex = C_Item.GetItemIconByID(itemID)
        if tex then return tex end
    end
    if GetItemIcon then
        local tex = GetItemIcon(itemID)
        if tex then return tex end
    end
    local _, _, _, _, icon = GetItemInfoInstantSafe(itemID)
    return icon
end

local function GetItemCountSafe(itemID, includeBank)
    if not itemID then return 0 end
    if C_Item and C_Item.GetItemCount then
        return C_Item.GetItemCount(itemID, includeBank or false, false) or 0
    elseif GetItemCount then
        return GetItemCount(itemID, includeBank or false, false) or 0
    end
    return 0
end

local function RequestItemData(itemID)
    if not itemID then return end
    if C_Item and C_Item.RequestLoadItemDataByID then
        C_Item.RequestLoadItemDataByID(itemID)
    else
        GetItemInfoSafe(itemID)
    end
end

local function GetQualityColorSafe(quality)
    if not quality then return 0.78, 0.84, 0.90 end
    if C_Item and C_Item.GetItemQualityColor then
        return C_Item.GetItemQualityColor(quality)
    elseif GetItemQualityColor then
        return GetItemQualityColor(quality)
    end
    return 0.78, 0.84, 0.90
end

local function GetBagNumSlots(bag)
    if C_Container and C_Container.GetContainerNumSlots then
        return C_Container.GetContainerNumSlots(bag) or 0
    elseif GetContainerNumSlots then
        return GetContainerNumSlots(bag) or 0
    end
    return 0
end

local function GetBagItem(bag, slot)
    if C_Container and C_Container.GetContainerItemInfo then
        local info = C_Container.GetContainerItemInfo(bag, slot)
        if info then
            return info.itemID, info.stackCount or 1, info.hyperlink
        end
        return nil
    elseif GetContainerItemInfo then
        local _, count, _, _, _, _, link, _, _, itemID = GetContainerItemInfo(bag, slot)
        if link then
            if not itemID then
                local parsed = link:match("item:(%d+)")
                itemID = parsed and tonumber(parsed) or nil
            end
            return itemID, count or 1, link
        end
    end
    return nil
end

local function GetItemUseToken(itemID)
    if UseItemIDMacroSyntax() then
        return "item:" .. tostring(itemID)
    end
    local name = GetItemInfoSafe(itemID) or state.itemNameCache[itemID]
    if name and name ~= "" then
        state.itemNameCache[itemID] = name
        return name
    end
    return "item:" .. tostring(itemID)
end

local function GetItemEquipName(itemID)
    local name = GetItemInfoSafe(itemID) or state.itemNameCache[itemID]
    if name and name ~= "" then
        state.itemNameCache[itemID] = name
        return name
    end
    return "item:" .. tostring(itemID)
end

local function FormatDuration(seconds)
    if not seconds or seconds <= 0 then return "" end
    if seconds >= 3600 then
        return string.format("%dh", math.floor(seconds / 3600 + 0.5))
    elseif seconds >= 60 then
        return string.format("%dm", math.ceil(seconds / 60))
    end
    return string.format("%ds", math.floor(seconds))
end

local function GetLocalizedFishingPoleSubType()
    if GetItemSubClassInfo then
        local name = GetItemSubClassInfo(FISHING_POLE_CLASS, FISHING_POLE_SUBCLASS)
        if name and name ~= "" then return name end
    end
    local _, _, _, _, _, _, subType = GetItemInfoSafe(6256)
    return (subType and subType ~= "") and subType or "Fishing Poles"
end

local function IsItemFishingPole(link)
    if not link then return false end
    local _, _, _, _, _, classID, subclassID = GetItemInfoInstantSafe(link)
    if classID then
        if classID == FISHING_POLE_CLASS and subclassID == FISHING_POLE_SUBCLASS then
            return true
        end
        if FISHING_PROF_CLASS and FISHING_PROF_SUBCLASS
            and classID == FISHING_PROF_CLASS and subclassID == FISHING_PROF_SUBCLASS then
            return true
        end
        return false
    end
    local _, _, _, _, _, _, subType = GetItemInfoSafe(link)
    return subType ~= nil and subType == GetLocalizedFishingPoleSubType()
end

local function GetEquippedPoleInfo()
    if not GetInventoryItemLink then return nil, nil end
    local link16 = GetInventoryItemLink("player", 16)
    if IsItemFishingPole(link16) then
        return 16, link16
    end
    if Enum and Enum.Profession and Enum.Profession.Fishing then
        local ok, link28 = pcall(GetInventoryItemLink, "player", 28)
        if ok and IsItemFishingPole(link28) then
            return 28, link28
        end
    end
    return nil, nil
end

local function GetCurrentFishingSkill()
    local fishingName = "Fishing"
    if C_Spell and C_Spell.GetSpellName then
        fishingName = C_Spell.GetSpellName(131474) or C_Spell.GetSpellName(7620) or "Fishing"
    elseif GetSpellInfo then
        fishingName = (GetSpellInfo(131474)) or (GetSpellInfo(7620)) or "Fishing"
    end

    if GetNumSkillLines and GetSkillLineInfo then
        for i = 1, GetNumSkillLines() do
            local name, isHeader, _, rank, _, modifier = GetSkillLineInfo(i)
            if not isHeader and name == fishingName then
                return rank or 0, modifier or 0
            end
        end
    end

    if GetProfessions and GetProfessionInfo then
        local _, _, _, fishing = GetProfessions()
        if fishing then
            local _, _, rank, _, _, _, _, modifier = GetProfessionInfo(fishing)
            return rank or 0, modifier or 0
        end
    end
    return nil, nil
end

-- =========================================================================
-- Tooltip Scanning (Fishing Line Enchant + Custom Server Lures)
-- =========================================================================
local function ReadTooltipLinesFromBag(bag, slot)
    local lines = {}
    if C_TooltipInfo and C_TooltipInfo.GetBagItem then
        local ok, data = pcall(C_TooltipInfo.GetBagItem, bag, slot)
        if ok and data and data.lines then
            for _, line in ipairs(data.lines) do
                if line.leftText and line.leftText ~= "" then
                    table.insert(lines, line.leftText)
                end
            end
            return lines
        end
    end
    scanTooltip:ClearLines()
    scanTooltip:SetOwner(WorldFrame, "ANCHOR_NONE")
    scanTooltip:SetBagItem(bag, slot)
    for i = 1, scanTooltip:NumLines() do
        local fs = _G["FishingPopUpScanTipTextLeft" .. i]
        local text = fs and fs:GetText()
        if text and text ~= "" then
            table.insert(lines, text)
        end
    end
    return lines
end

local function ReadTooltipLinesFromSlot(invSlot)
    local lines = {}
    if C_TooltipInfo and C_TooltipInfo.GetInventoryItem then
        local ok, data = pcall(C_TooltipInfo.GetInventoryItem, "player", invSlot)
        if ok and data and data.lines then
            for _, line in ipairs(data.lines) do
                if line.leftText and line.leftText ~= "" then
                    table.insert(lines, line.leftText)
                end
            end
            return lines
        end
    end
    scanTooltip:ClearLines()
    scanTooltip:SetOwner(WorldFrame, "ANCHOR_NONE")
    scanTooltip:SetInventoryItem("player", invSlot)
    for i = 1, scanTooltip:NumLines() do
        local fs = _G["FishingPopUpScanTipTextLeft" .. i]
        local text = fs and fs:GetText()
        if text and text ~= "" then
            table.insert(lines, text)
        end
    end
    return lines
end

local function IsEnchantAppliedOnPole(enchantPatterns)
    if not state.poleSlot or not enchantPatterns then return false end
    local lines = ReadTooltipLinesFromSlot(state.poleSlot)
    for _, raw in ipairs(lines) do
        local lower = raw:lower()
        local isBaseOrTemp = lower:find("^equip:") or lower:find("^use:")
            or lower:find("min%)") or lower:find("sec%)") or lower:find("hour%)")
        if not isBaseOrTemp then
            for _, pat in ipairs(enchantPatterns) do
                if lower:find(pat) then
                    return true
                end
            end
        end
    end
    return false
end

-- Items that should never be auto-detected as fishing lures (by lowercase name pattern or itemID)
local EXCLUDED_LURE_IDS = {}
local EXCLUDED_LURE_NAME_PATTERNS = {
    "fish%s*bowl",
}

local function IsExcludedLure(itemID, itemName)
    if EXCLUDED_LURE_IDS[itemID] then return true end
    if itemName and itemName ~= "" then
        local lowerName = itemName:lower()
        for _, pat in ipairs(EXCLUDED_LURE_NAME_PATTERNS) do
            if lowerName:find(pat) then
                return true
            end
        end
    end
    return false
end

local function ParseCustomLure(itemID, bag, slot)
    if state.customLureCache[itemID] then return state.customLureCache[itemID] end
    if state.nonLureCache[itemID] then return nil end

    local _, _, _, _, _, classID = GetItemInfoInstantSafe(itemID)
    -- Skip containers (1), weapons (2), armor (4), recipes (9)
    if classID == 1 or classID == 2 or classID == 4 or classID == 9 then
        state.nonLureCache[itemID] = true
        return nil
    end

    local cachedName = GetItemInfoSafe(itemID)
    if IsExcludedLure(itemID, cachedName) then
        state.nonLureCache[itemID] = true
        return nil
    end

    local lines = ReadTooltipLinesFromBag(bag, slot)
    if #lines == 0 then return nil end

    if IsExcludedLure(itemID, lines[1]) then
        state.nonLureCache[itemID] = true
        return nil
    end

    -- Inspect only the Use: line(s) so item names, flavor quotes, or other stats don't false-match
    local useParts = {}
    for _, line in ipairs(lines) do
        local trimmed = line:match("^%s*(.-)%s*$"):lower()
        if trimmed:find("^use:") then
            table.insert(useParts, trimmed)
        end
    end
    if #useParts == 0 then
        state.nonLureCache[itemID] = true
        return nil
    end

    local useText = table.concat(useParts, " ")

    local hasPoleTarget = useText:find("fishing pole") ~= nil
        or useText:find("your pole") ~= nil
        or useText:find("equipped pole") ~= nil
        or useText:find("lure on") ~= nil

    local bonus = tonumber(useText:match("fishing skill by%s*(%d+)"))
        or tonumber(useText:match("fishing by%s*(%d+)"))
        or tonumber(useText:match("%+(%d+)%s*fishing"))
        or tonumber(useText:match("fishing%s*%+(%d+)"))

    local durMin = useText:match("(%d+)%s*min")
    local durHr = useText:match("(%d+)%s*hour")
    local durSec = useText:match("(%d+)%s*sec")
    local durText = durHr and (durHr .. "h") or (durMin and (durMin .. "m")) or (durSec and (durSec .. "s")) or ""

    if not (hasPoleTarget and bonus and durText ~= "") then
        state.nonLureCache[itemID] = true
        return nil
    end

    local entry = {
        id = itemID,
        bonus = bonus,
        dur = durText,
        source = "Detected in your bags",
        minExp = 0,
        isCustom = true,
    }
    state.customLureCache[itemID] = entry
    return entry
end

local function ScanBags()
    local bagCounts = {}
    local bagLocations = {}
    local customFound = {}
    local customSeen = {}

    local maxBag = NUM_BAG_SLOTS or 4
    if Enum and Enum.BagIndex and Enum.BagIndex.ReagentBag then
        maxBag = math.max(maxBag, Enum.BagIndex.ReagentBag)
    end

    for bag = 0, maxBag do
        local slots = GetBagNumSlots(bag)
        for slot = 1, slots do
            local itemID, count = GetBagItem(bag, slot)
            if itemID then
                bagCounts[itemID] = (bagCounts[itemID] or 0) + (count or 1)
                if not bagLocations[itemID] then
                    bagLocations[itemID] = { bag = bag, slot = slot }
                end
                if not LURE_BY_ID[itemID] and not BONUS_BY_ID[itemID] and not customSeen[itemID] then
                    local custom = ParseCustomLure(itemID, bag, slot)
                    if custom then
                        customSeen[itemID] = true
                        table.insert(customFound, custom)
                    end
                end
            end
        end
    end

    table.sort(customFound, function(a, b)
        return (a.bonus or 0) < (b.bonus or 0)
    end)

    return bagCounts, bagLocations, customFound
end

local function GetEquippedItemSet()
    local equipped = {}
    if not GetInventoryItemID then return equipped end
    for slot = 1, 19 do
        local id = GetInventoryItemID("player", slot)
        if id then equipped[id] = slot end
    end
    if Enum and Enum.Profession and Enum.Profession.Fishing then
        local ok, id = pcall(GetInventoryItemID, "player", 28)
        if ok and id then equipped[id] = 28 end
    end
    return equipped
end

-- =========================================================================
-- Tooltip Rendering
-- =========================================================================
local function AnchorTooltip(owner)
    local x = owner:GetCenter()
    if x and x > ((UIParent:GetWidth() or 1200) * 0.65) then
        GameTooltip:SetOwner(owner, "ANCHOR_LEFT")
    else
        GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    end
end

local function SetItemTooltipSafe(itemID, bagLoc)
    if bagLoc and bagLoc.bag ~= nil and bagLoc.slot ~= nil then
        GameTooltip:SetBagItem(bagLoc.bag, bagLoc.slot)
    elseif GameTooltip.SetItemByID then
        GameTooltip:SetItemByID(itemID)
    else
        GameTooltip:SetHyperlink("item:" .. tostring(itemID) .. ":0:0:0:0:0:0:0")
    end
end

local function ShowPoleTooltip(self)
    if not state.poleSlot then return end
    AnchorTooltip(self)
    GameTooltip:SetInventoryItem("player", state.poleSlot)
    GameTooltip:AddLine(" ")
    if state.selectedLureID then
        local lureName = GetItemInfoSafe(state.selectedLureID) or state.itemNameCache[state.selectedLureID] or "selected lure"
        GameTooltip:AddLine("Click to apply: " .. lureName, 1, 0.82, 0.22)
    else
        GameTooltip:AddLine("Select a lure below, then click here to apply.", 0.25, 0.85, 0.98)
    end
    GameTooltip:AddLine("Shift-click to link pole in chat.", 0.58, 0.64, 0.72)
    GameTooltip:Show()
end

local function ShowLureTooltip(self)
    local info = self.itemInfo
    if not info then return end
    AnchorTooltip(self)
    SetItemTooltipSafe(info.id, self.bagLoc)

    GameTooltip:AddLine(" ")
    if info.bonus then
        local durStr = (info.dur and info.dur ~= "") and ("  (" .. info.dur .. ")") or ""
        GameTooltip:AddLine(string.format("+%d Fishing%s", info.bonus, durStr), 0.25, 0.85, 0.98)
    end
    if info.source then
        GameTooltip:AddLine("Source: " .. info.source, 0.72, 0.76, 0.82, true)
    end
    if (self.bagCount or 0) > 0 then
        GameTooltip:AddLine("In bags: " .. self.bagCount, 0.25, 0.92, 0.55)
        if state.selectedLureID == info.id then
            GameTooltip:AddLine("Selected - click the Fishing Pole icon above to apply!", 1, 0.82, 0.22, true)
        else
            GameTooltip:AddLine("Left-click: Select  |  Right-click: Apply now", 1, 0.82, 0.22)
        end
    else
        GameTooltip:AddLine("Not in backpack (0)", 0.90, 0.38, 0.38)
    end
    GameTooltip:AddLine("Shift-click to link in chat.", 0.58, 0.64, 0.72)
    GameTooltip:Show()
end

local function ShowBonusTooltip(self)
    local info = self.itemInfo
    if not info then return end
    AnchorTooltip(self)
    if self.isEquipped and self.eqSlot then
        GameTooltip:SetInventoryItem("player", self.eqSlot)
    else
        SetItemTooltipSafe(info.id, self.bagLoc)
    end

    GameTooltip:AddLine(" ")
    if info.bonus then
        local label = info.isEnchant and string.format("+%d Fishing (Pole Enchant)", info.bonus)
            or string.format("+%d Fishing", info.bonus)
        GameTooltip:AddLine(label, 0.25, 0.85, 0.98)
    end
    if info.source then
        GameTooltip:AddLine(info.source, 0.76, 0.80, 0.86, true)
    end

    if self.isEquipped then
        GameTooltip:AddLine("Status: Equipped", 0.25, 0.92, 0.55)
        if info.useWhenEquipped then
            GameTooltip:AddLine("Left-click: Apply built-in +75 lure to pole", 1, 0.82, 0.22)
        end
    elseif self.isApplied then
        GameTooltip:AddLine("Status: Applied to your Fishing Pole", 0.25, 0.92, 0.55)
    elseif (self.bagCount or 0) > 0 then
        GameTooltip:AddLine("Status: In bags (x" .. self.bagCount .. ")", 0.25, 0.92, 0.55)
        if info.isEnchant then
            GameTooltip:AddLine("Left-click: Apply to Fishing Pole", 1, 0.82, 0.22)
        elseif info.isConsumable then
            GameTooltip:AddLine("Left-click: Drink", 1, 0.82, 0.22)
        else
            GameTooltip:AddLine("Left-click: Equip", 1, 0.82, 0.22)
        end
    elseif (self.bankCount or 0) > 0 then
        GameTooltip:AddLine("Status: In Bank (x" .. self.bankCount .. ")", 0.98, 0.74, 0.28)
    else
        GameTooltip:AddLine("Status: Not obtained", 0.90, 0.38, 0.38)
    end
    GameTooltip:AddLine("Shift-click to link in chat.", 0.58, 0.64, 0.72)
    GameTooltip:Show()
end

-- =========================================================================
-- Position & Active Lure Timer Helpers
-- =========================================================================
local function SavePopupPosition()
    if not ui.frame or not state.pdb then return end
    local point, _, relPoint, x, y = ui.frame:GetPoint(1)
    if point and relPoint then
        state.pdb.pos = { point = point, relPoint = relPoint, x = x or 0, y = y or 0 }
    end
end

local function RestorePopupPosition()
    if not ui.frame then return end
    ui.frame:ClearAllPoints()
    local pos = state.pdb and state.pdb.pos
    if pos and pos.point and pos.relPoint and pos.x and pos.y then
        ui.frame:SetPoint(pos.point, UIParent, pos.relPoint, pos.x, pos.y)
    else
        ui.frame:SetPoint("CENTER", UIParent, "CENTER", 320, 40)
    end
end

local function UpdatePoleEnchantTimer()
    if not ui.frame or not ui.poleTimer then return end
    local hasEnchant, msLeft = false, 0
    if GetWeaponEnchantInfo then
        hasEnchant, msLeft = GetWeaponEnchantInfo()
    end
    if state.poleSlot == 16 and hasEnchant and msLeft and msLeft > 0 then
        local txt = FormatDuration(msLeft / 1000)
        ui.poleTimer:SetText(txt)
        ui.poleTimerBg:Show()
        ui.poleTimer:Show()
        if (msLeft / 1000) <= 60 then
            ui.poleTimer:SetTextColor(1, 0.45, 0.35)
        else
            ui.poleTimer:SetTextColor(0.32, 0.96, 0.62)
        end
    else
        ui.poleTimerBg:Hide()
        ui.poleTimer:Hide()
    end
end

local function UpdateSelectionVisuals()
    if not ui.frame or InLockdown() then return end

    -- Pole button secure macro
    local selID = state.selectedLureID
    if selID and state.poleSlot then
        local token = GetItemUseToken(selID)
        ui.poleBtn:SetAttribute("type1", "macro")
        ui.poleBtn:SetAttribute("macrotext1", "/use " .. token .. "\n/use " .. tostring(state.poleSlot))
        local lureName = GetItemInfoSafe(selID) or state.itemNameCache[selID] or "Lure"
        ui.poleHint:SetText("Click pole icon to apply " .. lureName)
        ui.poleHint:SetTextColor(COLOR_GOLD[1], COLOR_GOLD[2], COLOR_GOLD[3])
    else
        ui.poleBtn:SetAttribute("type1", "")
        ui.poleBtn:SetAttribute("macrotext1", "")
        ui.poleHint:SetText("Click a lure below, then click pole")
        ui.poleHint:SetTextColor(COLOR_MUTED[1], COLOR_MUTED[2], COLOR_MUTED[3])
    end

    -- Highlight glow on selected lure + pole card
    for _, btn in ipairs(ui.lureButtons) do
        if btn:IsShown() and btn.itemInfo and btn.itemInfo.id == selID then
            btn.selGlow:Show()
            btn.border:SetBackdropBorderColor(COLOR_GOLD[1], COLOR_GOLD[2], COLOR_GOLD[3], 1)
        elseif btn:IsShown() then
            btn.selGlow:Hide()
            if (btn.bagCount or 0) > 0 then
                btn.border:SetBackdropBorderColor(COLOR_BORDER[1], COLOR_BORDER[2], COLOR_BORDER[3], 0.95)
            else
                btn.border:SetBackdropBorderColor(COLOR_BORDER_DIM[1], COLOR_BORDER_DIM[2], COLOR_BORDER_DIM[3], 0.55)
            end
        end
    end

    if selID then
        ui.poleSelGlow:Show()
    else
        ui.poleSelGlow:Hide()
        if ui.poleCard.SetBackdropBorderColor then
            ui.poleCard:SetBackdropBorderColor(COLOR_BORDER[1], COLOR_BORDER[2], COLOR_BORDER[3], 0.75)
        end
    end
end

-- =========================================================================
-- Reusable Icon Button Factory
-- =========================================================================
local function CreateIconSlot(parent, kind, index)
    local name = "FishingPopUp" .. kind .. "Btn" .. index
    local btn = CreateFrame("Button", name, parent, "SecureActionButtonTemplate")
    btn:SetWidth(ICON_SIZE)
    btn:SetHeight(ICON_SIZE)
    btn:SetAttribute("useOnKeyDown", false)
    btn:SetAttribute("shift-type1", "")
    btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")

    local border = CreateStyledFrame("Frame", nil, btn)
    border:SetPoint("TOPLEFT", btn, "TOPLEFT", -1, 1)
    border:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", 1, -1)
    border:SetFrameLevel(math.max(0, btn:GetFrameLevel() - 1))
    ApplyCardBackdrop(border, { 0.06, 0.08, 0.12, 0.95 }, COLOR_BORDER_DIM, 1)
    btn.border = border

    local icon = btn:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT", btn, "TOPLEFT", 1, -1)
    icon:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -1, 1)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    btn.icon = icon

    local selGlow = CreateStyledFrame("Frame", nil, btn)
    selGlow:SetPoint("TOPLEFT", btn, "TOPLEFT", -2, 2)
    selGlow:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", 2, -2)
    selGlow:SetFrameLevel(btn:GetFrameLevel() + 2)
    ApplyCardBackdrop(selGlow, { 0, 0, 0, 0 }, COLOR_GOLD, 2)
    selGlow:Hide()
    btn.selGlow = selGlow

    local highlight = btn:CreateTexture(nil, "HIGHLIGHT")
    highlight:SetPoint("TOPLEFT", btn, "TOPLEFT", 1, -1)
    highlight:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -1, 1)
    SetSolidColor(highlight, 1, 1, 1, 0.16)

    -- Top-left micro badge (+skill)
    local topBg = btn:CreateTexture(nil, "OVERLAY")
    topBg:SetPoint("TOPLEFT", btn, "TOPLEFT", 1, -1)
    topBg:SetHeight(11)
    topBg:SetWidth(24)
    SetSolidColor(topBg, 0, 0, 0, 0.72)
    btn.topBg = topBg

    local topText = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    topText:SetPoint("TOPLEFT", btn, "TOPLEFT", 2, -1)
    topText:SetFont(topText:GetFont(), 8, "OUTLINE")
    topText:SetShadowOffset(1, -1)
    btn.topText = topText

    -- Bottom-right badge (count / EQ / ON / BANK)
    local botText = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    botText:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -2, 2)
    botText:SetFont(botText:GetFont(), 10, "OUTLINE")
    botText:SetShadowOffset(1, -1)
    btn.botText = botText

    btn:SetScript("OnLeave", function() GameTooltip:Hide() end)

    if kind == "Lure" then
        btn:SetScript("OnEnter", ShowLureTooltip)
        btn:SetScript("PostClick", function(self, button)
            if not self.itemInfo then return end
            if button == "LeftButton" and IsShiftKeyDown and IsShiftKeyDown() then
                local _, link = GetItemInfoSafe(self.itemInfo.id)
                if link and ChatEdit_InsertLink then ChatEdit_InsertLink(link) end
                return
            end
            if (self.bagCount or 0) <= 0 then return end
            if button == "LeftButton" then
                if state.selectedLureID == self.itemInfo.id then
                    state.selectedLureID = nil
                else
                    state.selectedLureID = self.itemInfo.id
                end
                UpdateSelectionVisuals()
                if GameTooltip:GetOwner() == self then ShowLureTooltip(self) end
            elseif button == "RightButton" then
                state.selectedLureID = nil
                UpdateSelectionVisuals()
                RunAfter(0.30, function() if ui.Refresh then ui.Refresh() end end)
                RunAfter(1.00, function() if ui.Refresh then ui.Refresh() end end)
            end
        end)
    else
        btn:SetScript("OnEnter", ShowBonusTooltip)
        btn:SetScript("PostClick", function(self, button)
            if not self.itemInfo then return end
            if button == "LeftButton" and IsShiftKeyDown and IsShiftKeyDown() then
                local _, link = GetItemInfoSafe(self.itemInfo.id)
                if link and ChatEdit_InsertLink then ChatEdit_InsertLink(link) end
                return
            end
            RunAfter(0.25, function() if ui.Refresh then ui.Refresh() end end)
            RunAfter(0.90, function() if ui.Refresh then ui.Refresh() end end)
        end)
    end

    return btn
end

local function LayoutIconRow(pool, kind, items, startY, renderFn)
    local count = #items
    local cols = ICONS_PER_ROW
    local rows = math.max(1, math.ceil(count / cols))

    for i = 1, count do
        local btn = pool[i]
        if not btn then
            btn = CreateIconSlot(ui.frame, kind, i)
            pool[i] = btn
        end
        local col = (i - 1) % cols
        local row = math.floor((i - 1) / cols)
        btn:ClearAllPoints()
        btn:SetPoint("TOPLEFT", ui.frame, "TOPLEFT",
            PAD + col * (ICON_SIZE + ICON_GAP),
            -(startY + row * (ICON_SIZE + ICON_GAP))
        )
        renderFn(btn, items[i])
        btn:Show()
    end

    for i = count + 1, #pool do
        pool[i]:Hide()
    end

    return startY + rows * ICON_SIZE + math.max(0, rows - 1) * ICON_GAP
end

-- =========================================================================
-- Double Right-Click Toggle Helpers
-- =========================================================================
local function IsDoubleClickEnabled()
    return FishingPopUpDB == nil or FishingPopUpDB.enabled ~= false
end

local function UpdateDoubleClickToggle()
    if not ui.toggleBtn then return end
    local isOn = IsDoubleClickEnabled()
    local hovered = ui.toggleBtn.isHovered
    state.lastEnabledState = isOn

    if isOn then
        if ui.toggleBtn.SetBackdropColor then
            if hovered then
                ui.toggleBtn:SetBackdropColor(0.09, 0.17, 0.14, 0.96)
                ui.toggleBtn:SetBackdropBorderColor(0.25, 0.85, 0.56, 0.95)
            else
                ui.toggleBtn:SetBackdropColor(0.06, 0.12, 0.10, 0.90)
                ui.toggleBtn:SetBackdropBorderColor(0.18, 0.62, 0.42, 0.75)
            end
        end
        SetSolidColor(ui.toggleDot, COLOR_GREEN[1], COLOR_GREEN[2], COLOR_GREEN[3], 1)
        ui.toggleText:SetTextColor(COLOR_SUBTEXT[1], COLOR_SUBTEXT[2], COLOR_SUBTEXT[3])
        if ui.togglePill.SetBackdropColor then
            ui.togglePill:SetBackdropColor(0.10, 0.28, 0.18, 0.95)
            ui.togglePill:SetBackdropBorderColor(COLOR_GREEN[1], COLOR_GREEN[2], COLOR_GREEN[3], 0.65)
        end
        ui.togglePillText:SetText("ON")
        ui.togglePillText:SetTextColor(COLOR_GREEN[1], COLOR_GREEN[2], COLOR_GREEN[3])
    else
        if ui.toggleBtn.SetBackdropColor then
            if hovered then
                ui.toggleBtn:SetBackdropColor(0.16, 0.10, 0.11, 0.96)
                ui.toggleBtn:SetBackdropBorderColor(0.80, 0.36, 0.36, 0.95)
            else
                ui.toggleBtn:SetBackdropColor(0.11, 0.07, 0.08, 0.90)
                ui.toggleBtn:SetBackdropBorderColor(0.55, 0.24, 0.24, 0.75)
            end
        end
        SetSolidColor(ui.toggleDot, 0.95, 0.36, 0.36, 1)
        ui.toggleText:SetTextColor(COLOR_MUTED[1], COLOR_MUTED[2], COLOR_MUTED[3])
        if ui.togglePill.SetBackdropColor then
            ui.togglePill:SetBackdropColor(0.28, 0.10, 0.10, 0.95)
            ui.togglePill:SetBackdropBorderColor(0.95, 0.36, 0.36, 0.65)
        end
        ui.togglePillText:SetText("OFF")
        ui.togglePillText:SetTextColor(0.95, 0.42, 0.42)
    end
end

local function ShowToggleTooltip(self)
    local isOn = IsDoubleClickEnabled()
    AnchorTooltip(self)
    GameTooltip:AddLine("Double Right-Click Fishing", 0.25, 0.85, 0.98)
    GameTooltip:AddLine("Double right-click over usable water with a pole equipped to cast Fishing.", 0.82, 0.86, 0.92, true)
    GameTooltip:AddLine(" ")
    if isOn then
        GameTooltip:AddLine("Status: Enabled", 0.25, 0.92, 0.55)
        GameTooltip:AddLine("Click to turn OFF", 1, 0.82, 0.22)
    else
        GameTooltip:AddLine("Status: Disabled", 0.95, 0.40, 0.40)
        GameTooltip:AddLine("Click to turn ON", 1, 0.82, 0.22)
    end
    GameTooltip:Show()
end

-- =========================================================================
-- Build Popup Window Frame
-- =========================================================================
local function BuildPopupFrame()
    if ui.frame then return end

    local f = CreateStyledFrame("Frame", "FishingPopUpFrame", UIParent)
    f:SetWidth(POPUP_WIDTH)
    f:SetHeight(340)
    f:SetFrameStrata("MEDIUM")
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    ApplyCardBackdrop(f, COLOR_BG, COLOR_BORDER, 1)
    f:Hide()
    ui.frame = f

    -- Top accent strip
    local accent = f:CreateTexture(nil, "ARTWORK")
    accent:SetPoint("TOPLEFT", f, "TOPLEFT", 1, -1)
    accent:SetPoint("TOPRIGHT", f, "TOPRIGHT", -1, -1)
    accent:SetHeight(2)
    SetSolidColor(accent, COLOR_ACCENT[1], COLOR_ACCENT[2], COLOR_ACCENT[3], 0.95)

    -- Draggable header bar
    local header = CreateFrame("Frame", nil, f)
    header:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -2)
    header:SetPoint("TOPRIGHT", f, "TOPRIGHT", -28, -2)
    header:SetHeight(28)
    header:EnableMouse(true)
    header:RegisterForDrag("LeftButton")
    header:SetScript("OnDragStart", function() f:StartMoving() end)
    header:SetScript("OnDragStop", function()
        f:StopMovingOrSizing()
        SavePopupPosition()
    end)

    local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("LEFT", header, "LEFT", PAD, 0)
    title:SetText("|cff2ec7f2Fishing hub|r")
    title:SetShadowOffset(1, -1)

    -- Close button
    local closeBtn = CreateFrame("Button", nil, f)
    closeBtn:SetWidth(20)
    closeBtn:SetHeight(20)
    closeBtn:SetPoint("TOPRIGHT", f, "TOPRIGHT", -6, -6)
    local closeText = closeBtn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    closeText:SetPoint("CENTER", closeBtn, "CENTER", 0, 1)
    closeText:SetText("×")
    closeText:SetTextColor(0.75, 0.80, 0.86)
    closeBtn:SetScript("OnEnter", function() closeText:SetTextColor(1, 0.42, 0.42) end)
    closeBtn:SetScript("OnLeave", function() closeText:SetTextColor(0.75, 0.80, 0.86) end)
    closeBtn:SetScript("OnClick", function()
        if InLockdown() then
            PrintUI("Cannot close Fishing Hub during combat.")
            return
        end
        state.userDismissed = true
        f:Hide()
    end)

    -- Divider below header
    local hLine = f:CreateTexture(nil, "ARTWORK")
    hLine:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -30)
    hLine:SetPoint("TOPRIGHT", f, "TOPRIGHT", -PAD, -30)
    hLine:SetHeight(1)
    SetSolidColor(hLine, 0.25, 0.36, 0.46, 0.45)

    -- Pole Hero Card
    local poleCard = CreateStyledFrame("Frame", nil, f)
    poleCard:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -38)
    poleCard:SetPoint("TOPRIGHT", f, "TOPRIGHT", -PAD, -38)
    poleCard:SetHeight(62)
    ApplyCardBackdrop(poleCard, COLOR_CARD, COLOR_BORDER, 1)
    ui.poleCard = poleCard

    local poleBtn = CreateFrame("Button", "FishingPopUpPoleBtn", poleCard, "SecureActionButtonTemplate")
    poleBtn:SetWidth(POLE_ICON_SIZE)
    poleBtn:SetHeight(POLE_ICON_SIZE)
    poleBtn:SetPoint("LEFT", poleCard, "LEFT", 9, 0)
    poleBtn:SetAttribute("useOnKeyDown", false)
    poleBtn:SetAttribute("shift-type1", "")
    poleBtn:RegisterForClicks("LeftButtonUp")
    ui.poleBtn = poleBtn

    local poleBorder = CreateStyledFrame("Frame", nil, poleBtn)
    poleBorder:SetPoint("TOPLEFT", poleBtn, "TOPLEFT", -1, 1)
    poleBorder:SetPoint("BOTTOMRIGHT", poleBtn, "BOTTOMRIGHT", 1, -1)
    poleBorder:SetFrameLevel(math.max(0, poleBtn:GetFrameLevel() - 1))
    ApplyCardBackdrop(poleBorder, { 0.04, 0.05, 0.08, 1 }, COLOR_BORDER, 1)
    ui.poleBorder = poleBorder

    local poleIcon = poleBtn:CreateTexture(nil, "ARTWORK")
    poleIcon:SetPoint("TOPLEFT", poleBtn, "TOPLEFT", 1, -1)
    poleIcon:SetPoint("BOTTOMRIGHT", poleBtn, "BOTTOMRIGHT", -1, 1)
    poleIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    ui.poleIcon = poleIcon

    local poleSelGlow = CreateStyledFrame("Frame", nil, poleBtn)
    poleSelGlow:SetPoint("TOPLEFT", poleBtn, "TOPLEFT", -2, 2)
    poleSelGlow:SetPoint("BOTTOMRIGHT", poleBtn, "BOTTOMRIGHT", 2, -2)
    poleSelGlow:SetFrameLevel(poleBtn:GetFrameLevel() + 2)
    ApplyCardBackdrop(poleSelGlow, { 0, 0, 0, 0 }, COLOR_GOLD, 2)
    poleSelGlow:Hide()
    ui.poleSelGlow = poleSelGlow

    local poleHL = poleBtn:CreateTexture(nil, "HIGHLIGHT")
    poleHL:SetPoint("TOPLEFT", poleBtn, "TOPLEFT", 1, -1)
    poleHL:SetPoint("BOTTOMRIGHT", poleBtn, "BOTTOMRIGHT", -1, 1)
    SetSolidColor(poleHL, 1, 1, 1, 0.16)

    local poleTimerBg = poleBtn:CreateTexture(nil, "OVERLAY")
    poleTimerBg:SetPoint("BOTTOMLEFT", poleBtn, "BOTTOMLEFT", 1, 1)
    poleTimerBg:SetPoint("BOTTOMRIGHT", poleBtn, "BOTTOMRIGHT", -1, 1)
    poleTimerBg:SetHeight(13)
    SetSolidColor(poleTimerBg, 0, 0, 0, 0.78)
    poleTimerBg:Hide()
    ui.poleTimerBg = poleTimerBg

    local poleTimer = poleBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    poleTimer:SetPoint("BOTTOM", poleBtn, "BOTTOM", 0, 2)
    poleTimer:SetFont(poleTimer:GetFont(), 9, "OUTLINE")
    poleTimer:Hide()
    ui.poleTimer = poleTimer

    poleBtn:SetScript("OnEnter", ShowPoleTooltip)
    poleBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    poleBtn:SetScript("PostClick", function(self, button)
        if button ~= "LeftButton" then return end
        if IsShiftKeyDown and IsShiftKeyDown() then
            if state.poleLink and ChatEdit_InsertLink then
                ChatEdit_InsertLink(state.poleLink)
            end
            return
        end
        if state.selectedLureID then
            state.selectedLureID = nil
            UpdateSelectionVisuals()
            RunAfter(0.30, function() if ui.Refresh then ui.Refresh() end end)
            RunAfter(1.00, function() if ui.Refresh then ui.Refresh() end end)
        else
            state.hintFlashUntil = GetTime() + 1.0
        end
    end)

    local poleName = poleCard:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    poleName:SetPoint("TOPLEFT", poleBtn, "TOPRIGHT", 10, -2)
    poleName:SetPoint("RIGHT", poleCard, "RIGHT", -8, 0)
    poleName:SetJustifyH("LEFT")
    poleName:SetWordWrap(false)
    ui.poleName = poleName

    local poleSkill = poleCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    poleSkill:SetPoint("TOPLEFT", poleName, "BOTTOMLEFT", 0, -3)
    poleSkill:SetTextColor(COLOR_SUBTEXT[1], COLOR_SUBTEXT[2], COLOR_SUBTEXT[3])
    ui.poleSkill = poleSkill

    local poleHint = poleCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    poleHint:SetPoint("TOPLEFT", poleSkill, "BOTTOMLEFT", 0, -4)
    poleHint:SetPoint("RIGHT", poleCard, "RIGHT", -8, 0)
    poleHint:SetJustifyH("LEFT")
    poleHint:SetWordWrap(false)
    poleHint:SetFont(poleHint:GetFont(), 9)
    poleHint:SetText("Click a lure below, then click pole")
    poleHint:SetTextColor(COLOR_MUTED[1], COLOR_MUTED[2], COLOR_MUTED[3])
    ui.poleHint = poleHint

    -- Section labels (Y updated dynamically during layout)
    local luresLabel = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    luresLabel:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -110)
    luresLabel:SetText("FISHING LURES")
    luresLabel:SetTextColor(COLOR_ACCENT[1], COLOR_ACCENT[2], COLOR_ACCENT[3])
    ui.luresLabel = luresLabel

    local luresSub = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    luresSub:SetPoint("TOPRIGHT", f, "TOPRIGHT", -PAD, -110)
    luresSub:SetText("L-Click: Select  |  R-Click: Apply")
    luresSub:SetFont(luresSub:GetFont(), 8)
    luresSub:SetTextColor(COLOR_MUTED[1], COLOR_MUTED[2], COLOR_MUTED[3])
    ui.luresSub = luresSub

    local questLabel = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    questLabel:SetText("Quest and bonus items")
    questLabel:SetTextColor(COLOR_ACCENT[1], COLOR_ACCENT[2], COLOR_ACCENT[3])
    ui.questLabel = questLabel

    local bbLabel = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    bbLabel:SetText("Booty Bay Extravaganza Items")
    bbLabel:SetTextColor(COLOR_ACCENT[1], COLOR_ACCENT[2], COLOR_ACCENT[3])
    ui.bbLabel = bbLabel

    -- Footer line + interactive toggle bar
    local fLine = f:CreateTexture(nil, "ARTWORK")
    fLine:SetHeight(1)
    SetSolidColor(fLine, 0.25, 0.36, 0.46, 0.45)
    ui.fLine = fLine

    local toggleBtn = CreateStyledFrame("Button", "FishingPopUpToggleBtn", f)
    toggleBtn:SetHeight(24)
    toggleBtn:RegisterForClicks("LeftButtonUp")
    ApplyCardBackdrop(toggleBtn, { 0.06, 0.12, 0.10, 0.90 }, { 0.18, 0.62, 0.42, 0.75 }, 1)
    ui.toggleBtn = toggleBtn

    local toggleDot = toggleBtn:CreateTexture(nil, "ARTWORK")
    toggleDot:SetWidth(6)
    toggleDot:SetHeight(6)
    toggleDot:SetPoint("LEFT", toggleBtn, "LEFT", 8, 0)
    SetSolidColor(toggleDot, COLOR_GREEN[1], COLOR_GREEN[2], COLOR_GREEN[3], 1)
    ui.toggleDot = toggleDot

    local togglePill = CreateStyledFrame("Frame", nil, toggleBtn)
    togglePill:SetWidth(32)
    togglePill:SetHeight(15)
    togglePill:SetPoint("RIGHT", toggleBtn, "RIGHT", -6, 0)
    togglePill:EnableMouse(false)
    ApplyCardBackdrop(togglePill, { 0.10, 0.28, 0.18, 0.95 }, { 0.25, 0.92, 0.55, 0.65 }, 1)
    ui.togglePill = togglePill

    local togglePillText = togglePill:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    togglePillText:SetPoint("CENTER", togglePill, "CENTER", 0, 0)
    togglePillText:SetFont(togglePillText:GetFont(), 8, "OUTLINE")
    ui.togglePillText = togglePillText

    local toggleText = toggleBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    toggleText:SetPoint("LEFT", toggleDot, "RIGHT", 6, 0)
    toggleText:SetPoint("RIGHT", togglePill, "LEFT", -6, 0)
    toggleText:SetJustifyH("LEFT")
    toggleText:SetWordWrap(false)
    toggleText:SetFont(toggleText:GetFont(), 9)
    toggleText:SetText("Double Right-Click over usable water")
    ui.toggleText = toggleText

    toggleBtn:SetScript("OnEnter", function(self)
        self.isHovered = true
        UpdateDoubleClickToggle()
        ShowToggleTooltip(self)
    end)
    toggleBtn:SetScript("OnLeave", function(self)
        self.isHovered = false
        UpdateDoubleClickToggle()
        GameTooltip:Hide()
    end)
    toggleBtn:SetScript("OnClick", function(self)
        if type(FishingPopUpDB) ~= "table" then FishingPopUpDB = {} end
        FishingPopUpDB.enabled = not IsDoubleClickEnabled()
        if not FishingPopUpDB.enabled and ns.Disarm then
            ns.Disarm()
        end
        UpdateDoubleClickToggle()
        if GameTooltip:GetOwner() == self then
            ShowToggleTooltip(self)
        end
    end)

    local footerLeft = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    footerLeft:SetFont(footerLeft:GetFont(), 8)
    footerLeft:SetText("Click bar to toggle  |  /fpu help")
    footerLeft:SetTextColor(COLOR_MUTED[1], COLOR_MUTED[2], COLOR_MUTED[3])
    ui.footerLeft = footerLeft

    local footerRight = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    footerRight:SetFont(footerRight:GetFont(), 8)
    footerRight:SetText("/fpu")
    footerRight:SetTextColor(COLOR_MUTED[1], COLOR_MUTED[2], COLOR_MUTED[3])
    ui.footerRight = footerRight

    -- Smooth pulse + active lure countdown + toggle sync (zero cost when popup is hidden)
    f:SetScript("OnUpdate", function()
        local now = GetTime()
        if state.selectedLureID then
            local pulse = 0.50 + 0.50 * math.sin(now * 5.2)
            ui.poleSelGlow:SetAlpha(pulse)
            if ui.poleCard.SetBackdropBorderColor then
                ui.poleCard:SetBackdropBorderColor(COLOR_GOLD[1], COLOR_GOLD[2], COLOR_GOLD[3], 0.45 + 0.55 * pulse)
            end
            for _, btn in ipairs(ui.lureButtons) do
                if btn:IsShown() and btn.itemInfo and btn.itemInfo.id == state.selectedLureID then
                    btn.selGlow:SetAlpha(pulse)
                end
            end
        elseif now < state.hintFlashUntil then
            local flash = 0.5 + 0.5 * math.sin(now * 16)
            ui.poleHint:SetTextColor(1, 0.65 + 0.25 * flash, 0.25)
        elseif ui.poleHint then
            ui.poleHint:SetTextColor(COLOR_MUTED[1], COLOR_MUTED[2], COLOR_MUTED[3])
        end

        if (now - state.lastTimerTick) >= 0.25 then
            state.lastTimerTick = now
            UpdatePoleEnchantTimer()
            if IsDoubleClickEnabled() ~= state.lastEnabledState then
                UpdateDoubleClickToggle()
            end
        end
    end)

    RestorePopupPosition()
end

-- =========================================================================
-- Refresh & Render Logic
-- =========================================================================
local function FilterCatalogByExpansion(catalog, bagCounts, equippedSet)
    local exp = GetClientExpansion()
    local list = {}
    for _, info in ipairs(catalog) do
        local owned = (bagCounts[info.id] or 0) > 0 or equippedSet[info.id] ~= nil
        if (info.minExp or 0) <= exp or owned then
            table.insert(list, info)
        end
    end
    return list
end

ui.Refresh = function(forceShow)
    local poleSlot, poleLink = GetEquippedPoleInfo()
    state.poleSlot = poleSlot
    state.poleLink = poleLink

    local isEquipped = (poleSlot ~= nil)
    if InLockdown() then
        state.pendingRefresh = true
        if forceShow ~= nil then state.pendingToggle = forceShow end
        return
    end

    if not ui.frame then BuildPopupFrame() end

    -- Track equip transitions for auto-popup / auto-hide
    if not isEquipped then
        state.wasPoleEquipped = false
        state.userDismissed = false
        state.selectedLureID = nil
        ui.frame:Hide()
        return
    end

    local justEquipped = not state.wasPoleEquipped
    state.wasPoleEquipped = true

    local autoEnabled = (state.pdb == nil or state.pdb.autoPopup ~= false)
    if forceShow == true then
        state.userDismissed = false
        ui.frame:Show()
    elseif forceShow == false then
        state.userDismissed = true
        ui.frame:Hide()
        return
    elseif justEquipped and autoEnabled and not state.userDismissed then
        ui.frame:Show()
    end

    if not ui.frame:IsShown() then return end

    -- Scan bags + equipped items
    local bagCounts, bagLocations, customLures = ScanBags()
    local equippedSet = GetEquippedItemSet()

    -- Clear selected lure if we ran out
    if state.selectedLureID and (bagCounts[state.selectedLureID] or 0) <= 0 then
        state.selectedLureID = nil
    end

    -- Pole Hero Card
    local poleItemID = poleLink and tonumber(poleLink:match("item:(%d+)")) or nil
    local pName, _, pQuality, _, _, _, _, _, _, pTex = GetItemInfoSafe(poleLink or poleItemID)
    if poleItemID and not pName then RequestItemData(poleItemID) end
    ui.poleIcon:SetTexture(pTex or GetItemIconSafe(poleItemID) or "Interface\\Icons\\INV_Fishingpole_02")
    local qr, qg, qb = GetQualityColorSafe(pQuality)
    ui.poleName:SetText(pName or "Fishing Pole")
    ui.poleName:SetTextColor(qr, qg, qb)
    if ui.poleBorder.SetBackdropBorderColor then
        ui.poleBorder:SetBackdropBorderColor(qr, qg, qb, 0.90)
    end

    local rank, mod = GetCurrentFishingSkill()
    if rank then
        if mod and mod > 0 then
            ui.poleSkill:SetText(string.format("Fishing Skill: %d |cff42f595(+%d)|r", rank, mod))
        else
            ui.poleSkill:SetText(string.format("Fishing Skill: %d", rank))
        end
    else
        ui.poleSkill:SetText("Pole equipped")
    end
    UpdatePoleEnchantTimer()

    -- Section 1: Lures
    local lureList = FilterCatalogByExpansion(LURE_CATALOG, bagCounts, equippedSet)
    for _, custom in ipairs(customLures) do
        table.insert(lureList, custom)
    end

    local y = 110
    ui.luresLabel:ClearAllPoints()
    ui.luresLabel:SetPoint("TOPLEFT", ui.frame, "TOPLEFT", PAD, -y)
    ui.luresSub:ClearAllPoints()
    ui.luresSub:SetPoint("TOPRIGHT", ui.frame, "TOPRIGHT", -PAD, -y)
    y = y + 15

    y = LayoutIconRow(ui.lureButtons, "Lure", lureList, y, function(btn, info)
        btn.itemInfo = info
        btn.bagCount = bagCounts[info.id] or 0
        btn.bagLoc = bagLocations[info.id]

        local name, _, _, _, _, _, _, _, _, tex = GetItemInfoSafe(info.id)
        if name then state.itemNameCache[info.id] = name else RequestItemData(info.id) end
        btn.icon:SetTexture(tex or GetItemIconSafe(info.id) or "Interface\\Icons\\INV_Misc_QuestionMark")

        if info.bonus then
            btn.topText:SetText("+" .. info.bonus)
            btn.topBg:SetWidth(math.max(18, btn.topText:GetStringWidth() + 4))
            btn.topBg:Show()
            btn.topText:Show()
        else
            btn.topBg:Hide()
            btn.topText:Hide()
        end

        if btn.bagCount > 0 then
            btn.icon:SetDesaturated(false)
            btn.icon:SetAlpha(1.0)
            btn.topText:SetTextColor(COLOR_ACCENT[1], COLOR_ACCENT[2], COLOR_ACCENT[3])
            btn.botText:SetText(btn.bagCount)
            btn.botText:SetTextColor(1, 1, 1)
            local token = GetItemUseToken(info.id)
            btn:SetAttribute("type2", "macro")
            btn:SetAttribute("macrotext2", "/use " .. token .. "\n/use " .. tostring(state.poleSlot))
        else
            btn.icon:SetDesaturated(true)
            btn.icon:SetAlpha(0.40)
            btn.topText:SetTextColor(0.58, 0.62, 0.68)
            btn.botText:SetText("")
            btn:SetAttribute("type2", "")
            btn:SetAttribute("macrotext2", "")
        end
        btn:SetAttribute("type1", "")
    end)

    local function RenderBonusButton(btn, info)
        btn.itemInfo = info
        local bCount = bagCounts[info.id] or 0
        local totalCount = GetItemCountSafe(info.id, true)
        local eqSlot = equippedSet[info.id]
        local isEq = eqSlot ~= nil
        local isApplied = info.isEnchant and IsEnchantAppliedOnPole(info.enchantPatterns) or false
        local bankCount = math.max(0, totalCount - bCount - (isEq and 1 or 0))

        btn.bagCount = bCount
        btn.bagLoc = bagLocations[info.id]
        btn.isEquipped = isEq
        btn.eqSlot = eqSlot
        btn.isApplied = isApplied
        btn.bankCount = bankCount

        local name, _, _, _, _, _, _, _, _, tex = GetItemInfoSafe(info.id)
        if name then state.itemNameCache[info.id] = name else RequestItemData(info.id) end
        btn.icon:SetTexture(tex or GetItemIconSafe(info.id) or "Interface\\Icons\\INV_Misc_QuestionMark")

        if info.bonus then
            btn.topText:SetText("+" .. info.bonus)
            btn.topBg:SetWidth(math.max(18, btn.topText:GetStringWidth() + 4))
            btn.topBg:Show()
            btn.topText:Show()
        else
            btn.topBg:Hide()
            btn.topText:Hide()
        end

        btn.selGlow:Hide()
        btn:SetAttribute("type1", "")
        btn:SetAttribute("macrotext1", "")
        btn:SetAttribute("type2", "")
        btn:SetAttribute("macrotext2", "")

        if isEq or isApplied then
            btn.icon:SetDesaturated(false)
            btn.icon:SetAlpha(1.0)
            btn.topText:SetTextColor(COLOR_GREEN[1], COLOR_GREEN[2], COLOR_GREEN[3])
            btn.botText:SetText(isEq and "EQ" or "ON")
            btn.botText:SetTextColor(COLOR_GREEN[1], COLOR_GREEN[2], COLOR_GREEN[3])
            btn.border:SetBackdropBorderColor(COLOR_GREEN[1], COLOR_GREEN[2], COLOR_GREEN[3], 0.90)
            if isEq and info.useWhenEquipped then
                btn:SetAttribute("type1", "macro")
                btn:SetAttribute("macrotext1", "/use item:" .. tostring(info.id) .. "\n/use " .. tostring(state.poleSlot))
            end
        elseif bCount > 0 then
            btn.icon:SetDesaturated(false)
            btn.icon:SetAlpha(1.0)
            btn.topText:SetTextColor(COLOR_ACCENT[1], COLOR_ACCENT[2], COLOR_ACCENT[3])
            btn.botText:SetText(bCount > 1 and tostring(bCount) or "")
            btn.botText:SetTextColor(1, 1, 1)
            btn.border:SetBackdropBorderColor(COLOR_BORDER[1], COLOR_BORDER[2], COLOR_BORDER[3], 0.95)
            local token = GetItemUseToken(info.id)
            if info.isEnchant then
                btn:SetAttribute("type1", "macro")
                btn:SetAttribute("macrotext1", "/use " .. token .. "\n/use " .. tostring(state.poleSlot))
            elseif info.isConsumable then
                btn:SetAttribute("type1", "macro")
                btn:SetAttribute("macrotext1", "/use " .. token)
            else
                btn:SetAttribute("type1", "macro")
                btn:SetAttribute("macrotext1", "/equip " .. GetItemEquipName(info.id))
            end
        elseif bankCount > 0 then
            btn.icon:SetDesaturated(false)
            btn.icon:SetAlpha(0.68)
            btn.topText:SetTextColor(COLOR_BANK[1], COLOR_BANK[2], COLOR_BANK[3])
            btn.botText:SetText("BK")
            btn.botText:SetTextColor(COLOR_BANK[1], COLOR_BANK[2], COLOR_BANK[3])
            btn.border:SetBackdropBorderColor(COLOR_BANK[1], COLOR_BANK[2], COLOR_BANK[3], 0.60)
        else
            btn.icon:SetDesaturated(true)
            btn.icon:SetAlpha(0.36)
            btn.topText:SetTextColor(0.55, 0.58, 0.64)
            btn.botText:SetText("")
            btn.border:SetBackdropBorderColor(COLOR_BORDER_DIM[1], COLOR_BORDER_DIM[2], COLOR_BORDER_DIM[3], 0.50)
        end
    end

    -- Section 2: Quest and bonus items
    local questList = FilterCatalogByExpansion(QUEST_BONUS_CATALOG, bagCounts, equippedSet)
    y = y + 12
    ui.questLabel:ClearAllPoints()
    ui.questLabel:SetPoint("TOPLEFT", ui.frame, "TOPLEFT", PAD, -y)
    y = y + 15

    y = LayoutIconRow(ui.questButtons, "Quest", questList, y, RenderBonusButton)

    -- Section 3: Booty Bay Extravaganza Items
    local bbList = FilterCatalogByExpansion(EXTRAVAGANZA_CATALOG, bagCounts, equippedSet)
    y = y + 12
    ui.bbLabel:ClearAllPoints()
    ui.bbLabel:SetPoint("TOPLEFT", ui.frame, "TOPLEFT", PAD, -y)
    y = y + 15

    y = LayoutIconRow(ui.bbButtons, "BB", bbList, y, RenderBonusButton)

    -- Footer
    y = y + 10
    ui.fLine:ClearAllPoints()
    ui.fLine:SetPoint("TOPLEFT", ui.frame, "TOPLEFT", PAD, -y)
    ui.fLine:SetPoint("TOPRIGHT", ui.frame, "TOPRIGHT", -PAD, -y)

    y = y + 8
    ui.toggleBtn:ClearAllPoints()
    ui.toggleBtn:SetPoint("TOPLEFT", ui.frame, "TOPLEFT", PAD, -y)
    ui.toggleBtn:SetPoint("TOPRIGHT", ui.frame, "TOPRIGHT", -PAD, -y)
    UpdateDoubleClickToggle()

    y = y + 29
    ui.footerLeft:ClearAllPoints()
    ui.footerLeft:SetPoint("TOPLEFT", ui.frame, "TOPLEFT", PAD, -y)
    ui.footerRight:ClearAllPoints()
    ui.footerRight:SetPoint("TOPRIGHT", ui.frame, "TOPRIGHT", -PAD, -y)

    ui.frame:SetHeight(y + 18)
    UpdateSelectionVisuals()
end

local function QueueRefresh()
    if state.refreshQueued then return end
    state.refreshQueued = true
    RunAfter(0.15, function()
        state.refreshQueued = false
        if ui.Refresh then ui.Refresh() end
    end)
end

local function ApplyTurnSpeedCVar()
    if C_CVar and C_CVar.SetCVar then
        pcall(C_CVar.SetCVar, "TurnSpeed", "700")
    elseif SetCVar then
        pcall(SetCVar, "TurnSpeed", "700")
    end
end

-- =========================================================================
-- Events & Slash Commands
-- =========================================================================
local evt = CreateFrame("Frame")
evt:RegisterEvent("ADDON_LOADED")
evt:RegisterEvent("PLAYER_LOGIN")
evt:RegisterEvent("PLAYER_ENTERING_WORLD")
evt:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
evt:RegisterEvent("BAG_UPDATE")
evt:RegisterEvent("SKILL_LINES_CHANGED")
evt:RegisterEvent("GET_ITEM_INFO_RECEIVED")
evt:RegisterEvent("PLAYER_REGEN_ENABLED")

evt:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" and arg1 == addonName then
        if type(FishingPopUpDB) ~= "table" then FishingPopUpDB = {} end
        if type(FishingPopUpDB.popup) ~= "table" then FishingPopUpDB.popup = {} end
        state.pdb = FishingPopUpDB.popup
        if state.pdb.autoPopup == nil then state.pdb.autoPopup = true end
    elseif event == "PLAYER_LOGIN" or event == "PLAYER_ENTERING_WORLD" then
        ApplyTurnSpeedCVar()
        BuildPopupFrame()
        RunAfter(0.6, function() ui.Refresh() end)
    elseif event == "PLAYER_EQUIPMENT_CHANGED" or event == "BAG_UPDATE" or event == "SKILL_LINES_CHANGED" then
        QueueRefresh()
    elseif event == "GET_ITEM_INFO_RECEIVED" then
        local now = GetTime()
        if (now - state.lastItemRefresh) > 0.25 and ui.frame and ui.frame:IsShown() then
            state.lastItemRefresh = now
            QueueRefresh()
        end
    elseif event == "PLAYER_REGEN_ENABLED" then
        if state.pendingRefresh then
            local toggle = state.pendingToggle
            state.pendingRefresh = false
            state.pendingToggle = nil
            ui.Refresh(toggle)
        end
    end
end)

local function EnsurePopupDB()
    if type(FishingPopUpDB) ~= "table" then FishingPopUpDB = {} end
    if type(FishingPopUpDB.popup) ~= "table" then FishingPopUpDB.popup = {} end
    state.pdb = FishingPopUpDB.popup
    if state.pdb.autoPopup == nil then state.pdb.autoPopup = true end
    return state.pdb
end

ns.ToggleAutoPopup = function()
    local pdb = EnsurePopupDB()
    pdb.autoPopup = not (pdb.autoPopup ~= false)
    PrintUI("Auto-popup on pole equip: " .. tostring(pdb.autoPopup))
end

ns.ResetPopupPos = function()
    local pdb = EnsurePopupDB()
    pdb.pos = nil
    if ui.frame then RestorePopupPosition() end
    PrintUI("Popup position reset.")
end

ns.ShowPopup = function()
    if not GetEquippedPoleInfo() then
        PrintUI("Equip a Fishing Pole first to open the Fishing Hub.")
        return
    end
    ui.Refresh(true)
end

ns.HidePopup = function()
    ui.Refresh(false)
end

ns.UpdateToggle = UpdateDoubleClickToggle

ns.TogglePopup = function()
    local isShown = ui.frame and ui.frame:IsShown()
    if isShown then
        ns.HidePopup()
    else
        if not GetEquippedPoleInfo() then
            PrintUI("Equip a Fishing Pole first to open the Fishing Hub. (Type /fpu help for commands.)")
            return
        end
        ui.Refresh(true)
    end
end
