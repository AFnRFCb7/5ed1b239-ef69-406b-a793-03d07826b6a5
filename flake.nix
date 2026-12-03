{
    inputs = { } ;
    outputs =
        { self } :
            {
                lib =
                    { input ? x : x , output ? x : x } :
                        let
                            check =
                                system : runNixosTest : { pass ? true } :
                                    runNixosTest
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
                                                                    log =
                                                                        lib.mkOption
                                                                            {
                                                                                default =
                                                                                    pkgs.writeShellApplication
                                                                                        {
                                                                                            name = "log" ;
                                                                                            runtimeInputs = [ pkgs.yq-go ] ;
                                                                                            text =
                                                                                                ''
                                                                                                    yq eval --prettyPrint yq eval '
                                                                                                                              map(
                                                                                                                                  map(select((.branches // []) | length > 0))
                                                                                                                                  | select(length > 0)
                                                                                                                              )
                                                                                                                          ' /run/promoter/temporary/pk0OpKzd.yaml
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
                                                                                                                runtimeInputs = [ pkgs.bash pkgs.coreutils pkgs.jq ] ;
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
                                                                                                                                    NAME="$2"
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
                                                                                                                            STANDARD_ERROR="$( mktemp --suffix ".standard-error" "${ config.promoter.directory }/temporary/XXXXXXXX" )"
                                                                                                                            STANDARD_OUTPUT="$( mktemp --suffix ".standard-output" "${ config.promoter.directory }/temporary/XXXXXXXX" )"
                                                                                                                            for EXPORT in "${ "$" }{exports[@]}"
                                                                                                                            do
                                                                                                                                # shellcheck disable=SC2163
                                                                                                                                export "$EXPORT"
                                                                                                                            done
                                                                                                                            if bash -c "$COMMAND" > "$STANDARD_OUTPUT" 2> "$STANDARD_ERROR"
                                                                                                                            then
                                                                                                                                EXIT_CODE="$?"
                                                                                                                            else
                                                                                                                                EXIT_CODE="$?"
                                                                                                                            fi
                                                                                                                            AFTER="$( date +%s )"
                                                                                                                            ELAPSED=$(( AFTER - BEFORE ))
                                                                                                                            jq \
                                                                                                                                --null-input \
                                                                                                                                --sort-keys \
                                                                                                                                --argjson AFTER "$AFTER" \
                                                                                                                                --argjson BEFORE "$BEFORE" \
                                                                                                                                --arg COMMAND "$COMMAND" \
                                                                                                                                --argjson ELAPSED "$ELAPSED" \
                                                                                                                                --argjson EXIT_CODE "$EXIT_CODE" \
                                                                                                                                --argjson EXPORTS "$EXPORTS_JSON" \
                                                                                                                                --arg NAME "$NAME" \
                                                                                                                                --rawfile STANDARD_ERROR "$STANDARD_ERROR" \
                                                                                                                                --rawfile STANDARD_OUTPUT "$STANDARD_OUTPUT" \
                                                                                                                                --argjson STATUS "$STATUS" \
                                                                                                                                '{
                                                                                                                                    "after" : $AFTER ,
                                                                                                                                    "before" : $BEFORE ,
                                                                                                                                    "command" : $COMMAND ,
                                                                                                                                    "exit-code" : $EXIT_CODE ,
                                                                                                                                    "elapsed" : $ELAPSED ,
                                                                                                                                    "exports" : $EXPORTS ,
                                                                                                                                    "name" : $NAME ,
                                                                                                                                    "standard-error" : $STANDARD_ERROR ,
                                                                                                                                    "standard-output" : $STANDARD_OUTPUT ,
                                                                                                                                    "status" : $STATUS
                                                                                                                                }'
                                                                                                                            rm "$STANDARD_ERROR" "$STANDARD_OUTPUT"
                                                                                                                        else
                                                                                                                            jq --null-input --sort-keys --arg COMMAND "$COMMAND" --argjson EXPORTS "$EXPORTS_JSON" --arg NAME "$NAME" --argjson STATUS "$STATUS" '{ "command" : $COMMAND , "exports" : $EXPORTS , "name" : $NAME , "status" : $STATUS }'
                                                                                                                        fi
                                                                                                                        if [[ "$TERMINAL" == true ]] && [[ "$STATUS" == false ]]
                                                                                                                        then
                                                                                                                            exit 9
                                                                                                                        else
                                                                                                                            exit "$EXIT_CODE"
                                                                                                                        fi
                                                                                                                    '' ;
                                                                                                            } ;
                                                                                                    in
                                                                                                        [
                                                                                                            execute
                                                                                                            pkgs.coreutils
                                                                                                            pkgs.jq
                                                                                                            (
                                                                                                                pkgs.writeShellApplication
                                                                                                                    {
                                                                                                                        name = "launch" ;
                                                                                                                        runtimeInputs =
                                                                                                                            [
                                                                                                                                pkgs.jq
                                                                                                                                (
                                                                                                                                    pkgs.writeShellApplication
                                                                                                                                        {
                                                                                                                                            name = "iterate" ;
                                                                                                                                            runtimeInputs =
                                                                                                                                                [
                                                                                                                                                    pkgs.jq
                                                                                                                                                    (
                                                                                                                                                        pkgs.writeShellApplication
                                                                                                                                                            {
                                                                                                                                                                name = "repository" ;
                                                                                                                                                                runtimeInputs =
                                                                                                                                                                    [
                                                                                                                                                                        pkgs.coreutils
                                                                                                                                                                        pkgs.git
                                                                                                                                                                        pkgs.jq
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
                                                                                                                                                                                            pkgs.jq
                                                                                                                                                                                            pkgs.nix
                                                                                                                                                                                            (
                                                                                                                                                                                                pkgs.writeShellApplication
                                                                                                                                                                                                    {
                                                                                                                                                                                                        name = "bootstrap" ;
                                                                                                                                                                                                        runtimeInputs = [ execute pkgs.coreutils pkgs.git ] ;
                                                                                                                                                                                                        text =
                                                                                                                                                                                                            ''
                                                                                                                                                                                                                STATUS=true
                                                                                                                                                                                                                # shellcheck disable=SC2016
                                                                                                                                                                                                                execute --command 'git switch --orphan "$TARGET"' --name "switch" --export TARGET "$TARGET" --status "$STATUS" --terminal false || STATUS=false
                                                                                                                                                                                                                execute --command 'git commit -m "" --allow-empty --allow-empty-message' --name "commit" --status "$STATUS" --terminal false || STATUS=false
                                                                                                                                                                                                                SSH=${ pkgs.openssh }
                                                                                                                                                                                                                # shellcheck disable=SC2016
                                                                                                                                                                                                                execute --command 'git push origin "HEAD:$TARGET"' --name "push" --export SSH "$SSH" --status "$STATUS" --terminal false || STATUS=false
                                                                                                                                                                                                                # shellcheck disable=SC2016
                                                                                                                                                                                                                execute --command 'git fetch origin "+$TARGET:refs/remotes/origin/$TARGET"' --name "fetch" --export SSH "$SSH" --status "$STATUS" --terminal true
                                                                                                                                                                                                            '' ;
                                                                                                                                                                                                    }
                                                                                                                                                                                            )
                                                                                                                                                                                            (
                                                                                                                                                                                                pkgs.writeShellApplication
                                                                                                                                                                                                    {
                                                                                                                                                                                                        name = "check" ;
                                                                                                                                                                                                        runtimeInputs = [ execute pkgs.coreutils pkgs.jq pkgs.nix ] ;
                                                                                                                                                                                                        text =
                                                                                                                                                                                                            ''
                                                                                                                                                                                                                : "${ "$" }{CHECK:?CHECK must be exported by the calling script}"
                                                                                                                                                                                                                STATUS=true
                                                                                                                                                                                                                echo '{'
                                                                                                                                                                                                                # shellcheck disable=SC2016
                                                                                                                                                                                                                execute --command 'nix --extra-experimental-features nix-command eval --raw ".#lib.checks.$CHECK.drvPath"' --name eval --export CHECK --status "$STATUS" --terminal false || STATUS=false
                                                                                                                                                                                                                # shellcheck disable=SC2016
                                                                                                                                                                                                                execute --command 'nix build "$DERIVATION" --no-link --show-trace' --name "build" --export DERIVATION 'nix --extra-experimental-features nix-command eval --raw ".#lib.checks.$CHECK.drvPath"' --status "$STATUS" --terminal true
                                                                                                                                                                                                                echo '}'
                                                                                                                                                                                                            '' ;
                                                                                                                                                                                                    }
                                                                                                                                                                                            )
                                                                                                                                                                                        ] ;
                                                                                                                                                                                    text =
                                                                                                                                                                                        ''
                                                                                                                                                                                            : "${ "$" }{BRANCH:?BRANCH must be exported by the calling script}"
                                                                                                                                                                                            STATUS=true
                                                                                                                                                                                            SSH=${ pkgs.openssh }
                                                                                                                                                                                            echo '{'
                                                                                                                                                                                            # shellcheck disable=SC2016
                                                                                                                                                                                            execute --command 'git fetch origin "+$TARGET:refs/remotes/origin/$TARGET"' --name "fetch" --export SSH "$SSH" --export TARGET "$TARGET" --status "$STATUS" --terminal false || STATUS=false
                                                                                                                                                                                            if [[ "$STATUS" == false ]]
                                                                                                                                                                                            then
                                                                                                                                                                                                STATUS=true
                                                                                                                                                                                                # shellcheck disable=SC2016
                                                                                                                                                                                                execute --command 'bootstrap' --name bootstrap --export TARGET "$TARGET" --status "$STATUS" --terminal false | jq --sort-keys '{ "bootstrap" : . }' || STATUS=false
                                                                                                                                                                                            fi
                                                                                                                                                                                            # shellcheck disable=SC2016
                                                                                                                                                                                            execute --command 'git switch --detach "refs/remotes/origin/${ "$" }{BRANCH}"' --name "switch" --export BRANCH "$BRANCH" --status "$STATUS" --terminal false || STATUS=false
                                                                                                                                                                                            # shellcheck disable=SC2016
                                                                                                                                                                                            execute --command 'git rebase "origin/$TARGET"' --name rebase --export TARGET "$TARGET" --status "$STATUS" --terminal false || STATUS=false
                                                                                                                                                                                            CHECKS_JSON="{}" ;
                                                                                                                                                                                            while IFS= read -r CHECK
                                                                                                                                                                                            do
                                                                                                                                                                                                # shellcheck disable=SC2016
                                                                                                                                                                                                RESULT="$( execute --command 'check' --name "$CHECK" --export CHECK "$CHECK" --status "$STATUS" --terminal false )" || STATUS=false
                                                                                                                                                                                                CHECKS_JSON="$( jq --null-input --sort-keys --arg check "$CHECK" --argjson RESULT "$RESULT" --argjson checks "$CHECKS_JSON" '$checks + { ($check): [ $RESULT ] }' )"
                                                                                                                                                                                            done < <( nix eval --json .#lib.checks | jq -r 'keys[]' | sort )
                                                                                                                                                                                            jq --null-input --sort-keys --argjson CHECKS "$CHECKS_JSON" '{ "checks" : $CHECKS }'
                                                                                                                                                                                            SSH=${ pkgs.openssh }
                                                                                                                                                                                            # shellcheck disable=SC2016
                                                                                                                                                                                            execute --command 'nix flake check --show-trace' --name "check" --status "$STATUS" --terminal false || STATUS=false
                                                                                                                                                                                            # shellcheck disable=SC2016
                                                                                                                                                                                            execute --command 'git push origin "HEAD:refs/heads/$TARGET"' --name "push" --export SSH "$SSH" --export TARGET "$TARGET" --status "$STATUS" --terminal false || STATUS=false
                                                                                                                                                                                            # shellcheck disable=SC2016
                                                                                                                                                                                            execute --command 'git push origin "HEAD:refs/heads/$SUCCESS$BRANCH"' --name "success" --export BRANCH "$BRANCH" --export SSH "$SSH" --export SUCCESS "$SUCCESS" --status ! "$STATUS" --terminal false || true
                                                                                                                                                                                            # shellcheck disable=SC2016
                                                                                                                                                                                            execute --command 'git push origin "HEAD:refs/heads/$FAILURE$BRANCH"' --name "failure" --export BRANCH "$BRANCH" --export FAILURE "$FAILURE" --export SSH "$SSH" --status ! "$STATUS" --terminal false || true
                                                                                                                                                                                            # shellcheck disable=SC2016
                                                                                                                                                                                            execute --command 'git push origin "$BRANCH" --delete' --name "delete" --export BRANCH "$BRANCH" --export SSH "$SSH" --status true --terminal true
                                                                                                                                                                                            echo '}'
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
                                                                                                                                                                        # shellcheck disable=SC2016
                                                                                                                                                                        execute --command 'mkdir --parents "${ config.promoter.directory }/polling/$NAME"' --name "mkdir" --export NAME "$NAME" --status "$STATUS" --terminal false || STATUS=false
                                                                                                                                                                        cd "${ config.promoter.directory }/polling/$NAME"
                                                                                                                                                                        execute --command 'git init' --name "init" --status "$STATUS" --terminal false || STATUS=false
                                                                                                                                                                        SSH_COMMAND="$( jq --raw-output --sort-keys '.value.committer["ssh-command"]' "$JSON" )"
                                                                                                                                                                        # shellcheck disable=SC2016
                                                                                                                                                                        execute --command 'git config core.sshCommand "$SSH_COMMAND"' --name "ssh-command" --export SSH_COMMAND "$SSH_COMMAND" --status "$STATUS" --terminal false || STATUS=false
                                                                                                                                                                        EMAIL="$( jq --raw-output --sort-keys '.value.committer.email' "$JSON" )"
                                                                                                                                                                        # shellcheck disable=SC2016
                                                                                                                                                                        execute --command 'git config user.email "$EMAIL"' --name "email" --export EMAIL "$EMAIL" --status "$STATUS" --terminal false || STATUS=false
                                                                                                                                                                        NAME="$( jq --raw-output --sort-keys '.value.committer.name' "$JSON" )"
                                                                                                                                                                        # shellcheck disable=SC2016
                                                                                                                                                                        execute --command 'git config user.name "$NAME"' --name "name" --export NAME "$NAME" --status "$STATUS" --terminal false || STATUS=false
                                                                                                                                                                        execute --command 'git config remote.origin.prune true' --name "prune" --status "$STATUS" --terminal false || STATUS=false
                                                                                                                                                                        URL="$( jq --raw-output --sort-keys '.value.url' "$JSON" )"
                                                                                                                                                                        if execute --command 'git remote get-url origin' --name "get-url" --status "$STATUS" --terminal false
                                                                                                                                                                        then
                                                                                                                                                                            # shellcheck disable=SC2016
                                                                                                                                                                            execute --command 'git remote set-url origin "$URL"' --name "set-url" --export URL "$URL" --status "$STATUS" --terminal false || STATUS=false
                                                                                                                                                                        else
                                                                                                                                                                            # shellcheck disable=SC2016
                                                                                                                                                                            execute --command 'git remote add origin "$URL"' --name "add" --export URL "$URL" --status "$STATUS" --terminal false || STATUS=false
                                                                                                                                                                        fi
                                                                                                                                                                        PREPARATION="$( jq --raw-output --sort-keys '.value.branch.preparation' "$JSON" )"
                                                                                                                                                                        TARGET="$( jq --raw-output --sort-keys '.value.branch.target' "$JSON" )"
                                                                                                                                                                        SUCCESS="$( jq --raw-output --sort-keys '.value.branch.success' "$JSON" )"
                                                                                                                                                                        FAILURE="$( jq --raw-output --sort-keys '.value.branch.failure' "$JSON" )"
                                                                                                                                                                        SSH=${ pkgs.openssh }
                                                                                                                                                                        # shellcheck disable=SC2016
                                                                                                                                                                        execute --command 'git fetch origin "+refs/heads/$PREPARATION*:refs/remotes/origin/$PREPARATION*"' --name "fetch" --export SSH "$SSH" --export PREPARATION "$PREPARATION" --status "$STATUS" --terminal false || STATUS=false
                                                                                                                                                                        BRANCHES_JSON="{}"
                                                                                                                                                                        while IFS= read -r BRANCH
                                                                                                                                                                        do
                                                                                                                                                                            export BRANCH
                                                                                                                                                                            # shellcheck disable=SC2016
                                                                                                                                                                            RESULT="$( execute --command "branch" --name "$BRANCH" --export BRANCH "$BRANCH" --export SUCCESS "$SUCCESS" --export FAILURE "$FAILURE" --export PREPARATION "$PREPARATION" --export TARGET "$TARGET" --status "$STATUS" --terminal false )" || STATUS=false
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
                                                                                                                                                                jq --sort-keys '.' ${ builtins.toFile "repository.json" ( builtins.toJSON { name = name ; value = value ; } ) } | repository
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
                                                                                                    launch | jq --slurp '[.]'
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
                                    checks = system : runNixosText : { } ;
                                    implementation = output implementation ;
                                } ;
            } ;
}