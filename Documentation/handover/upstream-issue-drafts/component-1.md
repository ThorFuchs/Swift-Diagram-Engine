# [Bug] Marker type check throws ReferenceError where `Image` is undefined

**Version:** @antv/component 2.1.12 (via @antv/g2 5.4.8), any environment without a global `Image` (server-side rendering with a DOM shim, workers, JavaScriptCore).

**Steps to reproduce**

```js
import { Marker } from '@antv/component';
// in an environment where globalThis.Image is undefined:
new Marker({ style: { symbol: (x, y, r) => [['M', x - r, y], ['L', x + r, y]], size: 6 } });
```

In G2: any `connector` mark, or a text mark with `style: { shape: 'badge' }`.

**Expected**

The marker draws the symbol.

**Actual**

`ui/marker/utils.js` checks `isObject(symbol) && symbol instanceof Image`, which throws `ReferenceError: Image is not defined` for every function or object symbol. In G2 the error is lost and the mark is missing.

**Suggestion**

Guard the check: `typeof Image !== 'undefined' && symbol instanceof Image`.
