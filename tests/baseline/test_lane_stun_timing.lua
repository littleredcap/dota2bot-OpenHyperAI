local fixture=dofile('tests/baseline/patch742_fixture.lua')
local count,errors=0,{}
local function scene()
    local s=fixture('shadow_shaman')
    s.env.LANE_TOP,s.env.LANE_MID,s.env.LANE_BOT=1,2,3
    s.clock=314.33
    s.bot.GetAssignedLane=function()return s.lane or 3 end
    s.j.IsEndingLaneTrade=function()return false end
    s.j.IsDisabled=function(t)return t.stunned end
    s.j.CanStartOffensiveLaneChannel=function()return true end
    s.bot.level=5
    s.target=s.unit(330)
    s.target.name='npc_dota_hero_warlock'
    s.source=s.unit(200)
    s.source.team=2
    s.source.name='npc_dota_hero_skeleton_king'
    s.p={is_attack=false,location={x=162,y=0},caster=s.source,ability=s.ability('skeleton_king_hellfire_blast')}
    s.p.ability.level=2
    s.target.projectiles={s.p}
    s.going=true
    s.nearby={s.target}
    s.allies={s.bot,s.source}
    s.target.GetEstimatedDamageToTarget=function()return 100 end
    s.target.IsChanneling=function()return s.channel end
    s.w=s:activate('shadow_shaman_voodoo',1)
    s.e=s:activate('shadow_shaman_shackles',2)
    function s:check(expect)
        self.module.SkillsComplement()
        if not expect then assert(#self.actions==0,'unexpected '..tostring(self.actions[1]and self.actions[1][2]))
        else assert(#self.actions==1 and self.actions[1][2]==expect and self.actions[1][3]==self.target,'missing '..expect) end
    end
    return s
end
local function test(name,fn)
    local ok,err=pcall(fn,scene())
    if ok then count=count+1 else errors[#errors+1]=name..': '..tostring(err) end
end
local w,e='shadow_shaman_voodoo','shadow_shaman_shackles'
test('R358 314.33 hold both disables while a launched stun is 0.14s away',function(s)s:check()end)
test('reevaluate after flight and stun end without retaining a target',function(s)
    s:check();s.target.projectiles={};s.clock=314.50;s.target.stunned=true;s:check()
    s.clock=315.90;s.target.stunned=false;s:check(w)
end)
test('team fight does not spend a second control',function(s)s.fight=true;s:check()end)
test('no substitution of Shackles for Hex',function(s)s.w.castable=false;s:check()end)
test('no substitute in team fight',function(s)s.w.castable=false;s.fight=true;s:check()end)
test('ordinary Hex when no tracking projectile',function(s)s.target.projectiles={};s:check(w)end)
test('ordinary Shackles when available',function(s)s.w.castable=false;s.target.projectiles={};s:check(e)end)
test('current channel takes priority',function(s)s.channel=true;s:check(w)end)
test('interrupt the cast',function(s)s.target.casting=true;s:check(w)end)
test('interrupt with Shackles',function(s)s.channel=true;s.w.castable=false;s:check(e)end)
test('a normal attack is not a stun',function(s)s.p.is_attack=true;s:check(w)end)
test('a projectile with no ability cannot claim',function(s)s.p.ability=nil;s:check(w)end)
test('foreign projectile',function(s)s.source.team=3;s:check(w)end)
test('unseen caster',function(s)s.source.visible=false;s:check(w)end)
test('missing position',function(s)s.p.location=nil;s:check(w)end)
test('unknown speed',function(s)s.p.ability.special={blast_speed=0};s:check(w)end)
test('non-stun spell',function(s)s.p.ability=s.ability('warlock_shadow_word');s:check(w)end)
test('far projectile does not suppress immediate control',function(s)s.p.location.x=-120;s:check(w)end)
test('other lane',function(s)s.lane=2;s:check(w)end)
test('outside opening',function(s)s.clock=600;s:check(w)end)
test('spent mana does not invalidate a launched stun',function(s)s.source.mana=0;s:check()end)
test('a defensive Hex remains available',function(s)s.going=false;s.retreat=true;s.target.x=440;s:check(w)end)
print(string.format('Lane stun timing: %d passed, %d failed',count,#errors))
if #errors>0 then error(table.concat(errors,'\n'))end
