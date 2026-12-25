function _easifem_output_reshape -d "show only the last stage of an easifem run log"
    if not test -f "$argv[1]"
        echo "a text file input is necessary"
        return 1
    end
    set -l logfile $argv[1]

    # easifem logs "<date> <time> running cmd:  [...]" before the configure,
    # build and run stages. The last one is the stage that finished or failed.
    set -l marker (grep -nE '^[0-9/]+ [0-9:]+ running cmd: ' $logfile | tail -n 1)
    if test -z "$marker"
        cat $logfile
        return 0
    end

    if string match -q '*running cmd:*[cmake --build*' -- $marker
        echo "!! BUILDING ERROR IS DETECTED !!"
    else if string match -q '*running cmd:*[cmake *' -- $marker
        echo "!! CONFIG ERROR IS DETECTED !!"
    else if grep -qE '^[0-9/]+ [0-9:]+ \[err\]' $logfile
        echo "!! RUNNING ERROR IS DETECTED !!"
    end

    set -l rownum (string split -f 1 : -- $marker)
    tail -n +(math $rownum + 1) $logfile
end
