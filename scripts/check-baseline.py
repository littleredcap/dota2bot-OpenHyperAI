"""Validate the pure-Lua reference baseline without a build."""
from pathlib import Path
import argparse,hashlib,json,os,re,subprocess,sys
from baseline_source import adapt
ROOT=Path(__file__).resolve().parents[1]
def sha(raw):return hashlib.sha256(raw).hexdigest()
def run():
    parser=argparse.ArgumentParser();parser.add_argument('--strict-origin',action='store_true')
    args=parser.parse_args();m=json.loads((ROOT/'reference-source.json').read_text(encoding='utf8'))
    actual={p.relative_to(ROOT/'bots').as_posix():sha(p.read_bytes())for p in (ROOT/'bots').rglob('*.lua')}
    assert set(actual)==set(m['files'])and len(actual)==76,'runtime file set must equal the imported baseline'
    heroes=[name for name in actual if name.startswith('BotLib/hero_')]
    assert len(heroes)==53,'do not imply the legacy 128-file coverage'
    for name,digest in actual.items():
        assert digest==m['activeFiles'][name],('unrecorded runtime change',name)
        assert (digest!=m['files'][name])==(name in m['adaptationsByFile']),('runtime change lacks an explicit adaptation',name)
        if args.strict_origin:
            raw=subprocess.check_output(['git','show',m['verbatimCommit']+':bots/'+name],cwd=ROOT)
            assert sha(raw)==m['files'][name],('upstream raw hash',name)
            expected,changes=adapt(name,raw)
            assert (ROOT/'bots'/name).read_bytes()==expected,('undeclared adaptation',name)
            assert changes==m['adaptationsByFile'].get(name,[]),('adaptation record',name)
    # All mandatory relative library imports resolve in this baseline.
    for name in actual:
        text=(ROOT/'bots'/name).read_text(encoding='utf-8-sig')
        for path in re.findall(r"GetScriptDirectory\(\)\s*\.\.\s*['\"]([^'\"]+)",text):
            if path.endswith('/BotLib/')or '/user/'in path.lower()or path.endswith('/'):continue
            assert (ROOT/'bots'/path.lstrip('/')).with_suffix('.lua').exists(),('missing dependency',name,path)
    lua=os.environ.get('LUA','lua5.1');luac=os.environ.get('LUAC','luac5.1')
    for binary in(lua,luac):
        p=subprocess.run([binary,'-v'],capture_output=True,text=True)
        assert p.returncode==0 and re.search(r'Lua 5\.1(?:\.\d+)?',p.stdout+p.stderr),'Lua 5.1 is required'
    tests=sorted((ROOT/'tests/baseline').rglob('*.lua'))
    syntax=sorted((ROOT/'bots').rglob('*.lua'))+sorted((ROOT/'game').rglob('*.lua'))+tests
    assert len(syntax)==m['validation']['lua51Syntax'],'syntax coverage metadata differs from actual files'
    assert len([f for f in tests if f.name.startswith('test_')])==m['validation']['luaTestEntries'],'test entry coverage metadata differs'
    failures=[]
    for f in syntax:
        p=subprocess.run([luac,'-p',str(f)],capture_output=True,text=True)
        if p.returncode:failures.append(p.stderr)
    assert not failures,'\n'.join(failures)
    print('PASS source/provenance/dependencies: 76 Lua / 53 hero scripts; '+str(len(syntax))+' Lua 5.1 syntax checks',flush=True)
    for f in tests:
        if f.name.startswith('test_'):subprocess.run([lua,str(f)],cwd=ROOT,check=True)
    print('PASS reference baseline offline suite; no build; gameplay and full 7.42 coverage remain unverified',flush=True)
if __name__=='__main__':run()
