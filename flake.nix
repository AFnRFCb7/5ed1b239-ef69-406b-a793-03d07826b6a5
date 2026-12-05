{
    inputs = { } ;
    outputs =
        { self } :
            {
                lib =
                    { input ? x : x , output ? x : x } :
                        let
                            check =
                                system : runNixOSTest : { pass ? true } :
                                    runNixOSTest
                                        {
                                            name = "promoter-core" ;
                                            nodes.client = { ... } : { } ;
                                            testScript =
                                                if pass then
                                                    ''
                                                        client.wait_for_unit("multi-user.target")
                                                    ''
                                                else
                                                    ''
                                                        assert False, "Intentional test failure"
                                                    '' ;
                                        } ;
                            implementation =
                                { pkgs , ... } @module :
                                    let
                                        inputed = input module ;
                                        in
                                            with inputed ;
                                                {
                                                    options.promoter =
                                                        {
                                                            bin =
                                                                {
                                                                    halt =
                                                                        lib.mkOption
                                                                            {
                                                                                default =
                                                                                    pkgs.writeShellApplication
                                                                                        {
                                                                                            name = "halt" ;
                                                                                            runtimeInputs = [ pkgs.coreutils pkgs.flock ] ;
                                                                                            text =
                                                                                                ''
                                                                                                    mkdir --parents "${ config.promoter.directory }"
                                                                                                    exec 154> "${ config.promoter.directory }/control.lock"
                                                                                                    flock -x 154
                                                                                                    echo HALT > "${ config.promoter.directory }/control.asc"
                                                                                                    if [[ -f "${ config.promoter.directory }/control.pid" ]]
                                                                                                    then
                                                                                                        flock -u 154
                                                                                                        PID="$( cat "${ config.promoter.directory }/control.pid" )"
                                                                                                        tail --follow --pid="$PID" /dev/null
                                                                                                    fi
                                                                                                '' ;
                                                                                        } ;
                                                                                type = lib.types.package ;
                                                                            } ;
                                                                    poll =
                                                                        lib.mkOption
                                                                            {
                                                                                default =
                                                                                    pkgs.writeShellApplication
                                                                                        {
                                                                                            name = "poll" ;
                                                                                            runtimeInputs =
                                                                                                let
                                                                                                    execute =
                                                                                                        pkgs.writeShellApplication
                                                                                                            {
                                                                                                                name = "execute" ;
                                                                                                                runtimeInputs = [ pkgs.bash pkgs.coreutils jq ] ;
                                                                                                                text =
                                                                                                                    ''
                                                                                                                        exports=()
                                                                                                                        while [[ "$#" -gt 0 ]]
                                                                                                                        do
                                                                                                                            case "$1" in
                                                                                                                                --command)
                                                                                                                                    if [[ "$#" -lt 2 ]]
                                                                                                                                    then
                                                                                                                                        exit 9
                                                                                                                                    fi
                                                                                                                                    COMMAND="$2"
                                                                                                                                    shift 2
                                                                                                                                    ;;
                                                                                                                                --export)
                                                                                                                                    if [[ "$#" -lt 3 ]]
                                                                                                                                    then
                                                                                                                                        exit 9
                                                                                                                                    fi
                                                                                                                                    NAME="$2"
                                                                                                                                    VALUE="$3"
                                                                                                                                    exports+=( "$NAME=$VALUE" )
                                                                                                                                    shift 3
                                                                                                                                    ;;
                                                                                                                                --name)
                                                                                                                                    if [[ "$#" -lt 2 ]]
                                                                                                                                    then
                                                                                                                                        exit 9
                                                                                                                                    fi
                                                                                                                                    NAME_="$2"
                                                                                                                                    shift 2
                                                                                                                                    ;;
                                                                                                                                --output)
                                                                                                                                    if [[ "$#" -lt 2 ]]
                                                                                                                                    then
                                                                                                                                        exit 9
                                                                                                                                    fi
                                                                                                                                    OUTPUT="$2"
                                                                                                                                    if [[ "$OUTPUT" != "text" ]] && [[ "$OUTPUT" != "json" ]]
                                                                                                                                    then
                                                                                                                                        exit 9
                                                                                                                                    fi
                                                                                                                                    shift 2
                                                                                                                                    ;;
                                                                                                                                --status)
                                                                                                                                    if [[ "$#" -lt 2 ]]
                                                                                                                                    then
                                                                                                                                        exit 9
                                                                                                                                    fi
                                                                                                                                    STATUS="$2"
                                                                                                                                    shift 2
                                                                                                                                    ;;
                                                                                                                                --terminal)
                                                                                                                                    if [[ "$#" -lt 2 ]]
                                                                                                                                    then
                                                                                                                                        exit 9
                                                                                                                                    fi
                                                                                                                                    TERMINAL="$2"
                                                                                                                                    shift 2
                                                                                                                                    ;;
                                                                                                                                *)
                                                                                                                                    exit 9
                                                                                                                                    ;;
                                                                                                                            esac
                                                                                                                        done
                                                                                                                        EXIT_CODE=0
                                                                                                                        EXPORTS_JSON="$( jq --null-input --sort-keys --args '$ARGS.positional | map(capture("^(?<name>[^=]+)=(?<value>.*)$") | { (.name) : .value } ) | add // {}' "${ "$" }{exports[@]}" )"
                                                                                                                        if [[ "$STATUS" == true ]]
                                                                                                                        then
                                                                                                                            mkdir --parents "${ config.promoter.directory }/temporary"
                                                                                                                            BEFORE="$( date +%s )"
                                                                                                                            STANDARD_ERROR_FILE="$( mktemp --suffix ".standard-error" "${ config.promoter.directory }/temporary/XXXXXXXX" )"
                                                                                                                            STANDARD_OUTPUT_FILE="$( mktemp --suffix ".standard-output" "${ config.promoter.directory }/temporary/XXXXXXXX" )"
                                                                                                                            for EXPORT in "${ "$" }{exports[@]}"
                                                                                                                            do
                                                                                                                                # shellcheck disable=SC2163
                                                                                                                                export "$EXPORT"
                                                                                                                            done
                                                                                                                            if bash -c "$COMMAND" > "$STANDARD_OUTPUT_FILE" 2> "$STANDARD_ERROR_FILE"
                                                                                                                            then
                                                                                                                                EXIT_CODE="$?"
                                                                                                                            else
                                                                                                                                EXIT_CODE="$?"
                                                                                                                            fi
                                                                                                                            AFTER="$( date +%s )"
                                                                                                                            ELAPSED=$(( AFTER - BEFORE ))
                                                                                                                            if [[ "$OUTPUT" == "text" ]]
                                                                                                                            then
                                                                                                                                jq \
                                                                                                                                    --null-input \
                                                                                                                                    --sort-keys \
                                                                                                                                    --argjson AFTER "$AFTER" \
                                                                                                                                    --argjson BEFORE "$BEFORE" \
                                                                                                                                    --arg COMMAND "$COMMAND" \
                                                                                                                                    --argjson ELAPSED "$ELAPSED" \
                                                                                                                                    --argjson EXIT_CODE "$EXIT_CODE" \
                                                                                                                                    --argjson EXPORTS "$EXPORTS_JSON" \
                                                                                                                                    --arg NAME "$NAME_" \
                                                                                                                                    --arg OUTPUT "$OUTPUT" \
                                                                                                                                    --rawfile STANDARD_ERROR "$STANDARD_ERROR_FILE" \
                                                                                                                                    --rawfile STANDARD_OUTPUT "$STANDARD_OUTPUT_FILE" \
                                                                                                                                    --argjson STATUS "$STATUS" \
                                                                                                                                    '{
                                                                                                                                        "after" : $AFTER ,
                                                                                                                                        "before" : $BEFORE ,
                                                                                                                                        "command" : $COMMAND ,
                                                                                                                                        "exit-code" : $EXIT_CODE ,
                                                                                                                                        "elapsed" : $ELAPSED ,
                                                                                                                                        "exports" : $EXPORTS ,
                                                                                                                                        "name" : $NAME ,
                                                                                                                                        "output" : $OUTPUT ,
                                                                                                                                        "standard-error" : $STANDARD_ERROR ,
                                                                                                                                        "standard-output" : $STANDARD_OUTPUT ,
                                                                                                                                        "status" : $STATUS
                                                                                                                                    }'
                                                                                                                            elif [[ "$OUTPUT" == "json" ]]
                                                                                                                            then
                                                                                                                                if [[ -s "$STANDARD_OUTPUT_FILE" ]]
                                                                                                                                then
                                                                                                                                    STANDARD_OUTPUT="$( jq --sort-keys '.' "$STANDARD_OUTPUT_FILE" )"
                                                                                                                                else
                                                                                                                                    STANDARD_OUTPUT='null'
                                                                                                                                fi
                                                                                                                                jq \
                                                                                                                                    --null-input \
                                                                                                                                    --sort-keys \
                                                                                                                                    --argjson AFTER "$AFTER" \
                                                                                                                                    --argjson BEFORE "$BEFORE" \
                                                                                                                                    --arg COMMAND "$COMMAND" \
                                                                                                                                    --argjson ELAPSED "$ELAPSED" \
                                                                                                                                    --argjson EXIT_CODE "$EXIT_CODE" \
                                                                                                                                    --argjson EXPORTS "$EXPORTS_JSON" \
                                                                                                                                    --arg NAME "$NAME_" \
                                                                                                                                    --arg OUTPUT "$OUTPUT" \
                                                                                                                                    --rawfile STANDARD_ERROR "$STANDARD_ERROR_FILE" \
                                                                                                                                    --argjson STANDARD_OUTPUT "$STANDARD_OUTPUT" \
                                                                                                                                    --argjson STATUS "$STATUS" \
                                                                                                                                    '{
                                                                                                                                        "after" : $AFTER ,
                                                                                                                                        "before" : $BEFORE ,
                                                                                                                                        "command" : $COMMAND ,
                                                                                                                                        "exit-code" : $EXIT_CODE ,
                                                                                                                                        "elapsed" : $ELAPSED ,
                                                                                                                                        "exports" : $EXPORTS ,
                                                                                                                                        "name" : $NAME ,
                                                                                                                                        "output" : $OUTPUT ,
                                                                                                                                        "standard-error" : $STANDARD_ERROR ,
                                                                                                                                        "standard-output" : $STANDARD_OUTPUT ,
                                                                                                                                        "status" : $STATUS
                                                                                                                                    }'
                                                                                                                            else
                                                                                                                                exit 9
                                                                                                                            fi
                                                                                                                            rm "$STANDARD_ERROR_FILE" "$STANDARD_OUTPUT_FILE"
                                                                                                                        else
                                                                                                                            jq \
                                                                                                                                --null-input \
                                                                                                                                --sort-keys \
                                                                                                                                --arg COMMAND "$COMMAND" \
                                                                                                                                --argjson EXPORTS "$EXPORTS_JSON" \
                                                                                                                                --arg NAME "$NAME_" \
                                                                                                                                --arg OUTPUT "$OUTPUT" \
                                                                                                                                --argjson STATUS "$STATUS" \
                                                                                                                                '{ "command" : $COMMAND , "exports" : $EXPORTS , "name" : $NAME , "status" : $STATUS }'
                                                                                                                        fi
                                                                                                                        if [[ "$TERMINAL" == true ]] && [[ "$STATUS" == false ]]
                                                                                                                        then
                                                                                                                            exit 9
                                                                                                                        else
                                                                                                                            exit "$EXIT_CODE"
                                                                                                                        fi
                                                                                                                    '' ;
                                                                                                            } ;
                                                                                                    jq =
                                                                                                        pkgs.writeShellApplication
                                                                                                            {
                                                                                                                name = "jq" ;
                                                                                                                runtimeInputs = [ pkgs.coreutils pkgs.jq ] ;
                                                                                                                text =
                                                                                                                    ''
                                                                                                                        if [[ ! -t 0 ]]
                                                                                                                        then
                                                                                                                            INPUT="$( mktemp )"
                                                                                                                            trap 'rm -f "$INPUT"' EXIT
                                                                                                                            cat > "$INPUT"
                                                                                                                            if ${ pkgs.jq }/bin/jq "$@" < "$INPUT"
                                                                                                                            then
                                                                                                                                exit 0
                                                                                                                            else
                                                                                                                                STATUS="$?"
                                                                                                                                echo "jq failed (exit $STATUS)" >&2
                                                                                                                                echo "Arguments: $*" >&2
                                                                                                                                echo "INPUT: $INPUT" >&2
                                                                                                                                echo "Input:" >&2
                                                                                                                                cat -n "$INPUT" >&2
                                                                                                                                exit "$STATUS"
                                                                                                                            fi
                                                                                                                        else
                                                                                                                            if ${ pkgs.jq }/bin/jq "$@"
                                                                                                                            then
                                                                                                                                exit 0
                                                                                                                            else
                                                                                                                                STATUS="$?"
                                                                                                                                echo "jq failed (exit $STATUS)" >&2
                                                                                                                                echo "Arguments: $*" >&2
                                                                                                                                exit "$STATUS"
                                                                                                                            fi
                                                                                                                        fi
                                                                                                                    '' ;
                                                                                                            } ;
                                                                                                    in
                                                                                                        [
                                                                                                            execute
                                                                                                            pkgs.coreutils
                                                                                                            jq
                                                                                                            (
                                                                                                                pkgs.writeShellApplication
                                                                                                                    {
                                                                                                                        name = "launch" ;
                                                                                                                        runtimeInputs =
                                                                                                                            [
                                                                                                                                jq
                                                                                                                                (
                                                                                                                                    pkgs.writeShellApplication
                                                                                                                                        {
                                                                                                                                            name = "iterate" ;
                                                                                                                                            runtimeInputs =
                                                                                                                                                [
                                                                                                                                                    jq
                                                                                                                                                    (
                                                                                                                                                        pkgs.writeShellApplication
                                                                                                                                                            {
                                                                                                                                                                name = "repository" ;
                                                                                                                                                                runtimeInputs =
                                                                                                                                                                    [
                                                                                                                                                                        pkgs.coreutils
                                                                                                                                                                        pkgs.git
                                                                                                                                                                        jq
                                                                                                                                                                        pkgs.nix
                                                                                                                                                                        pkgs.yq-go
                                                                                                                                                                        (
                                                                                                                                                                            pkgs.writeShellApplication
                                                                                                                                                                                {
                                                                                                                                                                                    name = "branch" ;
                                                                                                                                                                                    runtimeInputs =
                                                                                                                                                                                        [
                                                                                                                                                                                            execute
                                                                                                                                                                                            pkgs.coreutils
                                                                                                                                                                                            pkgs.git
                                                                                                                                                                                            jq
                                                                                                                                                                                            pkgs.nix
                                                                                                                                                                                            (
                                                                                                                                                                                                pkgs.writeShellApplication
                                                                                                                                                                                                    {
                                                                                                                                                                                                        name = "bootstrap" ;
                                                                                                                                                                                                        runtimeInputs = [ execute pkgs.coreutils pkgs.git ] ;
                                                                                                                                                                                                        text =
                                                                                                                                                                                                            ''
                                                                                                                                                                                                                STATUS=true
                                                                                                                                                                                                                echo '['
                                                                                                                                                                                                                trap 'echo "]"' EXIT
                                                                                                                                                                                                                # shellcheck disable=SC2016
                                                                                                                                                                                                                : "${ "$" }{WORK_DIR:?WORK_DIR must be exported by the calling script}"
                                                                                                                                                                                                                cd "$WORK_DIR/candidate"
                                                                                                                                                                                                                # shellcheck disable=SC2016
                                                                                                                                                                                                                execute --command 'git switch --orphan "$TARGET"' --name "switch" --output "text" --export TARGET "$TARGET" --status "$STATUS" --terminal false || STATUS=false
                                                                                                                                                                                                                echo ','
                                                                                                                                                                                                                execute --command 'git commit -m "" --allow-empty --allow-empty-message' --name "commit" --output "text" --status "$STATUS" --terminal false || STATUS=false
                                                                                                                                                                                                                echo ','
                                                                                                                                                                                                                SSH=${ pkgs.openssh }
                                                                                                                                                                                                                # shellcheck disable=SC2016
                                                                                                                                                                                                                execute --command 'git push origin "HEAD:$TARGET"' --name "push" --export SSH "$SSH" --output "text" --status "$STATUS" --terminal false || STATUS=false
                                                                                                                                                                                                                echo ','
                                                                                                                                                                                                                # shellcheck disable=SC2016
                                                                                                                                                                                                                execute --command 'git fetch origin "+$TARGET:refs/remotes/origin/$TARGET"' --name "fetch" --output "text" --export SSH "$SSH" --status "$STATUS" --terminal true
                                                                                                                                                                                                            '' ;
                                                                                                                                                                                                    }
                                                                                                                                                                                            )
                                                                                                                                                                                            (
                                                                                                                                                                                                pkgs.writeShellApplication
                                                                                                                                                                                                    {
                                                                                                                                                                                                        name = "check" ;
                                                                                                                                                                                                        runtimeInputs = [ execute pkgs.coreutils pkgs.git jq pkgs.nix ] ;
                                                                                                                                                                                                        text =
                                                                                                                                                                                                            ''
                                                                                                                                                                                                                : "${ "$" }{CHECK:?CHECK must be exported by the calling script}"
                                                                                                                                                                                                                : "${ "$" }{WORK_DIR:?WORK_DIR must be exported by the calling script}"
                                                                                                                                                                                                                cd "$WORK_DIR/machine"
                                                                                                                                                                                                                STATUS=true
                                                                                                                                                                                                                echo '['
                                                                                                                                                                                                                trap 'echo "]"' EXIT
                                                                                                                                                                                                                # shellcheck disable=SC2016
                                                                                                                                                                                                                execute --command 'nix --extra-experimental-features "nix-command flakes" eval --raw ".#lib.checks.$CHECK.drvPath" --override-input candidate "git+file://$WORK_DIR/candidate"' --name eval --output "text" --export CHECK --status "$STATUS" --export WORK_DIR "$WORK_DIR" --terminal false || STATUS=false
                                                                                                                                                                                                                echo ','
                                                                                                                                                                                                                DERIVATION="$( nix --extra-experimental-features "nix-command flakes" eval --raw ".#lib.checks.$CHECK.drvPath"  --override-input candidate "git+file://$WORK_DIR/candidate" )"
                                                                                                                                                                                                                # shellcheck disable=SC2016
                                                                                                                                                                                                                execute --command 'nix build --extra-experimental-features "nix-command flakes" "$DERIVATION" --no-link --show-trace' --name "build" --output "text" --export DERIVATION "$DERIVATION" --status "$STATUS" --terminal true
                                                                                                                                                                                                            '' ;
                                                                                                                                                                                                    }
                                                                                                                                                                                            )
                                                                                                                                                                                        ] ;
                                                                                                                                                                                    text =
                                                                                                                                                                                        ''
                                                                                                                                                                                            : "${ "$" }{BRANCH:?BRANCH must be exported by the calling script}"
                                                                                                                                                                                            : "${ "$" }{WORK_DIR:?WORK_DIR must be exported by the calling script}"
                                                                                                                                                                                            cd "$WORK_DIR/candidate"
                                                                                                                                                                                            STATUS=true
                                                                                                                                                                                            echo '['
                                                                                                                                                                                            trap 'echo "]"' EXIT
                                                                                                                                                                                            SSH=${ pkgs.openssh }
                                                                                                                                                                                            # shellcheck disable=SC2016
                                                                                                                                                                                            execute --command 'git fetch origin "+$TARGET:refs/remotes/origin/$TARGET"' --name "fetch" --output "text" --export SSH "$SSH" --export TARGET "$TARGET" --status "$STATUS" --terminal false || STATUS=false
                                                                                                                                                                                            echo ','
                                                                                                                                                                                            if [[ "$STATUS" == false ]]
                                                                                                                                                                                            then
                                                                                                                                                                                                STATUS=true
                                                                                                                                                                                                # shellcheck disable=SC2016
                                                                                                                                                                                                execute --command 'bootstrap' --name bootstrap --output "json" --export TARGET "$TARGET" --status "$STATUS" --terminal false || STATUS=false
                                                                                                                                                                                                echo ','
                                                                                                                                                                                            fi
                                                                                                                                                                                            # shellcheck disable=SC2016
                                                                                                                                                                                            execute --command 'git switch --detach "refs/remotes/origin/${ "$" }{BRANCH}"' --name "switch" --output "text" --export BRANCH "$BRANCH" --status "$STATUS" --terminal false || STATUS=false
                                                                                                                                                                                            echo ','
                                                                                                                                                                                            # shellcheck disable=SC2016
                                                                                                                                                                                            execute --command 'git rebase "origin/$TARGET"' --name rebase --output "text" --export TARGET "$TARGET" --status "$STATUS" --terminal false || STATUS=false
                                                                                                                                                                                            cd "$WORK_DIR/machine"
                                                                                                                                                                                            echo ','
#                                                                                                                                                                                            CHECKS_JSON="{}" ;
#                                                                                                                                                                                            while IFS= read -r CHECK
#                                                                                                                                                                                            do
#                                                                                                                                                                                                # shellcheck disable=SC2016
#                                                                                                                                                                                                RESULT="$( execute --command 'check' --name "$CHECK" --output "json" --export CHECK "$CHECK" --status "$STATUS" --terminal false | jq '.' )" || STATUS=false
#                                                                                                                                                                                                CHECKS_JSON="$( jq --null-input --sort-keys --arg check "$CHECK" --argjson RESULT "$RESULT" --argjson checks "$CHECKS_JSON" '$checks + { ($check): [ $RESULT ] }' )"
#                                                                                                                                                                                            done < <( nix --extra-experimental-features "nix-command flakes" eval --json .#lib.checks --override-input candidate "git+file://$WORK_DIR/candidate" | jq -r 'keys[]' | sort )
#                                                                                                                                                                                            jq --null-input --sort-keys --argjson CHECKS "$CHECKS_JSON" '{ "checks" : $CHECKS }'
#                                                                                                                                                                                            echo ','
                                                                                                                                                                                            SSH=${ pkgs.openssh }
                                                                                                                                                                                            # shellcheck disable=SC2016
                                                                                                                                                                                            execute --command 'nix --extra-experimental-features "nix-command flakes" flake check --show-trace --override-input candidate "git+file://$WORK_DIR/candidate"' --name "check" --export WORK_DIR "$WORK_DIR" --output "text" --status "$STATUS" --terminal false || STATUS=false
                                                                                                                                                                                            echo ','
                                                                                                                                                                                            cd "$WORK_DIR/candidate"
                                                                                                                                                                                            # shellcheck disable=SC2016
                                                                                                                                                                                            execute --command 'git push origin "HEAD:refs/heads/$TARGET"' --name "push" --output "text" --export SSH "$SSH" --export TARGET "$TARGET" --status "$STATUS" --terminal false || STATUS=false
                                                                                                                                                                                            echo ','
                                                                                                                                                                                            # shellcheck disable=SC2016
                                                                                                                                                                                            execute --command 'git push origin "HEAD:refs/heads/$SUCCESS$BRANCH"' --name "success" --output "text" --export BRANCH "$BRANCH" --export SSH "$SSH" --export SUCCESS "$SUCCESS" --status "$STATUS" --terminal false || true
                                                                                                                                                                                            echo ','
                                                                                                                                                                                            FAILURE_STATUS=false
                                                                                                                                                                                            if [[ "$STATUS" == "false" ]]
                                                                                                                                                                                            then
                                                                                                                                                                                                FAILURE_STATUS=true
                                                                                                                                                                                            fi
                                                                                                                                                                                            # shellcheck disable=SC2016
                                                                                                                                                                                            execute --command 'git push origin "HEAD:refs/heads/$FAILURE$BRANCH"' --name "failure" --output "text" --export BRANCH "$BRANCH" --export FAILURE "$FAILURE" --export SSH "$SSH" --status "$FAILURE_STATUS" --terminal false || true
                                                                                                                                                                                            echo ','
                                                                                                                                                                                            # shellcheck disable=SC2016
                                                                                                                                                                                            execute --command 'git push origin "$BRANCH" --delete' --name "delete" --export BRANCH "$BRANCH" --output "text" --export SSH "$SSH" --status true --terminal false

                                                                                                                                                                                            cd "$WORK_DIR/candidate"
                                                                                                                                                                                            execute --command 'nix --extra-experimental-features "nix-command flakes" -vvv flake update --show-trace' --name 'update' --output 'text' --status "$STATUS" --terminal false || STATUS=false
                                                                                                                                                                                            execute --command 'git add flake.lock' --name 'add flake lock' --output 'text' --status "$STATUS" --terminal false || STATUS=false
                                                                                                                                                                                            execute --command 'if ! git diff --cached --quiet ; then git commit -m "FLAKE LOCK UPDATE" ; fi' --name 'commit flake lock update' --output 'text' --status "$STATUS" --terminal false || STATUS=false
                                                                                                                                                                                            # shellcheck disable=SC2016
                                                                                                                                                                                            execute --command 'git push origin  "HEAD:refs/heads/$TARGET"' --name 'git push flake update' --export TARGET "$TARGET" --output 'text' --status "$STATUS" --terminal true
                                                                                                                                                                                        '' ;
                                                                                                                                                                                }
                                                                                                                                                                        )
                                                                                                                                                                    ] ;
                                                                                                                                                                text =
                                                                                                                                                                    ''
                                                                                                                                                                        STATUS=true
                                                                                                                                                                        mkdir --parents "${ config.promoter.directory }/temporary"
                                                                                                                                                                        JSON="$( mktemp --suffix ".json" ${ config.promoter.directory }/temporary/XXXXXXXX )"
                                                                                                                                                                        jq --sort-keys '.' > "$JSON"
                                                                                                                                                                        NAME="$( jq --raw-output --sort-keys ".name" "$JSON" )"
                                                                                                                                                                        WORK_DIR="$( mktemp --directory "${ config.promoter.directory }/temporary/XXXXXXXX" )"
                                                                                                                                                                        trap 'rm --recursive --force "$WORK_DIR"' EXIT
                                                                                                                                                                        export WORK_DIR
                                                                                                                                                                        mkdir --parents "$WORK_DIR/machine"
                                                                                                                                                                        cd "$WORK_DIR/machine"
                                                                                                                                                                        execute --command 'git init' --name "pre-init" --output "text" --status "$STATUS" --terminal false || STATUS=false
                                                                                                                                                                        cat ${ ./machine.nix } > flake.nix
                                                                                                                                                                        execute --command 'git add flake.nix' --name "add machine flake" --output "text" --status "$STATUS" --terminal false || STATUS=false
                                                                                                                                                                        mkdir --parents "$WORK_DIR/candidate"
                                                                                                                                                                        cd "$WORK_DIR/candidate"
                                                                                                                                                                        execute --command 'git init' --name 'git init' --output text --status "$STATUS" --terminal false || STATUS=false
                                                                                                                                                                        SSH_COMMAND="$( jq --raw-output --sort-keys '.value.committer["ssh-command"]' "$JSON" )"
                                                                                                                                                                        # shellcheck disable=SC2016
                                                                                                                                                                        execute --command 'git config core.sshCommand "$SSH_COMMAND"' --name "ssh-command" --output "text" --export SSH_COMMAND "$SSH_COMMAND" --status "$STATUS" --terminal false || STATUS=false
                                                                                                                                                                        EMAIL="$( jq --raw-output --sort-keys '.value.committer.email' "$JSON" )"
                                                                                                                                                                        # shellcheck disable=SC2016
                                                                                                                                                                        execute --command 'git config user.email "$EMAIL"' --name "email" --output "text" --export EMAIL "$EMAIL" --status "$STATUS" --terminal false || STATUS=false
                                                                                                                                                                        NAME="$( jq --raw-output --sort-keys '.value.committer.name' "$JSON" )"
                                                                                                                                                                        # shellcheck disable=SC2016
                                                                                                                                                                        execute --command 'git config user.name "$NAME"' --name "name" --output "text" --export NAME "$NAME" --status "$STATUS" --terminal false || STATUS=false
                                                                                                                                                                        URL="$( jq --raw-output --sort-keys '.value.url' "$JSON" )"
                                                                                                                                                                        if execute --command 'git remote get-url origin' --name "get-url" --output "text" --status "$STATUS" --terminal false
                                                                                                                                                                        then
                                                                                                                                                                            # shellcheck disable=SC2016
                                                                                                                                                                            execute --command 'git remote set-url origin "$URL"' --name "set-url" --output "text" --export URL "$URL" --status "$STATUS" --terminal false || STATUS=false
                                                                                                                                                                        else
                                                                                                                                                                            # shellcheck disable=SC2016
                                                                                                                                                                            execute --command 'git remote add origin "$URL"' --name "add" --output "text" --export URL "$URL" --status "$STATUS" --terminal false || STATUS=false
                                                                                                                                                                        fi
                                                                                                                                                                        PREPARATION="$( jq --raw-output --sort-keys '.value.branch.preparation' "$JSON" )"
                                                                                                                                                                        TARGET="$( jq --raw-output --sort-keys '.value.branch.target' "$JSON" )"
                                                                                                                                                                        SUCCESS="$( jq --raw-output --sort-keys '.value.branch.success' "$JSON" )"
                                                                                                                                                                        FAILURE="$( jq --raw-output --sort-keys '.value.branch.failure' "$JSON" )"
                                                                                                                                                                        SSH=${ pkgs.openssh }
                                                                                                                                                                        # shellcheck disable=SC2016
                                                                                                                                                                        execute --command 'git fetch origin "+refs/heads/$PREPARATION*:refs/remotes/origin/$PREPARATION*"' --name "fetch" --output "text" --export SSH "$SSH" --export PREPARATION "$PREPARATION" --status "$STATUS" --terminal false || STATUS=false
                                                                                                                                                                        BRANCHES_JSON="{}"
                                                                                                                                                                        while IFS= read -r BRANCH
                                                                                                                                                                        do
                                                                                                                                                                            #shellcheck disable=SC2016
                                                                                                                                                                            RESULT="$( execute --command "branch" --name "$BRANCH" --output "json" --export BRANCH "$BRANCH" --export SUCCESS "$SUCCESS" --export FAILURE "$FAILURE" --export PREPARATION "$PREPARATION" --export TARGET "$TARGET" --status "$STATUS" --terminal false )" || STATUS=false
                                                                                                                                                                            BRANCHES_JSON="$( jq --null-input --sort-keys --arg branch "$BRANCH" --argjson RESULT "$RESULT" --argjson branches "$BRANCHES_JSON" '$branches + { ($branch): [ $RESULT ] }' )"
                                                                                                                                                                        done < <( git for-each-ref --format='%(refname:strip=3)' "refs/remotes/origin/$PREPARATION*" | sort )
                                                                                                                                                                        jq --null-input --sort-keys --argjson BRANCHES "$BRANCHES_JSON" '{ "branches" : $BRANCHES }'
                                                                                                                                                                    '' ;
                                                                                                                                                            }
                                                                                                                                                    )
                                                                                                                                                ] ;
                                                                                                                                            text =
                                                                                                                                                let
                                                                                                                                                    mapper =
                                                                                                                                                        name : value :
                                                                                                                                                            ''
                                                                                                                                                                jq --sort-keys '.' ${ builtins.toFile "repository.json" ( builtins.toJSON { name = name ; value = value ; } ) } | repository | jq --slurp '[.]'
                                                                                                                                                            '' ;
                                                                                                                                                    in builtins.concatStringsSep "\n" ( builtins.attrValues ( builtins.mapAttrs mapper config.promoter.polling ) ) ;
                                                                                                                                        }
                                                                                                                                )
                                                                                                                                (
                                                                                                                                    pkgs.writeShellApplication
                                                                                                                                        {
                                                                                                                                            name = "proceed" ;
                                                                                                                                            runtimeInputs = [ pkgs.coreutils pkgs.flock ] ;
                                                                                                                                            text =
                                                                                                                                                ''
                                                                                                                                                    exec 186> "${ config.promoter.directory }/control.lock"
                                                                                                                                                    flock -x 186
                                                                                                                                                    if [[ ! -f "${ config.promoter.directory }/control.asc" ]]
                                                                                                                                                    then
                                                                                                                                                        echo POLL > "${ config.promoter.directory }/control.asc"
                                                                                                                                                    fi
                                                                                                                                                    STATE="$( cat "${ config.promoter.directory }/control.asc" )"
                                                                                                                                                    if [[ "$STATE" != "POLL" ]]
                                                                                                                                                    then
                                                                                                                                                        exit 1
                                                                                                                                                    fi
                                                                                                                                                '' ;
                                                                                                                                        }
                                                                                                                                )
                                                                                                                            ] ;
                                                                                                                        text =
                                                                                                                            ''
                                                                                                                                iterate | jq --slurp '[.]'
                                                                                                                            '' ;
                                                                                                                    }
                                                                                                            )
                                                                                                        ] ;
                                                                                            text =
                                                                                                ''
                                                                                                    launch | jq '.'
                                                                                                '' ;
                                                                                        } ;
                                                                                type = lib.types.package ;
                                                                            } ;
                                                                } ;
                                                            directory = lib.mkOption { default = "/tmp/run/promoter" ; type = lib.types.str ; } ;
                                                            polling =
                                                                lib.mkOption
                                                                    {
                                                                        default = { } ;
                                                                        type =
                                                                            let
                                                                                type =
                                                                                    lib.types.submodule
                                                                                        {
                                                                                            options =
                                                                                                {
                                                                                                    branch =
                                                                                                        {
                                                                                                            failure = lib.mkOption { default = "failure/" ; type = lib.types.str ; } ;
                                                                                                            preparation = lib.mkOption { default = "preparation/" ; type = lib.types.str ; } ;
                                                                                                            success = lib.mkOption { default = "success/" ; type = lib.types.str ; } ;
                                                                                                            target = lib.mkOption { default = "main" ; type = lib.types.str ; } ;
                                                                                                        } ;
                                                                                                    committer =
                                                                                                        {
                                                                                                            ssh-command = lib.mkOption { type = lib.types.str ; } ;
                                                                                                            email = lib.mkOption { type = lib.types.str ; } ;
                                                                                                            name = lib.mkOption { type = lib.types.str ; } ;
                                                                                                        } ;
                                                                                                    url = lib.mkOption { type = lib.types.str ; } ;
                                                                                                } ;
                                                                                        } ;
                                                                                in lib.types.attrsOf type ;
                                                                    } ;
                                                        } ;
                                                } ;
                            in
                                {
                                    check = check ;
                                    checks = system : runNixOSTest : { easy = check system runNixOSTest { pass = true ; } ; } ;
                                    implementation = output implementation ;
                                } ;
            } ;
}