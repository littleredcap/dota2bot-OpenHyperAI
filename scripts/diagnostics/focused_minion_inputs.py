"""Reversible, bounded observations of the original visible threat inputs.
Only diagnostic output reads unit/ability names; no extra stats or cooldowns.
"""
import hashlib

def instrument(text, include_edits=False):
    text=text.replace('\r\n','\n');original=text;edits=[]
    assert 'xyPhysicalRows' not in text,'diagnostic already applied'
    def swap(before,after,count=1):
        nonlocal text
        assert text.count(before)==count,(before,text.count(before),count)
        text=text.replace(before,after);edits.append((before,after,count))
    start='function J.GetVisibleThreatBudget(bot, horizon, landingDeadline, laneBudget)\n'
    if start not in text:
        start=start.replace("laneBudget)", "laneBudget, returnTarget)")
    helper="""    -- Frozen read-only trace. Name queries below are auxiliary identity
    -- labels, never inputs to the budget. All numeric values are originals.
    local xyPhysicalRows,xyZeroSpells
    local xyAt
    if bot.xingyiPhysicalInputTrace==true and not landingDeadline and (horizon==nil or horizon==3) then
        xyAt=DotaTime()
        local old=bot.xyPhysicalInputAt
        if xyAt>=0 and xyAt<=615 and (not old or xyAt<old or xyAt-old>=1) then
            xyPhysicalRows={};xyZeroSpells={}
        end
    end
    local function xyValue(value,row,key)
        if row then row[key]=value end
        return value
    end
"""
    swap(start,start+helper)
    timed='local function attackDamage(source, window, startsAt)' in text
    if timed:
        swap('local function attackDamage(source, window, startsAt)','local function attackDamage(source, window, startsAt, xyPhysicalRow)')
    else:
        swap('local function attackDamage(source, window)','local function attackDamage(source, window, xyPhysicalRow)')
    swap('if source:IsDisarmed() then return 0 end','if xyValue(source:IsDisarmed(),xyPhysicalRow,"disarmed") then return 0 end')
    swap('local distance = GetUnitToUnitDistance(bot, source)','local distance = xyValue(GetUnitToUnitDistance(bot, source),xyPhysicalRow,"distance")')
    swap('local contact,known=J.GetAttackContactRange(source,bot)','local contact,known=J.GetAttackContactRange(source,bot)\n        if xyPhysicalRow then xyPhysicalRow.contact=contact;xyPhysicalRow.knownContact=known end')
    swap('local speed = math.max(1, source:GetCurrentMovementSpeed())','local speed = math.max(1, xyValue(source:GetCurrentMovementSpeed(),xyPhysicalRow,"move"))')
    swap('local travel = reach/speed + source:GetAttackPoint()','local travel = reach/speed + xyValue(source:GetAttackPoint(),xyPhysicalRow,"point")')
    swap('local interval = math.max(0.2, source:GetSecondsPerAttack())','local interval = math.max(0.2, xyValue(source:GetSecondsPerAttack(),xyPhysicalRow,"interval"))')
    if timed:
        swap('hits*source:GetAttackDamage()+guaranteed*extra','hits*xyValue(source:GetAttackDamage(),xyPhysicalRow,"attack")+guaranteed*extra')
    else:
        swap('return bot:GetActualIncomingDamage(hits*source:GetAttackDamage(), DAMAGE_TYPE_PHYSICAL)','return bot:GetActualIncomingDamage(hits*xyValue(source:GetAttackDamage(),xyPhysicalRow,"attack"), DAMAGE_TYPE_PHYSICAL)')
    before='local projectiles = bot:GetIncomingTrackingProjectiles() or {}\n    local linear=linearFireBudget'
    extra='\n    local xyIncoming={}\n    if xyPhysicalRows then for _,shot in pairs(projectiles) do if shot.caster then xyIncoming[shot.caster]=true end end end'
    swap(before,before.replace('\n    local linear=',extra+'\n    local linear='))
    swap('local function addFocusedMinions(list)','local function addFocusedMinions(list, xyCatalogue)')
    before='''        for _,unit in pairs(list) do
            if unit ~= nil and not counted[unit] and not unit:IsNull() and unit:CanBeSeen() and J.IsValid(unit)
                and not unit:IsHero() and unit:GetTeam()~=bot:GetTeam()
                and GetUnitToUnitDistance(bot,unit)<=1200 then'''
    after='''        for _,unit in pairs(list) do
            local xyRow=xyPhysicalRows and {unit=unit,catalogue=xyCatalogue}
            if unit ~= nil and not counted[unit] and not unit:IsNull() and xyValue(unit:CanBeSeen(),xyRow,"visible") and xyValue(J.IsValid(unit),xyRow,"valid")
                and not xyValue(unit:IsHero(),xyRow,"hero") and xyValue(unit:GetTeam(),xyRow,"team")~=bot:GetTeam()
                and xyValue(GetUnitToUnitDistance(bot,unit),xyRow,"distance")<=1200 then
                if xyRow then xyRow.accepted=true end'''
    swap(before,after)
    swap('local focused = hasOwnAttackTarget(bot,unit)','local focused = hasOwnAttackTarget(bot,unit)\n                if xyRow then xyRow.focused=focused end')
    call='local damage = attackDamage(unit,horizon,nil,xyRow)' if timed else 'local damage = attackDamage(unit,horizon,xyRow)'
    swap('local damage = attackDamage(unit,horizon)',call+'\n                    if xyRow then xyRow.damage=damage end')
    before='''                end
            end
        end
    end
    addFocusedMinions(bot:GetNearbyCreeps(1200,true))'''
    after='''                end
            end
            if xyRow and xyRow.visible and xyRow.hero~=true and (xyRow.accepted or xyIncoming[unit]) and #xyPhysicalRows<64 then
                xyPhysicalRows[#xyPhysicalRows+1]=xyRow
            end
        end
    end
    addFocusedMinions(bot:GetNearbyCreeps(1200,true),"nearby-creep")'''
    swap(before,after)
    swap('addFocusedMinions(bot:GetNearbyNeutralCreeps(1200))','addFocusedMinions(bot:GetNearbyNeutralCreeps(1200),"neutral")')
    swap('addFocusedMinions(GetUnitList(UNIT_LIST_ENEMIES) or {})','addFocusedMinions(GetUnitList(UNIT_LIST_ENEMIES) or {},"all-visible")')
    swap("""                    local a=enemy:GetAbilityInSlot(slot)
                    if a~=nil and not seen[a] and a:IsTrained() and not a:IsPassive() and not a:IsHidden()""", """                    local a=enemy:GetAbilityInSlot(slot)
                    local xySpellRow=xyZeroSpells and a~=nil and not seen[a] and {source=enemy,ability=a}
                    if xySpellRow and #xyZeroSpells<16 then xyZeroSpells[#xyZeroSpells+1]=xySpellRow end
                    if a~=nil and not seen[a] and xyValue(a:IsTrained(),xySpellRow,"trained") and not xyValue(a:IsPassive(),xySpellRow,"passive") and not xyValue(a:IsHidden(),xySpellRow,"hidden")""")
    swap('and a:GetTargetTeam()~=1 then','and xyValue(a:GetTargetTeam(),xySpellRow,"targetTeam")~=1 then')
    before='local raw=math.max(a:GetAbilityDamage(),a:GetSpecialValueFloat("damage"))'
    swap(before,before+'\n                        if xySpellRow then xySpellRow.raw=raw;xySpellRow.mana=mana end')
    before='''    return result
end

local observedInterrupt'''
    # Anchor at the complete budget return, before the next public-control table.
    a=text.index('function J.GetVisibleThreatBudget(');z=text.index('    return result\n\nend',a) if '    return result\n\nend'in text[a:] else -1
    tail='''    return result

end'''
    if z<0:
        tail='''    return result
end''';z=text.index(tail,a)
    emit='''    if xyPhysicalRows then
        bot.xyPhysicalInputAt=xyAt
        local actor=bot:GetUnitName()
        local emitted=0
        for _,row in ipairs(xyPhysicalRows) do
            local name=row.unit:GetUnitName() -- auxiliary visible identity only
            if emitted<16 and not string.find(name,"npc_dota_creep_goodguys_",1,true)
                and not string.find(name,"npc_dota_creep_badguys_",1,true) then
                emitted=emitted+1
                print(string.format("[XY physical-input] t=%.3f hero=%s source=%s handle=%s catalogue=%s accepted=%s valid=%s unitHero=%s team=%s distance=%s focus=%s damage=%s attack=%s interval=%s point=%s contact=%s known=%s move=%s disarmed=%s",
                    xyAt,actor,name,tostring(row.unit),tostring(row.catalogue),tostring(row.accepted),tostring(row.valid),tostring(row.hero),tostring(row.team),tostring(row.distance),tostring(row.focused),tostring(row.damage),tostring(row.attack),tostring(row.interval),tostring(row.point),tostring(row.contact),tostring(row.knownContact),tostring(row.move),tostring(row.disarmed)))
            end
        end
        for _,row in ipairs(xyZeroSpells) do
            local name=row.ability:GetName() -- auxiliary identity, no extra stats
            if name=="shadow_shaman_mass_serpent_ward" then
                print(string.format("[XY spell-filter-input] t=%.3f hero=%s source=%s ability=%s trained=%s passive=%s hidden=%s targetTeam=%s raw=%s mana=%s",xyAt,actor,row.source:GetUnitName(),name,tostring(row.trained),tostring(row.passive),tostring(row.hidden),tostring(row.targetTeam),tostring(row.raw),tostring(row.mana)))
            end
        end
    end
'''
    before=tail;after=emit+tail
    assert text[z:z+len(before)]==before
    text=text[:z]+after+text[z+len(before):];edits.append((before,after,1))
    restored=text
    for before,after,count in reversed(edits):
        assert restored.count(after)==count,(after,restored.count(after))
        restored=restored.replace(after,before)
    assert restored==original,'diagnostic inverse differs'
    proof={'inverseEqualsSource':True,'sourceSha256':hashlib.sha256(original.encode()).hexdigest(),'diagnosticSha256':hashlib.sha256(text.encode()).hexdigest(),'auxiliaryReads':'unit/ability names only,after numeric decisions,on original visible objects,no extra stats,cooldown,orders or forecast'}
    proof['timedAttackWindow']=timed
    return (text,proof,edits) if include_edits else (text,proof)


def remove(text,edits):
    text=text.replace('\r\n','\n')
    for before,after,count in reversed(edits):
        assert text.count(after)==count,('inverse anchor',after,text.count(after),count)
        text=text.replace(after,before)
    return text
