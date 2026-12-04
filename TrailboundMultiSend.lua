-- Right-click an item in your bags while a trade or the mail send tab is open: click the same spot again
-- and the next copy of that item is added too, so you do not have to hunt for each stack.
ForeverAssistMultiSend={Version='1.9.41'}
local M=ForeverAssistMultiSend
local function cfg() return ForeverAssistPlay and ForeverAssistPlay.Settings and ForeverAssistPlay.Settings() or {} end
local function safe(v) return not issecretvalue or not issecretvalue(v) end
local last  -- {bag,slot,id,time}
local busy=false

local function context()
 if TradeFrame and TradeFrame:IsShown() then return 'trade' end
 if SendMailFrame and SendMailFrame:IsShown() and MailFrame and MailFrame:IsShown() then return 'mail' end
end
local function info(bag,slot)
 local f=C_Container and C_Container.GetContainerItemInfo or GetContainerItemInfo
 if not f then return end
 local ok,item=pcall(f,bag,slot)
 if ok and type(item)=='table' then return item end
end
local function freeTradeSlot()
 for i=1,6 do
  local ok,name=pcall(GetTradePlayerItemInfo,i)
  if ok and not name then return i end
 end
end
local function mailItem(i)
 local f=C_SendMail and C_SendMail.GetSendMailItem or GetSendMailItem
 if not f then return true end
 local ok,name=pcall(f,i);return ok and name
end
local function freeMailSlot()
 local max=ATTACHMENTS_MAX_SEND or 12
 for i=1,max do if not mailItem(i) then return i end end
end
local function place(kind,bag,slot)
 local free=kind=='trade' and freeTradeSlot() or freeMailSlot()
 if not free then return false end
 local pickup=C_Container and C_Container.PickupContainerItem or PickupContainerItem
 ClearCursor();pickup(bag,slot)
 if not (CursorHasItem and CursorHasItem()) then ClearCursor();return false end
 if kind=='trade' then ClickTradeButton(free)
 else
  local click=C_SendMail and C_SendMail.ClickSendMailItemButton or ClickSendMailItemButton
  click(free)
 end
 ClearCursor()
 return true
end
local function nextCopy(id,skipBag,skipSlot)
 local num=C_Container and C_Container.GetContainerNumSlots or GetContainerNumSlots
 for bag=0,(NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4) do
  for slot=1,(num(bag) or 0) do
   if not (bag==skipBag and slot==skipSlot) then
    local item=info(bag,slot)
    if item and not item.isLocked and item.itemID==id then return bag,slot end
   end
  end
 end
end
local function onUse(bag,slot)
 if busy or cfg().multiSend==false then return end
 local kind=context();if not kind then last=nil;return end
 if type(bag)~='number' or type(slot)~='number' then return end
 local item=info(bag,slot)
 local same=last and last.bag==bag and last.slot==slot and GetTime()-last.time<60
 if item and not item.isLocked then
  -- Blizzard moves this stack with the click. Remember it.
  last={bag=bag,slot=slot,id=item.itemID,time=GetTime()}
  return
 end
 if item and not same then last={bag=bag,slot=slot,id=item.itemID,time=GetTime()};return end
 -- The spot is empty or still locked after the first click: the player is clicking it again.
 if same then
  local nb,ns=nextCopy(last.id,bag,slot)
  if nb then
   busy=true;local ok=pcall(place,kind,nb,ns);busy=false
   if ok then last.time=GetTime() end
  end
 end
end
local function install()
 if M.installed then return end
 M.installed=true
 if C_Container and C_Container.UseContainerItem then hooksecurefunc(C_Container,'UseContainerItem',onUse) end
 if _G.UseContainerItem then hooksecurefunc('UseContainerItem',onUse) end
end
local f=CreateFrame('Frame');f:RegisterEvent('PLAYER_LOGIN');f:RegisterEvent('TRADE_CLOSED');f:RegisterEvent('MAIL_CLOSED')
f:SetScript('OnEvent',function(_,event) if event=='PLAYER_LOGIN' then pcall(install) else last=nil end end)
