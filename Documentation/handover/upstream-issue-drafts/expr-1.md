# [Bug] Unary minus binds tighter than member access

**Version:** @antv/expr 1.0.2 (as used by @antv/g2 5.4.8 for `"{…}"` strings).

**Steps to reproduce**

```js
import { evaluate } from '@antv/expr';
evaluate('-a.b', { a: { b: 3 } });
```

**Expected**

`-3`, as in JavaScript (member access has higher precedence than unary minus).

**Actual**

`Error: Cannot apply unary - to non-number: [object Object]` — the expression is parsed as `(-a).b`. `0 - a.b` works.

**Suggestion**

Parse postfix member access and calls before prefix operators.
