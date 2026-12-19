"""Frozen-only receipts around original Action calls; no policy or extra orders.

The original receiver, method lookup and arguments are evaluated before the
receipt. Exactly one original call returns all original values/errors. A broken
observer cannot suppress the original action. The source inverse is checked.
"""
import hashlib,json,re

SINK='__XYFrozenActionReceipt_20261220'
HELPER='''local function xyOriginalActionObservation(phase, actor, site, method, ...)
    local observer=_G and _G.__XYFrozenActionReceipt_20261220
    if type(observer)=="function" then
        local ok,reason=pcall(observer,phase,actor,site,method,...)
        if not ok then
            _G.__XYFrozenActionReceiptFailed_20261220=true
            pcall(print,"[XY action-receipt-failed] site="..site.." reason="..tostring(reason))
        end
    end
end

local function xyOriginalActionReturned(actor, site, method, ...)
    xyOriginalActionObservation("returned",actor,site,method,...)
    return ...
end

local function xyOriginalActionReceipt(actor, original, site, method, ...)
    xyOriginalActionObservation("before",actor,site,method,...)
    return xyOriginalActionReturned(actor,site,method,original(actor,...))
end

'''
GETTER_HELPER='''local function xyOriginalActionReceiver(actor, site, method)
    local original=actor[method]
    return function(...)
        return xyOriginalActionReceipt(actor,original,site,method,...)
    end
end

'''

def code_mask(text):
    """Mask Lua 5.1 strings/comments without changing offsets or newlines."""
    chars=list(text);i=0
    def blank(a,z):
        for p in range(a,z):
            if chars[p] not in '\r\n':chars[p]=' '
    def long_end(at):
        m=re.match(r'\[(=*)\[',text[at:])
        if not m:return None
        token=']'+m[1]+']';z=text.find(token,at+len(m[0]))
        if z<0:raise ValueError('unterminated long string/comment')
        return z+len(token)
    while i<len(text):
        if text.startswith('--',i):
            z=long_end(i+2)
            if z is None:z=text.find('\n',i);z=len(text)if z<0 else z
            blank(i,z);i=z
        elif text[i]in '\"\'':
            quote=text[i];a=i;i+=1
            while i<len(text):
                if text[i]=='\\':i+=2
                elif text[i]==quote:i+=1;break
                else:i+=1
            else:raise ValueError('unterminated quoted string')
            blank(a,i)
        elif text[i]=='['and long_end(i)is not None:
            z=long_end(i);blank(i,z);i=z
        else:i+=1
    return ''.join(chars)

ACTION=re.compile(r'\bAction(?:Immediate|Queue|Push)?_[A-Za-z_]\w*\b')
CALL=re.compile(r'\b([A-Za-z_]\w*)\s*:\s*(Action(?:Immediate|Queue|Push)?_[A-Za-z_]\w*)\s*\(')
GETTER_CALL=re.compile(r'\b(GetBot\s*\(\s*\))\s*:\s*(Action(?:Immediate|Queue|Push)?_[A-Za-z_]\w*)\s*\(')

def instrument(text,path):
    original=text.replace('\r\n','\n');mask=code_mask(original)
    assert 'xyOriginalActionReceipt'not in mask,'already instrumented'
    calls=sorted([(m,False)for m in CALL.finditer(mask)]+[(m,True)for m in GETTER_CALL.finditer(mask)],key=lambda q:q[0].start());tokens=list(ACTION.finditer(mask))
    assert len(calls)==len(tokens),f'{path}: unhandled Action token/alias; cannot claim complete receipts'
    assert {m.start(2)for m,_ in calls}=={m.start()for m in tokens},'unhandled action form'
    replacements=[];sites=[];previousEnd=-1
    for m,getter in calls:
        prior=mask[:m.start()].rstrip()
        assert not prior or prior[-1]not in '.:',f'{path}: complex receiver needs explicit support'
        depth=1;z=m.end()
        while depth and z<len(mask):
            if mask[z]=='(':depth+=1
            elif mask[z]==')':depth-=1
            z+=1
        assert depth==0,'unbalanced original action call'
        assert m.start()>=previousEnd,'nested Action call needs explicit support'
        previousEnd=z
        line=original.count('\n',0,m.start())+1;receiver,method=m[1],m[2]
        site=f'{path}:{line}:{method}';args=original[m.end():z-1]
        if getter:
            changed=f'xyOriginalActionReceiver({receiver}, {json.dumps(site)}, {json.dumps(method)})('+args+')'
        else:
            changed=f'xyOriginalActionReceipt({receiver}, {receiver}.{method}, {json.dumps(site)}, {json.dumps(method)}'+(', '+args if args.strip()else'')+')'
        replacements.append((m.start(),z,original[m.start():z],changed))
        sites.append(dict(path=path,line=line,receiver=receiver,receiverKind='getter'if getter else'identifier',method=method,site=site))
    text=original
    for a,z,before,after in reversed(replacements):text=text[:a]+after+text[z:]
    insertion=None
    helpers=HELPER+(GETTER_HELPER if any(q['receiverKind']=='getter'for q in sites)else'')
    if sites:
        first=re.search(r'\S',code_mask(text));assert first is not None
        insertion=first.start();text=text[:insertion]+helpers+text[insertion:]
    restored=text
    if sites:
        assert restored.count(helpers)==1;restored=restored.replace(helpers,'',1)
    for _,_,before,after in replacements:
        assert restored.count(after)==1;restored=restored.replace(after,before,1)
    assert restored==original,'inverse changed original source'
    return text,dict(sourceSha256=hashlib.sha256(original.encode()).hexdigest(),diagnosticSha256=hashlib.sha256(text.encode()).hexdigest(),inverseEqualsSource=True,sites=sites,actionSites=len(sites),defaultOffExtraUnitQueries=0)

def install_sink(text,sink):
    """Install under the existing once-per-loader guard, never each Think."""
    original=text.replace('\r\n','\n');sink=sink.replace('\r\n','\n').strip()
    mask=code_mask(original)
    assert not re.search(r'_G\.'+SINK+r'\s*=',mask) and 'bot.xingyiActionReceiptTrace'not in mask,'sink already installed'
    flag='    bot.xingyiLaneSafetyTrace = true\n'
    once='    if not trialVersionPrinted then\n'
    assert original.count(flag)==1 and original.count(once)==1,'unexpected frozen loader lifecycle'
    flagged=flag+'    bot.xingyiActionReceiptTrace = true\n'
    installed=once+'\n'.join('        '+line if line else''for line in sink.splitlines())+'\n'
    changed=original.replace(flag,flagged,1).replace(once,installed,1)
    restored=changed.replace(installed,once,1).replace(flagged,flag,1)
    assert restored==original,'sink installation inverse changed the loader'
    return changed,dict(inverseEqualsSource=True,oncePerLoader=True,sourceSha256=hashlib.sha256(original.encode()).hexdigest(),diagnosticSha256=hashlib.sha256(changed.encode()).hexdigest(),sinkSha256=hashlib.sha256(sink.encode()).hexdigest())

if __name__=='__main__':
    from pathlib import Path
    import argparse
    p=argparse.ArgumentParser();p.add_argument('source',type=Path);p.add_argument('destination',type=Path);a=p.parse_args()
    proofs=[]
    for f in sorted(a.source.rglob('*.lua')):
        path=f.relative_to(a.source).as_posix();text,proof=instrument(f.read_text(encoding='utf8'),path);target=a.destination/path;target.parent.mkdir(parents=True,exist_ok=True);target.write_bytes(text.replace('\n','\r\n').encode());proofs.append(proof)
    (a.destination.parent/'action-receipt-inventory.json').write_text(json.dumps(proofs,ensure_ascii=False,indent=2)+'\n',encoding='utf8')
    print('Action receipts:',len(proofs),'files,',sum(q['actionSites']for q in proofs),'executable sites; all inverses passed')
