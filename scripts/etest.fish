function etest -d "pick easifem tests and run them with easifem test"
    argparse -i h/help p/pick \
        b/base c/classes a/acoustic e/elasticity 'n/name=' -- $argv
    or return 1

    if set -ql _flag_help
        echo "Usage: etest [-b|-c|-a|-e|-n NAME] [-p] [TARGET] [easifem test flags]

  -b/--base -c/--classes -a/--acoustic -e/--elasticity
                   look for tests in that library
  -n/--name NAME   look for tests in \$easifem/NAME
                   (without a library: the current directory)
  -p/--pick        pick individual tests (TAB selects several)

TARGET comes before any easifem test flags:
  with a library   a module name, such as Line
  without one      a directory or a test file
  omitted          pick a test folder, or use the whole tree with -r

Examples:
  etest                          pick a test folder below here
  etest -b Line                  all tests of base module Line
  etest -c -p                    pick tests from classes
  etest -b Line --filter 'Get*' --parallel 4
  etest -c FEDOF --list          show the tests without running them

Flags of easifem test (use --config, as -c means classes here):"
        easifem test --help | sed -n '/^Flags:/,$p'
        return 0
    end

    # Library to search
    set -l lib
    set -l root .
    set -l use_lib yes
    if set -ql _flag_base
        set lib $base
    else if set -ql _flag_classes
        set lib $classes
    else if set -ql _flag_acoustic
        set lib $acoustic
    else if set -ql _flag_elasticity
        set lib $elasticity
    else if set -ql _flag_name
        set lib $easifem/$_flag_name
    else
        set use_lib no
    end
    if test $use_lib = yes
        if not test -d "$lib"
            echo "etest: library directory not found: $lib" >&2
            return 1
        end
        set root $lib
    end

    # TARGET is the first argument, unless that is already a flag
    set -l target
    if set -q argv[1]; and not string match -q -- '-*' $argv[1]
        set target $argv[1]
        set -e argv[1]
    end

    set -l recursive
    if test -n "$target"
        if test -n "$lib"
            set root
            for dir in $lib/src/modules/$target $lib/tests/$target
                test -d $dir; or continue
                # some libraries keep their tests outside src/modules
                if test -n "$(fd -I --type f -1 '_test_.+\.[fF]90$' $dir)"
                    set root $dir
                    break
                end
            end
            if test -z "$root"
                echo "etest: no tests found for module $target in $lib" >&2
                return 1
            end
            set recursive --recursive
        else if test -f $target
            easifem test (path dirname -- $target) --filter (path basename -- $target) $argv
            return $status
        else if test -d $target
            set root $target
        else
            echo "etest: no such directory or test file: $target" >&2
            return 1
        end
    end

    set -l find_tests fd -I --type f -E build -E CMakeFiles --base-directory $root \
        --strip-cwd-prefix '_test_.+\.[fF]90$'

    if set -ql _flag_pick
        set -l tests ($find_tests | sort | fzf --multi)
        test -n "$tests"; or return 1
        set -l filters
        for t in $tests
            set -a filters --filter $t
        end
        easifem test $root --recursive $filters $argv
        return $status
    end

    if test -z "$target"; and not contains -- -r $argv; and not contains -- --recursive $argv
        set -l folders ($find_tests | path dirname | sort -u)
        if test -z "$folders"
            echo "etest: no *_test_*.F90 programs in $root" >&2
            return 1
        end
        set -l folder (printf '%s\n' $folders | fzf --select-1)
        test -n "$folder"; or return 1
        set root $root/$folder
    end

    easifem test $root $recursive $argv
end
