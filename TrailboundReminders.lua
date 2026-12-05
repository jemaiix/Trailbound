-- Additional reminder rules. All aura fields come through the restricted-aura guard.
ForeverAssistReminders={Version='1.9.50'}
local R=ForeverAssistReminders
local function safe(v) return not issecretvalue or not issecretvalue(v) end
local abilityCache,selectedCache={},{}
local function known(id)
 if abilityCache[id]~=nil then return abilityCache[id] end
 for _,fn in pairs({C_SpellBook and C_SpellBook.IsSpellKnown,IsPlayerSpell,IsSpellKnown}) do
  if fn then local ok,v=pcall(fn,id);if ok and safe(v) and v==true then abilityCache[id]=true;return true end end
 end
 abilityCache[id]=false;return false
end
local nameCache={}
local function spellName(id)
 if nameCache[id] then return nameCache[id] end
 local fn=C_Spell and C_Spell.GetSpellInfo or GetSpellInfo
 if fn then local ok,v=pcall(fn,id);if ok and safe(v) then
  local name=type(v)=='table' and v.name or v
  if safe(name) and type(name)=='string' then nameCache[id]=name;return name end
 end end
end
local function scanSelected(ids)
 local names={}
 for _,id in ipairs(ids) do if known(id) then return true end;local name=spellName(id);if name then names[name]=true end end
 -- Classic talent spells are not always reported by the spellbook API.
 if GetNumTalentTabs and GetNumTalents and GetTalentInfo then
  local ok,tabs=pcall(GetNumTalentTabs)
  if ok and safe(tabs) and type(tabs)=='number' then
   for tab=1,tabs do
    local got,n=pcall(GetNumTalents,tab)
    if got and safe(n) and type(n)=='number' then for index=1,n do
     local valid,name,_,_,_,rank=pcall(GetTalentInfo,tab,index)
     if valid and safe(name) and safe(rank) and names[name] and type(rank)=='number' and rank>0 then return true end
    end end
   end
  end
 end
 return false
end
local function selected(ids)
 local key=ids[1]
 if selectedCache[key]==nil then selectedCache[key]=scanSelected(ids) end
 return selectedCache[key]
end
function R.Invalidate() abilityCache,selectedCache,nameCache={},{},{};R.bagCacheAt=nil end
local loneWolf={1310684,415370,409979,155228}
local sacrifice={18788,108503}
local pact={425464}
local sacrificeAuras={[18789]=true,[18790]=true,[18791]=true,[18792]=true,[35701]=true,[108503]=true,[196099]=true}
function R.PetReminder(auras)
 local _,class=UnitClass('player')
 if class~='HUNTER' and class~='WARLOCK' then return end
 if UnitExists then local ok,exists=pcall(UnitExists,'pet');if not ok or not safe(exists) or exists then return end end
 if UnitHasVehicleUI and UnitHasVehicleUI('player') then return end
 if class=='HUNTER' then
  -- Call Pet alone can be granted before a hunter has learned to tame a pet.
  if not known(883) or not known(1515) or selected(loneWolf) then return end
  for _,a in ipairs(auras or {}) do for _,id in ipairs(loneWolf) do if a.spellId==id then return end end end
  return {label='Call pet',shortLabel='Pet',icon=132161}
 end
 local canSummon=false
 for _,id in ipairs({688,697,712,691,30146}) do if known(id) then canSummon=true;break end end
 if not canSummon then return end
 -- Demonic Pact permits a new pet alongside sacrifice; otherwise respect petless builds.
 if not selected(pact) then
  if selected(sacrifice) then return end
  for _,a in ipairs(auras or {}) do if sacrificeAuras[a.spellId] then return end end
 end
 return {label='Summon demon',shortLabel='Pet',icon=136218}
end
 -- Mage mana gems: remind (and let the player click to conjure) the highest known rank when no gem is carried.
local gemRanks={{27101,22044},{10054,8008},{10053,8007},{3552,5513},{759,5514}}
local gemItems={22044,8008,8007,5513,5514}
local function carryingGem()
 local count=C_Item and C_Item.GetItemCount or GetItemCount
 if not count then return true end
 for _,id in ipairs(gemItems) do local ok,n=pcall(count,id,false);if ok and safe(n) and type(n)=='number' and n>0 then return true end end
 return false
end
function R.ManaGemReminder()
 local _,class=UnitClass('player');if class~='MAGE' then return end
 for _,pair in ipairs(gemRanks) do
  if known(pair[1]) then
   if carryingGem() then return end
   local name=spellName(pair[1]);if not name then return end
   local info=C_Spell and C_Spell.GetSpellInfo and C_Spell.GetSpellInfo(pair[1])
   local icon=type(info)=='table' and safe(info.iconID) and info.iconID or (C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(pair[2])) or 134400
   return {label=name,shortLabel='Mana gem',icon=icon,spell=name,clickText='Click to conjure'}
  end
 end
end
-- Leveling reminder: no Well Fed buff below level 60. Not shown at the level cap.
function R.WellFedReminder(auras)
 local level=UnitLevel and UnitLevel('player');if not level or not safe(level) or level>=60 then return end
 if IsResting and IsResting() then return end
 local name=spellName(19705)
 for _,a in ipairs(auras or {}) do if a.spellId==19705 or (name and a.name==name) then return end end
 local info=C_Spell and C_Spell.GetSpellInfo and C_Spell.GetSpellInfo(19705)
 local icon=type(info)=='table' and safe(info.iconID) and info.iconID or 133950
 return {label='No Well Fed buff',shortLabel='Well Fed',icon=icon}
end
 -- Rogue poisons: when a weapon has no poison on it and poisons are in the bags, offer one (click to apply).
local poisonOrder={'deadly poison','instant poison','wound poison','crippling poison','mind-numbing poison','anesthetic poison'}
local function weaponIn(slot)
 local id=GetInventoryItemID and GetInventoryItemID('player',slot)
 if not id or not safe(id) then return false end
 local instant=C_Item and C_Item.GetItemInfoInstant
 if not instant then return slot==16 end
 local _,_,_,_,_,classID=instant(id)
 return classID==2
end
local function bestPoison()
 local read=C_Container and C_Container.GetContainerItemInfo
 if not read then return end
 local best,bestRank,bestID
 for bag=0,(NUM_BAG_SLOTS or 4) do
  for slot=1,(C_Container.GetContainerNumSlots(bag) or 0) do
   local info=read(bag,slot)
   if type(info)=='table' and safe(info.hyperlink) and safe(info.itemID) and type(info.hyperlink)=='string' then
    local name=(info.hyperlink:match('%[(.-)%]') or ''):lower()
    local rank
    for i,prefix in ipairs(poisonOrder) do if name:find(prefix,1,true)==1 then rank=i;break end end
    if rank and (not bestRank or rank<bestRank or (rank==bestRank and info.itemID>bestID)) then
     best,bestRank,bestID=info,rank,info.itemID
    end
   end
  end
 end
 return best
end
-- Every poison in the bags (one row per kind), for the picker.
local function poisonList()
 local read=C_Container and C_Container.GetContainerItemInfo
 local rows,byID={}, {}
 if not read then return rows end
 for bag=0,(NUM_BAG_SLOTS or 4) do
  for slot=1,(C_Container.GetContainerNumSlots(bag) or 0) do
   local info=read(bag,slot)
   if type(info)=='table' and safe(info.hyperlink) and safe(info.itemID) and type(info.hyperlink)=='string' then
    local name=info.hyperlink:match('%[(.-)%]') or ''
    local lower=name:lower()
    local isPoison=lower:find('poison',1,true)~=nil
    if isPoison then
     local instant=C_Item and C_Item.GetItemInfoInstant
     if instant then local _,_,_,_,_,classID=instant(info.itemID);if classID and classID~=0 then isPoison=false end end
    end
    if isPoison then
     local row=byID[info.itemID]
     if not row then row={itemID=info.itemID,name=name,icon=info.iconFileID,count=0};byID[info.itemID]=row;rows[#rows+1]=row end
     row.count=row.count+(info.stackCount or 1)
    end
   end
  end
 end
 table.sort(rows,function(a,b)return a.name<b.name end)
 return rows
end
local picker
local function buildPicker()
 picker=CreateFrame('Frame','TrailboundPoisonPicker',UIParent,'BackdropTemplate')
 picker:SetFrameStrata('DIALOG');picker:SetClampedToScreen(true);picker:EnableMouse(true)
 picker:SetBackdrop({bgFile='Interface/Buttons/WHITE8X8',edgeFile='Interface/Tooltips/UI-Tooltip-Border',edgeSize=12,insets={left=3,right=3,top=3,bottom=3}})
 picker:SetBackdropColor(.10,.065,.035,.97);picker:SetBackdropBorderColor(.6,.48,.31,1)
 picker.title=picker:CreateFontString(nil,'OVERLAY');picker.title:SetFont(STANDARD_TEXT_FONT,13,'OUTLINE');picker.title:SetPoint('TOPLEFT',12,-10);picker.title:SetTextColor(1,.82,0);picker.title:SetText('Choose a poison')
 picker.close=CreateFrame('Button',nil,picker,'UIPanelCloseButton');picker.close:SetPoint('TOPRIGHT',2,2)
 picker.empty=picker:CreateFontString(nil,'OVERLAY');picker.empty:SetFont(STANDARD_TEXT_FONT,12,'OUTLINE');picker.empty:SetPoint('TOPLEFT',12,-36);picker.empty:SetText('No poisons in your bags.')
 picker.rows={}
 picker:SetScript('OnHide',function() end)
 picker:RegisterEvent('PLAYER_REGEN_DISABLED');picker:SetScript('OnEvent',function(self) self:Hide() end)
 if UISpecialFrames then tinsert(UISpecialFrames,'TrailboundPoisonPicker') end
 picker:Hide()
end
local function applyButton(parent,label,slot)
 local b=CreateFrame('Button',nil,parent,'SecureActionButtonTemplate,UIPanelButtonTemplate')
 b:SetSize(74,22);b:SetText(label);b:RegisterForClicks('AnyUp','AnyDown');b:SetAttribute('useOnKeyDown',false)
 b:SetAttribute('type','macro')
 b.slot=slot
 b:HookScript('PostClick',function() if picker then picker:Hide() end end)
 if ForeverAssistStyleButton then ForeverAssistStyleButton(b) end
 return b
end
function R.PoisonPicker(anchor)
 if InCombatLockdown and InCombatLockdown() then return end
 local _,class=UnitClass('player');if class~='ROGUE' then return end
 if not picker then buildPicker() end
 if picker:IsShown() then picker:Hide();return end
 local list=poisonList()
 local hasOff=weaponIn(17)
 picker.empty:SetShown(#list==0)
 for i,row in ipairs(list) do
  local line=picker.rows[i]
  if not line then
   line=CreateFrame('Frame',nil,picker)
   line:SetSize(330,28)
   line.icon=line:CreateTexture(nil,'ARTWORK');line.icon:SetSize(24,24);line.icon:SetPoint('LEFT',0,0);line.icon:SetTexCoord(.07,.93,.07,.93)
   line.text=line:CreateFontString(nil,'OVERLAY');line.text:SetFont(STANDARD_TEXT_FONT,12,'OUTLINE');line.text:SetPoint('LEFT',line.icon,'RIGHT',6,0);line.text:SetWidth(150);line.text:SetJustifyH('LEFT');line.text:SetWordWrap(false)
   line.main=applyButton(line,'Main hand',16);line.main:SetPoint('RIGHT',line,'RIGHT',-80,0)
   line.off=applyButton(line,'Off hand',17);line.off:SetPoint('RIGHT',line,'RIGHT',0,0)
   picker.rows[i]=line
  end
  line:ClearAllPoints();line:SetPoint('TOPLEFT',12,-34-(i-1)*30)
  line.icon:SetTexture(row.icon or 134400)
  line.text:SetText(row.name..' |cffaaaaaa x'..row.count..'|r')
  line.main:SetAttribute('macrotext','/use item:'..row.itemID..'\n/use 16')
  line.off:SetAttribute('macrotext','/use item:'..row.itemID..'\n/use 17')
  line.main:SetEnabled(weaponIn(16));line.off:SetEnabled(hasOff);line.off:SetShown(hasOff)
  line:Show()
 end
 for i=#list+1,#picker.rows do picker.rows[i]:Hide() end
 picker:SetSize(354,math.max(70,44+#list*30))
 picker:ClearAllPoints()
 if anchor then picker:SetPoint('BOTTOM',anchor,'TOP',0,10) else picker:SetPoint('CENTER',UIParent,'CENTER',0,120) end
 picker:Show()
end
function R.PoisonReminder()
 local _,class=UnitClass('player');if class~='ROGUE' then return end
 if not GetWeaponEnchantInfo then return end
 local ok,hasMain,_,_,_,hasOff=pcall(GetWeaponEnchantInfo)
 if not ok then return end
 local slot
 if weaponIn(16) and not hasMain then slot=16 elseif weaponIn(17) and not hasOff then slot=17 end
 if not slot then return end
 local poison=bestPoison();if not poison then return end
 local name=poison.hyperlink:match('%[(.-)%]') or 'Poison'
 return {label='Apply '..name,shortLabel='Poison',icon=poison.iconFileID,macro='/use item:'..poison.itemID..'\n/use '..slot,
  clickText=(slot==16 and 'Click: apply to your main hand' or 'Click: apply to your off hand')..'  |  Right-click: choose another poison',poisonPicker=true}
end
 -- Hunter ammo: remind when fewer than 200 of the ammo the ranged weapon uses are left (equipped + bags).
-- Guns use bullets, bows and crossbows use arrows. The kind is read from the weapon's class and from its
-- type name, and falls back to the equipped ammo, so it works whichever way the client labels items.
local AMMO_LOW=200
local function lowerName(v) return type(v)=='string' and safe(v) and v:lower() or '' end
local function itemFacts(id)
 local instant=C_Item and C_Item.GetItemInfoInstant
 if not instant or not id or not safe(id) then return end
 local _,typeName,subName,_,icon,classID,subclassID=instant(id)
 return {sub=lowerName(subName),icon=icon,class=classID,subclass=subclassID}
end
local function kindOfWeapon(f)
 if not f then return end
 if f.class==2 then
  if f.subclass==3 or f.sub:find('gun',1,true) then return 'bullets' end
  if f.subclass==2 or f.subclass==18 or f.sub:find('bow',1,true) then return 'arrows' end
 end
 if f.sub:find('gun',1,true) then return 'bullets' end
 if f.sub:find('bow',1,true) then return 'arrows' end
end
local function kindOfAmmo(f)
 if not f then return end
 if f.class==6 then
  if f.subclass==3 or f.sub:find('bullet',1,true) then return 'bullets' end
  if f.subclass==2 or f.sub:find('arrow',1,true) then return 'arrows' end
 end
 if f.sub:find('bullet',1,true) then return 'bullets' end
 if f.sub:find('arrow',1,true) then return 'arrows' end
end
local function ammoKind()
 local weaponID=GetInventoryItemID and GetInventoryItemID('player',18)
 if not weaponID or not safe(weaponID) then return end
 return kindOfWeapon(itemFacts(weaponID)) or kindOfAmmo(itemFacts(GetInventoryItemID('player',0)))
end
local function countAmmo(kind)
 local total,iconID=0,nil
 local function add(id,count)
  if not id or not safe(id) or not safe(count) or type(count)~='number' then return end
  local f=itemFacts(id)
  if kindOfAmmo(f)==kind then total=total+count;iconID=iconID or f.icon end
 end
 add(GetInventoryItemID and GetInventoryItemID('player',0),GetInventoryItemCount and GetInventoryItemCount('player',0) or 0)
 local read=C_Container and C_Container.GetContainerItemInfo
 if read then
  for bag=0,(NUM_BAG_SLOTS or 4) do
   for slot=1,(C_Container.GetContainerNumSlots(bag) or 0) do
    local info=read(bag,slot)
    if type(info)=='table' and safe(info) then add(info.itemID,info.stackCount or 1) end
   end
  end
 end
 return total,iconID
end
function R.AmmoReminder()
 local _,class=UnitClass('player');if class~='HUNTER' then return end
 local kind=ammoKind();if not kind then return end
 local total,iconID=countAmmo(kind)
 if total>=AMMO_LOW then return end
 return {label=(total==0 and ('Out of '..kind) or ('Low on '..kind..' ('..total..' left)')),shortLabel=total==0 and 'No ammo' or ('Ammo '..total),icon=iconID or 134400}
end
-- /tb ammo: shows what the reminder sees, for troubleshooting.
function R.AmmoDebug()
 local weaponID=GetInventoryItemID and GetInventoryItemID('player',18)
 local ammoID=GetInventoryItemID and GetInventoryItemID('player',0)
 local w,a=itemFacts(weaponID),itemFacts(ammoID)
 local function show(f) return f and ('class '..tostring(f.class)..', subclass '..tostring(f.subclass)..', type "'..f.sub..'"') or 'none' end
 print('|cffd2b077Trailbound ammo:|r ranged weapon: '..show(w))
 print('|cffd2b077Trailbound ammo:|r equipped ammo: '..show(a))
 local kind=ammoKind()
 if kind then local total=countAmmo(kind);print('|cffd2b077Trailbound ammo:|r tracking '..kind..': '..total..' (reminder below '..AMMO_LOW..')') else print('|cffd2b077Trailbound ammo:|r no ranged weapon or ammo type recognised') end
end
local cities={[1453]=true,[1454]=true,[1455]=true,[1456]=true,[1457]=true,[1458]=true,[1947]=true,[1954]=true}
local cityNames={['Stormwind City']=true,Stormwind=true,Ironforge=true,Darnassus=true,Orgrimmar=true,['Thunder Bluff']=true,Undercity=true,['The Exodar']=true,Exodar=true,['Silvermoon City']=true}
function R.InCapital()
 if C_Map and C_Map.GetBestMapForUnit and C_Map.GetMapInfo then
  local ok,id=pcall(C_Map.GetBestMapForUnit,'player')
  if ok and safe(id) then for i=1,8 do
   if not id or id==0 then break end
   if cities[id] then return true end
   local got,info=pcall(C_Map.GetMapInfo,id);if not got or not info then break end
   id=info.parentMapID
  end end
  -- Use translated city names when the client's best-map result is a continent.
  for id in pairs(cities) do
   if not R.cityNamesLoaded then local got,info=pcall(C_Map.GetMapInfo,id);if got and info and info.name then cityNames[info.name]=true end end
  end
  R.cityNamesLoaded=true
 end
 local zone=GetRealZoneText and GetRealZoneText() or GetZoneText and GetZoneText()
 return zone and safe(zone) and cityNames[zone]==true or false
end
function R.ShortLabel(entry)
 if entry.shortLabel then return entry.shortLabel end
 local label=entry.label or '?'
 return label:gsub(' %(higher rank%)',' +'):gsub('^Greater Blessing of ',''):gsub('^Blessing of ',''):gsub('^Aspect of the ',''):gsub('^Aspect of ',''):gsub('^Power Word: ',''):gsub('^Mark of the Wild$','Mark'):gsub('^Gift of the Wild$','Gift'):gsub('^Find ',''):gsub('^Demon Armor$','Armor'):gsub('^Demon Skin$','Armor')
end
local sleepingItem,sleepingAura=211527,429959
local sleepSeen,sleepExpiration,sleepStacks=false,nil,nil
local notice,noticeUntil
local function popup()
 if not notice then
  notice=CreateFrame('Frame','ForeverAssistSleepingBagReady',UIParent);notice:SetSize(420,44);notice:SetPoint('CENTER',UIParent,'CENTER',0,205);notice:SetFrameStrata('HIGH')
  notice.text=notice:CreateFontString(nil,'OVERLAY','TrailboundTitle');notice.text:SetAllPoints();notice.text:SetTextColor(unpack(TrailboundTheme.accent))
  notice:SetScript('OnUpdate',function(self) if GetTime()>=noticeUntil then self:Hide() end end)
 end
 notice.text:SetText('Well-Rested refreshed — 3 stacks, 120 minutes');noticeUntil=GetTime()+3;notice:Show()
end
function R.ResetSleepingBag() sleepSeen,sleepExpiration,sleepStacks=false,nil,nil;if notice then notice:Hide() end end
local function readBagReady()
 local itemCount=C_Item and C_Item.GetItemCount or GetItemCount
 if itemCount then local ok,count=pcall(itemCount,sleepingItem,false,false,false);if ok and safe(count) and type(count)=="number" and count==0 then return false end end
 local slots=C_Container and C_Container.GetContainerNumSlots or GetContainerNumSlots
 local modern=C_Container and C_Container.GetContainerItemInfo
 if not slots or not (modern or GetContainerItemInfo) then return false end
 for bag=0,(NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4) do
  local ok,count=pcall(slots,bag)
  if not ok or not safe(count) or type(count)~='number' then return false end
  for slot=1,count do
   local id
   if modern then local got,item=pcall(modern,bag,slot);if got and item then id=item.itemID end
   else local got,_,_,_,_,_,_,link,_,_,itemID=pcall(GetContainerItemInfo,bag,slot);if got then id=itemID or link and tonumber(link:match('item:(%d+)')) end end
   if safe(id) and id==sleepingItem then
    local cooldown=C_Container and C_Container.GetContainerItemCooldown or GetContainerItemCooldown
    if not cooldown then return false end
    local got,start,duration,enabled=pcall(cooldown,bag,slot)
    if not got or not safe(start) or not safe(duration) or not safe(enabled) or type(start)~='number' or type(duration)~='number' then return false end
    return (enabled==1 or enabled==true) and (duration==0 or start+duration<=GetTime())
   end
  end
 end
 return false
end
local function bagReady()
 if R.bagCacheAt and GetTime()-R.bagCacheAt<1 then return R.bagCacheReady end
 R.bagCacheReady=readBagReady();R.bagCacheAt=GetTime();return R.bagCacheReady
end
local events=CreateFrame('Frame')
for _,event in ipairs({'SPELLS_CHANGED','PLAYER_TALENT_UPDATE','CHARACTER_POINTS_CHANGED','BAG_UPDATE_DELAYED','BAG_UPDATE_COOLDOWN','PLAYER_ENTERING_WORLD'}) do pcall(events.RegisterEvent,events,event) end
events:SetScript('OnEvent',R.Invalidate)
function R.SleepingBagReminder(auras,enabled)
 -- Not needed at the level cap (60).
 if not enabled or (UnitLevel('player') or 0)>=60 then R.ResetSleepingBag();return end
 local aura
 for _,a in ipairs(auras or {}) do if a.spellId==sleepingAura then aura=a;break end end
 local expires=aura and aura.expirationTime or 0
 local stacks=aura and aura.applications or 0
 local remaining=expires-GetTime()
 if sleepSeen and stacks>=3 and remaining>=7180 and (not sleepExpiration or expires>sleepExpiration+5 or (sleepStacks or 0)<3) then popup() end
 sleepSeen,sleepExpiration,sleepStacks=true,expires,stacks
 if aura and remaining>=300 then return end
 if not IsOutdoors or not IsOutdoors() or R.InCapital() or (IsResting and IsResting()) then return end
 local inside=IsInInstance and IsInInstance();if inside then return end
 if bagReady() then return {label=aura and 'Refresh Well-Rested (under 5 minutes)' or 'Gain Well-Rested',shortLabel='Sleep bag',icon=133851} end
end

-- Cooldown crafts: in a capital city, remind when a long-cooldown craft is ready again.
-- Mooncloth (tailoring) and Transmute: Arcanite Bar (alchemy). Only for characters that know the recipe.
-- profession = the spell id of the profession itself (Tailoring 3908, Alchemy 2259); minSkill is the skill the recipe needs.
local craftCooldowns={
 {spell=18560,item=14342,label='Mooncloth ready',short='Mooncloth',fallbackIcon=132895,profession=3908,minSkill=230},
 {spell=17187,item=12360,label='Arcanite Bar transmute ready',short='Arcanite',fallbackIcon=135811,profession=2259,minSkill=275},
}
-- Skill rank in a profession: a number (0 if the character does not have it), or nil when the client cannot tell.
local function professionRank(professionSpell)
 local wanted=spellName(professionSpell)
 if not wanted then return nil end
 local seen=false
 if GetNumSkillLines and GetSkillLineInfo then
  local ok,count=pcall(GetNumSkillLines)
  if ok and type(count)=='number' then
   seen=true
   for i=1,count do
    local got,name,header,_,rank=pcall(GetSkillLineInfo,i)
    if got and safe(name) and name==wanted and not header and type(rank)=='number' then return rank end
   end
  end
 end
 if GetProfessions and GetProfessionInfo then
  local ok,a,b,c,d,e=pcall(GetProfessions)
  if ok then
   seen=true
   for _,index in ipairs({a,b,c,d,e}) do
    if index then
     local got,name,_,rank=pcall(GetProfessionInfo,index)
     if got and safe(name) and name==wanted and type(rank)=='number' then return rank end
    end
   end
  end
 end
 return seen and 0 or nil
end
local recipeSeen={}
local function playerKey()
 local guid=UnitGUID and UnitGUID('player');if guid then return guid end
 local name=UnitName and UnitName('player');return (ForeverAssistFullMailName and ForeverAssistFullMailName('player')) or name or '?'
end
local function craftStore()
 local s=ForeverAssistPlay and ForeverAssistPlay.Settings and ForeverAssistPlay.Settings()
 if type(s)~='table' then return {} end
 s.knownCrafts=s.knownCrafts or {};s.knownCrafts[playerKey()]=s.knownCrafts[playerKey()] or {}
 return s.knownCrafts[playerKey()]
end
-- Recipes are not always in the spellbook, so they are also read from the profession window whenever it opens.
function R.ScanRecipes()
 local store=craftStore()
 for _,c in ipairs(craftCooldowns) do
  local name=spellName(c.spell)
  if C_TradeSkillUI and C_TradeSkillUI.GetRecipeInfo then
   local ok,info=pcall(C_TradeSkillUI.GetRecipeInfo,c.spell)
   if ok and type(info)=='table' and safe(info) and info.learned then store[c.spell]=true end
  end
  if name then
   for _,pair in ipairs({{GetNumTradeSkills,GetTradeSkillInfo},{GetNumCrafts,GetCraftInfo}}) do
    local count,info=pair[1],pair[2]
    if count and info then
     local ok,n=pcall(count)
     if ok and safe(n) and type(n)=='number' then for i=1,n do
      local got,recipe=pcall(info,i)
      if got and safe(recipe) and recipe==name then store[c.spell]=true;break end
     end end
    end
   end
  end
 end
end
local scanEvents=CreateFrame('Frame')
for _,event in ipairs({'TRADE_SKILL_SHOW','TRADE_SKILL_UPDATE','TRADE_SKILL_LIST_UPDATE','CRAFT_SHOW','NEW_RECIPE_LEARNED'}) do pcall(scanEvents.RegisterEvent,scanEvents,event) end
scanEvents:SetScript('OnEvent',function() if C_Timer then C_Timer.After(.3,function() pcall(R.ScanRecipes) end) else pcall(R.ScanRecipes) end end)
local function cooldownReady(id)
 local start,duration
 if C_Spell and C_Spell.GetSpellCooldown then
  local ok,info=pcall(C_Spell.GetSpellCooldown,id)
  if ok and type(info)=='table' and safe(info) then start,duration=info.startTime,info.duration end
 elseif GetSpellCooldown then
  local ok,a,b=pcall(GetSpellCooldown,id);if ok then start,duration=a,b end
 end
 if type(start)~='number' or type(duration)~='number' or not safe(start) or not safe(duration) then return false end
 return duration<=1.5 or start+duration<=GetTime()
end
local SALT_SHAKER=15846
-- The Salt Shaker is an item: its cooldown belongs to the item, which has to be in the bags.
local function saltShakerState()
 local count=C_Item and C_Item.GetItemCount or GetItemCount
 if not count then return false,'no item count API' end
 local ok,n=pcall(count,SALT_SHAKER,false)
 if not ok or not safe(n) or type(n)~='number' then return false,'item count unreadable' end
 if n<=0 then return false,'no Salt Shaker in bags' end
 local start,duration
 local function take(a,b)
  if type(a)=='table' and safe(a) then start,duration=a.startTime or a.start,a.duration else start,duration=a,b end
 end
 if C_Item and C_Item.GetItemCooldown then local got,a,b=pcall(C_Item.GetItemCooldown,SALT_SHAKER);if got then take(a,b) end end
 if start==nil and GetItemCooldown then local got,a,b=pcall(GetItemCooldown,SALT_SHAKER);if got then take(a,b) end end
 if type(start)~='number' or type(duration)~='number' or not safe(start) or not safe(duration) then return false,'cooldown unreadable' end
 if duration<=1.5 or start+duration<=GetTime() then return true,'ready' end
 return false,'on cooldown ('..math.ceil((start+duration-GetTime())/3600)..'h left)'
end
local function saltShakerReady() return (saltShakerState()) end
function R.CraftDebug()
 local function say(t) print('|cffd2b077Trailbound crafts:|r '..t) end
 local ready,why=saltShakerState()
 say('Salt Shaker: '..why)
 local store=craftStore()
 for _,c in ipairs(craftCooldowns) do
  local rank=professionRank(c.profession)
  say(c.label..': skill='..tostring(rank)..' (needs '..c.minSkill..') recipeKnown='..tostring(known(c.spell) or store[c.spell] or false)..' ready='..tostring(cooldownReady(c.spell)))
 end
 say('In a capital city: '..tostring(ForeverAssistReminders and ForeverAssistReminders.InCapital and ForeverAssistReminders.InCapital()))
end
function R.CraftCooldowns()
 local list={}
 local store=craftStore()
 if saltShakerReady() then
  list[#list+1]={label='Salt Shaker ready',shortLabel='Salt',icon=(C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(SALT_SHAKER)) or 134334}
 end
 for _,c in ipairs(craftCooldowns) do
  local rank=professionRank(c.profession)
  -- Needs the profession at a high enough skill; when the client cannot report skills, fall back to the recipe check alone.
  local qualified=(rank==nil) or rank>=c.minSkill
  if qualified and (known(c.spell) or store[c.spell]) and cooldownReady(c.spell) then
   local icon=C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(c.item) or c.fallbackIcon
   list[#list+1]={label=c.label,shortLabel=c.short,icon=icon or c.fallbackIcon}
  end
 end
 return list
end
