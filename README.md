# assets

Game assets for IW4x. The build links each zone into an IW4MS fastfile
with the open-asset-tools Linker and installs the result into the game
directory.

## Requirements

* [build2](https://build2.org/install.xhtml) 0.18.0 or later.
* An x64 build of the Linker and the Unlinker from
  [wroyca's open-asset-tools](https://github.com/wroyca/OpenAssetTools).

## Initialize

From the repository root, create a build configuration next to the
checkout. Set `oat` to the directory with the two tools and `game` to
the Modern Warfare 2 directory:

```sh
oat="$HOME/oat/build/bin/Release_x64"
game="$HOME/.local/share/Steam/steamapps/common/Call of Duty Modern Warfare 2"

bdep init -C ../assets-oat @oat -- -- \
  "config.assets.linker='$oat/Linker'" \
  "config.assets.unlinker='$oat/Unlinker'" \
  "config.install.root='$game/'"
```

The first `--` ends the configuration options and the second one passes
the variables to the package. Keep the inner single quotes so that a
path with spaces stays one value.

## Build

```sh
b
b test
```

`b` builds the fastfiles and `b test` reads each one back with the
Unlinker.

## Install

```sh
b install
```

The fastfiles go to `zone/<project>/` under the game directory
(`zone/iw4/patch_mp.ff`, say), and the localized ones to
`zone/<project>/<language>/`. The IW4x client loads each one by that
path, `iw4/patch_mp` for example.

To install into a directory other than the configured one, pass the
install root on the command line. For example, for the Steam
installation on Linux:

```sh
b install "config.install.root='$HOME/.local/share/Steam/steamapps/common/Call of Duty Modern Warfare 2/'"
```

The override only applies to this invocation. To make it permanent,
reconfigure with the same variable:

```sh
b configure "config.install.root='$HOME/.local/share/Steam/steamapps/common/Call of Duty Modern Warfare 2/'"
```
