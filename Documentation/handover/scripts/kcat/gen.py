import json, os, sys
ROOT = sys.argv[1]
T = []
def typ(id, title, symbol, summary, *ex):
    T.append(dict(id=id, title=title, symbol=symbol, summary=summary, examples=list(ex)))
def ex(tier, slug, title, summary, features, src, dark=True):
    return dict(tier=tier, slug=slug, title=title, summary=summary, features=features, src=src.strip("\n"), dark=dark)

typ("fractions-roots", "Fractions and roots", "divide",
    "Fractions, continued fractions and square or nth roots.",
    ex("simple", "mixed-arithmetic", "Mixed arithmetic",
       "A fraction, a square root and a cube root adding up to one result.",
       ["\\frac", "\\sqrt", "nth root"],
       r"\frac{3}{4} + \sqrt{16} - \sqrt[3]{27} = \frac{7}{4}"),
    ex("advanced", "golden-ratio", "Golden ratio and nested radicals",
       "A continued fraction for the golden ratio beside a nested radical identity.",
       ["\\cfrac", "nested \\sqrt", "\\cdots", "gathered"],
       r"""
\begin{gathered}
\varphi = 1 + \cfrac{1}{1 + \cfrac{1}{1 + \cfrac{1}{1 + \cdots}}} = \frac{1 + \sqrt{5}}{2}
\\[12pt]
2\cos\frac{\pi}{16} = \sqrt{2 + \sqrt{2 + \sqrt{2}}}
\end{gathered}
"""),
    ex("showcase", "rationalising-a-denominator", "Rationalising a denominator",
       "A four-step derivation with the conjugate, the difference of squares and the result highlighted.",
       ["multi-line derivation", "\\color", "\\boxed", "annotations"],
       r"""
\begin{aligned}
\frac{1}{\sqrt{3} - \sqrt{2}}
  &= \frac{1}{\sqrt{3} - \sqrt{2}} \cdot {\color{#0D9488}\frac{\sqrt{3} + \sqrt{2}}{\sqrt{3} + \sqrt{2}}}
  && \color{#8B5CF6}\text{multiply by the conjugate} \\[6pt]
  &= \frac{\sqrt{3} + \sqrt{2}}{{\color{#F97362}(\sqrt{3})^{2} - (\sqrt{2})^{2}}}
  && \color{#8B5CF6}\text{difference of squares} \\[6pt]
  &= \frac{\sqrt{3} + \sqrt{2}}{\color{#F97362}1} \\[6pt]
  &= \boxed{\sqrt{3} + \sqrt{2}}
\end{aligned}
"""))

typ("sums-products-limits", "Sums, products and limits", "sum",
    "Big operators with limits above and below, and limits of sequences.",
    ex("simple", "first-n-integers", "First n integers",
       "The sum of the first n whole numbers in closed form.",
       ["\\sum", "limits"],
       r"\sum_{k=1}^{n} k = \frac{n(n+1)}{2}"),
    ex("advanced", "operators-and-limits", "Operators and limits",
       "A limit, an infinite product equal to a series and a double sum with stacked conditions.",
       ["\\lim", "\\prod", "\\substack", "\\left \\right"],
       r"""
\begin{gathered}
\lim_{n \to \infty} \left( 1 + \frac{1}{n} \right)^{n} = e
\\[10pt]
\prod_{p\ \text{prime}} \frac{1}{1 - p^{-s}} = \sum_{n=1}^{\infty} \frac{1}{n^{s}}
\qquad
\sum_{\substack{0 \le i < m \\ 0 \le j < n}} a_{ij} = \sum_{i=0}^{m-1} \sum_{j=0}^{n-1} a_{ij}
\end{gathered}
"""),
    ex("showcase", "geometric-series", "Geometric series",
       "The shift-and-subtract derivation of a geometric series, ending in a boxed limit.",
       ["multi-line derivation", "\\color", "\\boxed", "\\lim"],
       r"""
\begin{aligned}
S_n &= \sum_{k=0}^{n-1} a r^{k} = a + ar + ar^{2} + \cdots + ar^{n-1} \\[4pt]
{\color{#0EA5E9}r S_n} &= {\color{#0EA5E9}ar + ar^{2} + \cdots + ar^{n-1} + ar^{n}} \\[4pt]
S_n - {\color{#0EA5E9}r S_n} &= a - ar^{n}
  && \color{#8B5CF6}\text{the middle terms cancel} \\[4pt]
S_n &= a \, \frac{1 - r^{n}}{1 - r} \\[8pt]
\lim_{n \to \infty} S_n &= \boxed{\frac{a}{1 - r}}
  && \color{#8B5CF6}\text{for } \lvert r \rvert < 1
\end{aligned}
"""))

typ("integrals-calculus", "Integrals and calculus", "function",
    "Derivatives, partial derivatives and single, multiple and contour integrals.",
    ex("simple", "area-under-a-parabola", "Area under a parabola",
       "A definite integral with a thin space before the differential.",
       ["\\int", "limits", "\\,dx"],
       r"\int_{0}^{2} \left( 3x^{2} + 1 \right) dx = 10"),
    ex("advanced", "derivatives-and-integrals", "Derivatives and integrals",
       "The product rule, an iterated double integral over a triangle and Stokes' theorem.",
       ["\\frac{d}{dx}", "\\iint", "\\oint", "\\nabla", "\\mathbf"],
       r"""
\begin{gathered}
\frac{d}{dx} \left[ x^{2} \sin x \right] = 2x \sin x + x^{2} \cos x
\\[10pt]
\iint_{D} (x + y) \, dA = \int_{0}^{1} \! \int_{0}^{1 - x} (x + y) \, dy \, dx = \frac{1}{3}
\\[10pt]
\oint_{\partial S} \mathbf{F} \cdot d\mathbf{r} = \iint_{S} \left( \nabla \times \mathbf{F} \right) \cdot d\mathbf{S}
\end{gathered}
"""),
    ex("showcase", "gaussian-integral", "The Gaussian integral",
       "Squaring the integral and switching to polar coordinates, with each move annotated.",
       ["multi-line derivation", "polar coordinates", "\\color", "\\boxed", "\\tfrac"],
       r"""
\begin{aligned}
I &= \int_{-\infty}^{\infty} e^{-x^{2}} \, dx \\[6pt]
I^{2} &= \int_{-\infty}^{\infty} \! \int_{-\infty}^{\infty} e^{-(x^{2} + y^{2})} \, dx \, dy
  && \color{#8B5CF6}\text{square it} \\[6pt]
&= \int_{0}^{2\pi} \! \int_{0}^{\infty} e^{-{\color{#0D9488}r^{2}}} \, {\color{#F97362}r \, dr \, d\theta}
  && \color{#8B5CF6}\text{polar coordinates} \\[6pt]
&= 2\pi \left[ -\tfrac{1}{2} e^{-r^{2}} \right]_{0}^{\infty} = \pi \\[6pt]
I &= \boxed{\sqrt{\pi}}
\end{aligned}
"""))

typ("matrices-arrays", "Matrices and arrays", "square.grid.3x3",
    "Matrices with every bracket style, determinants and augmented arrays.",
    ex("simple", "two-by-two", "A two-by-two matrix",
       "A bracketed matrix and its determinant.",
       ["bmatrix", "\\det"],
       r"A = \begin{bmatrix} 2 & 0 \\ 1 & 3 \end{bmatrix}, \qquad \det A = 6"),
    ex("advanced", "general-and-augmented", "General and augmented matrices",
       "An m by n matrix with ellipses, a determinant and the augmented matrix of a linear system.",
       ["pmatrix", "vmatrix", "\\ddots \\vdots", "array with a rule"],
       r"""
\begin{gathered}
\begin{pmatrix}
a_{11} & a_{12} & \cdots & a_{1n} \\
a_{21} & a_{22} & \cdots & a_{2n} \\
\vdots & \vdots & \ddots & \vdots \\
a_{m1} & a_{m2} & \cdots & a_{mn}
\end{pmatrix}
\qquad
\begin{vmatrix} 1 & 2 \\ 3 & 4 \end{vmatrix} = -2
\\[12pt]
\left[ \begin{array}{rrr|r}
1 & 1 & 1 & 6 \\
0 & 2 & 5 & -4 \\
2 & 5 & -1 & 27
\end{array} \right]
\;\Longrightarrow\;
(x, y, z) = (5, 3, -2)
\end{gathered}
"""),
    ex("showcase", "rotation-matrix", "A quarter turn",
       "A rotation matrix with colour-coded columns, applied to a vector with a boxed result.",
       ["bmatrix", "coloured entries", "\\boxed", "annotations"],
       r"""
\begin{aligned}
R_{\theta} &= \begin{bmatrix}
  {\color{#0D9488}\cos\theta} & {\color{#F97362}-\sin\theta} \\
  {\color{#0D9488}\sin\theta} & {\color{#F97362}\cos\theta}
\end{bmatrix}
  && \color{#8B5CF6}\text{columns are the turned axes} \\[10pt]
R_{\pi/2} \begin{bmatrix} 3 \\ 1 \end{bmatrix}
  &= \begin{bmatrix} {\color{#0D9488}0} & {\color{#F97362}-1} \\ {\color{#0D9488}1} & {\color{#F97362}0} \end{bmatrix}
     \begin{bmatrix} 3 \\ 1 \end{bmatrix}
   = \boxed{\begin{bmatrix} -1 \\ 3 \end{bmatrix}} \\[10pt]
\det R_{\theta} &= \cos^{2}\theta + \sin^{2}\theta = 1
  && \color{#8B5CF6}\text{lengths are preserved}
\end{aligned}
"""))

typ("alignment", "Alignment environments", "text.alignleft",
    "Multi-line equations aligned at chosen points with aligned, gathered, alignedat, split and align.",
    ex("simple", "solving-for-x", "Solving for x",
       "Three lines aligned at the equals sign.",
       ["aligned", "& alignment point"],
       r"""
\begin{aligned}
3x + 5 &= 20 \\
3x &= 15 \\
x &= 5
\end{aligned}
"""),
    ex("advanced", "systems-and-expansions", "Systems and expansions",
       "A linear system aligned column by column with alignedat, and a split expansion inside gathered.",
       ["alignedat", "split", "gathered", "row spacing"],
       r"""
\begin{gathered}
\begin{alignedat}{3}
2x &{}+{}& 3y &{}-{}& z &= 7 \\
 x &{}-{}&  y &{}+{}& 4z &= 1 \\
   &     & 5y &{}-{}& 2z &= 0
\end{alignedat}
\\[14pt]
\begin{split}
(a + b)^{3} &= (a + b)(a^{2} + 2ab + b^{2}) \\
            &= a^{3} + 3a^{2}b + 3ab^{2} + b^{3}
\end{split}
\end{gathered}
"""),
    ex("showcase", "doubling-time", "Doubling time of savings",
       "A numbered align derivation of the rule of 70, with the approximation and answer highlighted.",
       ["align", "\\tag", "\\color", "\\boxed", "annotations"],
       r"""
\begin{align}
P \, (1 + r)^{t} &= 2P && \color{#8B5CF6}\text{savings double} \tag{1} \\[4pt]
t \ln(1 + r) &= \ln 2 && \color{#8B5CF6}\text{take logarithms} \tag{2} \\[4pt]
t &= \frac{\ln 2}{\ln(1 + r)} \approx {\color{#0D9488}\frac{0.693}{r}} && \color{#8B5CF6}\ln(1 + r) \approx r \tag{3} \\[4pt]
t_{\,r = 7\%} &\approx \boxed{\color{#F97362}\text{about 10 years}} \tag{4}
\end{align}
"""))

typ("cases-piecewise", "Cases and piecewise functions", "arrow.triangle.branch",
    "Functions defined by cases, with left or right braces.",
    ex("simple", "absolute-value", "Absolute value",
       "The absolute value as a two-case function.",
       ["cases", "\\text"],
       r"""
\lvert x \rvert = \begin{cases}
  x & \text{if } x \ge 0 \\
  -x & \text{if } x < 0
\end{cases}
"""),
    ex("advanced", "parcel-postage", "Parcel postage",
       "A three-band postage price with dcases, and a divisibility rule with rcases.",
       ["dcases", "rcases", "\\lceil \\rceil", "\\pmod"],
       r"""
c(w) = \begin{dcases}
  4.50 & 0 < w \le 1 \\
  4.50 + 1.20 \left\lceil w - 1 \right\rceil & 1 < w \le 10 \\
  \frac{3w}{2} + 0.30 & w > 10
\end{dcases}
\qquad
\begin{rcases}
  n \equiv 0 \pmod{2} \\
  n \equiv 0 \pmod{3}
\end{rcases}
\Rightarrow n \equiv 0 \pmod{6}
"""),
    ex("showcase", "collatz-orbit", "A Collatz orbit",
       "The Collatz map in colour-coded cases, followed by the orbit of 6 drawn with labelled arrows.",
       ["cases", "\\dfrac", "\\xrightarrow", "\\color", "\\boxed"],
       r"""
\begin{gathered}
T(n) = \begin{cases}
  {\color{#0D9488}\dfrac{n}{2}} & \text{if } n \text{ is even} \\[12pt]
  {\color{#F97362}3n + 1} & \text{if } n \text{ is odd}
\end{cases}
\\[16pt]
6 \xrightarrow{\color{#0D9488}\div 2} 3
  \xrightarrow{\color{#F97362}\times 3 + 1} 10
  \xrightarrow{\color{#0D9488}\div 2} 5
  \xrightarrow{\color{#F97362}\times 3 + 1} 16
\\[4pt]
16 \xrightarrow{\color{#0D9488}\div 2} 8
  \xrightarrow{\color{#0D9488}\div 2} 4
  \xrightarrow{\color{#0D9488}\div 2} 2
  \xrightarrow{\color{#0D9488}\div 2} \boxed{1}
\end{gathered}
"""))

typ("greek-symbols", "Greek letters and symbols", "character",
    "Greek letters, their variants and the most used mathematical symbols.",
    ex("simple", "angular-motion", "Angular motion",
       "A kinematics formula written with Greek letters.",
       ["\\Delta", "\\theta \\omega \\alpha", "\\tfrac"],
       r"\Delta\theta = \omega \, \Delta t + \tfrac{1}{2} \, \alpha \, (\Delta t)^{2}"),
    ex("advanced", "greek-alphabet", "The Greek alphabet",
       "Every lowercase Greek letter, the uppercase forms that differ from Latin, the variants and common symbols.",
       ["array", "lowercase and uppercase", "\\var variants", "symbols"],
       r"""
\begin{array}{cccccccc}
\alpha & \beta & \gamma & \delta & \epsilon & \zeta & \eta & \theta \\
\iota & \kappa & \lambda & \mu & \nu & \xi & \omicron & \pi \\
\rho & \sigma & \tau & \upsilon & \phi & \chi & \psi & \omega \\[6pt]
\Gamma & \Delta & \Theta & \Lambda & \Xi & \Pi & \Sigma & \Phi \\
\Psi & \Omega & \varepsilon & \vartheta & \varpi & \varrho & \varsigma & \varphi \\[6pt]
\infty & \nabla & \partial & \hbar & \ell & \aleph & \emptyset & \angle
\end{array}
"""),
    ex("showcase", "symbol-sheet", "Symbol sheet",
       "A categorised cheat sheet of operators, relations, set symbols and Greek letters, one colour per group.",
       ["array", "\\textbf", "\\color", "symbol groups"],
       r"""
\begin{array}{rl}
{\color{#0D9488}\textbf{Operators}} &
  \pm \quad \mp \quad \times \quad \div \quad \cdot \quad \circ \quad \oplus \quad \otimes \quad \star \\[10pt]
{\color{#F97362}\textbf{Relations}} &
  \le \quad \ge \quad \ne \quad \approx \quad \equiv \quad \sim \quad \simeq \quad \propto \quad \perp \\[10pt]
{\color{#8B5CF6}\textbf{Sets and logic}} &
  \in \quad \notin \quad \subset \quad \supseteq \quad \cup \quad \cap \quad \forall \quad \exists \quad \neg \\[10pt]
{\color{#0EA5E9}\textbf{Calculus}} &
  \infty \quad \nabla \quad \partial \quad \int \quad \oint \quad \sum \quad \prod \quad \lim \quad \mathrm{d} \\[10pt]
{\color{#F59E0B}\textbf{Greek}} &
  \alpha \quad \beta \quad \gamma \quad \lambda \quad \mu \quad \sigma \quad \Phi \quad \Psi \quad \Omega
\end{array}
"""))

typ("delimiters-sizing", "Delimiters and sizing", "parentheses",
    "Brackets that grow with their content, manual sizes and size commands.",
    ex("simple", "squared-fraction", "A squared fraction",
       "Parentheses that stretch around a fraction with \\left and \\right.",
       ["\\left \\right", "auto-sized parentheses"],
       r"\left( \frac{a}{b} \right)^{2} = \frac{a^{2}}{b^{2}}"),
    ex("advanced", "bracket-zoo", "Bracket zoo",
       "Manual sizes, angle brackets with \\middle, norms, floor and ceiling, and an evaluation bar.",
       ["\\big \\Big \\bigg \\Bigg", "\\middle", "\\lVert \\rVert", "\\lfloor \\lceil", "\\left."],
       r"""
\begin{gathered}
\Bigg( \bigg[ \Big\{ \big( x \big) \Big\} \bigg] \Bigg)
\qquad
\left\langle \psi \,\middle|\, \hat{H} \,\middle|\, \psi \right\rangle
\\[12pt]
\left\lVert \mathbf{v} \right\rVert = \sqrt{v_1^{2} + v_2^{2}}
\qquad
\left\lfloor \frac{17}{5} \right\rfloor = 3
\qquad
\left\lceil \log_2 1000 \right\rceil = 10
\qquad
\left. \frac{df}{dx} \right\rvert_{x = 0}
\end{gathered}
"""),
    ex("showcase", "matching-pairs", "Matching pairs",
       "Nested brackets coloured pair by pair, a set with a stretching bar and the Cauchy-Schwarz inequality.",
       ["\\Biggl \\Biggr", "coloured delimiters", "\\middle", "\\boxed"],
       r"""
\begin{gathered}
f(x) = {\color{#0D9488}\Biggl[} \, 1 + {\color{#F97362}\biggl(} \frac{x}{2}
  + {\color{#8B5CF6}\Bigl\{} 3 - {\color{#0EA5E9}\bigl(} x - 1 {\color{#0EA5E9}\bigr)}^{2} {\color{#8B5CF6}\Bigr\}}
  {\color{#F97362}\biggr)}^{-1} {\color{#0D9488}\Biggr]}
\\[16pt]
D(c, r) = \left\{ \, z \in \mathbb{C} \;\middle|\; \lvert z - c \rvert < r \, \right\}
\\[16pt]
\boxed{\left\lvert \sum_{k=1}^{n} a_k b_k \right\rvert^{2}
  \le \left( \sum_{k=1}^{n} a_k^{2} \right) \left( \sum_{k=1}^{n} b_k^{2} \right)}
\end{gathered}
"""))

typ("accents-braces", "Accents and braces", "textformat.abc.dottedunderline",
    "Hats, arrows, bars and dots over symbols, and labelled braces over or under terms.",
    ex("simple", "vectors-and-conjugates", "Vectors and conjugates",
       "A vector arrow, a double dot for acceleration and a bar for the complex conjugate.",
       ["\\vec", "\\ddot", "\\bar"],
       r"\vec{F} = m \, \ddot{\vec{r}}, \qquad \bar{z} = a - bi"),
    ex("advanced", "pairing-trick", "The pairing trick",
       "Underbrace and overbrace labels, wide accents and stacked symbols with overset and underset.",
       ["\\underbrace \\overbrace", "\\widehat \\widetilde", "\\overrightarrow", "\\overset \\underset"],
       r"""
\begin{gathered}
\underbrace{1 + 2 + \cdots + 100}_{100 \text{ terms}}
  = \overbrace{101 + 101 + \cdots + 101}^{50 \text{ pairs}} = 5050
\\[12pt]
\widehat{ABC}, \quad \widetilde{xyz}, \quad \overline{AB}, \quad \overrightarrow{PQ}, \quad
\underline{\text{key}}, \quad
a \overset{\text{def}}{=} b, \quad
X_n \underset{n \to \infty}{\longrightarrow} \mu
\end{gathered}
"""),
    ex("showcase", "anatomy-of-a-taylor-series", "Anatomy of a Taylor series",
       "Each term of a Taylor expansion coloured and labelled with a brace.",
       ["\\underbrace", "\\overbrace", "coloured labels", "\\color"],
       r"""
f(x) = \underbrace{\color{#0D9488} f(a)}_{\color{#0D9488}\text{value}}
  + \underbrace{\color{#F97362} f'(a) \, (x - a)}_{\color{#F97362}\text{slope}}
  + \underbrace{\color{#8B5CF6} \frac{f''(a)}{2!} \, (x - a)^{2}}_{\color{#8B5CF6}\text{curvature}}
  + \overbrace{\color{#0EA5E9} \frac{f'''(a)}{3!} \, (x - a)^{3} + \cdots}^{\color{#0EA5E9}\text{higher-order corrections}}
"""))

typ("arrows-relations", "Arrows and relations", "arrow.right",
    "Relation symbols, implication arrows and extensible arrows with labels.",
    ex("simple", "orders-and-maps", "Orders and maps",
       "Inequalities, an implication and a function arrow.",
       ["\\le", "\\Rightarrow", "\\colon \\to"],
       r"x < y \le z, \qquad A \Rightarrow B, \qquad f \colon X \to Y"),
    ex("advanced", "arrow-catalogue", "Arrow catalogue",
       "Labelled extensible arrows, mapping and equivalence relations, and a row of direction arrows.",
       ["\\xrightarrow \\xleftarrow", "\\mapsto", "\\iff \\equiv \\cong", "\\hookrightarrow"],
       r"""
\begin{gathered}
A \xrightarrow{\; f \;} B \xrightarrow[\text{onto}]{\; g \;} C \xleftarrow{\; h \;} D
\\[10pt]
x \mapsto x^{2}, \quad p \iff q, \quad a \equiv b \pmod{n}, \quad u \approx v, \quad S \cong T, \quad \ell_1 \parallel \ell_2, \quad \ell_1 \perp m
\\[10pt]
\uparrow \quad \downarrow \quad \nearrow \quad \searrow \quad \leftrightarrow \quad \Leftrightarrow \quad \hookrightarrow \quad \twoheadrightarrow \quad \leadsto \quad \longmapsto
\end{gathered}
"""),
    ex("showcase", "sourdough-pipeline", "Sourdough pipeline",
       "A bread recipe as a chain of coloured, labelled extensible arrows, from starter to loaf.",
       ["\\xrightarrow[below]{above}", "\\xRightarrow", "\\color", "\\boxed"],
       r"""
\begin{gathered}
\text{starter} \xrightarrow[\color{#0D9488}\text{8 h}]{\color{#0D9488}\text{feed}}
\text{levain} \xrightarrow[\color{#0EA5E9}\text{30 min}]{\color{#0EA5E9}\text{mix}}
\text{dough} \xrightarrow[\color{#F59E0B}\text{4 h}]{\color{#F59E0B}\text{fold and rise}}
\text{loaf} \xrightarrow[\color{#F97362}\text{45 min}]{\color{#F97362}\text{bake}}
\boxed{\text{bread}}
\\[14pt]
\text{total} \xRightarrow{\color{#8B5CF6}\text{about}} 13 \ \text{h} \ 15 \ \text{min}
\end{gathered}
"""))

typ("font-styles", "Font styles", "textformat",
    "Blackboard bold, calligraphic, fraktur, script, bold and text fonts inside math.",
    ex("simple", "number-systems", "Number systems",
       "The chain of number systems in blackboard bold.",
       ["\\mathbb", "\\subset"],
       r"\mathbb{N} \subset \mathbb{Z} \subset \mathbb{Q} \subset \mathbb{R} \subset \mathbb{C}"),
    ex("advanced", "font-specimen", "Font specimen",
       "The same letters in every math font command, labelled in typewriter text.",
       ["\\mathbb \\mathcal \\mathfrak \\mathscr", "\\boldsymbol", "\\mathsf \\mathtt", "\\texttt"],
       r"""
\begin{array}{ll}
\texttt{\textbackslash mathrm} & \mathrm{ABCDE \; abcde} \\
\texttt{\textbackslash mathit} & \mathit{ABCDE \; abcde} \\
\texttt{\textbackslash mathbf} & \mathbf{ABCDE \; abcde} \\
\texttt{\textbackslash boldsymbol} & \boldsymbol{ABCDE \; \alpha\beta\gamma} \\
\texttt{\textbackslash mathsf} & \mathsf{ABCDE \; abcde} \\
\texttt{\textbackslash mathtt} & \mathtt{ABCDE \; abcde} \\
\texttt{\textbackslash mathbb} & \mathbb{ABCDE} \\
\texttt{\textbackslash mathcal} & \mathcal{ABCDE} \\
\texttt{\textbackslash mathscr} & \mathscr{ABCDE} \\
\texttt{\textbackslash mathfrak} & \mathfrak{ABCDE \; abcde}
\end{array}
"""),
    ex("showcase", "typographic-statements", "Typographic statements",
       "Mathematical statements where each font carries meaning, with the special fonts coloured.",
       ["\\mathscr", "\\mathfrak", "\\mathcal", "\\boldsymbol", "\\textit", "\\color"],
       r"""
\begin{gathered}
{\color{#0D9488}\mathscr{L}} \{ f \} (s) = \int_{0}^{\infty} f(t) \, e^{-st} \, dt
\\[12pt]
{\color{#F97362}\mathfrak{g}} = {\color{#F97362}\mathfrak{sl}}_{2}({\color{#0EA5E9}\mathbb{C}}),
\qquad
{\color{#8B5CF6}\mathcal{H}} = L^{2}({\color{#0EA5E9}\mathbb{R}}^{3}),
\qquad
\mathsf{Hom}_{\mathbf{Set}}(A, B)
\\[12pt]
\boldsymbol{\nabla} \cdot \boldsymbol{u} = 0
\quad \text{means the flow is \textit{incompressible}}
\end{gathered}
"""))

typ("spacing-text", "Spacing and text", "textformat.size",
    "Explicit spaces of every width and ordinary text mixed into formulas.",
    ex("simple", "area-of-a-rectangle", "Area of a rectangle",
       "Words inside a formula with \\text.",
       ["\\text", "\\times"],
       r"\text{area} = \text{length} \times \text{width}"),
    ex("advanced", "spacing-ruler", "Spacing ruler",
       "Every spacing command side by side, from a negative thin space to a fixed two em gap.",
       ["\\! \\, \\: \\;", "\\quad \\qquad", "\\hspace", "\\texttt labels"],
       r"""
\begin{array}{ll}
\texttt{\textbackslash!} & a \! b \\
\text{nothing} & ab \\
\texttt{\textbackslash,} & a \, b \\
\texttt{\textbackslash:} & a \: b \\
\texttt{\textbackslash;} & a \; b \\
\texttt{\textbackslash quad} & a \quad b \\
\texttt{\textbackslash qquad} & a \qquad b \\
\texttt{\textbackslash hspace\{3em\}} & a \hspace{3em} b
\end{array}
"""),
    ex("showcase", "cyclists-on-a-trail", "Cyclists on a trail",
       "A short word problem typeset in sentences and formulas, with each rider in their own colour.",
       ["\\text with units", "\\textbf", "\\ spacing", "\\color", "\\boxed"],
       r"""
\begin{aligned}
&\textbf{Two cyclists start at opposite ends of a 90 km trail.} \\[4pt]
&\text{Rider A rides at } {\color{#0D9488}v_A = 20 \ \text{km/h}},
  \text{ rider B at } {\color{#F97362}v_B = 25 \ \text{km/h}}. \\[10pt]
&t_{\text{meet}} = \frac{90 \ \text{km}}{({\color{#0D9488}20} + {\color{#F97362}25}) \ \text{km/h}}
  = \boxed{2 \ \text{h}} \\[10pt]
&\text{By then rider A has covered } {\color{#0D9488}20 \times 2 = 40 \ \text{km}}.
\end{aligned}
"""))

typ("colour-boxes", "Colour and boxes", "paintpalette",
    "Coloured symbols, highlighted backgrounds and framed results.",
    ex("simple", "coloured-legs", "Coloured legs",
       "The Pythagorean theorem with each leg in its own colour.",
       ["\\color", "grouping with braces"],
       r"{\color{#0D9488}a^{2}} + {\color{#F97362}b^{2}} = c^{2}"),
    ex("advanced", "box-styles", "Box styles",
       "Every box command next to the colour commands, with dark text set inside light fills.",
       ["\\boxed", "\\colorbox", "\\fcolorbox", "\\textcolor", "\\color"],
       r"""
\begin{gathered}
\boxed{a \cdot b = b \cdot a}
\qquad
\colorbox{#FFFBEB}{\(\color{#334155} x = 42\)}
\qquad
\fcolorbox{#0D9488}{#F0FDFA}{\(\color{#334155} y = 7\)}
\\[12pt]
\textcolor{#8B5CF6}{\text{violet text}}
\quad
\textcolor{#0EA5E9}{\sum_{i} x_i}
\quad
{\color{#E11D48} \text{a rose group}}
\end{gathered}
"""),
    ex("showcase", "factoring-step-by-step", "Factoring step by step",
       "A quadratic factored in three steps, with each changed term highlighted on a soft fill.",
       ["\\colorbox", "\\fcolorbox", "soft fills", "annotations", "multi-line derivation"],
       r"""
\begin{aligned}
x^{2} + 6x + 5
  &= x^{2} + \colorbox{#F0FDFA}{\(\color{#0D9488} x + 5x\)} + 5
  && \color{#8B5CF6}\text{split the middle term} \\[8pt]
  &= \colorbox{#FFF1EE}{\(\color{#F97362} x(x + 1)\)} + \colorbox{#EEF2FF}{\(\color{#4F46E5} 5(x + 1)\)}
  && \color{#8B5CF6}\text{group in pairs} \\[8pt]
  &= \fcolorbox{#0D9488}{#F0FDFA}{\(\color{#334155} (x + 1)(x + 5)\)}
  && \color{#8B5CF6}\text{factor out } (x + 1)
\end{aligned}
"""))

typ("physics", "Physics", "atom",
    "Laws of physics with vectors, operators and bra-ket notation.",
    ex("simple", "gravitation", "Gravitation",
       "Newton's law of gravitation.",
       ["\\frac", "subscripts"],
       r"F = G \, \frac{m_1 m_2}{r^{2}}"),
    ex("advanced", "maxwell-equations", "Maxwell's equations",
       "The four field equations in differential form, aligned in two columns.",
       ["aligned with two columns", "\\nabla \\cdot \\times", "\\mathbf", "\\partial"],
       r"""
\begin{aligned}
\nabla \cdot \mathbf{E} &= \frac{\rho}{\varepsilon_0}
  & \qquad \nabla \cdot \mathbf{B} &= 0 \\[8pt]
\nabla \times \mathbf{E} &= -\frac{\partial \mathbf{B}}{\partial t}
  & \qquad \nabla \times \mathbf{B} &= \mu_0 \mathbf{J} + \mu_0 \varepsilon_0 \frac{\partial \mathbf{E}}{\partial t}
\end{aligned}
"""),
    ex("showcase", "particle-in-a-box", "Particle in a box",
       "Eigenstates and energies of a quantum particle in a box, with the quantum number highlighted.",
       ["bra-ket", "\\hat \\hbar", "\\color", "\\boxed", "multi-line derivation"],
       r"""
\begin{aligned}
\hat{H} \, \lvert \psi_n \rangle &= E_n \, \lvert \psi_n \rangle,
  \qquad \hat{H} = -\frac{\hbar^{2}}{2m} \frac{d^{2}}{dx^{2}} \quad (0 < x < L) \\[10pt]
\psi_n(x) &= {\color{#0D9488}\sqrt{\frac{2}{L}}} \, \sin\!\left( \frac{{\color{#F97362}n} \pi x}{L} \right),
  \qquad {\color{#F97362}n = 1, 2, 3, \dots} \\[10pt]
E_n &= \boxed{\frac{{\color{#F97362}n}^{2} \pi^{2} \hbar^{2}}{2 m L^{2}}} \\[10pt]
\langle \psi_m \vert \psi_n \rangle &= \delta_{mn}
  && \color{#8B5CF6}\text{orthonormal states}
\end{aligned}
"""))

typ("statistics-probability", "Statistics and probability", "chart.bar",
    "Means, distributions, expectations and conditional probability.",
    ex("simple", "sample-mean", "Sample mean",
       "The mean of n observations.",
       ["\\bar", "\\sum"],
       r"\bar{x} = \frac{1}{n} \sum_{i=1}^{n} x_i"),
    ex("advanced", "distributions", "Distributions",
       "The binomial and normal distributions, an expectation and the variance identity.",
       ["\\binom", "\\exp", "\\mathbb{E}", "\\operatorname", "\\mid"],
       r"""
\begin{gathered}
P(X = k) = \binom{n}{k} \, p^{k} (1 - p)^{n - k}
\\[10pt]
f(x \mid \mu, \sigma^{2}) = \frac{1}{\sigma \sqrt{2\pi}} \exp\!\left( -\frac{(x - \mu)^{2}}{2\sigma^{2}} \right)
\\[10pt]
\mathbb{E}[X] = \sum_{x} x \, p(x),
\qquad
\operatorname{Var}(X) = \mathbb{E}\bigl[X^{2}\bigr] - \bigl( \mathbb{E}[X] \bigr)^{2}
\end{gathered}
"""),
    ex("showcase", "owl-detector", "The owl detector",
       "Bayes' theorem applied to a bird-call app: how likely is a rare owl when the app raises an alert?",
       ["Bayes' theorem", "\\underbrace labels", "\\color", "\\boxed", "multi-line derivation"],
       r"""
\begin{aligned}
P({\color{#0D9488}\text{owl}} \mid {\color{#F97362}\text{alert}})
  &= \frac{P({\color{#F97362}\text{alert}} \mid {\color{#0D9488}\text{owl}}) \; P({\color{#0D9488}\text{owl}})}
          {P({\color{#F97362}\text{alert}})} \\[10pt]
  &= \frac{\underbrace{0.90}_{\color{#8B5CF6}\text{hit rate}} \times \underbrace{0.02}_{\color{#8B5CF6}\text{prior}}}
          {0.90 \times 0.02 + \underbrace{0.05}_{\color{#8B5CF6}\text{false alarms}} \times 0.98} \\[10pt]
  &= \frac{0.018}{0.067} \approx \boxed{27\%}
\end{aligned}
"""))

typ("logic-sets", "Logic and set theory", "circle.lefthalf.filled",
    "Quantifiers, connectives, set-builder notation, truth tables and proof trees.",
    ex("simple", "union", "Union of two sets",
       "Set-builder notation for a union.",
       ["\\cup", "\\{ \\mid \\}", "\\lor"],
       r"A \cup B = \{ \, x \mid x \in A \lor x \in B \, \}"),
    ex("advanced", "laws-and-truth-tables", "Laws and truth tables",
       "De Morgan's laws, the epsilon-N definition of a limit and a truth table for implication.",
       ["\\neg \\land \\lor", "\\forall \\exists", "\\overline", "array with \\hline", "\\top \\bot"],
       r"""
\begin{gathered}
\neg (p \land q) \equiv \neg p \lor \neg q,
\qquad
\overline{A \cap B} = \overline{A} \cup \overline{B}
\\[10pt]
\forall \varepsilon > 0 \;\; \exists N \in \mathbb{N} \;\; \forall n \ge N : \;\; \lvert a_n - L \rvert < \varepsilon
\\[12pt]
\begin{array}{cc|c}
p & q & p \Rightarrow q \\ \hline
\top & \top & \top \\
\top & \bot & \bot \\
\bot & \top & \top \\
\bot & \bot & \top
\end{array}
\end{gathered}
"""),
    ex("showcase", "proof-tree-and-power-set", "Proof tree and power set",
       "A natural-deduction proof that conjunction commutes, and the power set of a three-element set.",
       ["proof tree with \\dfrac", "rule labels", "\\mathcal{P}", "\\color", "\\boxed"],
       r"""
\begin{gathered}
\dfrac{
  \dfrac{\color{#0D9488} A \land B}{B} \; {\color{#8B5CF6}\scriptstyle \land \mathrm{E}_2}
  \qquad
  \dfrac{\color{#0D9488} A \land B}{A} \; {\color{#8B5CF6}\scriptstyle \land \mathrm{E}_1}
}{\color{#F97362} B \land A} \; {\color{#8B5CF6}\scriptstyle \land \mathrm{I}}
\\[18pt]
\mathcal{P}(\{a, b, c\}) = \bigl\{ \varnothing, \{a\}, \{b\}, \{c\}, \{a, b\}, \{a, c\}, \{b, c\}, \{a, b, c\} \bigr\}
\\[10pt]
\boxed{\lvert \mathcal{P}(S) \rvert = 2^{\lvert S \rvert}}
\end{gathered}
"""))

typ("computer-science", "Computer science", "cpu",
    "Asymptotic notation, recurrences and algorithms laid out as arrays.",
    ex("simple", "merge-sort-recurrence", "Merge sort recurrence",
       "The divide-and-conquer recurrence of merge sort and its big-O solution.",
       ["big-O", "\\left( \\right)", "\\log"],
       r"T(n) = 2 \, T\!\left( \frac{n}{2} \right) + n = O(n \log n)"),
    ex("advanced", "growth-rates", "Growth rates",
       "A hierarchy of complexity classes, the definition of big-Theta and a halving sum.",
       ["\\subset chain", "\\Theta", "\\exists \\forall", "\\lfloor \\rfloor"],
       r"""
\begin{gathered}
O(1) \subset O(\log n) \subset O(n) \subset O(n \log n) \subset O(n^{2}) \subset O(2^{n})
\\[10pt]
f \in \Theta(g) \iff \exists \, c_1, c_2 > 0, \ n_0 \;\; \forall n \ge n_0 : \;\; c_1 \, g(n) \le f(n) \le c_2 \, g(n)
\\[10pt]
\sum_{i=0}^{\lfloor \log_2 n \rfloor} \frac{n}{2^{i}} < 2n
\end{gathered}
"""),
    ex("showcase", "euclid-algorithm", "Euclid's algorithm",
       "Pseudocode for the greatest common divisor set as an array, beside a trace table of one run.",
       ["algorithm in array form", "\\hline", "\\leftarrow \\bmod", "\\color", "\\boxed"],
       r"""
\begin{array}{l}
\hline
\textbf{Algorithm 1} \ \ \mathrm{GCD}(a, b) \\
\hline
1: \quad {\color{#0D9488}\textbf{while}} \ b \ne 0 \ {\color{#0D9488}\textbf{do}} \\
2: \quad \qquad (a, b) \leftarrow (b, \ a \bmod b)
  \quad {\color{#8B5CF6}\triangleright \ \text{shrink the pair}} \\
3: \quad {\color{#0D9488}\textbf{end while}} \\
4: \quad {\color{#0D9488}\textbf{return}} \ a \\
\hline
\end{array}
\qquad
\begin{array}{c|c|c}
a & b & a \bmod b \\
\hline
252 & 105 & 42 \\
105 & 42 & 21 \\
42 & 21 & 0 \\
{\color{#F97362}\boxed{21}} & 0 & \text{--}
\end{array}
"""))

typ("chemistry", "Chemistry-style notation", "flask",
    "Reactions, equilibria, isotopes and charges written with upright element symbols, without mhchem.",
    ex("simple", "making-water", "Making water",
       "A balanced reaction with upright element symbols.",
       ["\\mathrm", "\\longrightarrow", "subscripts"],
       r"2 \, \mathrm{H_2} + \mathrm{O_2} \longrightarrow 2 \, \mathrm{H_2O}"),
    ex("advanced", "equilibrium-and-decay", "Equilibrium and decay",
       "An equilibrium with conditions on the arrows, its equilibrium constant, a beta decay and a half-reaction.",
       ["\\xrightleftharpoons", "isotope notation", "charges", "states of matter"],
       r"""
\begin{gathered}
\mathrm{N_2(g)} + 3 \, \mathrm{H_2(g)}
  \xrightleftharpoons[\text{iron catalyst}]{450 \, {}^{\circ}\mathrm{C}}
  2 \, \mathrm{NH_3(g)}
\qquad
K_c = \frac{[\mathrm{NH_3}]^{2}}{[\mathrm{N_2}] \, [\mathrm{H_2}]^{3}}
\\[12pt]
{}^{14}_{\phantom{1}6}\mathrm{C} \longrightarrow {}^{14}_{\phantom{1}7}\mathrm{N} + \mathrm{e^{-}} + \bar{\nu}_{e}
\qquad
\mathrm{Cu^{2+}(aq)} + 2 \, \mathrm{e^{-}} \longrightarrow \mathrm{Cu(s)}
\end{gathered}
"""),
    ex("showcase", "burning-propane", "Burning propane",
       "A balanced combustion with colour-coded coefficients and the reaction enthalpy worked out to a boxed value.",
       ["coloured coefficients", "\\Delta H^{\\circ}", "units", "\\boxed", "multi-line derivation"],
       r"""
\begin{aligned}
\mathrm{C_3H_8} + {\color{#F97362}5} \, \mathrm{O_2}
  &\longrightarrow {\color{#0D9488}3} \, \mathrm{CO_2} + {\color{#0EA5E9}4} \, \mathrm{H_2O} \\[10pt]
\Delta H^{\circ}_{\text{rxn}}
  &= \sum \nu \, \Delta H^{\circ}_{f}(\text{products}) - \sum \nu \, \Delta H^{\circ}_{f}(\text{reactants}) \\[6pt]
  &= \bigl[ {\color{#0D9488}3}(-393.5) + {\color{#0EA5E9}4}(-285.8) \bigr] - \bigl[ (-103.8) + {\color{#F97362}5}(0) \bigr] \\[6pt]
  &= \boxed{-2219.9 \ \mathrm{kJ \, mol^{-1}}}
\end{aligned}
"""))

typ("commutative-diagrams", "Commutative diagrams", "arrow.triangle.swap",
    "Grids of objects and labelled arrows with the CD environment.",
    ex("simple", "commuting-square", "A commuting square",
       "Four objects and four labelled arrows.",
       ["CD", "@>>> @VVV", "arrow labels"],
       r"""
\begin{CD}
A @>{f}>> B \\
@V{g}VV @VV{h}V \\
C @>>{k}> D
\end{CD}
"""),
    ex("advanced", "short-exact-sequences", "Map of exact sequences",
       "Two short exact sequences joined by vertical maps, with empty cells and an equality.",
       ["CD", "@. empty cell", "@= equality", "primed labels"],
       r"""
\begin{CD}
0 @>>> A @>{\alpha}>> B @>{\beta}>> C @>>> 0 \\
@. @V{f}VV @V{g}VV @| @. \\
0 @>>> A' @>{\alpha'}>> B' @>{\beta'}>> C @>>> 0
\end{CD}
"""),
    ex("showcase", "change-of-basis", "Change of basis",
       "A linear map and its matrix connected by coordinate isomorphisms, with the commuting identity boxed.",
       ["CD", "coloured labels", "labels on both sides", "\\boxed"],
       r"""
\begin{CD}
V @>{\color{#0D9488}T}>> W \\
@V{\color{#F97362}\varphi}V{\cong}V @V{\cong}V{\color{#F97362}\psi}V \\
\mathbb{R}^{n} @>>{\color{#0D9488}[T]_{\mathcal{B}}^{\mathcal{C}}}> \mathbb{R}^{m}
\end{CD}
\qquad\qquad
\boxed{{\color{#F97362}\psi} \circ {\color{#0D9488}T} = {\color{#0D9488}[T]_{\mathcal{B}}^{\mathcal{C}}} \circ {\color{#F97362}\varphi}}
"""))

out = {"schemaVersion": 1, "engine": "katex", "tiers": ["simple", "advanced", "showcase"], "types": []}
for t in T:
    os.makedirs(os.path.join(ROOT, t["id"]), exist_ok=True)
    assert [e["tier"] for e in t["examples"]] == ["simple", "advanced", "showcase"], t["id"]
    exs = []
    for e in t["examples"]:
        f = f'{t["id"]}/{e["tier"]}-{e["slug"]}.tex'
        with open(os.path.join(ROOT, f), "w", encoding="utf-8") as fh: fh.write(e["src"] + "\n")
        assert 2 <= len(e["features"]) <= 6, f
        exs.append({"file": f, "tier": e["tier"], "title": e["title"], "summary": e["summary"], "features": e["features"], "darkSafe": e["dark"]})
    out["types"].append({"id": t["id"], "title": t["title"], "symbol": t["symbol"], "summary": t["summary"], "examples": exs})
with open(os.path.join(ROOT, "catalog.json"), "w", encoding="utf-8") as fh:
    json.dump(out, fh, indent=2, ensure_ascii=False); fh.write("\n")
print(len(T), "types", sum(len(t["examples"]) for t in T), "examples")
