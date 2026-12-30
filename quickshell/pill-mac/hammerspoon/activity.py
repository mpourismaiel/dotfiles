"""Read local Git activity without changing branches or contacting remotes."""
import concurrent.futures, json, os, subprocess, sys, time
from pathlib import Path

def git(path,*args):
    return subprocess.check_output(['/usr/bin/git','-C',str(path),*args],
        stderr=subprocess.DEVNULL,timeout=45).decode('utf8','replace')

def discover(roots):
    seen=set()
    for workspace,base in roots.items():
        base=Path(base).expanduser()
        for path,dirs,files in os.walk(base):
            here=Path(path)
            dirs[:]=sorted(d for d in dirs if not d.startswith('.') and d not in
                ('node_modules','vendor','build','target','dist','__pycache__'))
            if len(here.relative_to(base).parts)>=3: dirs.clear()
            marker=here/'.git'
            if not marker.exists(): continue
            common=marker.resolve()
            if marker.is_file():
                try:
                    common=(here/git(here,'rev-parse','--git-common-dir').strip()).resolve()
                except (OSError,subprocess.SubprocessError): continue
            if common in seen: continue
            seen.add(common)
            yield workspace,here

def collect(request):
    authors={a.lower() for a in request['authors']}
    since=int(request['since'])
    now=int(time.time())
    def read(item):
        ws,path=item
        result=dict(name=path.name,workspace=ws,count=0,added=0,removed=0,branches=0,merges=0,largest=[])
        try:
            refs=git(path,'for-each-ref','--format=%(committerdate:unix)','refs/heads')
            args=['log','--branches','--regexp-ignore-case','--fixed-strings','--no-ext-diff','--no-textconv','--format=%x1e%H%x1f%ae%x1f%ct%x1f%P%x1f%s','--numstat']
            if since: args.append('--since=@'+str(since))
            for address in authors:args.append('--author=<'+address+'>')
            history=git(path,*args)
        except (OSError,subprocess.SubprocessError):
            result['failed']=True
            return result
        result['branches']=sum(since<=int(t)<=now for t in refs.split() if t.isdigit())
        biggest=[]
        for block in history.split(chr(30)):
            header,_,stats=block.partition('\n')
            fields=header.split(chr(31),4)
            if len(fields)!=5: continue
            sha,email,ts,parents,title=fields
            if email.lower() not in authors or not ts.isdigit() or not since<=int(ts)<=now: continue
            if ' ' in parents:
                result['merges']+=1
                continue
            result['count']+=1
            change=0
            for line in stats.splitlines():
                parts=line.split('\t',2)
                if len(parts)==3 and parts[0].isdigit() and parts[1].isdigit():
                    a,b=map(int,parts[:2])
                    result['added']+=a
                    result['removed']+=b
                    change+=a+b
            biggest.append(dict(title=title[:140],lines=change,sha=sha[:8],repo=path.name))
        result['largest']=sorted(biggest,key=lambda x:-x['lines'])[:6]
        return result
    with concurrent.futures.ThreadPoolExecutor(max_workers=4) as workers:
        return list(workers.map(read,discover(request['roots'])))

if __name__=='__main__':
    print(json.dumps(collect(json.loads(sys.stdin.readline()))))
