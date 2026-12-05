--------------------------------------------------------------------
-- Trailbound 1.9.50
--  * Auto-opens vendor (and optionally trainer) gossip
--  * Auto accepts / turns in quests (skips quests with a reward choice)
--  * Auto-sells gray junk when a vendor window opens
--  * Five-second-rule bar under the player's mana bar
--  * Buff reminders (movable, resizable)
--  * Spellbook panel: unlearned class spells, level + cost
--  * Quest-object highlight (best effort, client setting)
--  * Settings window: /tb
-- Hold SHIFT while talking to an NPC / opening a vendor to bypass automation.
--------------------------------------------------------------------
local DB, characterDB
local defaults = {
    gossipVendor = true, gossipTrainer = false, gossipBank = true, gossipTaxi = true, fishSpace = false, fishLure = true, fishSounds = true, pvpTabPlayers = true, bgRelease = false, charItemLevel = true, charFlyout = true, pinSize = 44, flyoutDir = 'auto', multiSend = true, tsmHide = true, levelPath = true, charEnchants = true, compactMinimap = true, mailPrefill = true, customBag = false,
    acceptQuests = true, turnInQuests = true,
    sellJunk = true, junkReport = true,
    fsr = true, fsrScale = 1,
    book = true, gathering = true, accountBags = true, professionBook = true,
    cameraMax = true, cameraFactor = 4, cameraRequest = "4",
    sparkle = true,
    petReminder = true, sleepingBagReminder = true, audioFollowSystem = true, flightTimer = true, levelTimes = true, levelTimesBackgroundOpacity = 0, craftProfit = true,
    buffs = true, buffsHideCombat = false, buffsHideMounted = true,
    manaGemReminder = true, craftCooldownReminder = true, poisonReminder = true, ammoReminder = true, autoRepair = false, autoRepairGuild = false, wellFedLeveling = true, lowBagWarning = true, fullBagJunk = true,
    chatClassIcons = true, chatRaceIcons = true, chatCompact = true, chatTight = true, chatCopyLinks = true,
    buffSize = 48, buffTextSize = 14, buffX = 0, buffY = 150,
}
local skipQuests = {}
-- Auto-accept bookkeeping: a refused quest (log full, not allowed) must not be retried in a loop.
local declinedQuests, acceptPaused, lastAccept, lastFullWarning = {}, false, nil, 0
local function QuestLogHasRoom()
    local getNum = C_QuestLog and C_QuestLog.GetNumQuestLogEntries
    if not getNum then return true end
    local _, numQuests = getNum()
    local max = C_QuestLog.GetMaxNumQuestsCanAccept and C_QuestLog.GetMaxNumQuestsCanAccept() or 25
    if type(numQuests) ~= "number" or type(max) ~= "number" or max <= 0 then return true end
    return numQuests < max
end
local function AutoAcceptAllowed(questID)
    if acceptPaused then return false end
    if questID and declinedQuests[questID] then return false end
    if not QuestLogHasRoom() then
        if GetTime() - lastFullWarning > 15 then
            lastFullWarning = GetTime()
            print("|cffd2b077Trailbound:|r Quest log is full, so auto-accept is paused until you free a slot.")
        end
        return false
    end
    return true
end

local function Print(msg) print("|cffd2b077Trailbound:|r " .. msg) end

--------------------------------------------------------------------
-- Gossip
--------------------------------------------------------------------
local ICON_VENDOR, ICON_TRAINER, ICON_TAXI = 132060, 132058, 132057

local function OptionKind(o, allowNameMatch)
    if o.type then return o.type end
    local icon = o.overrideIconID or o.icon
    if icon == ICON_VENDOR then return "vendor" end
    if icon == ICON_TRAINER then return "trainer" end
    if icon == ICON_TAXI then return "taxi" end -- flight masters (gossip icon 132057)
    -- Bankers are recognised by their option text ("The bank", "...check my deposit box"). The icon is not
    -- used for banks: 132057 is the flight master icon (handled as taxi above).
    -- The text is only trusted on NPCs with few options, since guards list "Bank" among many destinations.
    local name = o.name
    if allowNameMatch and type(name) == "string" and not (issecretvalue and issecretvalue(name)) then
        local lower = name:lower()
        if lower:find("bank", 1, true) or lower:find("deposit", 1, true) or lower:find("vault", 1, true) then return "banker" end
    end
end

local function HandleGossip()
    if IsShiftKeyDown() or not C_GossipInfo then return end

    if DB.acceptQuests then
        for _, q in ipairs(C_GossipInfo.GetAvailableQuests() or {}) do
            if AutoAcceptAllowed(q.questID) then
                C_GossipInfo.SelectAvailableQuest(q.questID)
                return
            end
        end
    end
    if DB.turnInQuests then
        for _, q in ipairs(C_GossipInfo.GetActiveQuests() or {}) do
            if q.isComplete and not skipQuests[q.questID] then
                C_GossipInfo.SelectActiveQuest(q.questID)
                return
            end
        end
    end

    local options = C_GossipInfo.GetOptions() or {}
    -- Guards and other information NPCs list many destinations (bank, inn, trainers, vendors...) that
    -- merely show directions. Real vendors, bankers and class trainers have only a few options.
    if #options >= 6 then return end
    -- Innkeepers offer "Make this inn your home" next to their goods: never auto-open the vendor window there.
    local innkeeper = false
    for _, o in ipairs(options) do
        local text = type(o.name) == "string" and not (issecretvalue and issecretvalue(o.name)) and o.name:lower() or ""
        if text:find("this inn", 1, true) or text:find("your home", 1, true) or text:find("hearthstone", 1, true) then innkeeper = true end
    end
    for _, o in ipairs(options) do
        local kind = OptionKind(o, #options <= 4)
        if kind == "vendor" and innkeeper then kind = nil end
        if (kind == "vendor" and DB.gossipVendor) or (kind == "trainer" and DB.gossipTrainer) or (kind == "banker" and DB.gossipBank) or (kind == "taxi" and DB.gossipTaxi) then
            C_GossipInfo.SelectOption(o.gossipOptionID)
            return
        end
    end
end

--------------------------------------------------------------------
-- Quests
--------------------------------------------------------------------
local function IsTitleComplete(title)
    if C_QuestLog and C_QuestLog.GetInfo and C_QuestLog.GetNumQuestLogEntries then
        for i = 1, C_QuestLog.GetNumQuestLogEntries() do
            local info = C_QuestLog.GetInfo(i)
            if info and not info.isHeader and info.title == title then
                return C_QuestLog.IsComplete(info.questID)
            end
        end
    elseif GetQuestLogTitle then
        for i = 1, GetNumQuestLogEntries() do
            local t, _, _, isHeader, _, isComplete = GetQuestLogTitle(i)
            if not isHeader and t == title then return isComplete == 1 or isComplete == true end
        end
    end
    return false
end

local function HandleQuestGreeting()
    if IsShiftKeyDown() then return end
    if DB.acceptQuests and AutoAcceptAllowed() then
        for i = 1, GetNumAvailableQuests() do SelectAvailableQuest(i) return end
    end
    if DB.turnInQuests then
        for i = 1, GetNumActiveQuests() do
            if IsTitleComplete(GetActiveTitle(i)) then SelectActiveQuest(i) return end
        end
    end
end

local function HandleQuestComplete()
    if IsShiftKeyDown() or not DB.turnInQuests then return end
    if GetNumQuestChoices() > 1 then
        local id = GetQuestID and GetQuestID()
        if id then skipQuests[id] = true end
        return
    end
    GetQuestReward(1)
end

--------------------------------------------------------------------
-- Junk seller
--------------------------------------------------------------------
local function SellJunk()
    if IsShiftKeyDown() or not DB.sellJunk then return end
    ForeverAssistExtras.RequestAutoSale()
end

--------------------------------------------------------------------
-- Quest object highlight (best effort)
-- Quest-object highlighting uses the client's native outline setting.
-- Toggle only if the setting exists; gathering overlays are a separate module.
--------------------------------------------------------------------
local function ApplySparkle(report)
    local ok, cur = pcall(GetCVar, "outlineMode")
    if not ok or cur == nil then
        if report then Print("This client has no object-highlight setting I can change.") end
        return
    end
    if DB.sparkle then
        if DB.sparkleOrig == nil then DB.sparkleOrig = cur end
        pcall(SetCVar, "outlineMode", "2")
    elseif DB.sparkleOrig ~= nil then
        pcall(SetCVar, "outlineMode", DB.sparkleOrig)
        DB.sparkleOrig = nil
    end
end

--------------------------------------------------------------------
-- Five second rule bar
--------------------------------------------------------------------
local fsr = CreateFrame("StatusBar", "ForeverAssistFSR", UIParent)
fsr:SetSize(119, 10)
fsr:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
fsr:SetStatusBarColor(0.9, 0.3, 0.2)
fsr:SetMinMaxValues(0, 5)
fsr:SetFrameStrata("MEDIUM")
fsr.bg = fsr:CreateTexture(nil, "BACKGROUND")
fsr.bg:SetAllPoints()
fsr.bg:SetColorTexture(0, 0, 0, 0.6)
fsr.text = fsr:CreateFontString(nil, "OVERLAY", "TrailboundSmall")
fsr.text:SetPoint("CENTER")
fsr:Hide()

local function AnchorFSR()
    if DB and DB.fsrPosition then
        fsr:SetParent(UIParent);fsr:ClearAllPoints();fsr:SetPoint('CENTER',UIParent,'CENTER',DB.fsrPosition[1],DB.fsrPosition[2]);fsr:SetSize(160,10*(DB.fsrScale or 1));return true
    end
    local main = PlayerFrame and PlayerFrame.PlayerFrameContent
    main = main and main.PlayerFrameContentMain
    local target = main and main.ManaBarArea and main.ManaBarArea.ManaBar
        or PlayerFrameManaBar
    if not target then fsr:Hide(); return false end
    fsr:SetParent(target)
    fsr:ClearAllPoints()
    fsr:SetScale(1)
    fsr:SetPoint("TOPLEFT", target, "BOTTOMLEFT", 0, -2)
    fsr:SetPoint("TOPRIGHT", target, "BOTTOMRIGHT", 0, -2)
    fsr:SetHeight(10 * (DB and DB.fsrScale or 1))
    fsr:SetFrameLevel(target:GetFrameLevel() + 5)
    return true
end

local endTime, flashUntil = 0, 0
fsr:SetScript("OnUpdate", function(self)
    if not DB or not DB.fsr then self:Hide(); return end
    local now = GetTime()
    if now < endTime then
        self:SetValue(5 - (endTime - now))
        self.text:SetFormattedText("%.1fs", endTime - now)
    elseif now < flashUntil then
        self:SetValue(5)
        self:SetStatusBarColor(0.2, 0.9, 0.3)
        self.text:SetText("Mana regen!")
    else
        self:Hide()
    end
end)

-- Only spells that spend mana start the five-second rule. Drinks, food, mounts and wand
-- shots report no mana cost (or no cost data at all), so unknown means no.
local function CostsMana(spellID)
    local fn = (C_Spell and C_Spell.GetSpellPowerCost) or GetSpellPowerCost
    if not fn or not spellID then return false end
    if issecretvalue and issecretvalue(spellID) then return false end
    local ok, result = pcall(function()
        local costs = fn(spellID)
        if type(costs) ~= "table" then return false end
        for _, c in ipairs(costs) do
            local kind, cost = c.type, c.cost
            if not (issecretvalue and (issecretvalue(kind) or issecretvalue(cost))) and kind == 0 and (cost or 0) > 0 then return true end
        end
        return false
    end)
    return ok and result == true
end

local function StartFSR()
    if not AnchorFSR() then return end
    endTime = GetTime() + 5
    flashUntil = endTime + 0.8
    fsr:SetStatusBarColor(0.9, 0.3, 0.2)
    fsr:Show()
end

--------------------------------------------------------------------
-- Known spells (spellbook scan)
--------------------------------------------------------------------
local function BuildKnown()
    local set, names, ids = {}, {}, {}
    local getName
    if C_SpellBook and C_SpellBook.GetSpellBookItemName and Enum and Enum.SpellBookSpellBank then
        getName = function(i) return C_SpellBook.GetSpellBookItemName(i, Enum.SpellBookSpellBank.Player) end
    else
        local f = GetSpellBookItemName or GetSpellName
        getName = function(i) if f then return f(i, BOOKTYPE_SPELL or "spell") end end
    end
    for i = 1, 1024 do
        local ok, name, rank = pcall(getName, i)
        if not ok or not name then break end
        rank = ForeverAssistSystems.NormalizeRank(rank)
        local learned = true
        if C_SpellBook and C_SpellBook.GetSpellBookItemInfo and Enum and Enum.SpellBookSpellBank then
            local got, info = pcall(C_SpellBook.GetSpellBookItemInfo, i, Enum.SpellBookSpellBank.Player)
            local future = Enum.SpellBookItemType and Enum.SpellBookItemType.FutureSpell or 2
            if got and info and info.itemType == future then learned = false end
        end
        if learned then
            local id
            if C_SpellBook and C_SpellBook.GetSpellBookItemInfo and Enum and Enum.SpellBookSpellBank then
                local ok,info=pcall(C_SpellBook.GetSpellBookItemInfo,i,Enum.SpellBookSpellBank.Player)
                if ok and info then id=info.spellID end
            elseif GetSpellBookItemInfo then
                local ok,_,spellID=pcall(GetSpellBookItemInfo,i,BOOKTYPE_SPELL or "spell");if ok then id=spellID end
            end
            if id then ids[id]=true end
            set[name .. "|" .. (rank or "")] = true
            names[name] = true
        end
    end
    return set, names, ids
end

--------------------------------------------------------------------
-- Trainer scan (feeds the spellbook panel)
--------------------------------------------------------------------
local function ScanTrainer()
    if not GetNumTrainerServices then return end
    local professionTrainer = IsTradeskillTrainer and IsTradeskillTrainer() or false
    local n = GetNumTrainerServices()
    if not n or n == 0 then return end
    for i = 1, n do
        local name, second, third, reqLevel, fifth = GetTrainerServiceInfo(i)
        local rank, cat
        if second == "available" or second == "unavailable" or second == "used" or second == "header" then
            cat, rank = second, type(fifth) == "string" and fifth or ""
        else
            rank, cat = second, third
        end
        if name and cat ~= "header" then
            rank = ForeverAssistSystems.NormalizeRank(rank)
            local key = name .. "|" .. rank
            local level=type(reqLevel)=='number'and (not issecretvalue or not issecretvalue(reqLevel))and reqLevel or 0
            if GetTrainerServiceLevelReq then local ok,value=pcall(GetTrainerServiceLevelReq,i);if ok and (not issecretvalue or not issecretvalue(value))and type(value)=='number'then level=value end end
            local record = {
                name = name, rank = rank, icon=GetTrainerServiceIcon and GetTrainerServiceIcon(i) or nil,
                level = level,
                cost = GetTrainerServiceCost(i) or 0,
                available = cat == "available",
            }
            if GetTrainerServiceItemLink then
                local ok,link=pcall(GetTrainerServiceItemLink,i)
                if ok and (not issecretvalue or not issecretvalue(link))and type(link)=='string'then record.spellID=tonumber(link:match('spell:(%d+)'))end
            end
            ForeverAssistSystems.StoreTraining(key, record, i, professionTrainer, cat == "used")
        end
    end
end

--------------------------------------------------------------------
-- Spellbook panel
--------------------------------------------------------------------
local book, content, rows, header, footer = nil, nil, {}, nil, nil
local bookHost, bookRoot
local ROW_H = 30

local function GetRow(i)
    local r = rows[i]
    if not r then
        r = CreateFrame("Frame", nil, content)
        r:SetSize(284, ROW_H)
        r:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_H)
        r.left = r:CreateFontString(nil, "OVERLAY", "TrailboundHeading")
        r.icon=r:CreateTexture(nil,"ARTWORK");r.icon:SetSize(22,22);r.icon:SetPoint("LEFT",0,0)
        r.left:SetPoint("TOPLEFT", 28, -1)
        r.left:SetWidth(256)
        r.left:SetJustifyH("LEFT")
        r.left:SetHeight(14)
        r.left:SetMaxLines(1);r.left:SetWordWrap(false)
        r.level = r:CreateFontString(nil,"OVERLAY","TrailboundSmall");r.level:SetPoint("BOTTOMLEFT",28,2)
        r.right = r:CreateFontString(nil, "OVERLAY", "TrailboundSmall")
        r.right:SetPoint("BOTTOMRIGHT", -8, 2)
        r.right:SetJustifyH("RIGHT")
        r.right:SetWidth(104)
        r.right:SetWordWrap(false)
        r:EnableMouse(true)
        r:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            local spell = self.spell
            if spell and spell.spellID then GameTooltip:SetSpellByID(spell.spellID)
            elseif spell then GameTooltip:AddLine(spell.name .. " " .. (spell.rank or "")) end
            GameTooltip:AddLine("Class trainer spell. Prices update when you visit a trainer.", 1, 1, 1, true)
            GameTooltip:Show()
        end)
        r:SetScript("OnLeave", function() GameTooltip:Hide() end)
        rows[i] = r
    end
    return r
end

local function SpellKnown(spell)
    if not spell.spellID then return false end
    for _,fn in pairs({C_SpellBook and C_SpellBook.IsSpellKnown,IsPlayerSpell,IsSpellKnown}) do
        local ok,known=pcall(fn,spell.spellID);if ok and known then return true end
    end
    return false
end
local function TrainerEligible(spell)
    if spell.trainer == false or spell.talent or spell.passive then return false end
    if spell.faction and UnitFactionGroup and UnitFactionGroup("player") ~= spell.faction then return false end
    if spell.races and UnitRace then local _,_,race=UnitRace("player");local matches=false;for _,id in ipairs(spell.races) do if race==id then matches=true end end;if not matches then return false end end
    if spell.spellID and C_Spell then
        if C_Spell.IsSpellPassive and C_Spell.IsSpellPassive(spell.spellID) then return false end
        if C_Spell.IsClassTalentSpell and C_Spell.IsClassTalentSpell(spell.spellID) then return false end
    end
    return true
end
local function RefreshBook()
    if not book or not book:IsShown() then return end
    local _, class = UnitClass("player")
    local lvl = UnitLevel("player")
    local known,_,knownIDs = BuildKnown()
    local list = ForeverAssistSystems.ClassSpellList(ForeverAssistSpellData and ForeverAssistSpellData[class] or {},characterDB.trainer,known,knownIDs,SpellKnown,TrainerEligible)
    local totalNow = 0
    for i, spell in ipairs(list) do
        local row = GetRow(i)
        row.spell = spell
        local info=spell.spellID and C_Spell and C_Spell.GetSpellInfo and C_Spell.GetSpellInfo(spell.spellID)
        row.icon:SetTexture(spell.icon or info and info.iconID or 134400)
        local color = spell.level <= lvl and "|cffeacc91" or "|cffff5555"
        local rank = spell.rank and spell.rank ~= "" and (" (" .. spell.rank .. ")") or ""
        row.left:SetText(color..spell.name .. rank..'|r')
        row.level:SetText(color .. "Level " .. spell.level .. "|r")
        row.right:SetText(spell.cost ~= nil and ForeverAssistMoney(spell.cost) or "—")
        row:Show()
        if spell.cost and spell.level <= lvl and spell.available ~= false then totalNow = totalNow + spell.cost end
    end
    for i=#list+1,#rows do rows[i]:Hide() end
    content:SetHeight(math.max(1,#list*ROW_H))
    header:SetText("Unlearned trainer spells through level 60")
    footer:SetText(totalNow > 0 and ("Available scanned cost: " .. ForeverAssistMoney(totalNow)) or "Visit your class trainer to update prices.")
end

local function CreateBook()
    if book then return end
    bookRoot = PlayerSpellsFrame or SpellBookFrame
    bookHost = PlayerSpellsFrame and PlayerSpellsFrame.SpellBookFrame or SpellBookFrame
    if not bookHost then return end
    book = CreateFrame("Frame", "ForeverAssistBook", bookHost,
        BackdropTemplateMixin and "BackdropTemplate" or nil)
    book:SetSize(350, 420)
    book:SetPoint("TOPLEFT", bookRoot, "TOPRIGHT", 4, -10)
    book:SetClampedToScreen(true)
    book:SetBackdrop({
        bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
        edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
        tile = true, tileSize = 32, edgeSize = 32,
        insets = { left = 8, right = 8, top = 8, bottom = 8 },
    })
    local title = book:CreateFontString(nil, "OVERLAY", "TrailboundHeading")
    title:SetPoint("TOP", 0, -14)
    title:SetText("Trainable Spells")
    header = book:CreateFontString(nil, "OVERLAY", "TrailboundSmall")
    header:SetPoint("TOP", 0, -32)
    footer = book:CreateFontString(nil, "OVERLAY", "TrailboundHeading")
    footer:SetPoint("BOTTOM", 0, 14)
    footer:SetWidth(280)

    local close = CreateFrame("Button", nil, book, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -2, -2)
    close:HookScript("OnClick", function() DB.book = false end)

    local scroll = CreateFrame("ScrollFrame", "ForeverAssistBookScroll", book, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 14, -58)
    scroll:SetPoint("BOTTOMRIGHT", -32, 38)
    content = CreateFrame("Frame", nil, scroll)
    content:SetSize(284, 1)
    scroll:SetScrollChild(content)

    book:SetScript("OnShow", RefreshBook)
    bookHost:HookScript("OnShow", function()
        book:SetShown(DB.book)
        RefreshBook()
    end)
    book:SetShown(DB.book and bookHost:IsShown())
end

-- Learn events can precede the final spellbook/trainer cache update.
local catalogueRefreshPending=false
local function RefreshCataloguesSoon()
    if catalogueRefreshPending or not C_Timer or not C_Timer.After then return end
    catalogueRefreshPending=true
    C_Timer.After(.2,function()
        catalogueRefreshPending=false
        if ClassTrainerFrame and ClassTrainerFrame:IsShown()then ScanTrainer()end
        ForeverAssistSystems.RecordRecipes();ForeverAssistSystems.RefreshProfessions();RefreshBook()
    end)
end

local function SetBookShown()
    CreateBook()
    if book then
        book:SetShown(DB.book and bookHost:IsShown())
        RefreshBook()
    end
end

--------------------------------------------------------------------
-- Class buff reminders
--------------------------------------------------------------------
-- Each group = alternatives; having ANY of them counts as buffed.
-- Spell IDs are only used to look up localized names/icons.
local BUFF_GROUPS = {
    WARRIOR = { { 6673 } },
    PALADIN = { { 19740, 19742, 20217, 1038, 19977, 20911,
                  25782, 25894, 25898, 25895, 25890, 25899 } },
    PRIEST  = { { 1243, 21562 }, { 588 } },
    MAGE    = { { 1459, 23028 }, { 168, 7302, 6117, 30482 } },
    WARLOCK = { { 687, 706, 28176 } },
    DRUID   = { { 1126, 21849 }, { 467 } },
    HUNTER  = { { 13165, 13163, 5118, 13159, 13161, 20043, 34074, 61846 } },
    SHAMAN  = { { 324, 24398 } },
}

local function SpellNameIcon(id)
    if C_Spell and C_Spell.GetSpellInfo then
        local i = C_Spell.GetSpellInfo(id)
        if i then return i.name, i.iconID end
        return nil
    end
    local name, _, icon = GetSpellInfo(id)
    return name, icon
end

local activeGroups = {}

local function BuildBuffGroups()
    activeGroups = {}
    local _, class = UnitClass("player")
    local defs = BUFF_GROUPS[class]
    if not defs then return end
    local _, knownNames = BuildKnown()
    for _, ids in ipairs(defs) do
        local g = { names = {} }
        for _, id in ipairs(ids) do
            local name, icon = SpellNameIcon(id)
            if name then
                g.names[#g.names + 1] = name
                if knownNames[name] and not g.label then g.label, g.icon, g.spell = name, icon, name end
            end
        end
        if g.label then activeGroups[#activeGroups + 1] = g end
    end
end

local function PlayerBuffNames()
    local set,auras = {},{}
    for i = 1, 255 do
        local aura,readable=ForeverAssistReadPlayerAura(i)
        if not readable then return nil,{} end
        if not aura then break end
        local name=aura.name
        if name then auras[#auras+1]=aura;set[name]=true end
    end
    return set,auras
end

-- Buffs that cannot stack (a camp buff, another player's buff) are named in the buff's own tooltip
-- ("Does not stack with Mark of the Wild"). Read those once per buff and treat the named buff as already covered.
local conflictCache = {}
local function ConflictText(auras)
    local parts = {}
    for _, a in ipairs(auras or {}) do
        local id = a.spellId or a.spellID
        if type(id) == "number" then
            local text = conflictCache[id]
            if text == nil then
                text = ""
                local ok, data = pcall(function() return C_TooltipInfo and C_TooltipInfo.GetSpellByID and C_TooltipInfo.GetSpellByID(id) end)
                if ok and type(data) == "table" and type(data.lines) == "table" then
                    for _, line in ipairs(data.lines) do
                        local t = type(line) == "table" and line.leftText
                        if type(t) == "string" and (not issecretvalue or not issecretvalue(t)) then
                            t = t:lower()
                            if t:find("stack", 1, true) or t:find("overwrite", 1, true) or t:find("replace", 1, true) or t:find("overrid", 1, true) or t:find("supersede", 1, true) or t:find("instead of", 1, true) or t:find("variant", 1, true) or t:find("equivalent", 1, true) or t:find("same as", 1, true) then text = text .. " " .. t end
                        end
                    end
                end
                conflictCache[id] = text
            end
            if text ~= "" then parts[#parts + 1] = text end
        end
    end
    return table.concat(parts, " ")
end

local rem
local unlocked = false

local function GetReminderIcon(i)
    local b = rem.icons[i]
    if not b then
        b = CreateFrame("Button", nil, rem, "SecureActionButtonTemplate")
        b:RegisterForClicks("AnyUp", "AnyDown")
        b:SetAttribute("useOnKeyDown", false)
        b.tex = b:CreateTexture(nil, "ARTWORK")
        b.tex:SetAllPoints()
        b.tex:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        b.label = b:CreateFontString(nil, "OVERLAY")
        b.label:SetPoint("TOP", b, "BOTTOM", 0, -2)
        b:EnableMouse(true);b:RegisterForDrag("LeftButton")
        b:SetScript("OnEnter",function(self) GameTooltip:SetOwner(self,"ANCHOR_TOP");GameTooltip:AddLine(self.fullLabel or "Reminder",1,1,1);if self.castSpell then GameTooltip:AddLine(self.clickText or "Click to cast on yourself",.45,1,.65) end;GameTooltip:Show() end)
        b:SetScript("OnLeave",function() GameTooltip:Hide() end)
        b:HookScript("OnClick",function(self,button) if button=="RightButton" and self.poisonPicker and not unlocked then ForeverAssistReminders.PoisonPicker(self) end end)
        b:SetScript("OnDragStart",function() if unlocked and not InCombatLockdown() then rem:StartMoving() end end)
        b:SetScript("OnDragStop",function() local fn=rem:GetScript("OnDragStop");if fn then fn(rem) end end)
        rem.icons[i] = b
    end
    return b
end

local function AnchorReminder()
    if InCombatLockdown() then return end
    rem:ClearAllPoints()
    rem:SetPoint("CENTER", UIParent, "CENTER", DB.buffX, DB.buffY)
end

local function LayoutReminder(list)
    if RegisterStateDriver then
        local rule=DB.buffsHideCombat and "[combat] hide; show" or nil
        if rem.faVisibilityRule~=rule then
            if rule then RegisterStateDriver(rem,"visibility",rule)
            elseif UnregisterStateDriver then UnregisterStateDriver(rem,"visibility") end
            rem.faVisibilityRule=rule
        end
    end
    local size, tsize = DB.buffSize, DB.buffTextSize
    tsize=math.min(tsize,12)
    local spacing = size + 12
    for i, g in ipairs(list) do
        local b = GetReminderIcon(i)
        b:SetSize(size, size)
        b:ClearAllPoints()
        b:SetPoint("LEFT", rem, "LEFT", (i - 1) * spacing + (spacing - size) / 2, 0)
        b.tex:SetTexture(g.icon or 134400)
        b.label:SetFont(STANDARD_TEXT_FONT, tsize, "OUTLINE")
        b.label:SetWidth(spacing-4);b.label:SetHeight(tsize*2+4);b.label:SetJustifyH("CENTER");b.label:SetWordWrap(true)
        if not b:IsShown() or b.groupLabel~=g.label then b.shownAt=GetTime();b.groupLabel=g.label end
        b.fullLabel=g.label;b.names=g.names or (g.spell and {g.spell}) or nil
        b:SetAlpha(1)
        b.castSpell=not unlocked and (g.spell or g.macro) or nil;b.clickText=g.clickText
        b.poisonPicker=g.poisonPicker
        if not InCombatLockdown() then
            -- Right-click opens the poison picker, so it must not run the left-click macro.
            b:SetAttribute("type2",g.poisonPicker and "macro" or nil);b:SetAttribute("macrotext2",g.poisonPicker and "" or nil)
        end
        if not unlocked and g.macro then
            b:SetAttribute("type","macro");b:SetAttribute("macrotext",g.macro);b:SetAttribute("spell",nil)
        else
            b:SetAttribute("type",b.castSpell and "spell" or nil)
            b:SetAttribute("spell",b.castSpell);b:SetAttribute("macrotext",nil)
        end
        b:SetAttribute("unit","player")
        b.label:SetText("|cffff4040" .. ForeverAssistReminders.ShortLabel(g) .. "|r")
        b:Show()
    end
    for i = #list + 1, #rem.icons do rem.icons[i]:Hide() end
    rem:SetSize(math.max(1, #list * spacing), size)
    rem:SetShown(#list > 0)
end

-- Spells the player cast, by name, so a reminder can clear in combat when its spell is used.
local castSeen = {}
-- In combat the reminder buttons cannot be changed (they are secure), so a reminder whose spell was just
-- cast, or whose buff is now visible, is faded out instead; the next update out of combat re-lays everything out.
local function CombatReminderUpdate()
    if not rem or unlocked then return end
    local have
    local ok, names = pcall(PlayerBuffNames)
    if ok then have = names end
    for _, b in ipairs(rem.icons) do
        if b:IsShown() and b.names then
            local covered = false
            for _, n in ipairs(b.names) do
                if (have and have[n]) or (castSeen[n] and castSeen[n] > (b.shownAt or 0)) then covered = true break end
            end
            b:SetAlpha(covered and 0 or 1)
        end
    end
end

local function UpdateReminder()
    if not rem then return end
    if InCombatLockdown() then CombatReminderUpdate() return end
    local list = {}
    local have,auras
    if not unlocked then
        have,auras=PlayerBuffNames()
        if not have then LayoutReminder({});return end
    end
    local sleeping=not unlocked and ForeverAssistReminders.SleepingBagReminder(auras,DB.sleepingBagReminder)
    if unlocked then
        list = { { label = "Drag me", icon = 134400 }, { label = "Preview", icon = 134400 } }
    elseif (DB.buffs or DB.gathering or DB.petReminder or DB.sleepingBagReminder or DB.manaGemReminder~=false or DB.wellFedLeveling~=false or DB.poisonReminder~=false or DB.ammoReminder~=false)
        and not ForeverAssistReminders.InCapital()
        and not UnitIsDeadOrGhost("player")
        and not (DB.buffsHideCombat and UnitAffectingCombat("player"))
        and not (DB.buffsHideMounted and ((IsMounted and IsMounted()) or UnitOnTaxi("player"))) then
        local _,class=UnitClass("player")
        local conflicts = ConflictText(auras)
        if DB.buffs and class=="PALADIN" then
            local blessing=ForeverAssistPlay.PaladinReminder(auras,conflicts);if blessing then list[#list+1]=blessing end
        end
        for _, g in ipairs(DB.buffs and class~="PALADIN" and activeGroups or {}) do
            local ok = false
            for _, n in ipairs(g.names) do
                if have[n] then ok = true break end
            end
            -- A buff that is named as "does not stack" by something already on you (camp buffs, Fire Shield) is covered.
            if not ok and conflicts ~= "" then
                for _, n in ipairs(g.names) do if conflicts:find(n:lower(), 1, true) then ok = true break end end
            end
            -- Thorns and a warlock's Fire Shield cannot both be active, so never nag for Thorns then.
            if not ok and class=="DRUID" then
                local fireShield=SpellNameIcon(2947) or "Fire Shield"
                if have[fireShield] then
                    local thorns=SpellNameIcon(467) or "Thorns"
                    for _, n in ipairs(g.names) do if n==thorns then ok=true break end end
                end
            end
            if not ok then list[#list + 1] = g end
        end
        for _, g in ipairs(ForeverAssistSystems.GatheringReminders()) do list[#list + 1] = g end
        if DB.petReminder then local pet=ForeverAssistReminders.PetReminder(auras);if pet then list[#list+1]=pet end end
        if DB.poisonReminder~=false then local poison=ForeverAssistReminders.PoisonReminder();if poison then list[#list+1]=poison end end
        if DB.ammoReminder~=false then local ammo=ForeverAssistReminders.AmmoReminder();if ammo then list[#list+1]=ammo end end
        if DB.manaGemReminder~=false then local gem=ForeverAssistReminders.ManaGemReminder();if gem then list[#list+1]=gem end end
        if DB.wellFedLeveling~=false then local food=ForeverAssistReminders.WellFedReminder(auras);if food then list[#list+1]=food end end
        if sleeping then list[#list+1]=sleeping end
    end
    -- Long-cooldown crafts (Mooncloth, Arcanite transmute) are announced in capital cities, where they can be used.
    if not unlocked and DB.craftCooldownReminder~=false and not UnitIsDeadOrGhost("player") and ForeverAssistReminders.InCapital() then
        for _, c in ipairs(ForeverAssistReminders.CraftCooldowns()) do list[#list+1]=c end
    end
    LayoutReminder(list)
end

local optionsRefresh -- defined later

local function SetUnlocked(v)
    if InCombatLockdown() then Print("Change reminder position after combat.");return end
    unlocked = v
    rem:EnableMouse(v)
    rem.bg:SetShown(v)
    UpdateReminder()
    if optionsRefresh then optionsRefresh() end
end
function ForeverAssistApplyLayout()
    if InCombatLockdown() or not DB then return end
    ForeverAssistPlay.ApplyLayout()
    if rem then AnchorReminder() end
    AnchorFSR()
    if ForeverAssistExternals then ForeverAssistExternals.Refresh() end
    if ForeverAssistLevels then ForeverAssistLevels.Apply() end
end

local function CreateReminder()
    rem = CreateFrame("Frame", "ForeverAssistReminder", UIParent, "SecureHandlerStateTemplate")
    rem.icons = {}
    rem:SetFrameStrata("HIGH")
    rem:SetClampedToScreen(true)
    rem:SetMovable(true)
    rem:RegisterForDrag("LeftButton")
    rem.bg = rem:CreateTexture(nil, "BACKGROUND")
    rem.bg:SetPoint("TOPLEFT", -6, 6)
    rem.bg:SetPoint("BOTTOMRIGHT", 6, -24)
    rem.bg:SetColorTexture(0.2, 0.8, 0.2, 0.35)
    rem.bg:Hide()
    rem:SetScript("OnDragStart", function(self) if unlocked then self:StartMoving() end end)
    rem:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local cx, cy = self:GetCenter()
        local ux, uy = UIParent:GetCenter()
        DB.buffX = math.floor(cx - ux + 0.5)
        DB.buffY = math.floor(cy - uy + 0.5)
        AnchorReminder()
        if optionsRefresh then optionsRefresh() end
    end)
    AnchorReminder()
    rem:Hide()
end

--------------------------------------------------------------------
-- Settings window
--------------------------------------------------------------------
local opt
local refreshers = {}

local function Header(parent, text, x, y)
    local fs = parent:CreateFontString(nil, "OVERLAY", "TrailboundHeading")
    fs:SetPoint("TOPLEFT", x, y)
    fs:SetText(text)
end

-- Everything the options search can find: individual settings, notes, and sections.
local searchIndex = {}
local function registerSearch(parent, widget, text, kind)
    if type(text) == "string" and text ~= "" and parent then
        searchIndex[#searchIndex + 1] = { parent = parent, widget = widget, text = text, kind = kind }
    end
end
-- Settings the game cannot fully switch over while running: changing one offers a UI reload.
local RELOAD_KEYS = {
    squareMinimap = "Square minimap", compactMinimap = "Minimap spacing and mail icon", minimapMenu = "Addon icons on minimap right-click",
    moveBags = "Draggable bags", customBag = "Custom bag window",
}
local pendingReload, pendingReloadList = {}, {}
StaticPopupDialogs["TRAILBOUND_RELOAD"] = {
    text = "|cffd2b077Trailbound|r\n\nThese changes work best after a UI reload:\n%s\n\nReload now?",
    button1 = "Reload UI", button2 = "Later",
    OnAccept = function() ReloadUI() end,
    timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
}
function ForeverAssistAskReload(key)
    local name = RELOAD_KEYS[key]
    if not name then return end
    if not pendingReload[key] then pendingReload[key] = true; pendingReloadList[#pendingReloadList + 1] = "- " .. name end
    StaticPopup_Hide("TRAILBOUND_RELOAD")
    StaticPopup_Show("TRAILBOUND_RELOAD", table.concat(pendingReloadList, "\n"))
end
local function Check(parent, key, label, x, y, onChange)
    local name = "FACheck" .. key
    local cb = CreateFrame("CheckButton", name, parent, "UICheckButtonTemplate")
    cb:SetPoint("TOPLEFT", x, y)
    _G[name .. "Text"]:SetText(label)
    if _G[name .. "Text"].SetFontObject then _G[name .. "Text"]:SetFontObject('TrailboundText')end
    cb:SetScript("OnClick", function(self)
        DB[key] = self:GetChecked() and true or false
        if onChange then onChange() end
        ForeverAssistAskReload(key)
    end)
    refreshers[#refreshers + 1] = function() cb:SetChecked(DB[key]) end
    registerSearch(parent, cb, label, "setting")
    return cb
end

local function Slider(parent, key, label, x, y, minV, maxV, step, onChange)
    local name = "FASlider" .. key
    local s = CreateFrame("Slider", name, parent, "OptionsSliderTemplate")
    s:SetPoint("TOPLEFT", x, y)
    s:SetWidth(200)
    s:SetMinMaxValues(minV, maxV)
    s:SetValueStep(step)
    if s.SetObeyStepOnDrag then s:SetObeyStepOnDrag(true) end
    _G[name .. "Low"]:SetText(minV)
    _G[name .. "High"]:SetText(maxV)
    if _G[name .. "Low"].SetFontObject then _G[name .. "Low"]:SetFontObject('TrailboundSmall');_G[name .. "High"]:SetFontObject('TrailboundSmall')end
    local text = _G[name .. "Text"]
    s:SetScript("OnValueChanged", function(self, v)
        v = tonumber(string.format("%.2f", math.floor(v / step + 0.5) * step))
        text:SetText(label .. ": " .. string.format("%g", v))
        if self.syncing then return end
        DB[key] = v
        if onChange then onChange() end
    end)
    refreshers[#refreshers + 1] = function()
        s.syncing = true
        s:SetValue(DB[key])
        text:SetText(label .. ": " .. string.format("%g", DB[key]))
        s.syncing = false
    end
    registerSearch(parent, s, label, "setting")
    return s
end

local function Button(parent, label, x, y, onClick)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(170, 24)
    b:SetPoint("TOPLEFT", x, y)
    b:SetText(label)
    b:SetScript("OnClick", onClick)
    if ForeverAssistStyleButton then ForeverAssistStyleButton(b) end
    registerSearch(parent, b, label, "button")
    return b
end

local unlockButton

optionsRefresh = function()
    for _, fn in ipairs(refreshers) do fn() end
    if unlockButton then unlockButton:SetText(unlocked and "Lock reminder position" or "Unlock & move reminder") end
end

local function CreateOptions()
    local function label(parent,value,x,y,width,font)
        local t=parent:CreateFontString(nil,"OVERLAY",font or "TrailboundSmall");t:SetPoint("TOPLEFT",x,y);t:SetWidth(width or 460);t:SetJustifyH("LEFT");t:SetText(value)
        if not font and type(value)=="string" and #value>25 then registerSearch(parent,t,value,"note") end
        return t
    end
    local function tint(parent,x,y,width,height,r,g,b,a)
        local t=parent:CreateTexture(nil,"BACKGROUND");t:SetPoint("TOPLEFT",x,y);t:SetSize(width,height);t:SetColorTexture(r,g,b,a or 1);return t
    end
    opt=CreateFrame("Frame","ForeverAssistOptions",UIParent,"BackdropTemplate")
    opt:SetSize(860,710);opt:SetPoint("CENTER");opt:SetFrameStrata("FULLSCREEN_DIALOG");opt:SetToplevel(true);opt:SetClampedToScreen(true);opt:SetMovable(true);opt:EnableMouse(true);opt:RegisterForDrag("LeftButton");opt:SetScript("OnDragStart",opt.StartMoving);opt:SetScript("OnDragStop",opt.StopMovingOrSizing)
    opt:SetBackdrop({bgFile="Interface/DialogFrame/UI-DialogBox-Background",edgeFile="Interface/DialogFrame/UI-DialogBox-Border",tile=true,tileSize=32,edgeSize=24,insets={left=6,right=6,top=6,bottom=6}});opt:SetBackdropColor(.22,.17,.12,1);opt:SetBackdropBorderColor(.6,.48,.31,1)
    tint(opt,8,-8,844,56,.10,.065,.035);tint(opt,8,-65,186,617,.075,.05,.03);tint(opt,194,-65,1,617,.42,.30,.15)
    local brand=opt:CreateTexture(nil,"ARTWORK");brand:SetSize(44,44);brand:SetPoint("TOPLEFT",18,-10)
    brand:SetTexture("Interface/AddOns/Trailbound/Media/TrailboundMark");opt.brandIcon=brand
    local wordmark=label(opt,"Trailbound",74,-14,380,"TrailboundTitle");wordmark:SetFont('Fonts/FRIZQT__.TTF',24,'');wordmark:SetTextColor(.94,.80,.48)
    label(opt,"Quality-of-life tools    •    Made by Jemai    •    v"..ForeverAssistPlay.Version,75,-43,545)
    local footer=label(opt,"/tb   •   Changes save as you go   •   Drag the header to move",22,0,800);footer:ClearAllPoints();footer:SetPoint("BOTTOMLEFT",22,16);opt.footer=footer
    local close=CreateFrame("Button",nil,opt,"UIPanelCloseButton");close:SetPoint("TOPRIGHT",-5,-5);tinsert(UISpecialFrames,"ForeverAssistOptions")
    local edit=Button(opt,'Edit mode',660,-19,function()ForeverAssistLayout.Set(true)end);edit:SetSize(145,28);opt.editModeButton=edit
    local sections,nav={},{};local selected='general'
    local activeEditor
    local editorScroll=CreateFrame("ScrollFrame",nil,opt,"UIPanelScrollFrameTemplate")
    editorScroll:SetPoint("TOPLEFT",opt,"TOPLEFT",210,-74);editorScroll:SetPoint("BOTTOMRIGHT",opt,"BOTTOMRIGHT",-35,42);editorScroll:Hide();opt.editorScroll=editorScroll
    -- Keep one permanent scroll child. Swapping editor frames through
    -- SetScrollChild can detach the previous frame from the options hierarchy.
    local editorContent=CreateFrame('Frame',nil,editorScroll);editorContent:SetSize(610,550);editorScroll:SetScrollChild(editorContent);opt.editorContent=editorContent
    local editors={}
    function ForeverAssistShowEditor(editor)
        if not opt:IsShown() then opt:Show() end
        activeEditor=nil
        for other in pairs(editors)do if other~=editor then other:Hide()end end
        for _,page in pairs(sections) do page:Hide() end
        if not editors[editor] then
            editors[editor]=true;if editor.SetBackdrop then editor:SetBackdrop(nil) end;editor:SetMovable(false);editor:SetClampedToScreen(false)
            editor:SetScript("OnDragStart",nil);editor:SetScript("OnDragStop",nil)
            for _,child in ipairs({editor:GetChildren()}) do
                local value=child.GetText and child:GetText()
                if type(value)=="string" and (value:match("^Back") or value=="X") then child:Hide() end
                -- Template close buttons have no text; own editor constructors mark them.
                if child.faEditorClose then child:Hide() end
            end
            editor:HookScript("OnHide",function(self)
                if activeEditor==self then activeEditor=nil;editorScroll:Hide();for name,page in pairs(sections) do page:SetShown(name==selected) end end
            end)
            editor:HookScript('OnShow',function(self)
                if not opt:IsShown()or activeEditor~=self then self:Hide()end
            end)
        end
        activeEditor=editor
        editor:SetParent(editorContent);editor:ClearAllPoints();editor:SetPoint("TOPLEFT",editorContent,"TOPLEFT",0,0)
        editorContent:SetSize(math.max(1,editor:GetWidth()),math.max(1,editor:GetHeight()))
        if editorScroll.SetVerticalScroll then editorScroll:SetVerticalScroll(0) end
        editorScroll:Show();editor:Show()
    end
    opt:SetScript("OnHide",function()
        activeEditor=nil
        for editor in pairs(editors)do editor:Hide()end
        editorScroll:Hide()
    end)
    local function section(key,name,title,description)
        local f=CreateFrame("Frame",name,opt);f:SetSize(500,465);f:SetPoint("TOPLEFT",216,-83);f:Hide();sections[key]=f
        f.journalTitle=title;label(f,title,0,0,490,"TrailboundTitle");label(f,description,0,-29,490);return f
    end
    local function heading(f,title,y)
        label(f,title,0,y,490,"TrailboundHeading");tint(f,0,y-23,490,1,.38,.27,.14)
    end
    local function applyPlay() ForeverAssistPlay.ApplySettings() end
    local general=section('general','ForeverAssistGeneralOptions','Quests & class training','Quest interactions, NPC shortcuts, and your class spell catalogue.')
    heading(general,'Interactions',-70)
    Check(general,"gossipVendor","Auto-open vendor window (not at innkeepers)",0,-99)
    Check(general,"gossipTrainer","Auto-open trainer window",0,-132)
    Check(general,"gossipBank","Auto-open bank window",0,-165)
    Check(general,"gossipTaxi","Auto-open flight master map",0,-198)
    Check(general,"acceptQuests","Auto-accept quests",0,-231)
    Check(general,"turnInQuests","Auto turn-in without reward choice",0,-264)
    Check(general,"sparkle","Highlight quest objects",0,-297,function() ApplySparkle(true) end)
    label(general,'When auto-open is on for vendors, trainers, banks or flight masters, hold Shift while talking to an NPC to override it and get the normal gossip window. Shift also bypasses automatic quest accepting and turn-ins.',2,-336,470)
    heading(general,'Training catalogues',-390)
    Check(general,"book","Show class spells in spellbook",0,-419,SetBookShown)
    local junk=section('inventory','ForeverAssistJunkOptions','Bags, banks & vendors','Account inventory, bag movement, looting, and automatic selling.')
    heading(junk,'Vendor junk',-70)
    Check(junk,"sellJunk","Auto-sell gray items",0,-99,function() if not DB.sellJunk then ForeverAssistExtras.CancelAutomaticSale() end end)
    Check(junk,"junkReport","Print sale summary",0,-132)
    Check(junk,"autoRepair","Automatically repair gear at vendors",0,-165)
    Check(junk,"autoRepairGuild","Use guild funds for repairs when allowed",0,-198)
    Button(junk,"Open junk manager",0,-246,function() opt:Hide();ForeverAssistExtras.ToggleJunk() end)
    Button(junk,"Assign junk keybind",220,-246,function() ForeverAssistPlay.JunkBindingOptions() end)
    label(junk,'Hold Shift when opening a vendor to skip automatic selling and repairs.',2,-282,470)
    heading(junk,'Account inventory & movement',-326)
    Check(junk,"accountBags","Account bags, saved banks, gold & item counts",0,-355,function() ForeverAssistSystems.HookWindows() end)
    Check(junk,"moveBags","Drag bag headers to move",0,-388,applyPlay)
    Check(junk,"combinedReagents","Show the reagent bag in a drawer under the combined backpack",0,-421,applyPlay)
    Button(junk,"Browse account bags",0,-464,function() opt:Hide();ForeverAssistSystems.ToggleInventory() end)
    Button(junk,"Reset bag positions",220,-464,function() ForeverAssistPlay.ResetBags() end)
    Check(junk,"fastLoot","Faster auto looting",0,-506,applyPlay)
    local recovery=section('recovery','ForeverAssistRecoveryOptions','Combat & recovery','Combat errors, mana, food, drink, and camp timers.')
    heading(recovery,'Combat',-70)
    Check(recovery,"quietErrors","Hide and mute common combat errors",0,-99,applyPlay)
    Check(recovery,"fsr","Enable five-second mana-rule bar",0,-165)
    Slider(recovery,"fsrScale","Mana bar height",6,-216,.5,2,.1,AnchorFSR)
    heading(recovery,'Recovery',-244)
    Check(recovery,"nutritionTimers","Food, drink, bandage & Cannibalize timers",0,-273,applyPlay)
    Check(recovery,"campNotices","Camp notices, Sit button and welcome timer",0,-306,applyPlay)
    Check(recovery,"wellFedReminder","Remind me when Well Fed has under 2 minutes left",0,-339,applyPlay)
    Button(recovery,"Move recovery timer",0,-381,function() ForeverAssistPlay.Options("nutrition") end)
    label(recovery,"Food and drink show their remaining time in the middle of the screen. Well Fed gives a ready notice and a countdown in its last two minutes. Bandaging and Cannibalize follow their channels.",2,-427,460)
    local progress=section('progress','ForeverAssistProgressOptions','Experience & travel','Your experience bar, recorded level times, and flight-path timer.')
    heading(progress,'Experience bar',-70)
    Check(progress,'xpDetails','Show custom experience bar',0,-103,function()ForeverAssistPlay.UpdateXP()end)
    Check(progress,'xpLocked','Lock experience bar position',0,-136)
    heading(progress,'Level times',-193)
    Check(progress,'levelTimes','Show recorded level times',0,-226,function()ForeverAssistLevels.Apply()end)
    Slider(progress,'levelTimesBackgroundOpacity','Level-times background opacity',6,-298,0,1,.05,function()ForeverAssistLevels.Apply()end)
    label(progress,'0 = transparent background; 1 = opaque. Text stays fully visible. Drag the window to move it, or use Edit mode.',2,-329,470)
    heading(progress,'Flight paths',-389)
    Check(progress,'flightTimer','Show flight-path timer',0,-422)
    label(progress,'The first trip records its duration; later trips show a countdown.',2,-466,470)
    local professions=section('professions','ForeverAssistProfessionOptions','Professions & prices','Profession catalogue, recipe profit, and auction-price sources.')
    heading(professions,'Profession window',-70)
    Check(professions,'professionBook','Show profession catalogue',0,-103,function()ForeverAssistSystems.ProfessionOptionChanged()end)
    Check(professions,'craftProfit','Show crafting profit and recipe-list estimates',0,-136,function()ForeverAssistEconomy.Refresh()end)
    Button(professions,'Prices & profit settings',0,-194,ForeverAssistEconomy.Options)
    label(professions,'Choose Auctionator, TSM, or remembered auction prices. Configure fees and price age in Prices & profit settings.',2,-237,470)
    heading(professions,'Gathering',-317)
    Button(professions,'Herb & ore display',0,-353,ForeverAssistGathering.Options)
    label(professions,'Round minimap icons, skill warnings, and world sparkles for gathering nodes.',2,-396,470)
    local display=section('display','ForeverAssistDisplayOptions','Minimap, sound & camera','Map shape, addon launchers, audio output, and camera zoom.')
    heading(display,'Minimap',-70)
    Check(display,"minimapMenu","Reveal addon icons on minimap right-click",0,-99,applyPlay)
    Check(display,"squareMinimap","Use a square minimap",0,-132,applyPlay)
    local gathering=Button(display,'Gathering display',220,-132,ForeverAssistGathering.Options);gathering:SetSize(240,24)
    Check(display,"compactMinimap","Close the gap under the minimap header, mail icon on the map",0,-165,applyPlay)
    heading(display,'Audio',-199)
    Check(display,"audioFollowSystem","Follow Windows audio output",0,-232,function() ForeverAssistAudio.ApplySettings() end)
    Button(display,"Refresh audio",300,-232,function() ForeverAssistAudio.Refresh() end)
    label(display,'Audio follows System Default and briefly restarts sound when your output device changes.',2,-281,470)
    heading(display,'Camera',-354)
    label(display,'Extended zoom is applied on login. Use the mouse wheel to zoom out. To set another limit, use /tb camera NUMBER (0–100).',2,-397,470)
    local buffOpt=CreateFrame("Frame","ForeverAssistBuffOptions",UIParent,"BackdropTemplate")
    buffOpt:SetSize(410,715);buffOpt:SetPoint("CENTER");buffOpt:SetFrameStrata("DIALOG");buffOpt:SetClampedToScreen(true)
    buffOpt:SetBackdrop({bgFile="Interface/Tooltips/UI-Tooltip-Background",edgeFile="Interface/Tooltips/UI-Tooltip-Border",tile=true,tileSize=16,edgeSize=16,insets={left=4,right=4,top=4,bottom=4}});buffOpt:SetBackdropColor(.04,.04,.07,.96)
    buffOpt:SetMovable(true);buffOpt:EnableMouse(true);buffOpt:RegisterForDrag("LeftButton");buffOpt:SetScript("OnDragStart",buffOpt.StartMoving);buffOpt:SetScript("OnDragStop",buffOpt.StopMovingOrSizing)
    local closeBuff=CreateFrame("Button",nil,buffOpt,"UIPanelCloseButton");closeBuff:SetPoint("TOPRIGHT",-2,-2);closeBuff.faEditorClose=true
    tinsert(UISpecialFrames,"ForeverAssistBuffOptions")
    Header(buffOpt, "Buff reminders", 20, -42)
    Check(buffOpt, "buffs", "Enable buff reminders", 20, -58, UpdateReminder)
    Check(buffOpt, "buffsHideCombat", "Hide in combat", 20, -82, UpdateReminder)
    Check(buffOpt, "buffsHideMounted", "Hide while mounted / on taxi", 20, -106, UpdateReminder)
    Check(buffOpt,"petReminder","Missing hunter / warlock pet",20,-130,UpdateReminder)
    Check(buffOpt,"sleepingBagReminder","Cozy Sleeping Bag reminder",20,-154,UpdateReminder)
    Check(buffOpt,"manaGemReminder","Mage: conjure a mana gem when you have none",20,-178,UpdateReminder)
    Check(buffOpt,"wellFedLeveling","Missing Well Fed while leveling (below 60)",20,-202,UpdateReminder)
    Check(buffOpt,"poisonReminder","Rogue: apply a poison from your bags when none is on",20,-226,UpdateReminder)
    Check(buffOpt,"ammoReminder","Hunter: low on ammo (fewer than 200)",20,-250,UpdateReminder)
    Check(buffOpt,"craftCooldownReminder","Capital city: Mooncloth / Arcanite / Salt Shaker ready",20,-274,UpdateReminder)
    Slider(buffOpt, "buffSize", "Icon size", 26, -300, 24, 96, 2, UpdateReminder)
    Slider(buffOpt, "buffTextSize", "Text size", 26, -344, 8, 12, 1, UpdateReminder)
    Slider(buffOpt, "buffX", "Position X", 26, -388, -1000, 1000, 5, AnchorReminder)
    Slider(buffOpt, "buffY", "Position Y", 26, -432, -600, 600, 5, AnchorReminder)
    unlockButton = Button(buffOpt, "Unlock & move reminder", 26, -470, function() SetUnlocked(not unlocked) end)
    Button(buffOpt, "Reset position & size", 26, -500, function()
        DB.buffX, DB.buffY, DB.buffSize, DB.buffTextSize =
            defaults.buffX, defaults.buffY, defaults.buffSize, defaults.buffTextSize
        AnchorReminder()
        UpdateReminder()
        optionsRefresh()
    end)

    Check(buffOpt,"gathering","Gathering tracking reminders",20,-536,UpdateReminder)
    local note=buffOpt:CreateFontString(nil,"OVERLAY","TrailboundSmall");note:SetPoint("TOPLEFT",22,-579);note:SetWidth(350);note:SetJustifyH("LEFT");note:SetText("Hidden in capital cities. Click buff / tracking icons to cast on yourself. Combat keeps the last safe set until combat ends. Hover for full names. Pet reminders respect petless talents. Sleeping-bag reminders require the item ready to use outdoors. Paladin blessings are automatic.")
    buffOpt:SetScript("OnShow",function() optionsRefresh() end)
    buffOpt:SetScript("OnHide",function() if unlocked then SetUnlocked(false) end end)
    local backBuff=Button(buffOpt,"Back to settings",22,-554,function() buffOpt:Hide();opt:Show() end)
    backBuff:ClearAllPoints();backBuff:SetPoint("BOTTOMLEFT",22,12)
    buffOpt:Hide()

    local fishing=section('fishing','ForeverAssistFishingOptions','Fishing','Cast and reel in with the space bar while a fishing pole is equipped.')
    Check(fishing,"fishSpace","Fish with the space bar",0,-70,function() ForeverAssistFishing.Apply() end)
    Check(fishing,"fishLure","Apply a lure from my bags first (when the pole has none)",0,-103,function() ForeverAssistFishing.Update() end)
    Check(fishing,"fishSounds","Louder fishing sounds while a pole is equipped",0,-136,function() ForeverAssistFishing.Update() end)
    label(fishing,'Only active while a fishing pole is equipped; with any other weapon, Space works as normal. Press Space to cast. With the line out, press Space again to reel in and loot the fish, then Space casts again. If a lure is needed and you carry one, the first press applies it and the next press casts. Turning this on also enables "interact with target" in the game options so Space can reach the bobber. Louder fishing sounds raise effects volume to full and lower music, ambience and dialogue while a pole is equipped, then put your volumes back when it is not.',2,-175,470)
    local pvp=section('pvp','ForeverAssistPvPOptions','PvP & character','Battleground and arena helpers, plus gear details on the character window.')
    heading(pvp,'Arenas & battlegrounds',-70)
    Check(pvp,"pvpTabPlayers","Tab targets enemy players only in arenas and battlegrounds",0,-99,function() ForeverAssistPvP.Update() end)
    Check(pvp,"bgRelease","Automatically release spirit when I die in a battleground",0,-132)
    label(pvp,'Tab switches automatically by zone: enemy players only inside arenas and battlegrounds (no critters, pets or NPCs); dungeons, raids and the open world keep normal Tab. It uses your own Tab key. Hold Shift while dying to skip the automatic release, and it never releases if you can self-resurrect (Soulstone, Reincarnation).',2,-170,470)
    heading(pvp,'Character window (C)',-262)
    Check(pvp,"charItemLevel","Show item levels on equipped items and your average item level",0,-291,function() ForeverAssistCharacter.Update() end)
    Check(pvp,"charEnchants","Show enchants on equipped items and flag missing ones",0,-324,function() ForeverAssistCharacter.Update() end)
    Check(pvp,"levelPath","Suggested leveling path beside the talent window (N) below max level",0,-357,function() ForeverAssistPaths.Refresh() end)
    Check(pvp,"charFlyout","Hover an equipped item to pick a replacement from your bags",0,-390)
    do
        local dirs={'auto','right','left','up','down'}
        local names={auto='Automatic',right='Right',left='Left',up='Up',down='Down'}
        local dirButton=CreateFrame('Button',nil,pvp,'UIPanelButtonTemplate');dirButton:SetPoint('TOPLEFT',0,-423);dirButton:SetSize(240,24)
        local function dirText() dirButton:SetText('Pinned pop-up opens: '..(names[DB.flyoutDir or 'auto'] or 'Automatic')) end
        dirButton:SetScript('OnClick',function() local cur=1;for i,d in ipairs(dirs) do if d==(DB.flyoutDir or 'auto') then cur=i end end;DB.flyoutDir=dirs[cur%#dirs+1];dirText() end)
        refreshers[#refreshers+1]=dirText
        Slider(pvp,"pinSize","Pinned window size",262,-423,32,96,2,function() ForeverAssistCharacter.ApplyPinSize() end)
    end
    label(pvp,'Item levels appear on each item, your equipped average item level sits under your level, and enchants are listed beside each item. Items that can be enchanted (including necks) but are not show a red "No enchant" at maximum level. Hover an equipped item to see matching items from your bags and click one to equip it (queued during combat; the first entry unequips). Alt+right-click an equipped slot to pin it as its own small window: drag it, and windows snap together. Right-click a pinned window to set its own size and pop-up side (the settings above are the defaults for pinned windows; the character window itself always opens its pop-up toward the middle); Alt+right-click it to close.',2,-458,470)
    local searchPage=CreateFrame("Frame","ForeverAssistSearchResults",opt);searchPage:SetSize(500,465);searchPage:SetPoint("TOPLEFT",216,-83);searchPage:Hide()
    sections['search']=searchPage;searchPage.journalTitle='Search results'
    label(searchPage,'Search results',0,0,490,"TrailboundTitle")
    local searchHint=label(searchPage,'',0,-29,490)
    local function select(key)
        if key~='search' then opt.lastSection=key end
        selected=key;opt.selectedCategory=key
        footer:SetText('Trailbound / '..sections[key].journalTitle..'     •     Changes save as you go')
        for name,page in pairs(sections) do page:SetShown(name==key) end
        for _,entry in ipairs(nav) do
            local active=entry.key==key
            entry.bg:SetColorTexture(active and .24 or .075,active and .16 or .05,active and .07 or .03,1)
            entry.mark:SetShown(active)
        end
        optionsRefresh()
    end
    local function navigation(key,title,y,action,keywords)
        local b=CreateFrame("Button",nil,opt);b:SetSize(174,34);b:SetPoint("TOPLEFT",10,y);b.navLabel=title;b.key=key
        b.bg=tint(b,0,0,174,34,.075,.05,.03);b.mark=tint(b,0,0,3,34,.85,.64,.26);b.mark:Hide()
        b.originalY=y;b.searchText=(title..' '..(keywords or '')):lower()
        searchIndex[#searchIndex+1]={nav=b,text=title,keywords=keywords or '',kind='section'}
        label(b,title,20,-10,148)
        b:SetScript("OnClick",function()
            if action then action();footer:SetText('Trailbound / '..title..'     •     Changes save as you go')
                for _,entry in ipairs(nav)do entry.mark:SetShown(entry==b);entry.bg:SetColorTexture(entry==b and .24 or .075,entry==b and .16 or .05,entry==b and .07 or .03,1)end
            else if activeEditor then activeEditor:Hide() end;select(key) end
        end)
        b:SetScript("OnEnter",function(self) if self.key~=selected then self.bg:SetColorTexture(.18,.12,.06,1) end end)
        b:SetScript("OnLeave",function(self) if self.key~=selected then self.bg:SetColorTexture(.075,.05,.03,1) end end)
        nav[#nav+1]=b
    end
    local function groupHeading(title,y)
        tint(opt,14,y+7,164,1,.38,.27,.14)
        local t=label(opt,title,18,y,164,"TrailboundHeading")
        t:SetFont(STANDARD_TEXT_FONT,10,"");t:SetTextColor(.73,.58,.34)
        if t.EnableMouse then t:EnableMouse(false) end
        return t
    end
    local finder=CreateFrame('EditBox',nil,opt,'InputBoxTemplate');finder:SetSize(154,24);finder:SetPoint('TOPLEFT',24,-82);finder:SetAutoFocus(false);opt.finder=finder
    label(opt,'Find a setting',24,-112,155)
    opt.preferencesHeading=groupHeading('SETTINGS',-146)
    navigation('general','Quests & training',-166,nil,'quest spellbook auto accept turn in highlight')
    navigation('inventory','Bags & vendors',-200,nil,'bank gold inventory junk loot')
    navigation('recovery','Combat & recovery',-234,nil,'food drink mana errors stance camp')
    navigation('progress','Experience & travel',-268,nil,'xp levels played flight leveling')
    navigation('professions','Professions & prices',-302,nil,'crafting profit auction ah materials tsm auctionator herbs ore gathering nodes sparkle')
    navigation('display','Minimap & sound',-336,nil,'display camera audio map launchers')
    navigation('fishing','Fishing',-370,nil,'fish lure bobber space bar pole cast')
    navigation('pvp','PvP & character',-404,nil,'pvp battleground arena tab target enemy players release spirit character item level ilvl enchant gear')
    opt.editorsHeading=groupHeading('DISPLAYS & CONTROLS',-447)
    navigation(nil,'Buff & pet reminders',-468,function() ForeverAssistShowEditor(buffOpt) end,'sleeping bag tracking thorns')
    navigation(nil,'External buff notices',-501,ForeverAssistExternals.Options,'power infusion')
    navigation(nil,'Swing timer',-534,function() ForeverAssistPlay.Options('swing') end,'weapon appearance')
    navigation(nil,'Action rings & keys',-567,ForeverAssistPlay.RingEditor,'keybind macro')
    navigation(nil,'Chat appearance',-600,ForeverAssistChat.Options,'url copy icons channel font')
    navigation(nil,'Settings profiles',-633,ForeverAssistExtras.ToggleProfiles,'account character')
    local noResults=label(opt,'No matching section.',22,-180,160);noResults:Hide();opt.noResults=noResults
    -- Search: words, synonyms and small typos across every setting, note and section.
    local SYN_GROUPS={
     {'sound','audio','volume','music','noise','sfx'},{'gold','money','coin','coins','silver','copper','cash'},{'sell','vendor','merchant','junk','trash','gray','grey'},
     {'bank','vault','deposit'},{'bag','bags','inventory','backpack','reagent','reagents'},{'mail','mailbox','post','letter','letters'},{'quest','quests','questing'},
     {'train','trainer','training','learn'},{'flight','fly','taxi','flightmaster','gryphon','windrider'},{'xp','exp','experience','level','levels','played'},
     {'chat','message','messages','text','whisper'},{'map','minimap','worldmap','zone','coordinates'},{'minimap','square','round'},{'fish','fishing','bobber','lure','pole','cast'},
     {'auto','automatic','automatically'},{'repair','durability','armor','broken'},{'reminder','reminders','buff','buffs','aura','pet'},{'tooltip','tooltips','hover'},
     {'key','keys','keybind','binding','hotkey','shortcut'},{'move','drag','unlock','position','lock','edit','layout'},{'swing','weapon','attack','melee','timer'},
     {'food','drink','eat','well','fed','mana','regen'},{'profession','professions','crafting','recipe','recipes','skill'},{'herb','herbs','ore','mining','gathering','nodes','herbalism'},
     {'ammo','arrows','bullets','hunter'},{'poison','poisons','rogue'},{'camp','campfire','tent'},{'loot','looting','autoloot'},{'size','scale','bigger','smaller'},
     {'show','display','hide','visible','toggle'},{'price','prices','auction','ah','market'},{'gossip','npc','talk','dialog','interact'},
    }
    local syn={}
    for _,group in ipairs(SYN_GROUPS) do for _,w in ipairs(group) do syn[w]=syn[w] or {};for _,o in ipairs(group) do if o~=w then syn[w][#syn[w]+1]=o end end end end
    local function words(s) local list={};for w in (s or ''):lower():gsub('[^%w]+',' '):gmatch('%S+') do list[#list+1]=w end;return list end
    local function within(a,b,limit)
        if math.abs(#a-#b)>limit then return false end
        local prev={};for j=0,#b do prev[j]=j end
        for i=1,#a do
            local cur={[0]=i};local best=i
            for j=1,#b do
                local cost=(a:byte(i)==b:byte(j)) and 0 or 1
                local v=math.min(prev[j]+1,cur[j-1]+1,prev[j-1]+cost);cur[j]=v;if v<best then best=v end
            end
            if best>limit then return false end
            prev=cur
        end
        return prev[#b]<=limit
    end
    local function wordScore(token,word)
        if word==token then return 4 end
        if word:sub(1,#token)==token then return 3 end
        if #token>=3 and word:find(token,1,true) then return 2 end
        if #token>=4 and within(token,word,#token>=8 and 2 or 1) then return 1 end
        return 0
    end
    local function sectionTitleOf(entry)
        if entry.kind=='section' then return nil end
        for _,page in pairs(sections) do if page==entry.parent then return page.journalTitle end end
        if entry.parent==buffOpt then return 'Buff & pet reminders' end
    end
    local function scoreEntry(entry,tokens)
        if not entry.main then
            entry.main=words(entry.text)
            entry.extra=words((sectionTitleOf(entry) or '')..' '..(entry.keywords or ''))
        end
        local total,matched=0,0
        for _,token in ipairs(tokens) do
            local best=0
            local terms={{token,1}}
            for _,s in ipairs(syn[token] or {}) do terms[#terms+1]={s,.7} end
            for _,term in ipairs(terms) do
                for _,w in ipairs(entry.main) do local v=wordScore(term[1],w)*term[2];if v>best then best=v end end
                for _,w in ipairs(entry.extra) do local v=wordScore(term[1],w)*term[2]*.6;if v>best then best=v end end
            end
            if best>0 then matched=matched+1;total=total+best end
        end
        return total,matched
    end
    local function search(query)
        local tokens=words(query);if #tokens==0 then return {} end
        local full,partial={}, {}
        for _,entry in ipairs(searchIndex) do
            if entry.kind=='section' or sectionTitleOf(entry) then
                local score,matched=scoreEntry(entry,tokens)
                if matched>0 then
                    local item={entry=entry,score=score+(entry.kind=='setting' and .5 or 0)+(entry.kind=='section' and .3 or 0)}
                    if matched==#tokens then full[#full+1]=item else partial[#partial+1]=item end
                end
            end
        end
        local list=#full>0 and full or partial
        table.sort(list,function(a,b) if a.score~=b.score then return a.score>b.score end return a.entry.text<b.entry.text end)
        return list,#full==0 and #partial>0
    end
    local function highlight(entry)
        local w=entry.widget;if not w then return end
        local parent=w:GetParent() or opt
        local hl=parent.tbSearchGlow
        if not hl then hl=parent:CreateTexture(nil,'OVERLAY');parent.tbSearchGlow=hl end
        hl:ClearAllPoints();hl:SetColorTexture(1,.82,.3,.32)
        if entry.kind=='setting' and w:GetObjectType()=='CheckButton' then hl:SetPoint('TOPLEFT',w,'TOPLEFT',-4,2);hl:SetSize(430,30)
        elseif w.GetObjectType and w:GetObjectType()=='FontString' then hl:SetPoint('TOPLEFT',w,'TOPLEFT',-4,3);hl:SetPoint('BOTTOMRIGHT',w,'BOTTOMRIGHT',4,-3)
        else hl:SetPoint('TOPLEFT',w,'TOPLEFT',-6,6);hl:SetPoint('BOTTOMRIGHT',w,'BOTTOMRIGHT',6,-6) end
        hl:Show()
        local token=(parent.tbSearchToken or 0)+1;parent.tbSearchToken=token
        C_Timer.After(2.6,function() if parent.tbSearchToken==token then hl:Hide() end end)
    end
    local suppress=false
    local function jump(entry)
        suppress=true;finder:SetText('');finder:ClearFocus();suppress=false
        if entry.kind=='section' then
            local click=entry.nav:GetScript('OnClick');if click then click(entry.nav) end
            return
        end
        local key
        for k,page in pairs(sections) do if page==entry.parent then key=k end end
        if key then select(key)
        elseif entry.parent==buffOpt then ForeverAssistShowEditor(buffOpt) end
        C_Timer.After(.05,function() highlight(entry) end)
    end
    local resultRows={}
    for i=1,12 do
        local r=CreateFrame('Button',nil,searchPage);r:SetSize(490,34);r:SetPoint('TOPLEFT',0,-62-(i-1)*36)
        r.bg=r:CreateTexture(nil,'BACKGROUND');r.bg:SetAllPoints();r.bg:SetColorTexture(.075,.05,.03,1)
        r.title=r:CreateFontString(nil,'OVERLAY','TrailboundText');r.title:SetPoint('TOPLEFT',10,-4);r.title:SetWidth(470);r.title:SetJustifyH('LEFT')
        r.where=r:CreateFontString(nil,'OVERLAY','TrailboundSmall');r.where:SetPoint('TOPLEFT',10,-19);r.where:SetWidth(470);r.where:SetJustifyH('LEFT');r.where:SetTextColor(.73,.58,.34)
        r:SetScript('OnEnter',function(self) self.bg:SetColorTexture(.2,.13,.06,1) end)
        r:SetScript('OnLeave',function(self) self.bg:SetColorTexture(.075,.05,.03,1) end)
        r:SetScript('OnClick',function(self) if self.entry then jump(self.entry) end end)
        r:Hide();resultRows[i]=r
    end
    finder:SetScript('OnTextChanged',function(self)
        if suppress then return end
        local query=(self:GetText()or ''):match('^%s*(.-)%s*$')
        if query=='' then
            if selected=='search' then select(opt.lastSection or 'general') end
            return
        end
        local results,partial=search(query)
        for i,row in ipairs(resultRows) do
            local item=results[i]
            if item then
                local e=item.entry;row.entry=e
                row.title:SetText(e.kind=='section' and (e.text..'  (section)') or e.text)
                row.where:SetText(e.kind=='section' and 'Open this page' or ('in '..(sectionTitleOf(e) or '')))
                row:Show()
            else row.entry=nil;row:Hide() end
        end
        searchHint:SetText(#results==0 and 'Nothing matched. Try other words, for example: sound, gold, bank, chat, minimap, fishing, repair.' or (partial and 'No exact match for all words; closest matches:' or ('Matches for "'..query..'" - click one to jump to it.')))
        select('search')
    end)
    finder:SetScript('OnEscapePressed',function(self)self:SetText('');self:ClearFocus()end)
    opt:SetScript("OnShow",function()
        ForeverAssistPlay.CloseOptions();buffOpt:Hide()
        if ForeverAssistImportantBuffOptions then ForeverAssistImportantBuffOptions:Hide() end
        if ForeverAssistBuffCatalogue then ForeverAssistBuffCatalogue:Hide() end
        select(selected)
    end)
    opt:Hide()
end

local function ToggleOptions()
    if not opt then return end
    opt:SetShown(not opt:IsShown())
end

local function RegisterBlizzardPanel()
    local panel = CreateFrame("Frame")
    panel.name = "Trailbound"
    local btn = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    btn:SetSize(200, 26)
    btn:SetPoint("TOPLEFT", 20, -20)
    btn:SetText("Open Trailbound settings")
    btn:SetScript("OnClick", function()
        if HideUIPanel and SettingsPanel and SettingsPanel:IsShown() then HideUIPanel(SettingsPanel) end
        if InterfaceOptionsFrame and InterfaceOptionsFrame:IsShown() then InterfaceOptionsFrame:Hide() end
        if opt then opt:Show() end
    end)
    if Settings and Settings.RegisterCanvasLayoutCategory then
        local cat = Settings.RegisterCanvasLayoutCategory(panel, panel.name)
        Settings.RegisterAddOnCategory(cat)
    elseif InterfaceOptions_AddCategory then
        InterfaceOptions_AddCategory(panel)
    end
end

-- Default settings are shared; named profiles remain explicit snapshots.
local function ApplyLoadedSettings(settings)
    DB = settings
    if not DB.sellJunk then ForeverAssistExtras.CancelAutomaticSale() end
    for k,v in pairs(defaults) do if DB[k] == nil then DB[k] = v end end
    AnchorFSR()
    AnchorReminder()
    UpdateReminder()
    SetBookShown()
    ForeverAssistSystems.HookWindows()
    if ForeverAssistPlay then ForeverAssistPlay.ApplySettings() end
    if ForeverAssistAudio then ForeverAssistAudio.ApplySettings() end
    if ForeverAssistGathering then ForeverAssistGathering.ApplySettings() end
    if ForeverAssistLevels then ForeverAssistLevels.Apply() end
    if optionsRefresh then optionsRefresh() end
end

--------------------------------------------------------------------
-- Events
--------------------------------------------------------------------
local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:SetScript("OnEvent", function(self, event, arg1, arg2, arg3)
    if event == "ADDON_LOADED" then
        if arg1 ~= "Trailbound" then
            if DB then CreateBook() end
            return
        end
        TrailboundPrepareMigration()
        ForeverAssistDB = ForeverAssistDB or {}
        characterDB = ForeverAssistDB
        ForeverAssistAccountDB = ForeverAssistAccountDB or {}
        local account = ForeverAssistAccountDB
        DB = ForeverAssistExtras.Initialize(account, characterDB, defaults)
        ForeverAssistExtras.Configure(function() return DB end, ApplyLoadedSettings)
        if DB.quests ~= nil then -- migrate from 1.0
            DB.acceptQuests, DB.turnInQuests = DB.quests, DB.quests
            DB.quests = nil
        end
        for k, v in pairs(defaults) do if DB[k] == nil then DB[k] = v end end
        characterDB.trainer = characterDB.trainer or {}
        ForeverAssistGoldDB = ForeverAssistGoldDB or {}
        ForeverAssistSystems.Initialize(account, characterDB, function() return DB end, ForeverAssistGoldDB)
        ForeverAssistGoldDB = account.goldLedger
        ForeverAssistPlay.Initialize(account, characterDB, function() return DB end)
        ForeverAssistBuffTracker.Suspend()
        ForeverAssistExternals.Initialize(function() return DB end)
        ForeverAssistLayout.Initialize(function() return DB end)
        ForeverAssistFlight.Initialize(account,characterDB,function()return DB end)
        ForeverAssistChat.Initialize(function()return DB end)
        ForeverAssistEconomy.Initialize(account,function()return DB end)
        ForeverAssistGathering.Initialize(characterDB,function()return DB end)
        ForeverAssistLevels.Initialize(characterDB,function()return DB end)
        ForeverAssistAudio.Initialize(function() return DB end)
        ForeverAssistWindows.Initialize(characterDB)
        for _, e in ipairs({ "PLAYER_LOGIN", "PLAYER_LOGOUT", "GOSSIP_SHOW", "QUEST_GREETING", "QUEST_DETAIL",
            "QUEST_PROGRESS", "QUEST_COMPLETE", "UNIT_SPELLCAST_SUCCEEDED", "TRAINER_SHOW",
            "UI_ERROR_MESSAGE", "QUEST_ACCEPTED", "QUEST_REMOVED", "QUEST_FINISHED", "GOSSIP_CLOSED", "TRAINER_UPDATE", "PLAYER_LEVEL_UP", "SPELLS_CHANGED", "LEARNED_SPELL_IN_TAB", "MERCHANT_SHOW",
            "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED", "UNIT_AURA", "UNIT_PET", "PLAYER_TALENT_UPDATE", "CHARACTER_POINTS_CHANGED", "ZONE_CHANGED_NEW_AREA" }) do
            pcall(self.RegisterEvent, self, e)
        end
    elseif event == "PLAYER_LOGIN" then
        CreateBook()
        AnchorFSR()
        CreateReminder()
        CreateOptions()
        RegisterBlizzardPanel()
        BuildBuffGroups()
        ForeverAssistExtras.DefaultLogin()
        ForeverAssistAudio.ApplySettings()
        ForeverAssistSystems.Camera("4",false)
    elseif event == "UNIT_AURA" or event == "UNIT_PET" then
        if arg1=="player" then UpdateReminder() end
    elseif event == "PLAYER_TALENT_UPDATE" or event == "CHARACTER_POINTS_CHANGED" or event == "ZONE_CHANGED_NEW_AREA" then UpdateReminder()
    elseif event == "PLAYER_LOGOUT" then ForeverAssistExtras.DefaultLogout()
    elseif event == "PLAYER_ENTERING_WORLD" then
        AnchorFSR()
        CreateBook()
        UpdateReminder()
    elseif event == "PLAYER_REGEN_ENABLED" then
        AnchorFSR()
        UpdateReminder()
    elseif event == "GOSSIP_SHOW" then
        HandleGossip()
    elseif event == "QUEST_GREETING" then
        HandleQuestGreeting()
    elseif event == "QUEST_DETAIL" then
        if DB.acceptQuests and not IsShiftKeyDown() then
            local id = GetQuestID and GetQuestID()
            if AutoAcceptAllowed(id) then
                lastAccept = { id = id, at = GetTime() }
                AcceptQuest()
            end
        end
    elseif event == "UI_ERROR_MESSAGE" then
        -- The client refused the quest we just tried to accept: stop trying until something changes.
        if lastAccept and GetTime() - lastAccept.at < 2 then
            if lastAccept.id then declinedQuests[lastAccept.id] = true end
            acceptPaused = true
            lastAccept = nil
        end
    elseif event == "QUEST_ACCEPTED" then
        local id = type(arg2) == "number" and arg2 or arg1
        if type(id) == "number" then declinedQuests[id] = nil end
        lastAccept = nil
    elseif event == "QUEST_REMOVED" then
        declinedQuests = {}   -- a slot was freed; allow another try
        acceptPaused = false
    elseif event == "QUEST_FINISHED" or event == "GOSSIP_CLOSED" then
        acceptPaused = false  -- the dialog closed; declined quests stay declined, others may retry
    elseif event == "QUEST_PROGRESS" then
        if DB.turnInQuests and not IsShiftKeyDown() and IsQuestCompletable() then CompleteQuest() end
    elseif event == "QUEST_COMPLETE" then
        HandleQuestComplete()
    elseif event == "MERCHANT_SHOW" then
        SellJunk()
    elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
        if arg1 == "player" then
            if DB.fsr and CostsMana(arg3) then StartFSR() end
            if type(arg3) == "number" and (not issecretvalue or not issecretvalue(arg3)) then
                local castName = SpellNameIcon(arg3)
                if castName then castSeen[castName] = GetTime() end
            end
        end
    elseif event == "TRAINER_SHOW" or event == "TRAINER_UPDATE" then
        if event == "TRAINER_SHOW" and SetTrainerServiceTypeFilter then
            pcall(SetTrainerServiceTypeFilter, "available", 1)
            pcall(SetTrainerServiceTypeFilter, "unavailable", 1)
            pcall(SetTrainerServiceTypeFilter, "used", 1)
        end
        ScanTrainer()
        if event == "TRAINER_SHOW" and ForeverAssistSystems.TrainerOpened then ForeverAssistSystems.TrainerOpened() end
        ForeverAssistSystems.RefreshProfessions()
        RefreshBook()
        RefreshCataloguesSoon()
    else -- level up / spells changed
        if event == "SPELLS_CHANGED" and DB then BuildBuffGroups() end
        RefreshBook()
        if event=='SPELLS_CHANGED'or event=='LEARNED_SPELL_IN_TAB'or event=='PLAYER_LEVEL_UP'then RefreshCataloguesSoon()end
    end
end)

-- reminder refresh ticker
local acc = 0
local ticker = CreateFrame("Frame")
local reminderFailures, reminderPausedUntil = 0, 0
ticker:SetScript("OnUpdate", function(_, elapsed)
    acc = acc + elapsed
    if acc >= 0.5 then
        acc = 0
        if DB and rem and GetTime() >= (reminderPausedUntil or 0) then
            -- A restricted-data error (battlegrounds) must never repeat twice a second.
            if pcall(UpdateReminder) then reminderFailures = 0
            else reminderFailures = (reminderFailures or 0) + 1
                if reminderFailures >= 3 then reminderFailures = 0; reminderPausedUntil = GetTime() + 30 end
            end
        end
    end
end)

--------------------------------------------------------------------
-- Slash commands: /tb and /trailbound
--------------------------------------------------------------------
local function Toggle(key, label, after)
    DB[key] = not DB[key]
    Print(label .. ": " .. (DB[key] and "|cff00ff00ON|r" or "|cffff0000OFF|r"))
    if after then after() end
    if optionsRefresh then optionsRefresh() end
end

SLASH_FOREVERASSIST1, SLASH_FOREVERASSIST2 = "/tb", "/trailbound"
SlashCmdList["FOREVERASSIST"] = function(msg)
    msg = (msg or ""):lower()
    if msg == "camera" or msg:match("^camera%s+") then
        local value = msg:match("^camera%s+(.-)%s*$") or "4"
        ForeverAssistSystems.Camera(value, true)
        return
    end
    if msg == "version" then Print("Version 1.9.50 | Gameplay "..tostring(ForeverAssistPlay.Version or "old/unversioned").." | Buff rules "..tostring(ForeverAssistBuffRulesVersion or "old/unversioned").." | Bags "..tostring(ForeverAssistSystems.Version or "old/unversioned"))
    elseif msg == "edit" then ForeverAssistLayout.Set(not ForeverAssistLayout.active)
    elseif msg == "gold" then ForeverAssistSystems.GoldReport()
    elseif msg == "audiodebug" then ForeverAssistAudio.Debug()
    elseif msg == "audio" then ForeverAssistAudio.Refresh()
    elseif msg == "xpdebug" then ForeverAssistPlay.XPDebug()
    elseif msg == "maildebug" then ForeverAssistPlay.MailDebug()
    elseif msg == "bank" then ForeverAssistBank.Toggle()
    elseif msg == 'rings' then ForeverAssistPlay.RingEditor()
    elseif msg == "" or msg == "options" or msg == "config" then ToggleOptions()
    elseif msg == "vendor" then Toggle("gossipVendor", "Auto vendor")
    elseif msg == "trainer" then Toggle("gossipTrainer", "Auto trainer")
    elseif msg == "taxi" then Toggle("gossipTaxi", "Auto flight master")
    elseif msg == "poisons" then ForeverAssistReminders.PoisonPicker()
    elseif msg:match("^talented") then
      local n=tonumber(msg:match("^talented%s+(%d+)"))
      if n then ForeverAssistPlay.Settings().talentedRanks=math.min(5,n);ForeverAssistPaths.Refresh() end
      print("Trailbound: Talented ranks used for the leveling path: "..tostring(ForeverAssistPlay.Settings().talentedRanks or "not set (0)")..". Set it with /tb talented 0-5.")
    elseif msg == "crafts" then ForeverAssistReminders.CraftDebug()
    elseif msg == "buffdebug" then
      local _,auras=PlayerBuffNames()
      for _,a in ipairs(auras or {}) do
        local id=a.spellId or a.spellID
        print("|cffd2b077Trailbound buff:|r "..tostring(a.name).." ("..tostring(id)..") conflict text: "..tostring(ConflictText({a})))
      end
    elseif msg == "pathdebug" then ForeverAssistPaths.Debug()
    elseif msg == "flyoutdebug" then ForeverAssistCharacter.FlyoutDebug()
    elseif msg == "multisend" then Toggle("multiSend", "Repeat right-click adds the next copy in trade and mail", function() end)
    elseif msg == "tsmdebug" then ForeverAssistTSM.Debug()
    elseif msg == "tsmhide" then Toggle("tsmHide", "Hide Blizzard windows while a TSM window is open", function() end)
    elseif msg == "path" then Toggle("levelPath", "Leveling path beside the talent window", function() ForeverAssistPaths.Refresh() end)
    elseif msg == "ilvl" then ForeverAssistCharacter.Debug()
    elseif msg == "names" then ForeverAssistNameDebug();ForeverAssistRealmDebug()
    elseif msg == "release" then Toggle("bgRelease", "Auto-release in battlegrounds")
    elseif msg == "pvptab" then Toggle("pvpTabPlayers", "Enemy-player Tab in PvP", function() ForeverAssistPvP.Update() end)
    elseif msg == "fish" then Toggle("fishSpace", "Space-bar fishing");ForeverAssistFishing.Apply()
    elseif msg == "quests" then
        Toggle("acceptQuests", "Auto-accept quests")
        DB.turnInQuests = DB.acceptQuests
    elseif msg == "sell" then Toggle("sellJunk", "Auto-sell junk", function()
        if not DB.sellJunk then ForeverAssistExtras.CancelAutomaticSale() end
    end)
    elseif msg == "fsr" then Toggle("fsr", "5-second bar")
    elseif msg == "buffs" then Toggle("buffs", "Buff reminders", UpdateReminder)
    elseif msg == "sparkle" then Toggle("sparkle", "Quest object highlight", function() ApplySparkle(true) end)
    elseif msg == "book" then Toggle("book", "Spellbook panel", SetBookShown)
    elseif msg == "profile" or msg == "profiles" then
        ForeverAssistExtras.ToggleProfiles()
    elseif msg == "sellcheck" then ForeverAssistExtras.SellDiagnostics()
    elseif msg == "junk" then ForeverAssistExtras.ToggleJunk()
    elseif msg == "nodes" then ForeverAssistGathering.Debug()
    elseif msg == "levels" then Toggle('levelTimes','Level-times window',function()ForeverAssistLevels.Apply()end)
    elseif msg == "bags" then ForeverAssistSystems.ToggleInventory()
    elseif msg == "professions" then ForeverAssistSystems.ToggleProfessions()
    elseif msg == "ammo" then ForeverAssistReminders.AmmoDebug()
    elseif msg == "debug" then
        for _, o in ipairs((C_GossipInfo and C_GossipInfo.GetOptions()) or {}) do
            Print(("option '%s' type=%s icon=%s"):format(tostring(o.name), tostring(o.type), tostring(o.icon)))
        end
    else
        Print("/tb (settings window) | vendor | trainer | quests | sell | fsr | buffs | sparkle | book | profiles | bags | professions | camera [max/number] | debug")
    end
end
-- Add a shortcut only when another addon or the client has not claimed it.
local function ShortCommand(command,key,callback)
    for name,value in pairs(_G)do if type(name)=='string' and name:match('^SLASH_') and type(value)=='string' and (not issecretvalue or not issecretvalue(value)) and value==command then return end end
    _G['SLASH_'..key..'1']=command;SlashCmdList[key]=callback
end
ShortCommand('/rl','FOREVERASSISTRELOAD',function()if C_UI and C_UI.Reload then C_UI.Reload()elseif ReloadUI then ReloadUI()end end)
ShortCommand('/tbo','TRAILBOUNDOPEN',ToggleOptions)
ShortCommand('/tbedit','TRAILBOUNDEDIT',function()ForeverAssistLayout.Set(not ForeverAssistLayout.active)end)
