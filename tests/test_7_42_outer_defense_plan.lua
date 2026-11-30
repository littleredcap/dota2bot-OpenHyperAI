local defense = dofile('bots/FunLib/outer_defense_plan.lua')
local function d(key, deadline, priority, cover)
    return {key=key, deadline=deadline, priority=priority, coverUseful=cover}
end
local function c(option,id,key,role,eta,anchor,safe)
    return {option=option,id=id,key=key,role=role,readyIn=eta,anchor=anchor,safe=safe~=false}
end
local function f(now, demands, candidates)
    return {at=now,complete=true,demands=demands,candidates=candidates}
end
-- R102 19:59 and 21:21: same physical TP anchor appears in both
-- paths. Unlike live logs these inputs explicitly stipulate qualifications.
local t = 1281.4
local mid, bot = d('mid1',t+6,5,true), d('bot1',t+8,3,false)
local shaman = c('post-fight-shaman',2,'mid1','clear',3,'mid_t1')
local knight = c('planned-knight',4,'mid1','clear',3,'mid_t1')
local cover = c('knight-cover',4,'mid1','cover',3,'mid_t1')
local p = defense.Solve(t,f(t,{mid},{knight,shaman}))
assert(p.state=='ready' and #p.jobs==1 and p.jobs[1].option==shaman.option)
p = defense.Solve(t,f(t,{mid},{cover,shaman}))
assert(#p.jobs==2 and p.jobs[2].readyAt==t+5)
p = defense.Solve(t,f(t,{mid},{shaman,cover}))
assert(#p.jobs==2 and p.jobs[1].id==2 and p.jobs[2].id==4)
mid.deadline=t+4
p = defense.Solve(t,f(t,{mid},{shaman,cover}))
assert(#p.jobs==1 and p.rejected[cover.option]=='misses-deadline')
mid.deadline=t+6
local x = f(t,{mid,bot},{shaman,cover,c('bot-knight',4,'bot1','clear',5,'bot_t1')})
p = defense.Solve(t,x)
assert(#p.jobs==2 and p.jobs[2].key=='bot1' and p.rejected[cover.option]=='committed')
x = f(t,{mid,bot},{c('mid-sniper',0,'mid1','clear',3,'mid_t1',false),c('bot-sniper',0,'bot1','clear',4,'bot_t1')})
p = defense.Solve(t,x)
assert(p.rejected['mid-sniper']=='unsafe-or-unverified' and p.jobs[1].key=='bot1')
x.locked={[0]='retreat'}
p = defense.Solve(t,x)
assert(#p.jobs==0 and p.rejected['bot-sniper']=='protected-action')
x = f(t,{mid},{shaman})
x.bookings={{anchor='mid_t1',id=1,untilTime=t+3}}
assert(defense.Solve(t,x).jobs[1].readyAt==t+5)
x.bookings[2]={anchor='mid_t1',id=0,untilTime=t+1}
assert(defense.Solve(t,x).rejected[shaman.option]=='anchor-saturated')
x.bookings=nil
x.incumbents={{key='mid1',role='clear',id=1,untilTime=t+1,valid=true}}
assert(#defense.Solve(t,x).jobs==0)
assert(defense.Solve(t+1,x).jobs[1].id==2)
x.incumbents[2]={key='mid1',role='clear',id=0,untilTime=t+1,valid=true}
assert(defense.Solve(t,x).state=='incomplete')
x.incumbents=nil
assert(defense.Solve(t-0.1,x).state=='incomplete')
assert(defense.Solve(t+1.6,x).state=='incomplete')
x.complete=false
assert(#defense.Solve(t,x).jobs==0)
-- The best mid ETA belongs to the only available bottom clearer.
local midFast=c('mid-fast',0,'mid1','clear',3,'mid_t1')
local midOther=c('mid-other',2,'mid1','clear',4,'mid_t1')
local botOnly=c('bot-only',0,'bot1','clear',5,'bot_t1')
p=defense.Solve(t,f(t,{bot,mid},{midFast,botOnly,midOther}))
assert(#p.jobs==2 and p.jobs[1].id==2 and p.jobs[2].option=='bot-only')
print('PASS: outer defense planner applies shared TP cost, protected actions and exclusive tower seats')
