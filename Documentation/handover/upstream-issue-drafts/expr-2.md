# [Bug] Method calls return the function instead of calling it

**Version:** @antv/expr 1.0.2.

**Steps to reproduce**

```js
import { evaluate } from '@antv/expr';
evaluate('a.toFixed(1)', { a: 3.14159 });
```

**Expected**

`'3.1'`, or an error saying that calls aren't supported.

**Actual**

The result is the function itself; in G2, a label `"{a.b.toFixed(1)}"` renders the text `function toFixed() { [native code] }`.

**Suggestion**

Either call methods of the value (with an allow-list) or reject call syntax on members with a clear error.
