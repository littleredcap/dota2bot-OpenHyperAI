"""Diagnostic semantics and lexer coverage; does not build Bot code."""
import json,os,pathlib,subprocess,sys,unittest
ROOT=pathlib.Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/'scripts/diagnostics'))
from action_receipts import instrument,code_mask,install_sink
LUA=os.environ.get('LUA',r'D:\workspace\OpenHyperAI\temp_build\tools\lua-5.1.5\lua5.1.exe')
FROZEN=pathlib.Path(os.environ.get('RECEIPT_BOTS',r'D:\workspace\OpenHyperAI\temp_build\offline401\receipt-bots'))
BASE=pathlib.Path(os.environ.get('RECEIPT_BASE',r'D:\workspace\OpenHyperAI\temp_build\r400-xingyi-same-version-normal\frozen\bots'))
quote=lambda s:json.dumps(s,ensure_ascii=False)
def lua(code):
 p=subprocess.run([LUA,'-'],input=code,text=True,encoding='utf8',capture_output=True,cwd=ROOT)
 if p.returncode:raise AssertionError(p.stdout+p.stderr)
 return p.stdout

def equivalence(body,mode='values',observer='off'):
 original='return function(...) '+body+' end';changed,proof=instrument(original,'case.lua');assert proof['inverseEqualsSource']
 code='''local function pack(...)return {n=select('#',...),...}end
local function scene(source,mode,observer)
 local calls,receipts={},{};local env
 local actor=setmetatable({id='first'},{__index=function(self,key)
  if key:find('Action',1,true)==1 then
   calls[#calls+1]='lookup:'..key
   return function(who,...)
    local values={};for i=1,select('#',...)do values[#values+1]=tostring(select(i,...))end
    calls[#calls+1]='native:'..who.id..':'..key..':'..select('#',...)..':'..table.concat(values,',')
    if mode=='error'then error('NATIVE-FAIL',0)end
    if mode=='zero'then return end
    if mode=='nil'then return nil end
    return false,nil,'done',nil,5
   end
  end
 end})
 env=setmetatable({bot=actor},{__index=_G});env._G=env
 env.GetBot=function()calls[#calls+1]='getbot';return actor,'ignored'end
 env.mark=function(value)calls[#calls+1]='arg:'..tostring(value);return value end
 env.spread=function()calls[#calls+1]='spread';return 1,false,nil end
 env.change=function()calls[#calls+1]='change';env.bot={id='changed'};return 8 end
 env.failArg=function()error('ARG-FAIL',0)end
 if observer~='off'then
  env.__XYFrozenActionReceipt_20261220=function(phase,who,site,method,...)
   receipts[#receipts+1]=phase..':'..method..':'..select('#',...)
   if observer=='error'or observer==phase then error('OBSERVER-FAIL',0)end
  end
 end
 env.print=function()end
 local chunk=assert(loadstring(source));setfenv(chunk,env);local run=chunk()
 local result=pack(pcall(run,'v',false,nil))
 local text={};for i=1,result.n do text[#text+1]=type(result[i])..':'..tostring(result[i])end
 return table.concat(calls,'|'),result.n,table.concat(text,'|'),receipts,env.__XYFrozenActionReceiptFailed_20261220
end
'''
 code+=f'local a,b,c=scene({quote(original)},{quote(mode)},"off")\nlocal d,e,f,g,h=scene({quote(changed)},{quote(mode)},{quote(observer)})\n'
 code+='assert(a==d,"native lookups, receiver or argument order changed: "..a.." <> "..d);assert(b==e and c==f,"original return/error changed");'
 if observer=='off':code+='assert(#g==0 and not h);'
 elif observer in ['error','before','returned']:code+='assert(h==true,"observer failure not marked");'
 else:code+='assert(#g>0 and not h);'
 code+='print("PASS")'
 return lua(code)

class Lexer(unittest.TestCase):
 def test_comments_and_strings_are_not_calls(self):
  text='-- bot:Action_MoveToLocation(x)\nlocal x="bot:Action_AttackUnit(x)"\nlocal y=[=[bot:Action_ClearActions(true)]=]\n--[==[GetBot():ActionImmediate_Chat(x)]==]\nreturn x'
  changed,p=instrument(text,'strings.lua');self.assertEqual(changed,text);self.assertEqual(p['actionSites'],0)
 def test_short_string_escapes(self):
  text='local x="a\\\"bot:Action_ClearActions(true)"; return function() bot:Action_ClearActions(false) end'
  _,p=instrument(text,'quoted.lua');self.assertEqual(p['actionSites'],1)
 def test_multiline_and_inline_calls(self):
  text='return function()\n if true then bot \n : Action_ClearActions \n (false) end\n bot:Action_MoveToLocation(Vector(1,foo(2,3)))\nend'
  _,p=instrument(text,'multiline.lua');self.assertEqual(p['actionSites'],2)
 def test_getter_called_once_supported(self):
  _,p=instrument('return function() GetBot():ActionImmediate_Chat("ok",true) end','getter.lua');self.assertEqual(p['sites'][0]['receiverKind'],'getter')
 def test_crlf_inverse(self):
  _,p=instrument('-- header\r\nreturn function() bot:Action_ClearActions(true) end\r\n','crlf.lua');self.assertTrue(p['inverseEqualsSource'])
 def test_unknown_getter_rejected(self):
  with self.assertRaises(AssertionError):instrument('GetUnit():Action_ClearActions(true)','complex.lua')
 def test_alias_rejected(self):
  with self.assertRaises(AssertionError):instrument('local move=bot.Action_MoveToLocation;move(bot,x)','alias.lua')
 def test_dotted_receiver_rejected(self):
  with self.assertRaises(AssertionError):instrument('state.bot:Action_ClearActions(true)','dotted.lua')
 def test_nested_actions_rejected(self):
  with self.assertRaises(AssertionError):instrument('bot:Action_MoveToLocation(bot:Action_ClearActions(true))','nested.lua')
 def test_all_current_frozen_sources_are_covered(self):
  proofs=[instrument(p.read_text(encoding='utf8'),p.relative_to(BASE).as_posix())[1]for p in BASE.rglob('*.lua')]
  self.assertEqual(len(proofs),76);self.assertEqual(sum(p['actionSites']for p in proofs),422)

class Semantics(unittest.TestCase):
 def test_default_off_query_and_argument_order(self):equivalence('return bot:Action_MoveToLocation(mark("x"),mark("y"))')
 def test_enabled_order(self):equivalence('return bot:Action_MoveToLocation(mark("x"),mark("y"))',observer='on')
 def test_multireturn_and_trailing_nil_arguments(self):equivalence('return bot:Action_AttackUnit(mark("x"),spread())',observer='on')
 def test_nil_false_varargs(self):equivalence('return bot:Action_ClearActions(...)',observer='on')
 def test_void_return(self):equivalence('return bot:Action_ClearActions(false)',mode='zero',observer='on')
 def test_single_nil_return(self):equivalence('return bot:Action_ClearActions(false)',mode='nil',observer='on')
 def test_original_native_error_propagates(self):equivalence('return bot:Action_ClearActions(false)',mode='error',observer='on')
 def test_argument_error_propagates_before_receipt(self):equivalence('return bot:Action_MoveToLocation(failArg())',observer='off')
 def test_before_observer_error_does_not_skip_original(self):equivalence('return bot:Action_ClearActions(true)',observer='before')
 def test_returned_observer_error_does_not_change_result(self):equivalence('return bot:Action_ClearActions(true)',observer='returned')
 def test_both_observer_errors_do_not_change_result(self):equivalence('return bot:Action_ClearActions(true)',observer='error')
 def test_native_error_wins_over_observer_error(self):equivalence('return bot:Action_ClearActions(true)',mode='error',observer='error')
 def test_getter_receiver_once_before_arguments(self):equivalence('return GetBot():ActionImmediate_Chat(mark("message"),true)',observer='on')
 def test_receiver_binding_survives_argument_reassignment(self):equivalence('return bot:Action_MoveToLocation(change())',observer='on')
 def test_getter_binding_survives_argument_reassignment(self):equivalence('return GetBot():ActionImmediate_Chat(change(),true)',observer='on')
 def test_original_yield_is_not_wrapped_in_observer_pcall(self):
  original='return function() return bot:Action_UseAbility(17) end';changed,_=instrument(original,'yield.lua')
  code='''local function pack(...)return {n=select('#',...),...}end
local function run(source,on)
 local calls,receipts=0,{};local actor={}
 actor.Action_UseAbility=function(self,value)assert(self==actor and value==17);calls=calls+1;coroutine.yield('original-yield');return false,nil,'done',nil end
 local env=setmetatable({bot=actor},{__index=_G});env._G=env
 if on then env.__XYFrozenActionReceipt_20261220=function(phase)receipts[#receipts+1]=phase end end
 local chunk=assert(loadstring(source));setfenv(chunk,env);local co=coroutine.create(chunk())
 local first=pack(coroutine.resume(co));assert(first.n==2 and first[1]and first[2]=='original-yield'and coroutine.status(co)=='suspended')
 if on then assert(#receipts==1 and receipts[1]=='before')end
 local second=pack(coroutine.resume(co));assert(second.n==5 and second[1]and second[2]==false and second[3]==nil and second[4]=='done'and second[5]==nil)
 assert(calls==1 and coroutine.status(co)=='dead');if on then assert(#receipts==2 and receipts[2]=='returned')end
end
''';lua(code+f'run({quote(original)},false);run({quote(changed)},false);run({quote(changed)},true)')
 def test_real_queue_preparation(self):
  code='''local fixture=dofile('tests/baseline/patch742_fixture.lua');local getenv=os.getenv
local function run(path,on,ring,pt)
 os.getenv=function(k)if k=='COMPAT_BOTS'then return path end;return getenv(k)end
 local s=fixture('shadow_shaman');os.getenv=getenv;s.env._G=s.env
 local calls,observed={},{}
 s.bot.Action_ClearActions=function(self,value)assert(self==s.bot);calls[#calls+1]='clear:'..tostring(value)end
 s.j.SetQueueUseSoulRing=function(self)assert(self==s.bot);calls[#calls+1]='ring'end
 s.j.IsPTReady=function(self)assert(self==s.bot);calls[#calls+1]='pt-check';return pt end
 s.j.SetQueueSwitchPtToINT=function(self)assert(self==s.bot);calls[#calls+1]='pt-switch'end
 if on then s.env.__XYFrozenActionReceipt_20261220=function(phase)observed[#observed+1]=phase end end
 s.actualSetQueuePtToINT(s.bot,ring)
 return table.concat(calls,','),#observed
end
'''
  for ring in [False,True]:
   for pt in [False,True]:
    a,b=str(ring).lower(),str(pt).lower();code+=f'assert(run({quote(BASE.as_posix())},false,{a},{b})==run({quote(FROZEN.as_posix())},false,{a},{b})); local q,n=run({quote(FROZEN.as_posix())},true,{a},{b});assert(q==run({quote(BASE.as_posix())},false,{a},{b})and n==2)\n'
  lua(code+'print("PASS real J.SetQueuePtToINT")')

class Sink(unittest.TestCase):
 def test_loader_installs_once_without_losing_active_window(self):
  source='local bot=bot\nlocal trialVersionPrinted=false\nfunction AbilityLevelUpThink()\n    bot.xingyiLaneSafetyTrace = true\n    if not trialVersionPrinted then\n        trialVersionPrinted=true\n    end\nend\n'
  source+='function Drive() bot:Action_MoveToLocation({}) end\n';source,_=instrument(source,'loader.lua')
  sink=(ROOT/'scripts/diagnostics/action_receipt_sink.snippet.lua').read_text(encoding='utf8');changed,proof=install_sink(source,sink);self.assertTrue(proof['oncePerLoader'])
  code='''local logs={};local at=38.4
local actor={GetUnitName=function()return 'actor'end,GetCurrentActionType=function()return 1 end,IsUsingAbility=function()return false end,IsCastingAbility=function()return false end,IsChanneling=function()return false end,NumQueuedActions=function()return 0 end}
local env=setmetatable({bot=actor,DotaTime=function()return at end,print=function(s)logs[#logs+1]=s end},{__index=_G});env._G=env
local chunk=assert(loadstring(SOURCE));setfenv(chunk,env);chunk();env.AbilityLevelUpThink()
local sink=env.__XYFrozenActionReceipt_20261220
sink('before',actor,'cast:1','ActionQueue_UseAbility',{GetChannelTime=function()return 2.4 end,GetCastPoint=function()return .3 end})
local n=#logs;at=38.8;env.AbilityLevelUpThink();assert(env.__XYFrozenActionReceipt_20261220==sink,'reinstalled observer lost window')
sink('before',actor,'move:2','Action_MoveToLocation',{});assert(#logs==n+1 and logs[#logs]:find('phase=before'))
'''.replace('SOURCE',quote(changed));lua(code)
 def run_sink(self,trace=True,extra=''):
  sink=(ROOT/'scripts/diagnostics/action_receipt_sink.snippet.lua').read_text(encoding='utf8')
  code='''local logs={};local at=38.4;local reads=0
local actor={xingyiActionReceiptTrace=TRACE,queued=0,channel=false}
actor.GetUnitName=function()reads=reads+1;return 'test_actor'end
actor.GetCurrentActionType=function()reads=reads+1;return 1 end
actor.IsUsingAbility=function()reads=reads+1;return false end
actor.IsCastingAbility=function()reads=reads+1;return false end
actor.IsChanneling=function(self)reads=reads+1;return self.channel end
actor.NumQueuedActions=function(self)reads=reads+1;return self.queued end
local env=setmetatable({bot=actor,DotaTime=function()reads=reads+1;return at end,print=function(s)logs[#logs+1]=s end},{__index=_G});env._G=env
local chunk=assert(loadstring(SINK));setfenv(chunk,env);chunk()
local ability={GetChannelTime=function()reads=reads+1;return 2.4 end,GetCastPoint=function()reads=reads+1;return .3 end}
'''.replace('TRACE',str(trace).lower()).replace('SINK',quote(sink))
  return lua(code+extra+'\nprint("PASS sink")')
 def test_disabled_has_no_extra_queries(self):self.run_sink(False,'assert(env.__XYFrozenActionReceipt_20261220==nil and reads==0 and #logs==0)')
 def test_preroll_and_native_return_observation(self):
  self.run_sink(extra='''local note=env.__XYFrozenActionReceipt_20261220
 note('before',actor,'prepare:1','Action_ClearActions',true);note('returned',actor,'prepare:1','Action_ClearActions')
 at=38.433;note('before',actor,'skill:2','ActionQueue_UseAbilityOnEntity',ability,{});actor.queued=1;note('returned',actor,'skill:2','ActionQueue_UseAbilityOnEntity')
 assert(#logs==5 and logs[2]:find('receipt%-only')and logs[5]:find('phase=returned')and logs[5]:find('queued=1'))
 at=38.8;actor.channel=true;note('before',actor,'roam:3','Action_MoveToLocation',{});actor.channel=false;note('returned',actor,'roam:3','Action_MoveToLocation')
 assert(logs[6]:find('channel=true')and logs[7]:find('channel=false')and actor.queued==1)
 ''')
 def test_no_retroactive_state_on_preroll(self):
  self.run_sink(extra='''local note=env.__XYFrozenActionReceipt_20261220
 note('before',actor,'old:1','Action_ClearActions',true);at=38.433;note('before',actor,'skill:2','Action_UseAbilityOnEntity',ability,{})
 assert(logs[2]:find('capture=receipt%-only')and logs[2]:find('channel=nil'))
 ''')
 def test_negative_and_expired_game_clock(self):
  self.run_sink(extra='''local note=env.__XYFrozenActionReceipt_20261220
 at=-1;note('before',actor,'pre:1','Action_UseAbility',ability);at=616;note('before',actor,'late:1','Action_UseAbility',ability);assert(#logs==0)
 ''')
 def test_no_channel_means_no_window(self):self.run_sink(extra="env.__XYFrozenActionReceipt_20261220('before',actor,'move:1','Action_MoveToLocation',{});assert(#logs==0)")
 def test_zero_channel_api_is_explicit_not_silent(self):
  self.run_sink(extra="ability.GetChannelTime=function()return 0 end;env.__XYFrozenActionReceipt_20261220('before',actor,'cast:1','Action_UseAbility',ability);assert(#logs==1 and logs[1]:find('action%-window%-filter')and logs[1]:find('channelTime=0'))")
 def test_cold_zero_uses_the_actual_owned_duration_resolver(self):
  self.run_sink(extra="local s=dofile('tests/baseline/patch742_fixture.lua')('shadow_shaman');env.J=s.j;ability.GetChannelTime=function()return 0 end;ability.GetSpecialValueFloat=function(_,key)assert(key=='channel_time');return 2.4 end;env.__XYFrozenActionReceipt_20261220('before',actor,'cast:1','Action_UseAbility',ability);assert(#logs==2 and logs[1]:find('action%-window]')and logs[1]:find('nativeChannelTime=0')and logs[1]:find('resolution=special')and logs[1]:find('duration=2.400'))")
 def test_valid_native_window_does_not_call_the_fallback(self):
  self.run_sink(extra="env.J={GetOwnChannelDuration=function()error('unexpected fallback')end};env.__XYFrozenActionReceipt_20261220('before',actor,'cast:1','Action_UseAbility',ability);assert(#logs==2 and logs[1]:find('resolution=native'))")
 def test_after_window_cannot_claim_live_state(self):
  self.run_sink(extra='''local note=env.__XYFrozenActionReceipt_20261220
 note('before',actor,'skill:1','Action_UseAbility',ability);local count=#logs
 at=50;note('before',actor,'move:2','Action_MoveToLocation',{});assert(#logs==count)
 ''')

if __name__=='__main__':unittest.main(verbosity=1)
