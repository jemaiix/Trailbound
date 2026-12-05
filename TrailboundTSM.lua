-- While a TradeSkillMaster window is open, make the matching Blizzard window (mail, profession or auction)
-- invisible so you are not looking at two of them. It is only faded, not closed, because TSM needs the
-- game's own window to stay open underneath. Anything Trailbound adds inside those windows fades with them.
-- Only the kind that matches is faded: a TSM mail window does not hide the profession window.
ForeverAssistTSM={Version='1.9.50'}
local T=ForeverAssistTSM
T.lastError=nil
local function cfg() return ForeverAssistPlay and ForeverAssistPlay.Settings and ForeverAssistPlay.Settings() or {} end
local KINDS={
 auction={'AuctionHouseFrame','AuctionFrame'},
 crafting={'ProfessionsFrame','TradeSkillFrame','CraftFrame'},
 mail={'MailFrame'},
}
local GRACE=.3
local faded={}    -- frame -> true while we hold it at alpha 0
local grace={}    -- frame -> time until which a freshly opened window stays hidden while TSM decides
local windows={}  -- TSM window frame -> {kind=..., at=time}
local lastScan=0
local hooked={}
local notTSM={}   -- frame -> time it was last judged not to be a TSM window (skipped for a while: scanning is costly)

-- TSM's windows are recognised by the "WoW UI" button in their title bar; the kind comes from their tab labels.
local function texts(frame,set,depth)
 if depth>9 then return end
 for _,region in ipairs({frame:GetRegions()}) do
  if region.GetText then local ok,t=pcall(region.GetText,region);if ok and type(t)=='string' then set[t]=true end end
 end
 for _,child in ipairs({frame:GetChildren()}) do
  if child.GetText then local ok,t=pcall(child.GetText,child);if ok and type(t)=='string' then set[t]=true end end
  texts(child,set,depth+1)
 end
end
local function kindOfWindow(frame)
 local set={}
 texts(frame,set,0)
 if not set['WoW UI'] then return nil,set end
 if set['Inbox'] and set['Send'] then return 'mail',set end
 if set['Shopping'] or set['Auctioning'] or set['Sniper'] or set['My Auctions'] then return 'auction',set end
 if set['Crafting'] and set['Gathering'] then return 'crafting',set end
 return 'unknown',set
end
local function candidate(f)
 if not f:IsVisible() then return false end
 local w,h=f:GetSize()
 return type(w)=='number' and type(h)=='number' and w>=300 and h>=200
end
local function refreshWindows(force)
 local now=GetTime()
 for w,info in pairs(windows) do
  local ok,vis=pcall(w.IsVisible,w)
  if not ok or not vis then windows[w]=nil
  elseif now-info.at>1 then local ok2,k=pcall(kindOfWindow,w);if ok2 and k then info.kind=k;info.at=now end end
 end
 if not force and now-lastScan<.5 then return end
 lastScan=now
 for _,f in ipairs({UIParent:GetChildren()}) do
  if not windows[f] and not (notTSM[f] and now-notTSM[f]<5) then
   local ok,hit=pcall(function() if candidate(f) then local k=kindOfWindow(f);return k or false end end)
   if not ok then T.lastError=hit
   elseif hit then windows[f]={kind=hit,at=now}
   elseif hit==false then notTSM[f]=now end
  end
 end
end
local function activeKinds()
 local on={}
 for _,info in pairs(windows) do if info.kind then on[info.kind]=true end end
 return on
end
local function anyBlizzardShown()
 for _,names in pairs(KINDS) do for _,n in ipairs(names) do local fr=_G[n];if fr and fr:IsShown() then return true end end end
end
local function setFade(frame,on)
 if not frame then return end
 if on then
  if frame:IsShown() then faded[frame]=true;if frame:GetAlpha()~=0 then frame:SetAlpha(0) end end
 elseif faded[frame] then faded[frame]=nil;frame:SetAlpha(1) end
end
local function apply()
 if cfg().tsmHide==false then
  for f in pairs(faded) do f:SetAlpha(1);faded[f]=nil end
  return
 end
 if anyBlizzardShown() then refreshWindows() else for w in pairs(windows) do local ok,vis=pcall(w.IsVisible,w);if not ok or not vis then windows[w]=nil end end end
 local on=activeKinds()
 local now=GetTime()
 for kind,names in pairs(KINDS) do
  for _,n in ipairs(names) do
   local fr=_G[n]
   if fr then
    local hold=on[kind] or (grace[fr] and grace[fr]>now and not next(windows))
    setFade(fr,hold)
   end
  end
 end
 for f in pairs(faded) do if not f:IsShown() then f:SetAlpha(1);faded[f]=nil end end
end
-- Hide a Blizzard window the moment it opens (no flash); it is released again if no TSM window appears.
local function hookFrames()
 for _,names in pairs(KINDS) do
  for _,n in ipairs(names) do
   local fr=_G[n]
   if fr and not hooked[fr] and fr.HookScript then
    hooked[fr]=true
    fr:HookScript('OnShow',function(self)
     if cfg().tsmHide==false then return end
     local loaded=(C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded('TradeSkillMaster')) or (IsAddOnLoaded and IsAddOnLoaded('TradeSkillMaster'))
     if not loaded then return end
     grace[self]=GetTime()+GRACE
     self:SetAlpha(0);faded[self]=true
    end)
   end
  end
 end
end
local clock=0
local f=CreateFrame('Frame')
f:SetScript('OnUpdate',function(_,elapsed)
 clock=clock+elapsed;if clock<.1 then return end;clock=0
 local ok,err=pcall(function() hookFrames();apply() end);if not ok then T.lastError=err end
end)
function T.Debug()
 local function p(t) print('|cffd2b077Trailbound TSM:|r '..t) end
 p('option='..tostring(cfg().tsmHide~=false))
 refreshWindows(true)
 local n=0
 for w,info in pairs(windows) do n=n+1;p('TSM window: '..(w:GetName() or 'unnamed')..' kind='..tostring(info.kind)) end
 if n==0 then p('No TSM window found. Open one and run this again.') end
 if T.lastError then p('last error: '..tostring(T.lastError)) end
 for kind,names in pairs(KINDS) do for _,nm in ipairs(names) do if _G[nm] then p(nm..' shown='..tostring(_G[nm]:IsShown())..' faded='..tostring(faded[_G[nm]]==true)) end end end
end
