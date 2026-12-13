#set page(width: 14cm, height: auto, margin: 1cm, fill: rgb("#fbfaf7"))
#set text(font: "Libertinus Serif", size: 9.5pt, fill: rgb("#1f2933"))
#show math.equation: set text(font: "STIX Two Math")
#let ink = rgb("#1f4e79")
#let card(title, tint, body) = block(
  width: 100%, inset: 7pt, radius: 4pt, fill: tint.lighten(85%), stroke: 0.6pt + tint.lighten(40%),
  breakable: false,
)[
  #text(font: "DejaVu Sans Mono", size: 6.5pt, fill: tint, tracking: 0.06em, upper(title))
  #v(-2pt)
  #body
]

#align(center)[
  #text(size: 17pt, weight: "bold", fill: ink)[Calculus cheat sheet]
  #v(-6pt)
  #text(size: 8.5pt, style: "italic", fill: luma(110))[Everything you need on one card]
]
#v(2pt)

#grid(
  columns: (1fr, 1fr), gutter: 6pt,
  card("Derivatives", rgb("#1f6fb2"))[
    $ dif / (dif x) x^n = n x^(n-1) $
    $ (f g)' = f' g + f g' $
    $ (f compose g)'(x) = f'(g(x)) dot g'(x) $
  ],
  card("Integrals", rgb("#3b7a36"))[
    $ integral x^n dif x = x^(n+1) / (n+1) + C $
    $ integral e^(a x) dif x = 1/a e^(a x) + C $
    $ integral_a^b f'(x) dif x = f(b) - f(a) $
  ],
  card("Limits", rgb("#c98b2b"))[
    $ lim_(x -> 0) (sin x) / x = 1 $
    $ lim_(n -> infinity) (1 + 1/n)^n = e $
  ],
  card("Series", rgb("#b04a74"))[
    $ e^x = sum_(k=0)^infinity x^k / k! $
    $ 1 / (1 - x) = sum_(k=0)^infinity x^k, quad |x| < 1 $
  ],
  grid.cell(colspan: 2, card("Integration by parts and substitution", rgb("#5b4a9e"))[
    #grid(columns: (1fr, 1fr),
      $ integral u dif v = u v - integral v dif u $,
      $ integral f(g(x)) g'(x) dif x = integral f(u) dif u $,
    )
  ]),
  grid.cell(colspan: 2, card("Multivariable", rgb("#2b7a78"))[
    $ nabla f = vec((partial f) / (partial x), (partial f) / (partial y), (partial f) / (partial z)) quad
      bold(J) = mat(
        (partial u) / (partial x), (partial u) / (partial y);
        (partial v) / (partial x), (partial v) / (partial y);
      ) quad
      integral.double_D f dif A = integral_a^b integral_(g_1(x))^(g_2(x)) f(x, y) dif y dif x $
  ]),
)
