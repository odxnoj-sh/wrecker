# wrecker

A terminal game in plain `sh`. You drag a wrecking ball on a chain and whip it into whatever is chasing you.

```
WRECKER  score 40  best 40  lives 3
|                                       x       \*/            |
|                                                              |
|                                             (#)              |
|                                           ..                 |
|       x                                @..                   |
+--------------------------------------------------------------+
```

## Run

```sh
git clone https://github.com/odxnoj-sh/wrecker
cd wrecker
./wrecker.sh
```

Needs a 64x22 terminal and a `sleep` that accepts fractions. Tested on Linux with dash, bash, busybox, ksh and mksh.

## Keys

- arrows or `wasd`: run, you keep going until you turn or stop
- `space`: stop
- `p`: pause
- `r`: play again after game over
- `q`: quit

## Rules

The ball only hurts when it moves fast enough. Turn hard to speed it up.

| | |
|---|---|
| `(.)` | too slow |
| `(O)` | kills `x` and `{!}` |
| `(#)` | kills `[M]` too |

- `{!}` explodes when killed and takes everything near it along. The blast doesn't hurt you.
- `[M]` sometimes drops a `+`, which is an extra life, up to 5.
- Kills in quick succession build a combo that multiplies the score.

The best score is kept in `~/.wrecker_best`.
