import sys, subprocess, tempfile
from pathlib import Path
sys.path.insert(0,"hammerspoon")
from activity import collect
with tempfile.TemporaryDirectory() as folder:
    repo=Path(folder)/'repo'
    repo.mkdir()
    def git(*args):
        return subprocess.check_output(['git','-c','core.hooksPath=/dev/null','-C',str(repo),*args])
    git('init','-q','-b','main')
    git('config','user.name','Test')
    for i,email in enumerate(['me@example.test','peer@example.test','me@example.test']):
        if i==2:git('switch','-qc','extra')
        git('config','user.email',email)
        (repo/str(i)).write_text("x")
        git('add',str(i))
        git('-c','commit.gpgsign=false','commit','-qm','Example')
    git('switch','-q','main')
    git('worktree','add','-q',str(Path(folder)/'copy'),'extra')
    rows=collect(dict(roots={'Work':folder},authors=['me@example.test'],since=0))
    assert len(rows)==1 and rows[0]['count']==2 and rows[0]['added']==2,rows
print('PASS authors, branches and duplicate worktree')
