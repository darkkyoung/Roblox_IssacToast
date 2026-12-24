"""Remove repeated decor from co-op shells only after full fidelity matching."""
from collections import defaultdict
from venues import positions,plans

def key(name,part,x=0,z=0):
    p=part['$properties']
    a,b,c,*r=p['CFrame']
    return (name.split('_')[0],round(a+x,5),b,round(c+z,5),tuple(r),tuple(p['Size']),tuple(p['Color']),
            p['Material'],p.get('Shape','Block'),p['Transparency'],p['CastShadow'],p['CanCollide'])

def compact(solo,teams):
    for n,plan in plans.items():
        team=teams['Team'+str(n)]
        index=defaultdict(list)
        for g,group in team.items():
            if g.startswith('$'):continue
            for k,p in group.items():
                if not k.startswith('$'):index[g,key(k,p)].append(k)
        removed=0
        def take(target,sources,x,z=0):
            nonlocal removed
            for source in sources.split():
                for k,part in solo[source].items():
                    if k.startswith('$') or part['$properties']['CanCollide']:continue
                    if source=='Backsplash' and k.split('_')[0] in ('Support','Subway','Grout','KickWall','UpperWall','Cap','ChairRail','Fluorescent'):continue
                    assert len(part)==2,(source,k)
                    items=index[target,key(k,part,x,z)]
                    assert items,(source,k,target)
                    assert len(team[target].pop(items.pop()))==2
                    removed+=1
        for i,(x,z) in enumerate(positions(n),1):
            take('Grill'+str(i),'Cookline Griddle AssemblyBoard Packing IngredientRail Waste Backsplash',x,z)
            if i%2:take('Prep'+str(i),'PrepBoard',x,z)
            if i==1 or i==3 and n==4:take('Fridge'+str(i),'Pantry',x,z)
        mid=plan[2]/2
        for i,x in enumerate([mid] if n==2 else [0,plan[2]],1):
            take('Service'+str(i),'GuestCounter Register',x)
        take('FrontSign','FrontSign',mid)
        take('Storefront','Storefront',mid)
        print('PASS exact repeated parts including replaceable grill',n,removed)
