-- Real team matching, self navigation and selected Rune execution. The
-- supplied map/rune/creep observations are explicit contract inputs.
local function read(p)local f=assert(io.open(p,'rb'));local s=f:read('*a'):gsub('\r\n','\n');f:close();return s end
local source=read('tests/test_team_rune_task.lua')
local fixture=assert(loadstring(source:sub(1,assert(source:find('\ndo\n',1,true))-1)..'\nreturn fixture'))()
local n=0;local function check(v,why)n=n+1;assert(v,why)end
local function scene(kind)
    local s,h,m,j,e=fixture();s.now=600;s.status[1]=1;s.type=kind
    h[2].x=-1550;h[4].x=-1500;h[5].x=-2200
    j.GetNearbyHeroes=function()return {}end;j.GetLaningAttackDamage=function()return 60 end
    j.GetLaningLastHitTarget=function()return nil,false,s.urgent end
    for _,hero in ipairs(h)do hero.GetNearbyTowers=function()return {}end end
    for _,env in ipairs(e)do
        env.RUNE_DOUBLEDAMAGE=20;env.RUNE_HASTE=21;env.RUNE_INVISIBILITY=22;env.RUNE_ILLUSION=23
        env.RUNE_WATER=24;env.RUNE_BOUNTY=25
        env.GetRuneType=function()check(not s.unseen,'rune type is never read through fog');return s.type end
    end
    return s,h,m,j,e
end
for _,kind in ipairs({20,21})do
    local s,h,m,j,e=scene(kind);h[2].creeps={{}}
    local c=m[2].Resolve(j,h[2],e[2])
    check(c and c.task.kind=='power' and c.task.runeType==kind,'visible Double Damage/Haste prefers an available mid over a nearer support')
    h[2].mode=7;m[2].Think(j,h[2],e[2]);check(h[2].orders[1][1]=='move','the existing selected executor actually starts the mid rune leg')
    h[2].x=-1000;s.now=600.3;m[2].Think(j,h[2],e[2])
    check(h[2].orders[#h[2].orders][1]=='pick','arrival uses the same bounded pickup executor')
end
for _,kind in ipairs({22,23})do
    local s,h,m,j,e=scene(kind);h[2].creeps={{}}
    check(not m[2].Resolve(j,h[2],e[2]),'Invisibility/Illusion cannot pull a busy mid off the wave')
    s.now=601;h[2].creeps={}
    check(m[2].Resolve(j,h[2],e[2])~=nil,'a genuine spare window permits the mid to collect Invisibility/Illusion')
end
do
    local s,h,m,j,e=scene(20);s.urgent=true
    check(not m[2].Resolve(j,h[2],e[2]),'even the preferred rune cannot cancel an immediate own last-hit reservation')
    h[2].windup=true;h[2].target={IsCreep=function()return true end,x=h[2].x}
    check(not m[2].Resolve(j,h[2],e[2]),'a real started creep windup is protected in public matching as well')
end
do
    local s,h,m,j,e=scene(21);h[2].dead=true
    local owners={}
    for i=1,5 do local c=m[i].Resolve(j,h[i],e[i]);if c then owners[#owners+1]=c.id end end
    check(#owners==1 and owners[1]>=3,'an unavailable mid does not abandon a safe power rune to the opponent')
end
do
    local s,h,m,j,e=scene(20);h[4].x=-1000
    check(m[4].Resolve(j,h[4],e[4])~=nil,'an in-range free denial does not summon a needless mid walk')
end
do
    local s,h,m,j,e=scene(22);s.unseen=true;s.status[1]=2;s.now=600.2
    for i=1,5 do m[i].Resolve(j,h[i],e[i])end
    check(true,'unknown rune scouting never reads an unseen rune type')
end
do
    local s,h,m,j,e=scene(24);s.now=120;s.status[1]=1
    local c=m[2].Resolve(j,h[2],e[2])
    check(c and c.task.kind=='water','two-minute river rune uses the same team resolver')
    s.now=121;h[2].x=-2000;h[2].creeps={{}}
    check(not m[2].Resolve(j,h[2],e[2]),'healthy unbottled mid does not abandon a wave for a distant water rune')
    h[2].FindItemSlot=function()return 0 end;s.now=121.2
    check(m[2].Resolve(j,h[2],e[2])~=nil,'a bottled mid retains the existing replenishment opportunity')
end
print('PASS: '..n..' power/water rune priority and actual execution checks')
