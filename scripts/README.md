# Fish scripts

In your fish config file add following line.

First you need to set the environment variable for easifem configuration. See more at [website](https://www.easifem.com)

```bash
set -q XDG_DATA_HOME
and set -gx EASIFEM_CONFIG_PATH "$XDG_DATA_HOME/easifem"
or set -gx EASIFEM_CONFIG_PATH "$HOME/.config/easifem"
```

```bash
if test -f $EASIFEM_CONFIG_PATH/scripts/easifem_functions.fish
    source $EASIFEM_CONFIG_PATH/scripts/easifem_functions.fish
end
```

After that reload the fish.

## Requirements

- fish 3.5 or newer
- the `easifem` command line tool
- [fd](https://github.com/sharkdp/fd) and [fzf](https://github.com/junegunn/fzf), used to pick files and folders
- `nvim` for `edoc` and `evim`
- optional: `glow` or `bat` for `eview`

Some functions also need these variables in your fish config:

| Variable | Points to | Used by |
| --- | --- | --- |
| `$easifem` | folder that contains the EASIFEM repositories | `etest -n` |
| `$base`, `$classes`, `$acoustic`, `$elasticity` | source folder of each library | `etest -b`, `-c`, `-a`, `-e` |
| `$docs` | documentation folder | `edoc`, `eview` |

To build and install a library from your local sources, use the CLI:

```bash
easifem install base --no-download
```

Without `--no-download`, the sources are downloaded first, which can replace
your local changes.

## Fish functions

| Function | Purpose |
| --- | --- |
| [`erun`](#erun) | Run one Fortran file |
| [`etest`](#etest) | Pick tests and run them |
| `edoc` | Pick a file from `$docs` and open it in `nvim` |
| `eview` | Pick a file from `$docs` and view it with `glow`, `bat` or `cat` |
| `evim` | Pick a Markdown or Fortran file below the current folder and open it in `nvim` |
| `egreet` | Print the EASIFEM banner |

### erun

```fish
erun [-d] [-s] [file] [easifem run flags]
```

Runs a `.F90` or `.f90` file with `easifem run`, from the folder that contains
the file, so relative paths in the program are resolved from there. You are
returned to the folder you started in.

| Command | Result |
| --- | --- |
| `erun path/to/file.F90` | Run that file |
| `erun` | Pick a file below the current folder |
| `erun -d` | Pick a folder first, then a file inside it |
| `erun -s file.F90` | Show only the program output, or the stage that failed |
| `erun file.F90 --rebuild` | Pass other flags on to `easifem run` |

- `easifem run` creates `CMakeLists.txt` and `build/` next to the file.
- `erun` refuses to run if the folder has a `CMakeLists.txt` that easifem did
  not generate, because `easifem run` would overwrite it.
- Paths with spaces are not supported by `easifem run`.

### etest

```fish
etest [-b|-c|-a|-e|-n NAME] [-p] [TARGET] [easifem test flags]
```

Selects `*_test_*.F90` and `*_test_*.f90` programs and runs them with
`easifem test`. Tests use the installed libraries, so after changing library
code, install it first with `--no-download` as shown above.

| Option | Meaning |
| --- | --- |
| `-b`, `-c`, `-a`, `-e` | Look in base, classes, acoustic or elasticity |
| `-n NAME` | Look in `$easifem/NAME` |
| `-p` | Pick individual tests (TAB selects several) |
| `-h` | Show help, including the `easifem test` flags |

`TARGET` is a module name when a library is given, otherwise a folder or a
test file. Without it, you pick a test folder. It must come before any
`easifem test` flags.

```fish
etest                                      # pick a test folder below here
etest Get_test_1.F90                       # run one test file
etest -b Line                              # all tests of base module Line
etest -c -p                                # pick tests from classes
etest -c FEDOF --list                      # show the tests without running them
etest -b Line --filter 'Get*' --parallel 4 # filter, and run 4 at a time
etest -b -r                                # every test in base
```

`-c` means classes here; use `--config` to pass a config file to `easifem`.

## Other scripts

`split-use-only.sh` and `split-use-only.fish` do the same job: they split
Fortran `USE ..., ONLY:` lists into one import per line. They need Python 3 and
are run directly, not sourced.

```bash
./split-use-only.sh src/modules/Line     # preview the changes as a diff
./split-use-only.sh --write file.F90     # edit the file in place
./split-use-only.sh --check src          # exit with status 1 if changes are needed
```
