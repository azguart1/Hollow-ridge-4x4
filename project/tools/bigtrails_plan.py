"""The thinking part of tools/bigtrails.py: what a note means, what a trail is called, how hard it is and what goes where. It draws nothing and changes nothing.
Every choice comes from the trail's own id, so a new trail never changes what lies on the others."""
import hashlib, re, numpy as np
def seed(*a): return int(hashlib.md5('|'.join(map(str,a)).encode()).hexdigest()[:12],16)
def rng(*a): return np.random.default_rng(seed(*a))
GRADE=['','Easy','Medium','Hard','Extreme']
# ---------- what lies on trails: smallest grade, half its length in metres, steepest ground it can stand on, sharpest bend, and how well it fits on
# grass, forest, rock, dirt, sand, snow, swamp, red rock, gravel
KINDS={
 'pebbles': dict(say='small stones',       low=1,most=2,half=5.0,steep=.42,bend=.9,fit=[.8,.8,1.6,.9,.6,.9,.2,1.4,1.4]),
 'garden':  dict(say='rock garden',        low=2,half=7.0,steep=.42,bend=.9,fit=[.7,.8,2.2,.9,.4,.9,.1,1.9,1.6]),
 'boulder': dict(say='embedded boulders',  low=1,half=5.5,steep=.34,bend=.9,fit=[.8,.8,1.6,.8,.9,1.,.2,1.5,1.]),
 'ledge':   dict(say='rock ledge',         low=1,half=2.6,steep=.40,bend=.7,fit=[.25,.4,1.5,.4,.1,.4,0,2.,.6]),
 'ledges':  dict(say='rock staircase',     low=3,half=7.0,steep=.40,bend=.6,fit=[0,.1,.8,.1,0,.1,0,1.1,.3]),
 'gully':   dict(say='rock gully',         low=2,half=5.0,steep=.40,bend=.6,fit=[.3,.6,.9,.8,.3,.3,.1,1.3,.8]),
 'squeeze': dict(say='tight squeeze between boulders',low=1,half=3.6,steep=.40,bend=.6,fit=[.3,.7,1.,.4,.4,.5,.1,1.3,.5]),
 'jumble':  dict(say='boulder pile',       low=3,half=6.0,steep=.35,bend=.7,fit=[.2,.4,1.3,.3,.3,.5,0,1.1,.9]),
 'log':     dict(say='log across the trail',low=1,half=1.6,steep=.35,bend=.8,fit=[.6,1.6,.3,.8,.1,.6,1.,.1,.4]),
 'logwall': dict(say='log wall',           low=2,half=3.2,steep=.25,bend=.5,fit=[.5,1.2,.15,.6,.1,.4,.8,.05,.3]),
 'poles':   dict(say='row of small logs',  low=1,most=3,half=3.8,steep=.25,bend=.6,fit=[.5,1.,.1,.6,.1,.4,1.6,.05,.2]),
 'twister': dict(say='frame twister',      low=2,half=5.4,steep=.30,bend=.5,fit=[.5,.7,.2,.7,.5,.3,.7,.3,.7]),
 'tires':   dict(say='half buried tires',  low=1,half=4.6,steep=.30,bend=.6,fit=[.4,.35,.05,.5,.5,.05,.3,.05,.9]),
 'tirepit': dict(say='tire pit with muddy water',low=2,half=12.,steep=.09,bend=.25,fit=[.35,.3,0,.4,.15,0,.3,0,.5]),
 'logtrap': dict(say='log trap in deep mud',low=2,half=8.0,steep=.13,bend=.25,fit=[.3,.6,0,.4,0,.1,1.,0,.2]),
 'bridge':  dict(say='log bridge over mud',low=2,half=8.0,steep=.13,bend=.2,fit=[.3,.6,0,.3,0,.1,1.,0,.2]),
 'mud':     dict(say='mud',                low=1,half=8.0,steep=.17,bend=.9,fit=[1.,1.1,.1,1.,0,.5,2.2,.05,.3]),
 'mudhole': dict(say='mud hole with water',low=2,half=9.0,steep=.10,bend=.5,fit=[.6,.8,.05,.7,0,.3,2.,.05,.3]),
 'splash':  dict(say='muddy water',        low=1,half=6.0,steep=.06,bend=.6,fit=[0]*9),
 'ford':    dict(say='water crossing',     low=1,half=6.0,steep=9.,bend=9.,fit=[0]*9)}
WET=('mud','mudhole','splash','logtrap','bridge','tirepit'); ROCKY=('pebbles','garden','boulder','ledge','ledges','gully','squeeze','jumble'); WOOD=('log','logwall','poles','logtrap','bridge'); RUBBER=('tires','tirepit')
# ---------- notes. The words are only looked for, never obeyed.
# Driving a trail in leaves notes with exactly these words, so they must keep working: Rock garden here, Big rocks to climb here, Deep mud here, Logs across here, Tire pit here, Water crossing here, Keep this part easy
WORDS=[('tirepit',r'tire (?:pit|hole)s?|pit of tires'),('logtrap',r'log (?:trap|pit)s?|pit of logs'),('bridge',r'(?:log )?bridge'),('logwall',r'log (?:wall|step|ledge|stack|pile)s?|walls? of logs|stack(?:ed)? (?:of )?logs|pile of logs'),('poles',r'corduroy|poles|(?:small|little|tiny) logs|sticks'),('log',r'logs?|(?:fallen|downed|down) trees?|trees? (?:across|down)'),
 ('tires',r'tires?'),('ledges',r'stair ?(?:case|s|step|steps)|rock steps|steps|ledges'),('ledge',r'ledge|shelf|drop ?offs?|rock (?:wall|step)|waterfall'),('squeeze',r'squeezes?|narrow|needle|tight(?: spot| gap)?'),('gully',r'gull(?:y|ies)|v ?notch|washout|ditch'),('twister',r'twist(?:er|y)?|flex|off ?set|moguls?|whoops|bumps'),
 ('garden',r'rock gardens?'),('jumble',r'(?:boulder|rock) (?:field|pile|crawl)s?|(?:big|huge|giant|large) (?:rocks|boulders)|pile of (?:rocks|boulders)'),('boulder',r'boulders?|(?:big|huge|giant|large|embedded|one|single) rock'),('garden',r'rocks?|rocky|crawl(?:ing)?'),('pebbles',r'stones|gravel|pebbles'),
 ('mudhole',r'mud ?(?:hole|pit)s?|bog(?:s|gy)?|swamp(?:y)?|puddles?|water ?holes?|mud(?:dy)? (?:and|with|in|\+) water|muddy water'),('mud',r'mud(?:dy)?|slop(?:py)?|slick'),('ford',r'fords?|creek|river|stream|water(?: crossing)?|splash')]
FIND=re.compile('|'.join(r'(?P<k%d>\b(?:%s)\b)'%(i,w) for i,(k,w) in enumerate(WORDS)),re.I)
NO=re.compile(r"\b(?:no|not|without|don'?t (?:put|want|add)(?: any)?|zero|avoid|skip|never)\s+(?:\w+\s+){0,2}$",re.I); NOTHING=re.compile(r"\b(?:nothing|smooth|keep (?:this|it|that|the)(?: \w+)? (?:easy|simple)|(?:keep|leave) (?:it |this |here )?(?:clear|clean|open|empty|plain|alone)|no obstacles?)\b",re.I); ALL=re.compile(r"\b(?:whole|entire|all the way|everywhere|all over|full of|lots of)\b",re.I)
NUM={'two':2,'three':3,'four':4,'five':5,'couple':2,'few':3,'some':2}; HOW=[(4,r'extreme|insane|impossible|crazy|brutal|monster'),(3,r'hard|gnarly|nasty|big|huge|giant|large|deep|deeper|tall|bad|tough|rough'),(1,r'easy|small|little|tiny|shallow|light|mild|gentle|low'),(2,r'medium|normal|moderate')]
def level_of(t):
    for v,w in HOW:
        if re.search(r'\b(?:%s)\b'%w,t,re.I): return v
    return 0
def read_note(t):
    """{things: [(kind, how many, level or 0)], ban: [kinds], quiet, all, grade, name, known}. Things come in the order they were written."""
    out=dict(things=[],ban=[],quiet=False,all=bool(ALL.search(t)),grade=0,name='',known=False); m=re.search(r'\b(?:call(?:ed)?(?: it| this)?|name(?:d)?(?: it| this)?|name is)\s*:?\s+["\']?([A-Z][\w\' ]{2,28})',t)
    if m: out['name']=m.group(1).strip(); t=t[:m.start()]+t[m.end():]
    if NOTHING.search(t): out['quiet']=True
    last=0
    for f in FIND.finditer(t):
        k=WORDS[int(f.lastgroup[1:])][0]; before=t[last:f.start()]
        if NO.search(before): out['ban']+=[x for x in ROCKY if k in ROCKY]+[x for x in WOOD if k in WOOD]+[x for x in RUBBER if k in RUBBER]+[x for x in WET if k in('mud','mudhole')] or [k]
        elif out['things'] and out['things'][-1][0] in('bridge','logtrap','tirepit','mudhole') and k in('mud','mudhole','ford') and re.search(r'\b(?:over|in|with|across|of)\s+(?:\w+\s+){0,2}$',before,re.I): pass      # "log bridge over mud" is one thing
        elif not out['quiet']:
            n=re.search(r'\b(\d|two|three|four|five|couple|few|some)\b(?:\s+(?:of|big|small|deep|large|hard|little|huge|more))*\s*$',before,re.I); n=min(int(NUM.get(n.group(1).lower(),0) or n.group(1)),4) if n else 2 if f.group(0).lower()=='logs' else 1
            near=re.split(r'[,.;]|\bthen\b|\band\b',before)[-1]+f.group(0)+re.split(r'[,.;]|\bthen\b|\band\b',t[f.end():])[0]; out['things'].append((k,max(n,1),level_of(near)))
        last=f.end()
    kept=[]      # a thing said twice in one breath is one thing: "mud, deep mud"
    for k in out['things']:
        if kept and kept[-1][0]==k[0]: kept[-1]=(k[0],max(kept[-1][1],k[1]),max(kept[-1][2],k[2]))
        else: kept.append(k)
    out['things']=kept[:4]
    if not kept and not out['ban'] and not out['quiet']: out['grade']=level_of(t)
    out['known']=bool(kept or out['ban'] or out['quiet'] or out['grade'] or out['name']); return out
# ---------- names, by region. None of them is used on the normal map, because a save counts trails by name
FIRST={'Home Valley':'Haystack Meadow Tractor Fencepost Pasture Scarecrow Windmill Homestead Mailbox Barnyard Saddle Rooster',
 'Granite High Country':'Granite Slab Marmot Cairn Switchback Talus Whetstone Anvil Quartz Eagle Pinnacle Keystone','North Ridge':'Avalanche Icebox Cornice Snowblind Frostbite Whiteout Glacier Timberline Raven Blizzard Summit Hailstone',
 'High Meadows':'Elk Bugle Wildflower Columbine Antler Sagebrush Lupine Moose Fiddlehead Aspen Meadowlark Buckskin','Timber Hills':'Chainsaw Sawdust Lumberjack Widowmaker Cedar Hemlock Skidder Choker Slash Pinecone Hatchet Woodpecker',
 'The Hollows':'Moonshine Banjo Possum Copperhead Hogback Lantern Foxglove Whippoorwill Kudzu Bootleg Cellar Tanglefoot','Gravel Bar Creek':'Cobble Otter Heron Driftwood Minnow Sandbar Kingfisher Beaver Riffle Crawdad Pebble Willow',
 'Red Rock Canyons':'Rust Slickrock Coyote Vulture Copper Furnace Canteen Gecko Sundown Redbone Scorpion Dustdevil','Rattlesnake Mesa':'Rattler Tumbleweed Buckshot Jackrabbit Outlaw Fang Cactus Mirage Drygulch Sidewinder Spur Dustbowl',
 'Sand Hills':'Camel Sandpaper Hourglass Mirage Dune Whiskey Scorcher Lizard Sundial Drifter Thirsty Bleached','Blackwater Swamp':'Gator Blackwater Cypress Bullfrog Leech Mosquito Muskrat Catfish Moss Croaker Fogbank Sinker','Quarry Bowl':'Dynamite Crusher Rubble Pickaxe Blast Conveyor Gravel Powder Bucket Jackhammer Sledge Hardhat'}
SECOND={'climb':'Ladder Pitch Grade Staircase Chute Heave Scramble Wall Face Launch','mud':'Wallow Slop Soup Sinkhole Slurp Bog Plunge Mire Gumbo Slough','rock':'Crawl Grinder Knuckles Gauntlet Teeth Jaw Rubble Maze Spine Ribs','wood':'Tangle Crossing Shuffle Stumble Trace Snag Thicket Dodge Deadfall Alley','any':'Run Cutoff Track Loop Trace Shortcut Ramble Detour Wander Bypass'}
def make_name(i,region,sort,taken):
    A=FIRST.get(region,FIRST['Home Valley']).split(); B=SECOND[sort].split(); n=seed(i,'name')
    for k in range(len(A)*len(B)):
        q=(n+k*37)%(len(A)*len(B)); s='%s %s'%(A[q%len(A)],B[q//len(A)])
        if s.lower() not in taken and A[q%len(A)]!=B[q//len(A)]: return s
    return 'Trail '+i
# ---------- pay, the same sums as scripts/pay.gd and side_trails.gd
def pay(pts,stars,side,money):
    y=np.array([p[1] for p in pts]); d=np.diff(y); up=float(np.clip(d,0,None).sum()); down=float(np.clip(-d,0,None).sum()); w=money['ways']; a,b=(w['right'],w['right']) if stars>=w['both_from'] and min(up,down)>=max(up,down)*w['both_climb'] else (w['right'],w['wrong']) if up>=down else (w['wrong'],w['right'])
    par=(len(pts)-1)*2.0/side['speed'][stars-1]*money['par']['slack']/60; one=lambda q,first: max(int(np.floor((par*q*money['rate'][stars-1]*money['multiplier']*money['grades'][2]+first*int(side['first'][stars-1]*q)*money['multiplier'])/money['round']+.5)*money['round']),50)
    return dict(up=up,down=down,part=(a,b),first=(one(a,1),one(b,1)),again=(one(a,0),one(b,0)))
