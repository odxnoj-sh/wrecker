#!/bin/sh

WIDTH=31000
HEIGHT=18000
RUN=367
CHAIN=4000
SMASH=267
BRUTE_SMASH=500
BLAST=4500
MAX_LIVES=5
BEST_FILE=$HOME/.wrecker_best
ESC=$(printf '\033')

die() {
    echo "wrecker: $1" >&2
    exit 1
}

random() {
    seed=$(((seed * 75 + 74) % 65537))
    rand=$((seed % $1))
}

distance() {
    big=${1#-} small=${2#-}
    [ "$big" -ge "$small" ] || { big=${2#-} small=${1#-}; }
    dist=$((big + small * 3 / 8 + 1))
    dist=$(((dist + (big * big + small * small) / dist) / 2))
}

clamp() {
    clamped=$1
    [ "$1" -ge 0 ] || clamped=0
    [ "$1" -lt "$2" ] || clamped=$(($2 - 1))
}

new_game() {
    px=$((WIDTH / 2)) py=$((HEIGHT / 2)) dx=0 dy=0
    bx=$((px + CHAIN)) by=$py vx=0 vy=0 speed=0
    enemies='' blasts='' sparks='' hearts=''
    tick=0 next_spawn=30 safe_until=0
    lives=3 score=0 combo=0 combo_until=0
    state=play
}

move_player() {
    clamp $((px + dx * RUN)) $WIDTH
    px=$clamped
    clamp $((py + dy * RUN)) $HEIGHT
    py=$clamped
}

move_ball() {
    cx=$((px - bx)) cy=$((py - by))
    distance $cx $cy
    if [ $dist -gt $CHAIN ]; then
        vx=$((vx + cx * (dist - CHAIN) / dist / 15))
        vy=$((vy + cy * (dist - CHAIN) / dist / 15))
    fi
    vx=$((vx * 985 / 1000)) vy=$((vy * 985 / 1000))
    clamp $((bx + vx)) $WIDTH
    [ $clamped -eq $((bx + vx)) ] || vx=$((0 - vx))
    bx=$clamped
    clamp $((by + vy)) $HEIGHT
    [ $clamped -eq $((by + vy)) ] || vy=$((0 - vy))
    by=$clamped
    distance $vx $vy
    speed=$dist
}

spawn() {
    [ $tick -ge $next_spawn ] || return 0
    delay=$((54 - tick / 50))
    [ $delay -ge 11 ] || delay=11
    next_spawn=$((tick + delay))

    random $WIDTH; x=$rand
    random $HEIGHT; y=$rand
    random 4
    case $rand in
        0) x=0 ;;
        1) x=$((WIDTH - 1)) ;;
        2) y=0 ;;
        3) y=$((HEIGHT - 1)) ;;
    esac

    random 100
    if [ $tick -gt 600 ] && [ $rand -lt 25 ]; then
        kind=brute pace=83
    elif [ $tick -gt 300 ] && [ $rand -ge 85 ]; then
        kind=bomb pace=90
    else
        rush=$((tick / 36))
        [ $rush -le 100 ] || rush=100
        random 67
        kind=grunt pace=$((100 + rand + rush))
    fi
    enemies="$enemies $x $y $kind $pace"
}

smashed() {
    needed=$SMASH
    [ $kind != brute ] || needed=$BRUTE_SMASH
    [ $speed -ge $needed ] || return 1
    distance $((bx - x)) $((by - y))
    [ $dist -lt 1500 ]
}

blasted() {
    set -- $blasts
    while [ $# -gt 0 ]; do
        distance $((x - $1)) $((y - $2))
        [ $dist -ge $BLAST ] || return 0
        shift 2
    done
    return 1
}

destroy() {
    combo=$((combo + 1)) combo_until=$((tick + 36))
    case $kind in
        grunt) points=10 ;;
        bomb)
            points=20
            next_blasts="$next_blasts $x $y"
            ;;
        brute)
            points=30
            random 3
            [ $rand -ne 0 ] || hearts="$hearts $x $y $((tick + 240))"
            ;;
    esac
    score=$((score + points * combo))
    sparks="$sparks $x $y $kind $((tick + 9))"
}

move_enemies() {
    set -- $enemies
    enemies='' next_blasts=''
    while [ $# -gt 0 ]; do
        x=$1 y=$2 kind=$3 pace=$4
        shift 4
        if smashed || blasted; then
            destroy
            continue
        fi
        distance $((px - x)) $((py - y))
        if [ $dist -ge 1000 ]; then
            x=$((x + (px - x) * pace / dist))
            y=$((y + (py - y) * pace / dist))
        elif [ $tick -ge $safe_until ]; then
            lives=$((lives - 1)) safe_until=$((tick + 45))
            continue
        fi
        enemies="$enemies $x $y $kind $pace"
    done
    blasts=$next_blasts
}

collect_hearts() {
    set -- $hearts
    hearts=''
    while [ $# -gt 0 ]; do
        distance $((px - $1)) $((py - $2))
        if [ $dist -lt 1500 ]; then
            [ $lives -ge $MAX_LIVES ] || lives=$((lives + 1))
        elif [ $tick -lt $3 ]; then
            hearts="$hearts $1 $2 $3"
        fi
        shift 3
    done
}

step() {
    tick=$((tick + 1))
    move_player
    move_ball
    spawn
    move_enemies
    collect_hearts
    [ $tick -le $combo_until ] || combo=0
    [ $score -le $best ] || best=$score
    [ $lives -gt 0 ] || state=over
}

put() {
    [ $1 -ge 0 ] && [ $1 -lt $WIDTH ] && [ $2 -ge 0 ] && [ $2 -lt $HEIGHT ] || return 0
    col=$((2 + $1 / 500)) blank=' '
    if [ ${#3} -eq 3 ]; then
        col=$((col - 1)) blank='   '
        [ $col -ge 2 ] || col=2
        [ $col -le 61 ] || col=61
    fi
    at="${ESC}[$((3 + $2 / 1000));${col}H"
    frame="$frame$at${ESC}[$4m$3"
    wipe="$wipe$at$blank"
}

draw_blast() {
    r=$(((tick - $3 + 10) * BLAST / 10)) d=$((r * 7 / 10))
    put $(($1 - r)) $2 '*' '1;33'
    put $(($1 + r)) $2 '*' '1;33'
    put $1 $(($2 - r)) '*' '1;33'
    put $1 $(($2 + r)) '*' '1;33'
    put $(($1 - d)) $(($2 - d)) '*' '1;31'
    put $(($1 + d)) $(($2 - d)) '*' '1;31'
    put $(($1 - d)) $(($2 + d)) '*' '1;31'
    put $(($1 + d)) $(($2 + d)) '*' '1;31'
}

draw_sparks() {
    set -- $sparks
    sparks=''
    while [ $# -gt 0 ]; do
        if [ $tick -lt $4 ]; then
            sparks="$sparks $1 $2 $3 $4"
            case $3 in
                bomb) draw_blast $1 $2 $4 ;;
                *) put $1 $2 '\*/' '1;33' ;;
            esac
        fi
        shift 4
    done
}

draw_hearts() {
    set -- $hearts
    while [ $# -gt 0 ]; do
        put $1 $2 + '1;32'
        shift 3
    done
}

draw_enemies() {
    set -- $enemies
    while [ $# -gt 0 ]; do
        case $3 in
            grunt) put $1 $2 x 31 ;;
            bomb) put $1 $2 '{!}' '1;33' ;;
            brute) put $1 $2 '[M]' '1;35' ;;
        esac
        shift 4
    done
}

draw() {
    frame=$wipe wipe=''
    for link in 1 2 3 4 5; do
        put $((px + (bx - px) * link / 6)) $((py + (by - py) * link / 6)) . 0
    done
    draw_sparks
    draw_hearts
    draw_enemies
    if [ $speed -ge $BRUTE_SMASH ]; then
        put $bx $by '(#)' '1;37'
    elif [ $speed -ge $SMASH ]; then
        put $bx $by '(O)' '1;36'
    else
        put $bx $by '(.)' 36
    fi
    if [ $tick -ge $safe_until ] || [ $((tick / 3 % 2)) -eq 0 ]; then
        put $px $py @ '1;32'
    fi
    status="WRECKER  score $score  best $best  lives $lives"
    [ $combo -lt 2 ] || status="$status  ${ESC}[1;33mCOMBO x$combo"
    printf '%s' "$frame${ESC}[0m${ESC}[1;1H$status${ESC}[0m${ESC}[K"
}

redraw() {
    size=$(stty size 2>/dev/null)
    rows=${size% *} cols=${size#* }
    fits=1 wipe=''
    printf '%s' "${ESC}[0m${ESC}[2J${ESC}[1;1H"
    if [ "${rows:-0}" -gt 0 ] && { [ $rows -lt 22 ] || [ $cols -lt 64 ]; }; then
        fits=0
        printf 'need 64x22'
        return
    fi
    border=+--------------------------------------------------------------+
    printf '%s' "${ESC}[2;1H$border"
    row=3
    while [ $row -le 20 ]; do
        printf '%s' "${ESC}[$row;1H|${ESC}[$row;64H|"
        row=$((row + 1))
    done
    printf '%s' "${ESC}[21;1H$border${ESC}[22;1Harrows/wasd: run  space: stop  p: pause  q: quit"
    draw
    case $state in
        paused) banner '  PAUSED   p: go on  ' ;;
        over) banner '  GAME OVER   r: again   q: quit  ' ;;
    esac
}

banner() {
    printf '%s' "${ESC}[11;$((33 - ${#1} / 2))H${ESC}[7m$1${ESC}[0m"
}

read_keys() {
    keys=$(dd bs=64 count=1 2>/dev/null)
    while [ -n "$keys" ]; do
        case $keys in
            w* | "${ESC}[A"* | "${ESC}OA"*) dx=0 dy=-1 ;;
            s* | "${ESC}[B"* | "${ESC}OB"*) dx=0 dy=1 ;;
            d* | "${ESC}[C"* | "${ESC}OC"*) dx=1 dy=0 ;;
            a* | "${ESC}[D"* | "${ESC}OD"*) dx=-1 dy=0 ;;
            ' '*) dx=0 dy=0 ;;
            p*)
                case $state in
                    play) state=paused ;;
                    paused) state=play ;;
                esac
                redraw
                ;;
            r*)
                if [ $state = over ]; then
                    new_game
                    redraw
                fi
                ;;
            q*) exit 0 ;;
        esac
        keys=${keys#?}
    done
}

restore() {
    stty "$saved_tty"
    printf '%s' "${ESC}[0m${ESC}[?25h${ESC}[?1049l"
    [ $best -eq $saved_best ] || echo $best >"$BEST_FILE"
}

main() {
    [ -t 0 ] && [ -t 1 ] || die 'needs a terminal'
    sleep 0.01 2>/dev/null || die 'needs a sleep command that accepts fractions'

    best=0
    [ ! -r "$BEST_FILE" ] || read -r best <"$BEST_FILE"
    case $best in
        '' | *[!0-9]*) best=0 ;;
    esac
    saved_best=$best
    seed=$(((1$(date +%H%M%S) + $$) % 65537))

    saved_tty=$(stty -g)
    trap restore EXIT
    trap 'exit 1' HUP INT TERM
    trap 'resized=1' WINCH
    stty -icanon -echo min 0 time 0 susp undef
    printf '%s' "${ESC}[?1049h${ESC}[?25l"

    resized=0
    new_game
    redraw
    while :; do
        sleep 0.03
        read_keys
        if [ $resized -eq 1 ]; then
            resized=0
            redraw
        fi
        if [ $fits -eq 1 ] && [ $state = play ]; then
            step
            draw
            [ $state = play ] || redraw
        fi
    done
}

main
