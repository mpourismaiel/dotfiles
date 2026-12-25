# Sine Workspaces is now Foxfold

The Firefox workspaces mod that lived here has its own repository:
**[ainurdev/foxfold](https://github.com/ainurdev/foxfold)**. New versions only
appear there.

- [Install or update](https://github.com/ainurdev/foxfold#install-or-update)
- [What changes when you come from Sine Workspaces](https://github.com/ainurdev/foxfold#coming-from-sine-workspaces)
- [Script API (`ffws`)](https://github.com/ainurdev/foxfold#script-api-binffws)
- [Manual checks still to do](https://github.com/ainurdev/foxfold/blob/main/VERIFY.md)

## If you installed it from here

Close Firefox, get Foxfold as a new folder and run its installer with the same
profile as before:

```sh
git clone https://github.com/ainurdev/foxfold.git
cd foxfold
./deploy.sh "/absolute/path/to/your/firefox/profile"
```

It replaces the old mod in place. Your workspaces, rules, tabs and settings
stay. If you never picked a look, the sidebar changes from **Follow Firefox** to
**Porcelain Light**. You can change it back under **Settings → Foxfold**.

On Windows, follow [the steps without `deploy.sh`](https://github.com/ainurdev/foxfold#without-deploysh).
Don't run an older guide's PowerShell command again. It can reinstall the old
version from the files it unpacked last time.

## If a script still uses this path

`deploy.sh` and `bin/ffws` here pass their arguments on to a `foxfold` folder
next to this repository:

```
projects/
├── dotfiles/   this repository, under any name
└── foxfold/    git clone https://github.com/ainurdev/foxfold.git
```

Without that folder they stop and print the clone command. They never download
or update anything themselves, so update Foxfold with `git pull` in its folder.

The other tools (`check.sh`, `shoot.sh`, `bin/setup-sine`,
`bin/launch-macos.swift`, the tests) are only in the new repository. The old
source is still in this repository's history, last at
[`7c68fec`](https://github.com/mpourismaiel/dotfiles/tree/7c68fec4ff0d7e548537a8e4d357a3fc54701314/firefox/sine-workspaces).
