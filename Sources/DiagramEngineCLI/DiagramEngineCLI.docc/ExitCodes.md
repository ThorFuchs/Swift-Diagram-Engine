# Exit codes

What a script can rely on.

| Code | Meaning |
| --- | --- |
| 0 | Done: drawn, projected or listed |
| 1 | Invalid input: a parse error, a schema or data violation, a number that would round |
| 2 | Wrong usage: an unknown option, a missing file name |
| 3 | The renderer is unavailable on this platform or in this build |
| 4 | The renderer failed; the same command may work the next time |

Messages go to standard error. `select` reports unsuitable profiles in its
listing and still exits with 0, because the question was answered.
