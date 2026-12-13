#set page(width: 14cm, height: auto, margin: 1cm, fill: rgb("#f7f9fc"))
#set text(font: "Libertinus Serif", size: 9pt, fill: rgb("#1f2933"))
#let ink = rgb("#1f4e79")
#let mono(body) = text(font: "DejaVu Sans Mono", size: 7pt, body)

#text(size: 16pt, weight: "bold", fill: ink)[How a diagram is rendered]
#v(-6pt)
#text(size: 8.5pt, style: "italic", fill: luma(110))[Drawn only with rect, circle, line, polygon and curve.]
#v(4pt)

// An arrow from (x1, y1) to (x2, y2) on the canvas.
#let arrow(x1, y1, x2, y2, colour: luma(120)) = {
  let (dx, dy) = (x2 - x1, y2 - y1)
  let length = calc.sqrt(dx.cm() * dx.cm() + dy.cm() * dy.cm())
  let (ux, uy) = (dx.cm() / length, dy.cm() / length)
  let tip = 0.18
  place(line(start: (x1, y1), end: (x2 - ux * tip * 1cm, y2 - uy * tip * 1cm), stroke: 1pt + colour))
  place(polygon(
    fill: colour,
    (x2, y2),
    (x2 - (ux * tip + uy * tip / 2) * 1cm, y2 - (uy * tip - ux * tip / 2) * 1cm),
    (x2 - (ux * tip - uy * tip / 2) * 1cm, y2 - (uy * tip + ux * tip / 2) * 1cm),
  ))
}
#let stage(x, y, title, detail, colour) = place(dx: x, dy: y, rect(
  width: 2.6cm, height: 1.3cm, radius: 5pt, fill: colour.lighten(82%), stroke: 1pt + colour,
  align(center + horizon)[#text(weight: "bold", fill: colour.darken(25%), title) \ #mono(detail)],
))

#box(width: 100%, height: 9.6cm)[
  // Pipeline stages
  #stage(0cm, 0cm, [Source], [\*.dot  \*.puml], rgb("#5b7da8"))
  #stage(4.1cm, 0cm, [Parse], [tokens → AST], rgb("#3b7a36"))
  #stage(8.2cm, 0cm, [Layout], [ranks, splines], rgb("#c98b2b"))
  #arrow(2.6cm, 0.65cm, 4.1cm, 0.65cm)
  #arrow(6.7cm, 0.65cm, 8.2cm, 0.65cm)
  #arrow(9.5cm, 1.3cm, 9.5cm, 2.3cm)

  // Output formats fan out from a hub
  #place(dx: 8.75cm, dy: 2.3cm, circle(radius: 0.75cm, fill: ink, stroke: none,
    align(center + horizon, text(fill: white, weight: "bold")[SVG])))
  #arrow(8.75cm, 3.05cm, 6.7cm, 3.05cm, colour: ink)
  #arrow(9.5cm, 3.8cm, 9.5cm, 4.6cm, colour: ink)
  #stage(4.1cm, 2.4cm, [PDF], [vector, text], rgb("#b04a74"))
  #stage(8.2cm, 4.6cm, [PNG], [2× raster], rgb("#2b7a78"))

  // Decorative regular polygons
  #for (i, n) in (3, 4, 5, 6, 8).enumerate() {
    place(dx: 0.2cm + i * 0.75cm, dy: 4.5cm, polygon.regular(
      vertices: n, size: 0.6cm,
      fill: rgb("#5b7da8").lighten(20% + i * 12%), stroke: 0.6pt + white,
    ))
  }
  #place(dx: 0.2cm, dy: 5.25cm, mono[polygon.regular(vertices: 3…8)])

  // A damped sine wave drawn with curve segments
  #let samples = range(0, 121).map(i => {
    let t = i / 120
    (t * 12.6cm, 8.0cm - 1.1cm * calc.exp(-2.4 * t) * calc.sin(t * 6 * calc.pi))
  })
  #place(line(start: (0cm, 8.0cm), end: (12.6cm, 8.0cm), stroke: 0.5pt + luma(190)))
  #place(curve(
    stroke: 1.4pt + gradient.linear(rgb("#b04a74"), rgb("#1f6fb2")),
    curve.move(samples.first()),
    ..samples.slice(1).map(p => curve.line(p)),
  ))
  #place(dx: 0cm, dy: 6.2cm, mono[curve: y = e^(-2.4t) · sin(6πt)])

  // Bézier connector with a dashed stroke
  #place(curve(
    stroke: (paint: luma(140), thickness: 0.8pt, dash: "dashed"),
    curve.move((1.3cm, 1.3cm)),
    curve.cubic((1.3cm, 3.05cm), (2.4cm, 3.05cm), (3.95cm, 3.05cm)),
  ))
  #place(dx: 3.95cm - 0.1cm, dy: 3.05cm - 0.1cm, circle(radius: 0.1cm, fill: luma(140)))
  #place(dx: 1.5cm, dy: 3.25cm, mono[curve.cubic])
]
