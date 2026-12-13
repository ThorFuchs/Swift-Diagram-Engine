#set page(width: 14cm, height: auto, margin: 1cm, fill: white)
#set text(font: "Libertinus Serif", size: 9.5pt, fill: rgb("#1f2933"))
#let ink = rgb("#1f4e79")
#let planets = (
  ("Mercury", "rocky", 0.39, 0.055, 0, 88),
  ("Venus", "rocky", 0.72, 0.815, 0, 225),
  ("Earth", "rocky", 1.00, 1.000, 1, 365),
  ("Mars", "rocky", 1.52, 0.107, 2, 687),
  ("Jupiter", "gas giant", 5.20, 317.8, 95, 4333),
  ("Saturn", "gas giant", 9.58, 95.2, 146, 10759),
  ("Uranus", "ice giant", 19.2, 14.5, 28, 30687),
  ("Neptune", "ice giant", 30.1, 17.1, 16, 60190),
)
#let kind-colour = (
  "rocky": rgb("#c98b2b"),
  "gas giant": rgb("#1f6fb2"),
  "ice giant": rgb("#2b9a9a"),
)
#let pill(kind) = box(
  inset: (x: 5pt, y: 2pt), radius: 6pt, fill: kind-colour.at(kind).lighten(80%),
  text(size: 7.5pt, fill: kind-colour.at(kind).darken(20%), kind),
)
// A bar whose length is proportional to log10 of the mass.
#let bar(mass) = {
  let fraction = (calc.log(mass) + 1.5) / 4.1
  box(width: 1.8cm, height: 6pt, radius: 3pt, fill: luma(235))[
    #place(box(width: fraction * 100%, height: 6pt, radius: 3pt, fill: gradient.linear(ink.lighten(40%), ink)))
  ]
}

#text(size: 16pt, weight: "bold", fill: ink)[The planets at a glance]
#v(-6pt)
#text(size: 8.5pt, style: "italic", fill: luma(110))[Rows, pills and bars are generated from one array with a loop.]

#table(
  columns: (auto, auto, 1fr, auto, auto, auto),
  align: (left, left, left, right, right, right),
  inset: (x: 6pt, y: 5pt),
  stroke: (x, y) => if y == 0 { none } else { (bottom: 0.4pt + luma(225)) },
  fill: (x, y) => if y == 0 { ink } else if calc.even(y) { rgb("#f3f6fb") },
  table.header(
    ..([Planet], [Type], [Mass (Earth = 1)], [AU], [Moons], [Year (d)])
      .map(h => text(fill: white, weight: "bold", size: 8.5pt, h))
  ),
  ..planets.map(((name, kind, au, mass, moons, year)) => (
    strong(name), pill(kind), [#bar(mass) #h(4pt) #text(size: 8pt)[#mass]],
    [#au], if moons == 0 { text(fill: luma(150))[--] } else { [#moons] }, [#year],
  )).flatten(),
  table.footer(
    table.cell(colspan: 6, align: right, inset: (top: 7pt),
      text(size: 8pt, fill: luma(110))[Total moons: #planets.map(p => p.at(4)).sum() · Outer planets hold #calc.round(planets.slice(4).map(p => p.at(3)).sum() / planets.map(p => p.at(3)).sum() * 100, digits: 1) % of the mass]
    ),
  ),
)
