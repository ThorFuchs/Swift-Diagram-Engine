# Exit codes

What a script can rely on.

| Code | Meaning |
| --- | --- |
| 0 | Done: drawn, checked, projected or listed |
| 1 | Invalid input: a parse error, a schema or data violation, a number that would round. Also when `types` finds nothing |
| 2 | Wrong usage: an unknown option, a missing file name |
| 3 | Nothing draws it on this platform or in this format |
| 4 | The renderer failed; the same command may work the next time |
| 6 | The source is too long |
| 7 | A file could not be read or written |
| 70 | Internal error |
| 130 | Cancelled |

Messages go to standard error. `select` reports unsuitable profiles in its
listing and still exits with 0, because the question was answered.
