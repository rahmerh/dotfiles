# The terminal UI: colours, questions and the live run panel. Pure bash, so it works before
# anything is installed, from a desktop terminal down to the bare Linux console.
#
# Modes: fancy (unicode, 256 or truecolour), console (TERM=linux: glyphs its font has, 16 colours)
# and plain (no terminal: one line per step, no questions). DOTFILES_ASCII=1 forces console glyphs.

UI_TTY=0
UI_MODE=plain
UI_DEPTH=16
UI_ROWS=24
UI_COLS=80
UI_RESIZED=0

# Palette: r g b, then the 16-colour code used on the console.
C_PINK=(255 79 154 95)
C_SOFT=(255 168 210 95)
C_DEEP=(176 28 104 35)
C_TEXT=(238 226 234 97)
C_DIM=(150 128 142 37)
C_FAINT=(88 70 82 90)
C_WHITE=(255 244 250 97)
C_GREEN=(132 222 172 92)
C_YELLOW=(246 202 120 93)
C_RED=(255 104 116 91)

ui_init() {
    if [[ -t 1 ]] && { exec {UI_FD}<>/dev/tty; } 2>/dev/null; then
        UI_TTY=1
        if [[ $TERM == linux || ${DOTFILES_ASCII:-0} == 1 ]]; then
            UI_MODE=console
            UI_DEPTH=16
        else
            UI_MODE=fancy
            case ${COLORTERM:-} in
                truecolor | 24bit) UI_DEPTH=24 ;;
                *) UI_DEPTH=256 ;;
            esac
        fi
        ui_size
        trap 'UI_RESIZED=1' WINCH
    else
        UI_FD=1
    fi

    if [[ $UI_MODE == fancy ]]; then
        G_TL='╭' G_TR='╮' G_BL='╰' G_BR='╯' G_H='─' G_V='│' G_LT='├' G_RT='┤'
        G_SPIN=(⠋ ⠙ ⠹ ⠸ ⠼ ⠴ ⠦ ⠧ ⠇ ⠏)
        G_PENDING='·' G_OK='✓' G_CHANGED='✦' G_SKIP='–' G_FAIL='✗' G_TTY='❯'
        G_FULL='━' G_EMPTY='─' G_STAR='✦' G_ARROW='❯' G_ON='◉' G_OFF='○' G_ELLIPSIS='…' G_DOT='·'
    else
        G_TL='┌' G_TR='┐' G_BL='└' G_BR='┘' G_H='─' G_V='│' G_LT='├' G_RT='┤'
        G_SPIN=('|' '/' '-' '\')
        G_PENDING='.' G_OK='+' G_CHANGED='*' G_SKIP='-' G_FAIL='x' G_TTY='>'
        G_FULL='█' G_EMPTY='░' G_STAR='*' G_ARROW='>' G_ON='[x]' G_OFF='[ ]' G_ELLIPSIS='~' G_DOT='-'
    fi

    E_R=$'\e[0m'
    E_BOLD=$'\e[1m'
    local name
    for name in PINK SOFT DEEP TEXT DIM FAINT WHITE GREEN YELLOW RED; do
        local -n rgb="C_$name"
        ui_rgb "${rgb[@]}"
        printf -v "E_$name" '%s' "$REPLY"
    done
    case $UI_DEPTH in
        24) E_ROWBG=$'\e[48;2;52;20;40m' ;;
        256) E_ROWBG=$'\e[48;5;53m' ;;
        *) E_ROWBG='' ;;
    esac
    if ((!UI_TTY)); then
        E_R='' E_BOLD='' E_PINK='' E_SOFT='' E_DEEP='' E_TEXT='' E_DIM='' E_FAINT=''
        E_WHITE='' E_GREEN='' E_YELLOW='' E_RED='' E_ROWBG=''
    fi
}

ui_size() {
    local size
    size="$(stty size <&"$UI_FD" 2>/dev/null)" || return 0
    UI_ROWS=${size% *}
    UI_COLS=${size#* }
}

# ui_rgb <r> <g> <b> <code16>: REPLY = foreground escape at this terminal's colour depth.
ui_rgb() {
    case $UI_DEPTH in
        24) REPLY=$'\e[38;2;'"$1;$2;$3m" ;;
        256) REPLY=$'\e[38;5;'"$((16 + 36 * (($1 * 5 + 127) / 255) + 6 * (($2 * 5 + 127) / 255) + ($3 * 5 + 127) / 255))m" ;;
        *) REPLY=$'\e['"$4m" ;;
    esac
}

# ui_mix <palette a> <palette b> <0-100>: REPLY = escape for the blend of two palette colours.
ui_mix() {
    local -n a=$1 b=$2
    local v=$3
    if ((UI_DEPTH == 16)); then
        if ((v < 50)); then REPLY=$'\e['"${a[3]}m"; else REPLY=$'\e['"${b[3]}m"; fi
        return
    fi
    ui_rgb $((a[0] + (b[0] - a[0]) * v / 100)) $((a[1] + (b[1] - a[1]) * v / 100)) \
        $((a[2] + (b[2] - a[2]) * v / 100)) 0
}

# ui_wave <n>: REPLY = a triangle wave of n, 0..100..0 over every 200.
ui_wave() {
    local x=$(($1 % 200))
    ((x < 0)) && x=$((x + 200))
    REPLY=$((x < 100 ? x : 200 - x))
}

ui_now() {
    local t=${EPOCHREALTIME/[.,]/}
    REPLY=$((t / 1000))
}

# ui_duration <ms>: REPLY = 0.4s, 42s or 3m05s.
ui_duration() {
    local ms=$1
    if ((ms < 10000)); then
        REPLY="$((ms / 1000)).$((ms % 1000 / 100))s"
    elif ((ms < 60000)); then
        REPLY="$((ms / 1000))s"
    else
        printf -v REPLY '%dm%02ds' $((ms / 60000)) $((ms / 1000 % 60))
    fi
}

# ui_fit <text> <width>: REPLY = text cut to width.
ui_fit() {
    if ((${#1} > $2)); then
        REPLY="${1:0:$2-1}$G_ELLIPSIS"
    else
        REPLY=$1
    fi
}

ui_out() {
    printf '%s' "$*" >&"$UI_FD"
}

# ---------------------------------------------------------------------------------------------------
# Before the run: banner, messages and questions (on the normal screen, so they stay in scrollback).

# ui_title <text>: REPLY = text in a pink gradient that shifts with the clock.
ui_title() {
    local text=$1 i out='' now
    ui_now
    now=$REPLY
    for ((i = 0; i < ${#text}; i++)); do
        ui_wave $((i * 22 + now / 9))
        ui_mix C_PINK C_SOFT "$REPLY"
        out+="$REPLY${text:i:1}"
    done
    REPLY="$out$E_R"
}

ui_banner() {
    local text="dotfiles" i shown
    ((UI_TTY)) || {
        printf 'dotfiles: %s\n' "$1"
        return
    }
    ui_out $'\n'
    for ((i = 1; i <= ${#text}; i++)); do
        ui_title "${text:0:i}"
        shown=$REPLY
        ui_out $'\r'"   $E_PINK$G_STAR$E_R $E_BOLD$shown"
        read -rt 0.03 -u "$UI_FD" -N 0 2>/dev/null || true
    done
    ui_out "   $E_DIM$1$E_R"$'\n\n'
}

ui_say() {
    if ((UI_TTY)); then
        ui_out "   $E_PINK$G_STAR$E_R $E_TEXT$*$E_R"$'\n'
    else
        printf '%s\n' "$*"
    fi
}

ui_error() {
    if ((UI_TTY)); then
        ui_out "   $E_RED$G_FAIL $*$E_R"$'\n'
    else
        printf 'error: %s\n' "$*" >&2
    fi
}

# ui_key: REPLY = up, down, left, right, enter, space, esc or the character typed.
ui_key() {
    local k rest
    IFS= read -rsn1 -u "$UI_FD" k || return 1
    case $k in
        $'\e')
            IFS= read -rsn2 -t 0.02 -u "$UI_FD" rest || true
            case $rest in
                '[A' | 'OA') REPLY=up ;;
                '[B' | 'OB') REPLY=down ;;
                '[C' | 'OC') REPLY=right ;;
                '[D' | 'OD') REPLY=left ;;
                *) REPLY=esc ;;
            esac
            ;;
        '' | $'\n' | $'\r') REPLY=enter ;;
        ' ') REPLY=space ;;
        $'\t') REPLY=down ;;
        *) REPLY=$k ;;
    esac
}

ui_no_answer() {
    printf 'No answer for "%s": add it to %s\n' "$1" "$PREFS_FILE" >&2
    return 1
}

# Replaces an answered question with one line: the question and its answer.
ui_answered() {
    ui_out $'\e['"$1"$'A\r\e[J'"   $E_GREEN$G_OK$E_R $E_DIM$2$E_R  $E_PINK$3$E_R"$'\n'
}

# ui_choose <question> <option...>: REPLY = the picked option. UI_SELECT=<index> preselects one.
ui_choose() {
    local question=$1 sel=${UI_SELECT:-0} i out
    shift
    local options=("$@") n=$#
    ((UI_TTY)) || {
        ui_no_answer "$question"
        return
    }
    ui_out $'\e[?25l'
    while :; do
        out="   $E_PINK?$E_R $E_BOLD$E_TEXT$question$E_R"$'\n'
        for ((i = 0; i < n; i++)); do
            if ((i == sel)); then
                out+="     $E_PINK$G_ARROW $E_WHITE${options[i]}$E_R"$'\e[K\n'
            else
                out+="       $E_DIM${options[i]}$E_R"$'\e[K\n'
            fi
        done
        ui_out "$out"
        ui_key || return 1
        case $REPLY in
            up | k) sel=$(((sel + n - 1) % n)) ;;
            down | j) sel=$(((sel + 1) % n)) ;;
            [1-9]) ((REPLY <= n)) && sel=$((REPLY - 1)) ;;
            enter) break ;;
        esac
        ui_out $'\e['"$((n + 1))"$'A\r'
    done
    ui_answered $((n + 1)) "$question" "${options[sel]}"
    ui_out $'\e[?25h'
    REPLY=${options[sel]}
}

# ui_confirm <question> [yes|no]: succeeds on yes.
ui_confirm() {
    local select=0
    [[ ${2:-yes} == no ]] && select=1
    UI_SELECT=$select ui_choose "$1" Yes No || return 2
    [[ $REPLY == Yes ]]
}

# ui_input <question> [default]: REPLY = what was typed (the default stays editable).
ui_input() {
    local question=$1 default=${2:-} answer
    ((UI_TTY)) || {
        ui_no_answer "$question"
        return
    }
    ui_out "   $E_PINK?$E_R $E_BOLD$E_TEXT$question$E_R"$'\n'
    IFS= read -r -e -i "$default" -p $'     \001'"$E_PINK"$'\002'"$G_ARROW "$'\001'"$E_WHITE"$'\002' \
        answer <&"$UI_FD" 2>&"$UI_FD" || return 1
    ui_out "$E_R"
    ui_answered 2 "$question" "$answer"
    REPLY=$answer
}

# ui_pick_many <question> <option...>: REPLY = the picked options, one per line (space picks).
ui_pick_many() {
    local question=$1 sel=0 i out mark
    shift
    local options=("$@") n=$# picked=()
    ((UI_TTY)) || {
        ui_no_answer "$question"
        return
    }
    ((n)) || {
        REPLY=''
        return
    }
    ui_out $'\e[?25l'
    while :; do
        out="   $E_PINK?$E_R $E_BOLD$E_TEXT$question$E_R  $E_FAINT(space picks, enter goes on)$E_R"$'\n'
        for ((i = 0; i < n; i++)); do
            mark="$E_FAINT$G_OFF"
            [[ -n ${picked[i]:-} ]] && mark="$E_PINK$G_ON"
            if ((i == sel)); then
                out+="     $E_PINK$G_ARROW $mark $E_WHITE${options[i]}$E_R"$'\e[K\n'
            else
                out+="       $mark $E_DIM${options[i]}$E_R"$'\e[K\n'
            fi
        done
        ui_out "$out"
        ui_key || return 1
        case $REPLY in
            up | k) sel=$(((sel + n - 1) % n)) ;;
            down | j) sel=$(((sel + 1) % n)) ;;
            space | x) if [[ -n ${picked[sel]:-} ]]; then picked[sel]=''; else picked[sel]=1; fi ;;
            enter) break ;;
        esac
        ui_out $'\e['"$((n + 1))"$'A\r'
    done
    REPLY=''
    out=''
    for ((i = 0; i < n; i++)); do
        [[ -n ${picked[i]:-} ]] || continue
        REPLY+="${options[i]}"$'\n'
        out+="${out:+, }${options[i]}"
    done
    REPLY=${REPLY%$'\n'}
    ui_answered $((n + 1)) "$question" "${out:-nothing}"
    ui_out $'\e[?25h'
}

# ---------------------------------------------------------------------------------------------------
# The run panel. It reads the runner's state: S_TITLE, S_STATE (pending running tty changed ok skipped
# failed notrun), S_DETAIL, S_LIVE, S_T0, S_T1 (ms), STEP_COUNT, CURRENT, RUN_T0, PANEL_SUB, PANEL_FOOT.

UI_FILL=0

ui_live_begin() {
    UI_STTY="$(stty -g <&"$UI_FD")"
    stty -echo -icanon <&"$UI_FD"
    ui_out $'\e[?1049h\e[?25l\e[2J'
}

ui_live_end() {
    [[ -n ${UI_STTY:-} ]] || return 0
    ui_out $'\e[?25h\e[?1049l'
    stty "$UI_STTY" <&"$UI_FD"
    UI_STTY=''
}

# Line building: l_add <escape> <text> adds visible text; l_close pads it into a bordered line.
l_open() {
    L_TEXT=$1
    L_LEN=0
}

l_add() {
    L_TEXT+="$1$2"
    L_LEN=$((L_LEN + ${#2}))
}

l_close() {
    local pad=$((P_INNER - L_LEN)) spaces
    ((pad < 0)) && pad=0
    printf -v spaces '%*s' "$pad" ''
    PANEL+=("$P_BORDER$G_V$E_R$L_TEXT$spaces$E_R$P_BORDER$G_V$E_R")
}

l_rule() {
    local line
    printf -v line '%*s' "$P_INNER" ''
    PANEL+=("$P_BORDER$1${line// /$G_H}$2$E_R")
}

# ui_panel <now ms> <live 0|1>: builds PANEL, the panel's lines.
ui_panel() {
    local now=$1 live=$2 i j done=0 failed=0 first last visible fill target bar cells
    local name_w=18 time_w=7 detail_w icon icon_c name_c detail detail_c time bg pad
    PANEL=()

    P_WIDTH=$((UI_COLS - 4))
    ((P_WIDTH > 86)) && P_WIDTH=86
    ((P_WIDTH < 40)) && P_WIDTH=$((UI_COLS))
    P_INNER=$((P_WIDTH - 2))
    if ((live)) && ((UI_DEPTH > 16)); then
        ui_wave $((now / 25))
        ui_mix C_DEEP C_PINK "$REPLY"
        P_BORDER=$REPLY
    else
        P_BORDER=$E_DEEP
    fi

    for ((i = 0; i < STEP_COUNT; i++)); do
        case ${S_STATE[i]} in
            changed | ok | skipped) done=$((done + 1)) ;;
            failed) done=$((done + 1)) failed=1 ;;
        esac
    done

    l_rule "$G_TL" "$G_TR"
    l_open ''
    l_close

    # Title, with the machine on the right.
    if ((live)); then
        ui_wave $((now / 6))
        ui_mix C_DEEP C_WHITE "$REPLY"
        icon=$REPLY
        ui_title "dotfiles"
    else
        icon=$E_PINK
        REPLY="${E_PINK}${E_BOLD}dotfiles$E_R"
    fi
    l_open "   $icon$G_STAR$E_R $E_BOLD$REPLY"
    L_LEN=$((3 + 2 + 8))
    j=$((P_INNER - L_LEN - ${#PANEL_SUB} - 3))
    ((j < 0)) && j=0
    printf -v pad '%*s' "$j" ''
    l_add "" "$pad"
    l_add "$E_DIM" "$PANEL_SUB"
    l_close

    # Progress bar: eases towards the steps done, with a shimmer running through it.
    local count="$done/$STEP_COUNT" clock
    ui_now
    printf -v clock '%02d:%02d' $(((REPLY - RUN_T0) / 60000)) $(((REPLY - RUN_T0) / 1000 % 60))
    bar=$((P_INNER - 6 - ${#count} - 2 - ${#clock} - 3))
    target=$((STEP_COUNT ? done * 1000 / STEP_COUNT : 1000))
    if ((live)); then
        UI_FILL=$((UI_FILL + (target - UI_FILL + 4) / 5))
        ((UI_FILL > target)) && UI_FILL=$target
    else
        UI_FILL=$target
    fi
    fill=$((UI_FILL * bar / 1000))
    cells=''
    local shine=$(((now / 22) % (bar + 40) - 20)) d v
    for ((j = 0; j < bar; j++)); do
        if ((j < fill)); then
            if ((failed)); then
                REPLY=$E_RED
            else
                ui_mix C_DEEP C_SOFT $((j * 100 / (bar ? bar : 1)))
                d=$((j - shine))
                ((d < 0)) && d=$((-d))
                if ((live && d < 7 && UI_DEPTH > 16)); then
                    v=$(((7 - d) * 13))
                    ui_mix C_SOFT C_WHITE "$v"
                fi
            fi
            cells+="$REPLY$G_FULL"
        else
            cells+="$E_FAINT$G_EMPTY"
        fi
    done
    l_open ""
    l_add "" "   "
    L_TEXT+=$cells
    L_LEN=$((L_LEN + bar))
    l_add "$E_R" "   "
    l_add "$E_TEXT" "$count"
    l_add "" "  "
    l_add "$E_DIM" "$clock"
    l_close

    l_open ''
    l_close
    l_rule "$G_LT" "$G_RT"
    l_open ''
    l_close

    # Steps, in a window that keeps the running one in view when the terminal is short.
    visible=$STEP_COUNT
    if ((live)); then
        local room=$((UI_ROWS - 13))
        ((room < 3)) && room=3
        ((visible > room)) && visible=$room
    fi
    first=0
    if ((visible < STEP_COUNT)); then
        first=$((CURRENT - visible / 2))
        ((first < 0)) && first=0
        ((first + visible > STEP_COUNT)) && first=$((STEP_COUNT - visible))
    fi
    last=$((first + visible))
    detail_w=$((P_INNER - 4 - name_w - time_w - 3))

    for ((i = first; i < last; i++)); do
        bg=''
        time=''
        detail=${S_DETAIL[i]}
        name_c=$E_TEXT
        case ${S_STATE[i]} in
            pending)
                icon=$G_PENDING icon_c=$E_FAINT name_c=$E_DIM detail='' detail_c=''
                ;;
            running)
                icon=${G_SPIN[(now / 80) % ${#G_SPIN[@]}]} icon_c=$E_PINK name_c="$E_BOLD$E_WHITE"
                [[ -n ${S_LIVE[i]} ]] && detail=${S_LIVE[i]}
                detail_c=$E_SOFT bg=$E_ROWBG
                ui_duration $((now - S_T0[i]))
                time=$REPLY
                ;;
            tty)
                icon=$G_TTY icon_c=$E_PINK name_c="$E_BOLD$E_WHITE" detail_c=$E_PINK bg=$E_ROWBG
                ;;
            changed) icon=$G_CHANGED icon_c=$E_PINK detail_c=$E_SOFT ;;
            ok) icon=$G_OK icon_c=$E_GREEN detail_c=$E_DIM ;;
            skipped) icon=$G_SKIP icon_c=$E_YELLOW detail_c=$E_YELLOW ;;
            failed) icon=$G_FAIL icon_c=$E_RED detail_c=$E_RED name_c=$E_RED ;;
            notrun) icon=$G_PENDING icon_c=$E_FAINT name_c=$E_DIM detail_c=$E_FAINT ;;
        esac
        case ${S_STATE[i]} in
            changed | ok | skipped | failed)
                ui_duration $((S_T1[i] - S_T0[i]))
                time=$REPLY
                # A finished step flashes for a moment.
                if ((live && now - S_T1[i] < 400)); then
                    icon_c="$E_BOLD$E_WHITE" name_c=$E_WHITE
                fi
                ;;
        esac
        ui_fit "${S_TITLE[i]}" "$name_w"
        local name=$REPLY
        ui_fit "$detail" "$detail_w"
        detail=$REPLY
        l_open "$bg"
        l_add "" "  "
        l_add "$icon_c" "$icon"
        l_add "$E_R$bg" " "
        printf -v pad "%-${name_w}s" "$name"
        l_add "$name_c" "$pad"
        l_add "$E_R$bg" " "
        printf -v pad "%-${detail_w}s" "$detail"
        l_add "$detail_c" "$pad"
        printf -v pad "%${time_w}s" "$time"
        l_add "$E_R$bg$E_FAINT" "$pad"
        l_add "" "  "
        l_close
    done

    l_open ''
    l_close
    l_rule "$G_LT" "$G_RT"
    ui_fit "$PANEL_FOOT" $((P_INNER - 12 - (live ? 14 : 0)))
    l_open ""
    l_add "" "   "
    l_add "$E_FAINT" "logs  "
    l_add "$E_DIM" "$REPLY"
    if ((live)); then
        j=$((P_INNER - L_LEN - 15))
        ((j < 0)) && j=0
        printf -v pad '%*s' "$j" ''
        l_add "" "$pad"
        l_add "$E_FAINT" "ctrl-c stops"
    fi
    l_close
    l_rule "$G_BL" "$G_BR"
}

# ui_draw <now ms>: draws the live panel.
ui_draw() {
    local i buf='' top left
    if ((UI_RESIZED)); then
        UI_RESIZED=0
        ui_size
        buf+=$'\e[2J'
    fi
    ui_panel "$1" 1
    top=$(((UI_ROWS - ${#PANEL[@]}) / 3 + 1))
    ((top < 1)) && top=1
    left=$(((UI_COLS - P_WIDTH) / 2 + 1))
    ((left < 1)) && left=1
    for ((i = 0; i < ${#PANEL[@]}; i++)); do
        buf+=$'\e['"$((top + i));${left}H${PANEL[i]}"
    done
    ui_out "$buf"
}

# ui_print_panel: the final panel, printed into the normal screen.
ui_print_panel() {
    local i line
    ui_now
    ui_panel "$REPLY" 0
    for line in "${PANEL[@]}"; do
        ui_out "  $line"$'\n'
    done
}
