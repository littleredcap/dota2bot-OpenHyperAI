-- Exercise real skill-name mapping (including a hidden innate) and the
-- production purchasing queue. A duplicate Tango in a plain list is not
-- equivalent to a quantity-bearing opening bundle.
local function read(p)local f=assert(io.open(p,'rb'));local s=f:read('*a'):gsub('\r\n','\n');f:close();return s end
local a=read('tests/test_7_42_ability_parameters.lua')
local loadHero=assert(loadstring(a:sub(1,assert(a:find('\nlocal j = {',1,true))-1)..'\nreturn loadHero'))()
local p=read('tests/test_7_42_purchase_queue.lua')
local purchase=assert(loadstring(p:sub(1,assert(p:find('\ndo\n',1,true))-1)..'\nreturn fixture'))()
local n=0;local function check(v,why)n=n+1;assert(v,why)end
local no=function()return false end
local expected={
    skeleton_king={'pos_1',{1,3,1,2,1,6,1}},
    dragon_knight={'pos_3',{2,3,1,1,1,6,1}},
    warlock={'pos_4',{2,1,2,1,2,6,2}},
    shadow_shaman={'pos_5',{3,1,1,2,1,6,1}},
    sniper={'pos_2',{2,3,2,1,2,6,2}},
}
local names={
    skeleton_king={'skeleton_king_hellfire_blast','skeleton_king_vampiric_spirit','skeleton_king_mortal_strike'},
    dragon_knight={'dragon_knight_breathe_fire','dragon_knight_dragon_tail','dragon_knight_wyrms_wrath'},
    warlock={'warlock_fatal_bonds','warlock_shadow_word','warlock_upheaval'},
    shadow_shaman={'shadow_shaman_ether_shock','shadow_shaman_voodoo','shadow_shaman_shackles'},
    sniper={'sniper_shrapnel','sniper_headshot','sniper_take_aim'},
}
local plans={}
for hero,profile in pairs(expected)do
    local x=loadHero(hero,{},{},{},nil,profile[1]);plans[hero]=x.sBuyList
    local slots={};for i=1,3 do slots[i-1]=names[hero][i]end
    slots[3],slots[4],slots[5],slots[6]='generic_hidden','generic_hidden',hero..'_ultimate',hero..'_innate'
    local b={GetUnitName=function()return 'npc_dota_hero_'..hero end}
    b.GetAbilityInSlot=function(_,slot)
        local name=slots[slot] or 'generic_hidden'
        return {GetName=function()return name end,GetBehavior=function()return slot==6 and 64 or 0 end,
            IsHidden=function()return slot==6 end,IsUltimate=function()return slot==5 end,IsTalent=no}
    end
    local e=setmetatable({GetScriptDirectory=function()return 'bots'end,GetBot=function()return b end,
        require=function()return {AbilityBehaviorHasFlag=function(value,flag)return math.floor(value/flag)%2==1 end}end}, {__index=_G})
    local skill=setfenv(assert(loadfile('bots/FunLib/aba_skill.lua')),e)()
    local mapped=skill.GetSkillList(skill.GetAbilityList(b),x.sSkillList,{}, {})
    for level,index in ipairs(profile[2])do
        check(mapped[level]==slots[index-1],hero..' learns the intended actual spell at level '..level)
    end
end
for _,hero in ipairs({'warlock','shadow_shaman'})do
    local tick,orders=purchase(plans[hero],{time=-90,gold=10000})
    for i=1,7 do tick()end
    local tangos=0;for _,order in ipairs(orders)do if order[2]=='item_tango'then tangos=tangos+1 end end
    check(tangos==2,hero..' actually purchases both starting Tango stacks through the real queue')
    check(orders[1][2]=='item_tango' and orders[2][2]=='item_tango',hero..' does not deduplicate its second starting stack')
end
print('PASS: '..n..' actual opening skill mapping and purchase-quantity checks')
