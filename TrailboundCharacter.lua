-- Character window (C): item level on every equipped item, your average equipped item level,
-- and the enchant on each item (or a red "No enchant" for slots that can be enchanted).
-- Everything is drawn on the existing character frame; there is no separate window.
ForeverAssistCharacter={Version='1.9.50'}
local C=ForeverAssistCharacter
local function cfg() return ForeverAssistPlay and ForeverAssistPlay.Settings and ForeverAssistPlay.Settings() or {} end
local function safe(v) return not issecretvalue or not issecretvalue(v) end

local SLOTS={'Head','Neck','Shoulder','Back','Chest','Shirt','Tabard','Wrist','Hands','Waist','Legs','Feet','Finger0','Finger1','Trinket0','Trinket1','MainHand','SecondaryHand','Ranged'}
local LEFT={Head=1,Neck=1,Shoulder=1,Back=1,Chest=1,Shirt=1,Tabard=1,Wrist=1}
local BOTTOM={MainHand=1,SecondaryHand=1,Ranged=1}
-- Slots where players normally put an enchant; a missing one is flagged.
local ENCHANTABLE={Neck=1,Chest=1,Back=1,Wrist=1,Hands=1,Feet=1,MainHand=1,SecondaryHand=1}  -- Forever added neck enchants
local NO_ILVL={Shirt=1,Tabard=1}
local enchantPattern
do
 local fmt=ENCHANTED_TOOLTIP_LINE or 'Enchanted: %s'
 enchantPattern='^'..fmt:gsub('[%^%$%(%)%%%.%[%]%*%+%-%?]','%%%0'):gsub('%%%%s','(.+)')..'$'
end
local cache={}
local overlays={}
local avgText

local function itemLevel(link)
 if not link then return end
 local level=C_Item and C_Item.GetDetailedItemLevelInfo and C_Item.GetDetailedItemLevelInfo(link)
 if not level and GetDetailedItemLevelInfo then level=GetDetailedItemLevelInfo(link) end
 if not level then local f=C_Item and C_Item.GetItemInfo or GetItemInfo;if f then local _,_,_,l=f(link);level=l end end
 if type(level)=='number' and safe(level) and level>0 then return level end
end
local function enchantId(link)
 local id=link and link:match('item:%d+:(%d*)')
 id=tonumber(id)
 return id and id>0 and id or nil
end
local function enchantText(slotId)
 local data=C_TooltipInfo and C_TooltipInfo.GetInventoryItem and C_TooltipInfo.GetInventoryItem('player',slotId)
 if type(data)~='table' or not data.lines then return end
 for _,line in ipairs(data.lines) do
  local text=line.leftText
  if type(text)=='string' and safe(text) then
   local name=text:gsub('|c%x%x%x%x%x%x%x%x',''):gsub('|r','')
   local found=name:match(enchantPattern)
   if found then return found end
  end
 end
end
local function shortText(text)
 text=text:gsub('^Enchant %a+ %- ',''):gsub('^Enchant ','')
 if #text>22 then text=text:sub(1,21)..'…' end
 return text end
local function shortBottom(text) if #text>9 then text=text:sub(1,8)..'…' end
 return text
end
local function canBeEnchanted(name,link)
 if not ENCHANTABLE[name] then return false end
 if name=='SecondaryHand' or name=='MainHand' then
  local _,_,_,_,_,classId,subId=C_Item.GetItemInfoInstant(link)
  if classId==4 and subId~=6 and name=='SecondaryHand' then return false end -- off-hand frills cannot be enchanted; shields can
  if classId==2 and subId==20 then return false end                           -- fishing pole
  if classId~=2 and classId~=4 then return false end
 end
 return true
end
local function atMaxLevel()
 local max=GetMaxPlayerLevel and GetMaxPlayerLevel() or 60
 return (UnitLevel('player') or 1)>=max
end

local function overlay(button,name)
 local o=overlays[button]
 if o then return o end
 o={}
 o.ilvl=button:CreateFontString(nil,'OVERLAY')
 o.ilvl:SetFont(STANDARD_TEXT_FONT,12,'OUTLINE');o.ilvl:SetPoint('BOTTOM',button,'BOTTOM',0,3)
 o.ench=button:CreateFontString(nil,'OVERLAY')
 o.ench:SetFont(STANDARD_TEXT_FONT,10,'OUTLINE')
 if LEFT[name] then o.ench:SetPoint('LEFT',button,'RIGHT',6,-9);o.ench:SetJustifyH('LEFT')
 elseif BOTTOM[name] then o.ench:SetPoint('TOP',button,'BOTTOM',0,-2);o.ench:SetWidth(54);o.ench:SetJustifyH('CENTER');o.ench:SetWordWrap(false)
 else o.ench:SetPoint('RIGHT',button,'LEFT',-6,-9);o.ench:SetJustifyH('RIGHT') end
 overlays[button]=o
 return o
end

local function refreshSlot(name)
 local button=_G['Character'..name..'Slot']
 if not button then return end
 local o=overlay(button,name)
 local c=cfg()
 o.ilvl:SetText('');o.ench:SetText('')
 local slotId=button:GetID()
 local link=GetInventoryItemLink('player',slotId)
 if not link or not safe(link) then return end
 if c.charItemLevel~=false and not NO_ILVL[name] then
  local level=itemLevel(link)
  if level then
   local quality=C_Item.GetItemQualityByID and C_Item.GetItemQualityByID(link) or select(3,(C_Item and C_Item.GetItemInfo or GetItemInfo)(link))
   local color=quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
   if color then o.ilvl:SetTextColor(color.r,color.g,color.b) else o.ilvl:SetTextColor(1,1,1) end
   o.ilvl:SetText(level)
  end
 end
 if c.charEnchants~=false and not NO_ILVL[name] then
  if enchantId(link) then
   local key=slotId..link
   if cache[key]==nil then cache[key]=enchantText(slotId) or false end
   o.ench:SetTextColor(.35,1,.45)
   local label=shortText(cache[key] or 'Enchanted');o.ench:SetText(BOTTOM[name] and shortBottom(label) or label)
  elseif atMaxLevel() and canBeEnchanted(name,link) then
   o.ench:SetTextColor(1,.25,.25);o.ench:SetText(BOTTOM[name] and 'None' or 'No enchant')
  end
 end
end

local function averageLevel()
 if GetAverageItemLevel then
  local _,equipped=GetAverageItemLevel()
  if type(equipped)=='number' and safe(equipped) and equipped>0 then return equipped end
 end
 local total,count=0,0
 local mainLink=GetInventoryItemLink('player',16)
 local offLink=GetInventoryItemLink('player',17)
 for _,slotId in ipairs({1,2,3,15,5,9,10,6,7,8,11,12,13,14,16,17,18}) do
  local link=GetInventoryItemLink('player',slotId)
  local level=itemLevel(link)
  if level then total=total+level;count=count+1
  elseif slotId==17 and mainLink and not offLink then
   local l=itemLevel(mainLink);if l then total=total+l;count=count+1 end -- two-hander counts for both hands
  elseif slotId~=18 then count=count+1 end
 end
 if count>0 then return total/count end
end

local hookSlots
function C.Update()
 if not PaperDollFrame and not CharacterFrame then return end
 if hookSlots then pcall(hookSlots) end
 for _,name in ipairs(SLOTS) do pcall(refreshSlot,name) end
 if not avgText then
  local parent=CharacterFrame or PaperDollFrame
  -- Own frame in a higher strata than the 3D model and the stats panes, so nothing paints over it.
  local holder=CreateFrame('Frame',nil,parent)
  holder:SetSize(170,18);holder:SetFrameStrata('DIALOG');holder:SetFrameLevel(parent:GetFrameLevel()+60)
  local anchor=_G.CharacterLevelText
  if anchor and anchor.GetText and anchor:GetText() and anchor:GetText()~='' then
   -- Same row as "Level 60 Priest", just to its right.
   holder:SetPoint('LEFT',anchor,'RIGHT',12,0)
  else holder:SetPoint('TOP',parent,'TOP',0,-34) end
  avgText=holder:CreateFontString(nil,'OVERLAY')
  avgText:SetFont(STANDARD_TEXT_FONT,13,'OUTLINE');avgText:SetPoint('LEFT',holder,'LEFT',0,0);avgText:SetJustifyH('LEFT')
  C.holder=holder
 end
 C.lastError=nil
 if cfg().charItemLevel==false then avgText:SetText('');return end
 local ok,level=pcall(averageLevel)
 if not ok then C.lastError=level end
 if ok and level then avgText:SetText(string.format('|cffd2b077iLvl|r |cffffffff%.1f|r',level)) else avgText:SetText('') end
end

local pendingUpdate=false
local function schedule()
 if pendingUpdate then return end
 pendingUpdate=true
 local run=function() pendingUpdate=false;if CharacterFrame and CharacterFrame:IsShown() then pcall(C.Update) end end
 if C_Timer and C_Timer.After then C_Timer.After(.15,run) else run() end
end

local events=CreateFrame('Frame')
for _,e in ipairs({'PLAYER_EQUIPMENT_CHANGED','UNIT_INVENTORY_CHANGED','PLAYER_LEVEL_UP','GET_ITEM_INFO_RECEIVED','PLAYER_ENTERING_WORLD'}) do pcall(events.RegisterEvent,events,e) end
events:SetScript('OnEvent',function(_,event)
 if event=='PLAYER_EQUIPMENT_CHANGED' then wipe(cache) end
 schedule()
end)


-- Equipment flyout: hover an equipped item to see matching items in your bags and click one to swap.
local EQUIP_SLOTS={
 INVTYPE_HEAD={1},INVTYPE_NECK={2},INVTYPE_SHOULDER={3},INVTYPE_BODY={4},INVTYPE_CHEST={5},INVTYPE_ROBE={5},INVTYPE_WAIST={6},INVTYPE_LEGS={7},INVTYPE_FEET={8},
 INVTYPE_WRIST={9},INVTYPE_HAND={10},INVTYPE_FINGER={11,12},INVTYPE_TRINKET={13,14},INVTYPE_CLOAK={15},INVTYPE_WEAPON={16,17},INVTYPE_2HWEAPON={16},
 INVTYPE_WEAPONMAINHAND={16},INVTYPE_WEAPONOFFHAND={17},INVTYPE_SHIELD={17},INVTYPE_HOLDABLE={17},INVTYPE_RANGED={18},INVTYPE_RANGEDRIGHT={18},
 INVTYPE_THROWN={18},INVTYPE_RELIC={18},INVTYPE_TABARD={19},
}
local flyout,flyButtons,flyOwner
local function setCooldown(cd,start,duration,enable)
 if not cd then return end
 local ok=pcall(function()
  if start and duration and safe(start) and safe(duration) and start>0 and duration>0 and enable~=0 then cd:SetCooldown(start,duration) else cd:Clear() end
 end)
 if not ok then pcall(cd.Clear,cd) end
end
local queued={}  -- [slotId]={link=...} waiting for combat to end
local function slotButton(slotId)
 for _,name in ipairs(SLOTS) do local b=_G['Character'..name..'Slot'];if b and b:GetID()==slotId then return b end end
end
local function markQueued(slotId)
 local b=slotButton(slotId);if not b then return end
 if not b.tbQueue then
  b.tbQueue=b:CreateFontString(nil,'OVERLAY');b.tbQueue:SetFont(STANDARD_TEXT_FONT,10,'OUTLINE');b.tbQueue:SetPoint('CENTER',b,'CENTER',0,0);b.tbQueue:SetTextColor(1,.85,.1)
 end
 b.tbQueue:SetText(queued[slotId] and 'Queued' or '')
end
local function findInBags(link)
 local numSlots=C_Container and C_Container.GetContainerNumSlots or GetContainerNumSlots
 local info=C_Container and C_Container.GetContainerItemInfo
 if not numSlots or not info then return end
 for bag=0,(NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4) do
  for slot=1,(numSlots(bag) or 0) do
   local ok,item=pcall(info,bag,slot)
   if ok and type(item)=='table' and item.hyperlink==link then return bag,slot end
  end
 end
end
local function equipFromBag(bag,slot,target)
 ClearCursor()
 local pickup=C_Container and C_Container.PickupContainerItem or PickupContainerItem
 pickup(bag,slot)
 if CursorHasItem and CursorHasItem() then PickupInventoryItem(target) end
 ClearCursor()
end
local function unequip(slotId)
 ClearCursor()
 if not GetInventoryItemID('player',slotId) then return end
 PickupInventoryItem(slotId)
 if not (CursorHasItem and CursorHasItem()) then return end
 local free=C_Container and C_Container.GetContainerNumFreeSlots or GetContainerNumFreeSlots
 local numSlots=C_Container and C_Container.GetContainerNumSlots or GetContainerNumSlots
 local info=C_Container and C_Container.GetContainerItemInfo
 local pickup=C_Container and C_Container.PickupContainerItem or PickupContainerItem
 for bag=0,(NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4) do
  local n,family=free(bag)
  if n and n>0 and (family==nil or family==0) then
   for slot=1,(numSlots(bag) or 0) do
    local ok,item=pcall(info,bag,slot)
    if ok and not item then pickup(bag,slot);if not (CursorHasItem and CursorHasItem()) then return true end end
   end
  end
 end
 PickupInventoryItem(slotId);ClearCursor()  -- no room: put it back
 print('|cffd2b077Trailbound:|r Your bags are full.')
end
local function runQueue()
 if InCombatLockdown() or not next(queued) then return end
 for slotId,q in pairs(queued) do
  local bag,slot
  if q.unequip then unequip(slotId);print('|cffd2b077Trailbound:|r Unequipped the item.');queued[slotId]=nil;markQueued(slotId)
  else bag,slot=findInBags(q.link) end
  if q.unequip then
  elseif bag then equipFromBag(bag,slot,slotId);print('|cffd2b077Trailbound:|r Equipped '..q.link..'.')
  else print('|cffd2b077Trailbound:|r Queued item '..q.link..' was no longer in your bags.') end
  queued[slotId]=nil;markQueued(slotId)
 end
end
local queueEvents=CreateFrame('Frame');queueEvents:RegisterEvent('PLAYER_REGEN_ENABLED')
queueEvents:SetScript('OnEvent',function() if C_Timer and C_Timer.After then C_Timer.After(.3,runQueue) else runQueue() end end)
local function fits(equipLoc,slotId)
 local list=EQUIP_SLOTS[equipLoc]
 if not list then return false end
 for _,id in ipairs(list) do if id==slotId then return true end end
 return false
end
local function infoOf(link,index)
 local f=C_Item and C_Item.GetItemInfo or GetItemInfo
 if not f then return nil end
 local r={pcall(f,link)}
 if not r[1] then return nil end
 return r[index+1]
end
local function maxArmor()
 local _,class=UnitClass('player');local level=UnitLevel('player') or 1
 if class=='PRIEST' or class=='MAGE' or class=='WARLOCK' then return 1 end
 if class=='ROGUE' or class=='DRUID' or class=='MONK' or class=='DEMONHUNTER' then return 2 end
 if class=='HUNTER' or class=='SHAMAN' then return level>=40 and 3 or 2 end
 if class=='WARRIOR' or class=='PALADIN' then return level>=40 and 4 or 3 end
 if class=='DEATHKNIGHT' then return 4 end
 return nil
end
local function typeAllowed(cls,subcls,slotId)
 if cls~=4 or not subcls then return true end
 local _,class=UnitClass('player')
 if subcls==6 then return class=='WARRIOR' or class=='PALADIN' or class=='SHAMAN' end  -- shields
 if subcls>=7 then  -- librams, idols, totems, sigils
  return (subcls==7 and class=='PALADIN') or (subcls==8 and class=='DRUID') or (subcls==9 and class=='SHAMAN') or (subcls==10 and class=='DEATHKNIGHT')
 end
 if subcls>=1 and subcls<=4 and slotId~=15 then local m=maxArmor();return not m or subcls<=m end
 return true
end
local function candidates(slotId)
 local result={}
 local numSlots=C_Container and C_Container.GetContainerNumSlots or GetContainerNumSlots
 local info=C_Container and C_Container.GetContainerItemInfo
 if not numSlots or not info then return result end
 local level=UnitLevel('player')
 for bag=0,(NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4) do
  local n=numSlots(bag) or 0
  for slot=1,n do
   local ok,item=pcall(info,bag,slot)
   if ok and type(item)=='table' and item.hyperlink and safe(item.hyperlink) then
    local equipLoc,cls,subcls
    do
     local instant=C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
     if instant then local ok2,_,_,_,loc,_,c4,sc=pcall(instant,item.hyperlink);if ok2 then equipLoc=loc;cls,subcls=c4,sc end end
     if not equipLoc or equipLoc=='' then local v=infoOf(item.hyperlink,9);if type(v)=='string' then equipLoc=v end end
    end
    if equipLoc and equipLoc~='' and fits(equipLoc,slotId) and typeAllowed(cls,subcls,slotId) then
     local minLevel=infoOf(item.hyperlink,5)
     local usable=true
     if C_Item and C_Item.IsEquippableItem then local okE,eq=pcall(C_Item.IsEquippableItem,item.hyperlink);if okE and eq==false then usable=false end end
     if type(minLevel)=='number' and safe(minLevel) and minLevel>level then usable=false end
     if usable then result[#result+1]={bag=bag,slot=slot,link=item.hyperlink,icon=item.iconFileID,quality=item.quality or 1,ilvl=itemLevel(item.hyperlink) or 0} end
    end
   end
  end
 end
 table.sort(result,function(a,b) if a.ilvl~=b.ilvl then return a.ilvl>b.ilvl end return a.link<b.link end)
 return result
end
local function mouseInside()
 if flyout and flyout:IsShown() and flyout:IsMouseOver() then return true end
 if flyOwner and flyOwner:IsMouseOver() then return true end
 return false
end
local function buildFlyout()
 if flyout then return end
 flyout=CreateFrame('Frame','TrailboundEquipFlyout',UIParent,'BackdropTemplate')
 flyout:SetFrameStrata('DIALOG');flyout:SetFrameLevel(200);flyout:SetClampedToScreen(true);flyout:EnableMouse(true)
 flyout:SetBackdrop({bgFile='Interface/Buttons/WHITE8X8',edgeFile='Interface/Tooltips/UI-Tooltip-Border',edgeSize=12,insets={left=3,right=3,top=3,bottom=3}})
 flyout:SetBackdropColor(.05,.04,.03,.95);flyout:SetBackdropBorderColor(.7,.6,.4,1)
 flyButtons={}
 local clock=0
 flyout:SetScript('OnUpdate',function(self,elapsed)
  clock=clock+elapsed;if clock<.15 then return end;clock=0
  if not mouseInside() then self:Hide();flyOwner=nil end
 end)
 flyout:SetScript('OnHide',function() GameTooltip:Hide() end)
end
local function flyButton(i)
 local b=flyButtons[i]
 if b then return b end
 b=CreateFrame('Button',nil,flyout,'BackdropTemplate');b:SetSize(36,36)
 b:SetBackdrop({bgFile='Interface/Buttons/WHITE8X8',edgeFile='Interface/Buttons/WHITE8X8',edgeSize=1});b:SetBackdropColor(.04,.035,.03,.9)
 b.icon=b:CreateTexture(nil,'ARTWORK');b.icon:SetPoint('TOPLEFT',2,-2);b.icon:SetPoint('BOTTOMRIGHT',-2,2);b.icon:SetTexCoord(.07,.93,.07,.93)
 b.level=b:CreateFontString(nil,'OVERLAY');b.level:SetFont(STANDARD_TEXT_FONT,11,'OUTLINE');b.level:SetPoint('BOTTOM',0,2)
 b.cd=CreateFrame('Cooldown',nil,b,'CooldownFrameTemplate');b.cd:SetAllPoints(b.icon);b.cd:SetHideCountdownNumbers(false)
 b.hl=b:CreateTexture(nil,'HIGHLIGHT');b.hl:SetAllPoints();b.hl:SetTexture('Interface/Buttons/ButtonHilight-Square');b.hl:SetBlendMode('ADD')
 b:RegisterForClicks('LeftButtonUp')
 b:SetScript('OnEnter',function(self)
  GameTooltip:SetOwner(self,'ANCHOR_RIGHT')
  if self.unequip then GameTooltip:AddLine('Unequip');GameTooltip:AddLine('Moves the item to your bags.',.7,.7,.7) else GameTooltip:SetBagItem(self.bag,self.slot) end
  GameTooltip:Show()
 end)
 b:SetScript('OnLeave',function() GameTooltip:Hide() end)
 b:SetScript('OnClick',function(self)
  local slotId=self.target
  if InCombatLockdown() then
   if self.unequip then queued[slotId]={unequip=true};print('|cffd2b077Trailbound:|r The item will be unequipped when combat ends.')
   else queued[slotId]={link=self.link};print('|cffd2b077Trailbound:|r '..self.link..' will be equipped when combat ends.') end
   markQueued(slotId)
  elseif self.unequip then unequip(slotId)
  else
   equipFromBag(self.bag,self.slot,slotId)
  end
  flyout:Hide();flyOwner=nil
 end)
 flyButtons[i]=b
 return b
end
function C.ShowFlyout(button)
 if cfg().charFlyout==false then return end
 local slotId=button:GetID()
 if not slotId or slotId<1 or slotId>19 then return end
 if CursorHasItem and CursorHasItem() then return end
 local list=candidates(slotId)
 if GetInventoryItemID('player',slotId) then
  local tex
  local btn=slotButton(slotId)
  if btn and btn.GetName and btn:GetName() then local ok,_,t=pcall(GetInventorySlotInfo,btn:GetName():gsub('^Character',''));if ok then tex=t end end
  table.insert(list,1,{unequip=true,icon=tex or 'Interface/PaperDoll/UI-Backpack-EmptySlot',quality=1,ilvl=0})
 end
 buildFlyout()
 flyOwner=button
 if #list==0 then flyout:Hide();return end
 local perRow=math.min(#list,6)
 local rows=math.ceil(#list/perRow)
 for i=1,#flyButtons do flyButtons[i]:Hide() end
 for i,item in ipairs(list) do
  local b=flyButton(i)
  b.bag,b.slot,b.target,b.link,b.unequip=item.bag,item.slot,slotId,item.link,item.unequip
  b.icon:SetDesaturated(item.unequip and true or false)
  if item.unequip then setCooldown(b.cd) else
   local getCd=C_Container and C_Container.GetContainerItemCooldown or GetContainerItemCooldown
   local okC,st,du,en=pcall(getCd,item.bag,item.slot)
   if okC then setCooldown(b.cd,st,du,en) else setCooldown(b.cd) end
  end
  b:ClearAllPoints();b:SetPoint('TOPLEFT',flyout,'TOPLEFT',6+((i-1)%perRow)*38,-6-math.floor((i-1)/perRow)*38)
  b.icon:SetTexture(item.icon or 134400)
  local color=ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[item.quality]
  if color and item.quality>=2 then b:SetBackdropBorderColor(color.r,color.g,color.b,1) else b:SetBackdropBorderColor(.3,.24,.16,1) end
  if color then b.level:SetTextColor(color.r,color.g,color.b) end
  b.level:SetText(item.ilvl>0 and item.ilvl or '')
  b:Show()
 end
 flyout:SetSize(12+perRow*38-2,12+rows*38-2)
 flyout:ClearAllPoints()
 -- Direction: chosen in the settings; Auto opens toward the middle of the character window, or toward the roomier side for pinned windows.
 -- Direction settings only apply to pinned windows; the character window's own slots always open toward the middle.
 local dir=button.slotId and (button.ownDir or cfg().flyoutDir) or 'auto'
 if dir=='auto' then
  if button.slotId then
   local x=button:GetCenter()
   dir=(x and x<(UIParent:GetWidth()/2)) and 'right' or 'left'
  else
   if slotId==16 or slotId==17 or slotId==18 then dir='up' end
   local right=slotId==1 or slotId==2 or slotId==3 or slotId==15 or slotId==5 or slotId==4 or slotId==9 or slotId==19 or slotId==16 or slotId==17
   if dir~='up' then dir=right and 'right' or 'left' end
  end
 end
 if dir=='right' then flyout:SetPoint('TOPLEFT',button,'TOPRIGHT',4,0)
 elseif dir=='left' then flyout:SetPoint('TOPRIGHT',button,'TOPLEFT',-4,0)
 elseif dir=='up' then flyout:SetPoint('BOTTOMLEFT',button,'TOPLEFT',0,4)
 else flyout:SetPoint('TOPLEFT',button,'BOTTOMLEFT',0,-4) end
 flyout:Show()
end

-- Pinned slot windows: Alt+right-click an equipped slot to keep it on screen as its own small window.
local pins={}
local PIN_GAP,SNAP=2,14
local function pinSize(pin)
 local v=pin and pin.ownSize or tonumber(cfg().pinSize)
 if v and v>=24 and v<=120 then return v end
 return 44
end
local function pinStore()
 local c=cfg();if type(c)~='table' then return {} end
 c.pinnedSlots=c.pinnedSlots or {}
 return c.pinnedSlots
end
local function emptyTexture(slotId)
 local btn=slotButton(slotId)
 if btn and btn.GetName and btn:GetName() then
  local ok,_,t=pcall(GetInventorySlotInfo,(btn:GetName():gsub('^Character','')))
  if ok and t then return t end
 end
 return 'Interface/PaperDoll/UI-Backpack-EmptySlot'
end
local function refreshPin(pin)
 local slotId=pin.slotId
 local tex=GetInventoryItemTexture and GetInventoryItemTexture('player',slotId)
 local link=GetInventoryItemLink('player',slotId)
 pin.icon:SetTexture(tex or emptyTexture(slotId));pin.icon:SetAlpha(tex and 1 or .5)
 local q=link and safe(link) and (C_Item and C_Item.GetItemQualityByID and C_Item.GetItemQualityByID(link))
 local color=q and q>=2 and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
 if color then pin:SetBackdropBorderColor(color.r,color.g,color.b,1) else pin:SetBackdropBorderColor(.45,.4,.35,1) end
 local lvl=link and safe(link) and itemLevel(link)
 pin.level:SetText(lvl or '')
 do local okC,st,du,en=pcall(GetInventoryItemCooldown,'player',slotId);if okC and tex then setCooldown(pin.cd,st,du,en) else setCooldown(pin.cd) end end
 if color then pin.level:SetTextColor(color.r,color.g,color.b) else pin.level:SetTextColor(1,1,1) end
end
local function savePin(pin)
 local store=pinStore();local x,y=pin:GetLeft(),pin:GetBottom()
 if x and y then store[pin.slotId]={x=x,y=y,size=pin.ownSize,dir=pin.ownDir} end
end
local function applyOwn(pin)
 local size=pinSize(pin)
 pin:SetSize(size,size)
 pin.level:SetFont(STANDARD_TEXT_FONT,math.max(9,math.floor(size/4)),'OUTLINE')
end
local function snap(pin)
 local l,b=pin:GetLeft(),pin:GetBottom();if not l or not b then return end
 local size=pinSize(pin)
 local r,t=l+size,b+size
 local nl,nb=l,b
 for id,o in pairs(pins) do
  if o~=pin and o:IsShown() then
   local ol,ob=o:GetLeft(),o:GetBottom()
   if ol and ob then
    local osize=pinSize(o)
    local or_,ot=ol+osize,ob+osize
    local vNear=(b<ot+SNAP) and (t>ob-SNAP)
    local hNear=(l<or_+SNAP) and (r>ol-SNAP)
    if vNear then
     if math.abs(l-(or_+PIN_GAP))<SNAP then nl=or_+PIN_GAP;nb=ob
     elseif math.abs(r-(ol-PIN_GAP))<SNAP then nl=ol-PIN_GAP-size;nb=ob end
    end
    if hNear then
     if math.abs(b-(ot+PIN_GAP))<SNAP then nb=ot+PIN_GAP;nl=ol
     elseif math.abs(t-(ob-PIN_GAP))<SNAP then nb=ob-PIN_GAP-size;nl=ol end
    end
   end
  end
 end
 if nl~=l or nb~=b then pin:ClearAllPoints();pin:SetPoint('BOTTOMLEFT',UIParent,'BOTTOMLEFT',nl,nb) end
end
local function makePin(slotId,x,y,ownSize,ownDir)
 if pins[slotId] then return pins[slotId] end
 local pin=CreateFrame('Button',nil,UIParent,'BackdropTemplate')
 pin.slotId=slotId;pin:SetID(slotId);pin.ownSize=ownSize;pin.ownDir=ownDir;pin:SetSize(pinSize(pin),pinSize(pin));pin:SetFrameStrata('MEDIUM');pin:SetClampedToScreen(true)
 pin:SetBackdrop({bgFile='Interface/Buttons/WHITE8X8',edgeFile='Interface/Buttons/WHITE8X8',edgeSize=2});pin:SetBackdropColor(.04,.035,.03,.95)
 pin.icon=pin:CreateTexture(nil,'ARTWORK');pin.icon:SetPoint('TOPLEFT',3,-3);pin.icon:SetPoint('BOTTOMRIGHT',-3,3);pin.icon:SetTexCoord(.07,.93,.07,.93)
 pin.level=pin:CreateFontString(nil,'OVERLAY');pin.level:SetFont(STANDARD_TEXT_FONT,11,'OUTLINE');pin.level:SetPoint('BOTTOM',0,4)
 pin.cd=CreateFrame('Cooldown',nil,pin,'CooldownFrameTemplate');pin.cd:SetAllPoints(pin.icon);pin.cd:SetHideCountdownNumbers(false)
 pin.hl=pin:CreateTexture(nil,'HIGHLIGHT');pin.hl:SetAllPoints();pin.hl:SetTexture('Interface/Buttons/ButtonHilight-Square');pin.hl:SetBlendMode('ADD')
 pin:SetMovable(true);pin:RegisterForDrag('LeftButton');pin:RegisterForClicks('RightButtonUp')
 pin:SetScript('OnDragStart',function(self) if InCombatLockdown() then return end;GameTooltip:Hide();if flyout then flyout:Hide() end;self:StartMoving() end)
 pin:SetScript('OnDragStop',function(self) self:StopMovingOrSizing();snap(self);savePin(self) end)
 pin:SetScript('OnClick',function(self,mouse) if mouse~='RightButton' then return end;if IsAltKeyDown() then C.TogglePin(self.slotId) else C.PinMenu(self) end end)
 pin:SetScript('OnEnter',function(self)
  GameTooltip:SetOwner(self,'ANCHOR_TOP')
  if GetInventoryItemLink('player',self.slotId) then GameTooltip:SetInventoryItem('player',self.slotId) else GameTooltip:AddLine('Empty slot') end
  GameTooltip:AddLine('Drag to move • Right-click for size and pop-up side • Alt+right-click to close',.6,.6,.6);GameTooltip:Show()
  local ok,err=pcall(C.ShowFlyout,self);if not ok then C.flyError=err end
 end)
 pin:SetScript('OnLeave',function() GameTooltip:Hide() end)
 pin:ClearAllPoints()
 if x and y then pin:SetPoint('BOTTOMLEFT',UIParent,'BOTTOMLEFT',x,y) else pin:SetPoint('CENTER',UIParent,'CENTER',(slotId%7-3)*(pinSize()+PIN_GAP),-120) end
 pins[slotId]=pin
 applyOwn(pin);refreshPin(pin);pin:Show()
 return pin
end
function C.TogglePin(slotId)
 local store=pinStore()
 if pins[slotId] then pins[slotId]:Hide();pins[slotId]=nil;store[slotId]=nil
 else local pin=makePin(slotId);snap(pin);savePin(pin) end
end
function C.ApplyPinSize()
 for _,pin in pairs(pins) do applyOwn(pin);savePin(pin) end
end
-- Small per-window menu: size and pop-up side for just this pinned window.
local menu
local DIRS={'default','auto','right','left','up','down'}
local DIRNAMES={default='Same as settings',auto='Automatic',right='Right',left='Left',up='Up',down='Down'}
function C.PinMenu(pin)
 if not menu then
  menu=CreateFrame('Frame','TrailboundPinMenu',UIParent,'BackdropTemplate')
  menu:SetSize(230,104);menu:SetFrameStrata('DIALOG');menu:SetClampedToScreen(true);menu:EnableMouse(true)
  menu:SetBackdrop({bgFile='Interface/Buttons/WHITE8X8',edgeFile='Interface/Tooltips/UI-Tooltip-Border',edgeSize=12,insets={left=3,right=3,top=3,bottom=3}})
  menu:SetBackdropColor(.05,.04,.03,.96);menu:SetBackdropBorderColor(.7,.6,.4,1)
  menu.title=menu:CreateFontString(nil,'OVERLAY','GameFontNormalSmall');menu.title:SetPoint('TOPLEFT',12,-10);menu.title:SetText('Pinned window')
  local slider=CreateFrame('Slider','TrailboundPinMenuSize',menu,'OptionsSliderTemplate')
  slider:SetPoint('TOPLEFT',14,-38);slider:SetWidth(200);slider:SetMinMaxValues(32,96);slider:SetValueStep(2)
  if slider.SetObeyStepOnDrag then slider:SetObeyStepOnDrag(true) end
  _G['TrailboundPinMenuSizeLow']:SetText('');_G['TrailboundPinMenuSizeHigh']:SetText('')
  slider:SetScript('OnValueChanged',function(self,v)
   v=math.floor(v/2+.5)*2
   _G['TrailboundPinMenuSizeText']:SetText('Size: '..v)
   if self.syncing or not menu.pin then return end
   menu.pin.ownSize=v;applyOwn(menu.pin);savePin(menu.pin)
  end)
  menu.slider=slider
  local dir=CreateFrame('Button',nil,menu,'UIPanelButtonTemplate');dir:SetPoint('TOPLEFT',14,-68);dir:SetSize(202,24)
  local function text() local d=menu.pin and menu.pin.ownDir or 'default';dir:SetText('Pop-up: '..(DIRNAMES[d] or d)) end
  dir:SetScript('OnClick',function()
   if not menu.pin then return end
   local cur=1;for i,d in ipairs(DIRS) do if d==(menu.pin.ownDir or 'default') then cur=i end end
   local nextDir=DIRS[cur%#DIRS+1];menu.pin.ownDir=nextDir~='default' and nextDir or nil
   savePin(menu.pin);text()
  end)
  menu.dirText=text
  local clock=0
  menu:SetScript('OnUpdate',function(self,elapsed)
   if self:IsMouseOver() or (self.pin and self.pin:IsMouseOver()) then clock=0;return end
   clock=clock+elapsed;if clock>1.2 then self:Hide() end
  end)
  table.insert(UISpecialFrames,'TrailboundPinMenu')
 end
 menu.pin=pin;menu.slider.syncing=true;menu.slider:SetValue(pinSize(pin));menu.slider.syncing=false
 _G['TrailboundPinMenuSizeText']:SetText('Size: '..pinSize(pin))
 menu.dirText()
 menu:ClearAllPoints();menu:SetPoint('TOP',pin,'BOTTOM',0,-6)
 if flyout then flyout:Hide() end
 menu:Show()
end
function C.RefreshPins() for _,pin in pairs(pins) do refreshPin(pin) end end
function C.RestorePins()
 for slotId,pos in pairs(pinStore()) do if type(slotId)=='number' and type(pos)=='table' then makePin(slotId,pos.x,pos.y,pos.size,pos.dir) end end
end
local pinEvents=CreateFrame('Frame')
for _,e in ipairs({'PLAYER_ENTERING_WORLD','PLAYER_EQUIPMENT_CHANGED','UNIT_INVENTORY_CHANGED','GET_ITEM_INFO_RECEIVED','SPELL_UPDATE_COOLDOWN','BAG_UPDATE_COOLDOWN','ACTIONBAR_UPDATE_COOLDOWN'}) do pcall(pinEvents.RegisterEvent,pinEvents,e) end
pinEvents:SetScript('OnEvent',function(_,event)
 if event=='PLAYER_ENTERING_WORLD' then C.RestorePins() else C.RefreshPins() end
end)
hookSlots=function()
 for _,name in ipairs(SLOTS) do
  local b=_G['Character'..name..'Slot']
  if b and not b.trailboundFlyout then
   b.trailboundFlyout=true
   b:HookScript('OnMouseUp',function(self,mouse) if mouse=='RightButton' and IsAltKeyDown() and cfg().charFlyout~=false then pcall(C.TogglePin,self:GetID()) end end)
   b:HookScript('OnEnter',function(self) C.flyHovers=(C.flyHovers or 0)+1;local ok,err=pcall(C.ShowFlyout,self);if not ok then C.flyError=err end end)
  end
 end
end
local hooked=false
local function hook()
 if hooked or not CharacterFrame then return end
 hooked=true
 pcall(hookSlots)
 CharacterFrame:HookScript('OnShow',function() wipe(cache);schedule() end)
 if PaperDollFrame then PaperDollFrame:HookScript('OnShow',schedule) end
 if _G.PaperDollItemSlotButton_Update then hooksecurefunc('PaperDollItemSlotButton_Update',schedule) end
end
local loader=CreateFrame('Frame')
loader:RegisterEvent('PLAYER_LOGIN');loader:RegisterEvent('ADDON_LOADED')
loader:SetScript('OnEvent',function() pcall(hook) end)

function C.Debug()
 local function p(t) print('|cffd2b077Trailbound char:|r '..t) end
 p('CharacterFrame='..tostring(CharacterFrame~=nil)..' shown='..tostring(CharacterFrame and CharacterFrame:IsShown())..' levelText='..tostring(_G.CharacterLevelText and _G.CharacterLevelText:GetText()))
 local api,equipped=nil,nil
 if GetAverageItemLevel then api,equipped=GetAverageItemLevel() end
 p('GetAverageItemLevel -> '..tostring(api)..' / '..tostring(equipped))
 local ok,v=pcall(averageLevel);p('computed -> '..tostring(v)..(ok and '' or ' (error)'))
 p('text created='..tostring(avgText~=nil)..' text="'..tostring(avgText and avgText:GetText())..'" visible='..tostring(C.holder and C.holder:IsVisible()))
 if C.lastError then p('last error: '..tostring(C.lastError)) end
end

function C.FlyoutDebug()
 local function p(t) print('|cffd2b077Trailbound flyout:|r '..t) end
 local found,hooked=0,0
 for _,name in ipairs(SLOTS) do local b=_G['Character'..name..'Slot'];if b then found=found+1;if b.trailboundFlyout then hooked=hooked+1 end end end
 p('slot buttons found '..found..', hooked '..hooked..', setting='..tostring(cfg().charFlyout)..', hovers seen='..tostring(C.flyHovers or 0))
 if C.flyError then p('last error: '..tostring(C.flyError)) end
 for _,id in ipairs({1,5,13,16}) do local ok,list=pcall(candidates,id);p('slot '..id..': '..(ok and (#list..' candidates') or ('error '..tostring(list)))) end
 p('flyout frame='..tostring(flyout~=nil)..' shown='..tostring(flyout and flyout:IsShown()))
end
