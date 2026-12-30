"""Count merged GitHub PRs only for the configured identity and local checkouts."""
import datetime, json, re, subprocess, sys
from activity import discover,git

def gh(*args):
    return json.loads(subprocess.check_output(['/opt/homebrew/bin/gh','api',*args],
        stderr=subprocess.DEVNULL,timeout=25))

def report(req):
    owner=gh('user')['login']
    if owner!=req['owner']:raise ValueError('GitHub identity changed')
    repos={}
    for ws,path in discover(req['roots']):
        try:remote=git(path,'remote','get-url','origin').strip()
        except subprocess.SubprocessError:continue
        m=re.search(r'(?:@|//)github\.com[:/]([\w.-]+/[\w.-]+?)(?:\.git)?/?$',remote,re.I)
        if m:repos[m[1].lower()]=ws
    counts={ws:0 for ws in set(repos.values())}
    query='is:pr is:merged author:'+owner
    if req['since']:
        query+=' merged:>='+datetime.datetime.fromtimestamp(req['since'],datetime.timezone.utc).strftime('%Y-%m-%dT%H:%M:%SZ')
    for page in range(1,11):
        result=gh('search/issues','-X','GET','-f','q='+query,'-f','per_page=100','-f','page='+str(page))
        if result['incomplete_results']:raise ValueError('Incomplete results')
        for pr in result['items']:
            ws=repos.get(pr['repository_url'].split('/repos/')[-1].lower())
            if ws:counts[ws]+=1
        if page*100>=result['total_count']:return counts
    raise ValueError('PR result exceeds GitHub search limit')

if __name__=='__main__':
    print(json.dumps(report(json.loads(sys.stdin.readline()))))
