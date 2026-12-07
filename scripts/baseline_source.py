"""Only declared adaptations to the imported workshop source."""
import re
DEFERRED_SCEPTERS={'abaddon','abyssal_underlord','beastmaster','death_prophet','juggernaut',
 'life_stealer','lone_druid','leshrac','meepo','morphling','pugna','sand_king','weaver'}
DEFERRED_SHARDS={'abaddon','dazzle','death_prophet','disruptor','meepo','monkey_king','undying'}

def adapt(relative,raw):
    changes=[]
    if relative in('FunLib/jmz_func.lua','BotLib/hero_tiny.lua'):
        returned=b'J'if relative=='FunLib/jmz_func.lua'else b'X'
        marker=b'\r\nreturn '+returned+b'\r\n'
        if marker not in raw:marker=b'\nreturn '+returned+b'\n'
        end=raw.rindex(marker)+len(marker)
        tail=raw[end:].lstrip()
        while tail.startswith(b'--')and not tail.startswith(b'--[['):
            tail=tail.partition(b'\n')[2].lstrip()
        assert tail.startswith(b'--[['),'only a nonexecuting comment appendix may follow the module return'
        raw=raw[:end]
        changes.append(dict(kind='remove-nonexecuting-nested-api-comment'))
    if relative.startswith('BotLib/hero_'):
        hero=relative.removeprefix('BotLib/hero_').removesuffix('.lua')
        blocked=[]
        if hero in DEFERRED_SCEPTERS:blocked+=['item_ultimate_scepter','item_ultimate_scepter_2']
        if hero in DEFERRED_SHARDS:blocked+=['item_aghanims_shard']
        if blocked:
            text=raw.decode('utf-8-sig');start=text.index('local tOutFitList')
            end=text.index("X['sBuyList']")
            body=text[start:end]
            for item in blocked:
                pattern=r'(?m)^[ \t]*[\"\']'+re.escape(item)+r'[\"\'][ \t]*,?[ \t]*(?:--[^\r\n]*)?\r?\n'
                body,count=re.subn(pattern,'',body)
                if count:changes.append(dict(kind='deferred-default-purchase',item=item,count=count))
            raw=(text[:start]+body+text[end:]).encode('utf8')
    return raw,changes
