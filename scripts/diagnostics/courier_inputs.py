"""Read-only, reversible observation of values used by the courier classifier."""
import hashlib

START='function X.IsCourierTargetedByUnit( courier )'
END='function X.IsInvFull( bot )'

def instrument(text):
    text=text.replace('\r\n','\n');assert text.count(START)==1 and text.count(END)==1
    a=text.index(START);z=text.index(END,a)
    body=text[a:z];original=body;edits=[]
    assert 'local function xyDistance(' not in body,"diagnostic already applied"
    def swap(before,after,count=1):
        nonlocal body
        assert body.count(before)==count,(before,body.count(before),count)
        body=body.replace(before,after);edits.append((before,after,count))
    helper='''    -- Frozen diagnostic: record only values evaluated by the original
    -- classifier. No second visibility, enemy target, range or cover query.
    local xyInputs=bot.xingyiLaneSafetyTrace==true and {} or nil
    if xyInputs then bot.xyCourierInputs=xyInputs end
    local xyIDs={}
    local function xyDistance(enemy,distance,pool)
        if not xyInputs or distance>1600 or #xyInputs>=20 then return nil end
        local row={player=xyIDs[enemy],distance=distance,pool=pool}
        xyInputs[#xyInputs+1]=row
        return row
    end
    local function xyTarget(target,row)
        local aimed=target==courier
        if row then row.target=aimed end
        return aimed
    end
    local function xyRange(value,row)
        if row then row.range=value end
        return value
    end
    local function xyName(value,row)
        if row then row.name=value end
        return value
    end
'''
    swap(START+'\n',START+'\n'+helper)
    swap('if id~=nil then currentlyVisible[id]=true end','if id~=nil then currentlyVisible[id]=true;xyIDs[enemy]=id end')
    before='local distance=GetUnitToUnitDistance(enemy,courier)'
    assert body.count(before)==2
    first=body.index(before);second=body.index(before,first+len(before))
    # Apply from the end to retain the exact two pool identities.
    for at,pool in [(second,'nearby'),(first,'visible')]:
        replacement=before+'\n            local xyRow=xyDistance(enemy,distance,"'+pool+'")'
        body=body[:at]+replacement+body[at+len(before):]
        edits.append((before,replacement,1))
    for radius in [600,800]:
        before='local allies=J.GetAlliesNearLoc(enemy:GetLocation(),'+str(radius)+')'
        swap(before,before+'\n                if xyRow then xyRow.cover=#allies end')
    swap('enemy:GetAttackTarget()==courier','xyTarget(enemy:GetAttackTarget(),xyRow)',2)
    swap('enemy:GetAttackRange()+88','xyRange(enemy:GetAttackRange(),xyRow)+88')
    swap('enemy:GetAttackRange()+100','xyRange(enemy:GetAttackRange(),xyRow)+100')
    swap("enemy:GetUnitName()=='npc_dota_hero_sniper'","xyName(enemy:GetUnitName(),xyRow)=='npc_dota_hero_sniper'")
    restored=body
    for before,after,count in reversed(edits):
        assert restored.count(after)==count,(after,restored.count(after))
        restored=restored.replace(after,before)
    assert restored==original,'courier diagnostic inverse changed the classifier'
    return text[:a]+body+text[z:],{'originalBodySha256':hashlib.sha256(original.encode()).hexdigest(),
         'instrumentedBodySha256':hashlib.sha256(body.encode()).hexdigest(),'inverseEqualsSource':True}
