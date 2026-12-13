# [Feature] Provide Math (and String/Number) in expressions

**Version:** @antv/expr 1.0.2.

**Steps to reproduce**

```js
import { evaluate } from '@antv/expr';
evaluate('Math.max(a, 4)', { a: 3 });
```

**Expected**

`4` — or documented built-ins for rounding, min/max and number formatting.

**Actual**

`Error: Undefined variable: Math`. `String(…)` and `Number(…)` fail the same way, so a JSON-only G2 spec can't round or format values.

**Suggestion**

Expose a safe, read-only subset (`Math.*`, `String`, `Number`, `toFixed`-like helpers) by default. `register` can add functions, but G2 registers none and a JSON-only specification has no way to call it.
