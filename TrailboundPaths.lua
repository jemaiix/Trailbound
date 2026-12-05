-- Suggested leveling path shown beside the talent window (N) for characters below the maximum level.
-- The icon cells are in Media/Paths and the per-level icons in TrailboundPathData.lua. EDIT THE PATHS TABLE BELOW to change which picture belongs to which class/build.
ForeverAssistPaths={Version='1.9.50'}
local P=ForeverAssistPaths
local function cfg() return ForeverAssistPlay and ForeverAssistPlay.Settings and ForeverAssistPlay.Settings() or {} end
-- Icons per level come from ForeverAssistPathData (TrailboundPathData.lua); the icon cells are in Media/Paths/iconsNN.tga.
local DATA=ForeverAssistPathData or {}

-- Each class lists its builds; a build lists one picture, or several stages ({from level, picture}).
local PATHS={
 ROGUE={{name='Combat',stages={{10,1}}}},
 DRUID={{name='Feral',stages={{10,2}}}},
 HUNTER={{name='Beast Mastery',stages={{10,3}}}},
 MAGE={{name='Arcane',stages={{10,4}}},{name='Frost AoE',stages={{10,10}}},{name='Frost',stages={{10,11}}}},
 PALADIN={{name='Retribution',stages={{10,5}}}},
 PRIEST={{name='Shadow',stages={{10,6},{40,13}}}},
 SHAMAN={{name='Enhancement',stages={{10,7}}}},
 WARRIOR={{name='Protection',stages={{10,12}}}},
 WARLOCK={{name='Affliction',stages={{10,8}}},{name='Demonology',stages={{10,9}}}},
}
local ATLAS='Interface/AddOns/Trailbound/Media/Paths/icons%02d'
local COLS,CELL,STEP,SOURCE=17,30,34,34
local TALENT_FRAMES={'PlayerTalentFrame','TalentFrame','ClassTalentFrame','PlayerSpellsFrame'}

local panel,body,toggle,legend,icons,title,specButtons,stageButtons,levelText
local function maxLevel() return GetMaxPlayerLevel and GetMaxPlayerLevel() or 60 end
local function classToken() local _,token=UnitClass('player');return token end
local function builds() return PATHS[classToken()] end
-- The legacy talent "Talented" (max 5 ranks) gives one talent point per rank starting earlier (level 5 instead of 10).
local function scanTalents()
 local tabs,talented,found={},nil,false
 local ok,count=pcall(function() return GetNumTalentTabs and GetNumTalentTabs() end)
 if not ok or type(count)~='number' or count<1 then return tabs,talented,found end
 for t=1,count do
  local ok2,name,_,pts=pcall(GetTalentTabInfo,t)
  if ok2 and type(pts)=='number' and not (issecretvalue and issecretvalue(pts)) then found=true;tabs[#tabs+1]={name=name,points=pts} end
  if GetNumTalents and GetTalentInfo then
   local okn,num=pcall(GetNumTalents,t)
   if okn and type(num)=='number' then
    for i=1,num do
     local oki,tname,_,_,_,rank=pcall(GetTalentInfo,t,i)
     if oki and tname=='Talented' and type(rank)=='number' then talented=rank end
    end
   end
  end
 end
 return tabs,talented,found
end
-- Reads the Talented rank from the Legacy system (Y window). The Forever client has no documented Legacy API, so this looks
-- through the Legacy related read-only functions the client exposes and picks the record named "Talented".
local RANK_KEYS={'rank','ranks','currentRank','curRank','points','pointsSpent','spent','activeRank','purchasedRanks'}
local legacyCache={}
local function numberOf(v) if type(v)=='number' and not (issecretvalue and issecretvalue(v)) then return v end end
local function findTalented(value,depth,budget)
 if type(value)~='table' or depth>4 or budget.n<=0 then return nil end
 budget.n=budget.n-1
 local name=value.name or value.talentName or value.perkName or value.title
 if type(name)=='string' and name=='Talented' then
  for _,key in ipairs(RANK_KEYS) do local n=numberOf(value[key]);if n then return n,key end end
 end
 for _,child in pairs(value) do
  if type(child)=='table' then local n,k=findTalented(child,depth+1,budget);if n then return n,k end end
 end
end
local function legacyFunctions()
 local list={}
 for key,value in pairs(_G) do
  if type(key)=='string' and key:find('Legacy',1,true) then
   if type(value)=='function' and key:match('^Get') then list[#list+1]={name=key,fn=value}
   elseif type(value)=='table' and not value.GetObjectType then
    for fname,f in pairs(value) do
     if type(fname)=='string' and type(f)=='function' and (fname:match('^Get') or fname:match('^Is')) then list[#list+1]={name=key..'.'..fname,fn=f} end
    end
   end
  end
 end
 table.sort(list,function(x,y) return x.name<y.name end)
 return list
end
local function detectLegacyTalented()
 local now=GetTime and GetTime() or 0
 if legacyCache.at and now-legacyCache.at<5 then return legacyCache.rank,legacyCache.source end
 legacyCache.at=now;legacyCache.rank,legacyCache.source=nil,nil
 for _,entry in ipairs(legacyFunctions()) do
  for _,arg in ipairs({'none',1,2,3}) do
   local ok,result
   if arg=='none' then ok,result=pcall(entry.fn) else ok,result=pcall(entry.fn,arg) end
   if ok and type(result)=='table' then
    local n,key=findTalented(result,0,{n=3000})
    if n then legacyCache.rank,legacyCache.source=n,entry.name..(arg=='none' and '()' or '('..arg..')')..'.'..key;return n,legacyCache.source end
   end
  end
 end
end
P.LegacyFunctions=legacyFunctions
local function talentedRanks()
 local _,rank=scanTalents()
 if type(rank)=='number' then return rank,'talent tree' end
 local legacy,source=detectLegacyTalented()
 if type(legacy)=='number' then return legacy,'Legacy '..source end
 local manual=cfg().talentedRanks
 if type(manual)=='number' then return manual,'manual' end
 return 0,'not found'
end
P.TalentedRanks=talentedRanks
-- Talent points spent (next talent to take = this many points into the path).
-- Uses the talent trees if the client reports them, otherwise points earned minus unspent points.
local function spentPoints()
 local tabs,talented,found=scanTalents()
 if found then
  local total=0;for _,tab in ipairs(tabs) do total=total+tab.points end
  if total>0 or talented then return total,tabs end
 end
 local level=UnitLevel('player') or 1
 local earned=math.max(0,level-9+(talentedRanks()))
 local unspent=GetUnspentTalentPoints and select(2,pcall(GetUnspentTalentPoints))
 if type(unspent)=='number' and not (issecretvalue and issecretvalue(unspent)) then return math.max(0,earned-unspent),tabs end
 return earned,tabs
end
P.SpentPoints=spentPoints
local function chosen()
 local list=builds();if not list then return end
 local store=cfg();store.pathChoice=store.pathChoice or {}
 local index=store.pathChoice[classToken()]
 if type(index)~='number' or not list[index] then
  index=1
  -- No saved choice yet: pick the build whose name matches the talent tree with the most points.
  local total,tabs=spentPoints()
  if total and total>0 then
   local best
   for _,tab in ipairs(tabs) do if type(tab.name)=='string' and (not best or tab.points>best.points) then best=tab end end
   if best then for i,entry in ipairs(list) do if entry.name:lower():sub(1,#best.name)==best.name:lower() then index=i;break end end end
  end
 end
 return list[index],index
end
local function stageFor(build,level)
 local pick=build.stages[1]
 for _,stage in ipairs(build.stages) do if level>=stage[1] then pick=stage end end
 return pick
end
local note
local function setCollapsed(value)
 cfg().pathCollapsed=value and true or false
 P.Refresh()
end
local function build()
 if panel then return end
 panel=CreateFrame('Frame','TrailboundLevelingPath',UIParent,'BackdropTemplate')
 panel:SetFrameStrata('DIALOG');panel:SetSize(400,60);panel:Hide()
 panel:SetBackdrop({bgFile='Interface/Buttons/WHITE8X8',edgeFile='Interface/Buttons/WHITE8X8',edgeSize=1})
 panel:SetBackdropColor(.05,.05,.07,.95);panel:SetBackdropBorderColor(.35,.3,.2,1)
 body=CreateFrame('Frame',nil,panel);body:SetAllPoints()
 title=panel:CreateFontString(nil,'OVERLAY','GameFontNormal');title:SetPoint('TOPLEFT',10,-9);title:SetText('Suggested leveling path')
 toggle=CreateFrame('Button',nil,panel,'UIPanelButtonTemplate');toggle:SetSize(54,20);toggle:SetPoint('TOPRIGHT',-6,-5)
 toggle:SetScript('OnClick',function() setCollapsed(not cfg().pathCollapsed) end)
 levelText=panel:CreateFontString(nil,'OVERLAY','GameFontHighlightSmall');levelText:SetPoint('RIGHT',toggle,'LEFT',-8,0)
 legend=body:CreateFontString(nil,'OVERLAY','GameFontDisableSmall');legend:SetJustifyH('LEFT')
 note=body:CreateFontString(nil,'OVERLAY','GameFontHighlight');note:SetPoint('TOPLEFT',10,-34);note:SetWidth(360);note:SetJustifyH('LEFT')
 icons,specButtons,stageButtons={}, {}, {}
end
local function makeButton(list,index,text,onClick,x,y)
 local b=list[index]
 if not b then
  b=CreateFrame('Button',nil,body,'UIPanelButtonTemplate');b:SetHeight(20);list[index]=b
 end
 b:SetText(text);b:SetWidth(math.max(60,(b:GetFontString() and b:GetFontString():GetStringWidth() or 50)+18))
 b:ClearAllPoints();b:SetPoint('TOPLEFT',panel,'TOPLEFT',x,y);b:SetScript('OnClick',onClick);b:Show()
 return b
end
local function place(frame)
 panel:ClearAllPoints()
 local width,screen=panel:GetWidth(),UIParent:GetWidth()
 local right,left=frame:GetRight(),frame:GetLeft()
 if right and right+width+8<=screen then panel:SetPoint('TOPLEFT',frame,'TOPRIGHT',6,0)
 elseif left and left-width-8>=0 then panel:SetPoint('TOPRIGHT',frame,'TOPLEFT',-6,0)
 else panel:SetPoint('TOP',frame,'BOTTOM',0,-6) end
end
-- One icon of the path: the talent art for that level, the level number, and a tooltip.
local function pathIcon(index)
 local b=icons[index]
 if b then return b end
 b=CreateFrame('Frame',nil,body);b:SetSize(CELL,CELL);b:EnableMouse(true)
 b.edge=b:CreateTexture(nil,'BORDER');b.edge:SetPoint('TOPLEFT',-2,2);b.edge:SetPoint('BOTTOMRIGHT',2,-2);b.edge:SetColorTexture(0,0,0,1)
 b.tex=b:CreateTexture(nil,'ARTWORK');b.tex:SetAllPoints()
 b.badge=b:CreateTexture(nil,'OVERLAY');b.badge:SetColorTexture(.03,.03,.05,1);b.badge:SetSize(19,13);b.badge:SetPoint('BOTTOMRIGHT')
 b.num=b:CreateFontString(nil,'OVERLAY');b.num:SetFont(STANDARD_TEXT_FONT or 'Fonts/FRIZQT__.TTF',9,'OUTLINE');b.num:SetPoint('CENTER',b.badge,'CENTER',0,0)
 b:SetScript('OnEnter',function(self)
  GameTooltip:SetOwner(self,'ANCHOR_RIGHT')
  GameTooltip:AddLine('Level '..self.level,1,1,1)
  if self.total>1 then GameTooltip:AddLine('Point '..self.rank..' of '..self.total..' in this talent',.9,.8,.5) else GameTooltip:AddLine('1 point in this talent',.9,.8,.5) end
  if self.total>1 then GameTooltip:AddLine('Taken at levels '..self.span,.7,.7,.7) end
  GameTooltip:AddLine(self.state,self.stateR,self.stateG,self.stateB)
  GameTooltip:Show()
 end)
 b:SetScript('OnLeave',function() GameTooltip:Hide() end)
 icons[index]=b
 return b
end
local function refresh()
 if not panel then return end
 local level=UnitLevel('player') or 1
 local list=builds()
 local collapsed=cfg().pathCollapsed==true
 toggle:SetText(collapsed and 'Show' or 'Hide')
 body:SetShown(not collapsed)
 local spent=spentPoints()
 levelText:SetText(level>=10 and ('Level '..level..(spent and ('  -  '..spent..' points') or '')) or 'Talents start at level 10')
 for _,b in ipairs(specButtons) do b:Hide() end
 for _,b in ipairs(stageButtons) do b:Hide() end
 for _,b in ipairs(icons) do b:Hide() end
 legend:Hide();note:Hide()
 local fullWidth=COLS*STEP+14
 if collapsed then panel:SetSize(math.max(300,title:GetStringWidth()+levelText:GetStringWidth()+90),30);return end
 if not list then
  note:SetText('There is no suggested leveling path for '..tostring((UnitClass('player')))..' yet.');note:Show()
  panel:SetSize(400,66);return
 end
 local pick,index=chosen()
 local stage=stageFor(pick,level)
 if P.forceStage and pick.stages[P.forceStage] then stage=pick.stages[P.forceStage] end
 local seq=DATA[stage[2]]
 if not seq then panel:Hide();return end
 local x=10
 if #list>1 then
  for i,entry in ipairs(list) do
   local b=makeButton(specButtons,i,entry.name,function() local store=cfg();store.pathChoice=store.pathChoice or {};store.pathChoice[classToken()]=i;P.Refresh() end,x,-32)
   b:SetEnabled(i~=index);x=x+b:GetWidth()+4
  end
 end
 local sx=10
 if #pick.stages>1 then
  for i,st in ipairs(pick.stages) do
   local label=(i<#pick.stages) and ('Level '..st[1]..' - '..(pick.stages[i+1][1]-1)) or ('Level '..st[1]..' and up (after respec)')
   local b=makeButton(stageButtons,i,label,function() P.forceStage=i;P.Refresh() end,sx,-32-(#list>1 and 24 or 0))
   b:SetEnabled(not (stage==st));sx=sx+b:GetWidth()+4
  end
 end
 local top=34+((#list>1) and 24 or 0)+((#pick.stages>1) and 24 or 0)+8
 -- Which talent the outline marks: the one for the latest spent point, or the next one when points are unspent.
 local unspent=GetUnspentTalentPoints and select(2,pcall(GetUnspentTalentPoints))
 if type(unspent)~='number' or (issecretvalue and issecretvalue(unspent)) then unspent=0 end
 local current=spent and (unspent>0 and spent or math.max(spent-1,0)) or (level-10)
 -- Group the levels by icon so a tooltip can say which point of which talent a level is.
 local levelsOf={}
 for i,cell in ipairs(seq) do levelsOf[cell]=levelsOf[cell] or {};levelsOf[cell][#levelsOf[cell]+1]=9+i end
 local seen={}
 for i,cell in ipairs(seq) do
  local b=pathIcon(i)
  local row,col=math.floor((i-1)/COLS),(i-1)%COLS
  b:ClearAllPoints();b:SetPoint('TOPLEFT',panel,'TOPLEFT',12+col*STEP,-(top+row*STEP))
  b.tex:SetTexture(ATLAS:format(stage[2]))
  b.tex:SetTexCoord((cell*SOURCE+.5)/1024,((cell+1)*SOURCE-.5)/1024,.5/64,(SOURCE-.5)/64)
  seen[cell]=(seen[cell] or 0)+1
  b.level=9+i;b.rank=seen[cell];b.total=#levelsOf[cell]
  local lv=levelsOf[cell];b.span=lv[1]..' to '..lv[#lv]
  if #lv<=5 then b.span=table.concat(lv,', ') end
  b.num:SetText(b.level)
  local idx=i-1
  if idx==current then
   b.edge:SetColorTexture(0,1,.2,1);b.tex:SetVertexColor(1,1,1);b.state='Your current talent';b.stateR,b.stateG,b.stateB=0,1,.3
  elseif idx<current then
   b.edge:SetColorTexture(0,0,0,1);b.tex:SetVertexColor(.55,.55,.55);b.state='Already taken';b.stateR,b.stateG,b.stateB=.6,.6,.6
  else
   b.edge:SetColorTexture(0,0,0,1);b.tex:SetVertexColor(1,1,1);b.state='Coming up';b.stateR,b.stateG,b.stateB=.9,.9,.9
  end
  b:Show()
 end
 local rows=math.ceil(#seq/COLS)
 legend:ClearAllPoints();legend:SetPoint('TOPLEFT',panel,'TOPLEFT',12,-(top+rows*STEP+2))
 legend:SetText('Green outline = your current talent, dimmed = already taken. Hover an icon for details.');legend:Show()
 panel:SetSize(fullWidth,top+rows*STEP+22)
end
function P.Refresh() pcall(refresh) end

local function talentFrame()
 for _,name in ipairs(TALENT_FRAMES) do
  local frame=_G[name]
  if frame and frame.IsShown and frame:IsShown() then
   -- The combined spells window holds several tabs; only follow it while its talent page is open.
   if name~='PlayerSpellsFrame' or not frame.TalentsFrame or frame.TalentsFrame:IsShown() then return frame end
  end
 end
end
function P.Debug()
 local function say(t) print('|cffd2b077Trailbound path:|r '..t) end
 local level=UnitLevel('player') or 0
 say('class='..tostring(classToken())..' level='..level..' max='..maxLevel()..' setting='..tostring(cfg().levelPath~=false)..' hasPath='..tostring(builds()~=nil)..' pointsSpent='..tostring((spentPoints())))
 local rank,source=talentedRanks()
 say('Talented ranks='..rank..' ('..source..') tabsApi='..tostring(GetNumTalentTabs~=nil)..' talentInfoApi='..tostring(GetTalentInfo~=nil)..' unspentApi='..tostring(GetUnspentTalentPoints~=nil)..' unspent='..tostring(GetUnspentTalentPoints and select(2,pcall(GetUnspentTalentPoints))))
 for _,name in ipairs(TALENT_FRAMES) do
  local frame=_G[name]
  say(name..': '..(frame and ('exists, shown='..tostring(frame:IsShown())) or 'not found'))
 end
 local names={};for _,e in ipairs(legacyFunctions()) do names[#names+1]=e.name end
 say('Legacy functions found: '..(#names>0 and table.concat(names,', ',1,math.min(#names,40)) or 'none'))
 local frames={};for key,value in pairs(_G) do if type(key)=='string' and key:find('Legacy',1,true) and type(value)=='table' then frames[#frames+1]=key end end;table.sort(frames)
 say('Legacy globals: '..(#frames>0 and table.concat(frames,', ',1,math.min(#frames,40)) or 'none'))
 say('panel='..(panel and ('created, shown='..tostring(panel:IsShown())) or 'not created yet'))
end
-- Read-only polling: nothing is hooked on Blizzard frames, so nothing here can taint the talent window.
local watcher=CreateFrame('Frame')
local clock,lastShown,lastLevel,lastSpent=0
watcher:SetScript('OnUpdate',function(_,elapsed)
 clock=clock+elapsed;if clock<.25 then return end;clock=0
 local frame=cfg().levelPath~=false and (UnitLevel('player') or 1)<maxLevel() and talentFrame()
 if frame then
  build()
  if not panel:IsShown() or lastShown~=frame or lastLevel~=UnitLevel('player') or lastSpent~=spentPoints() then
   lastShown,lastLevel,lastSpent=frame,UnitLevel('player'),spentPoints();P.forceStage=nil;refresh();place(frame);panel:Show()
  end
 elseif panel and panel:IsShown() then panel:Hide();lastShown=nil end
end)
