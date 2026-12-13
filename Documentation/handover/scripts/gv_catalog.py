import json, os
root = "/home/user/swift-graphviz/Examples/Catalog"
T = []
def t(id, title, symbol, summary, layout, ex):
    T.append(dict(id=id, title=title, symbol=symbol, summary=summary,
        examples=[dict(file=f"{id}/{f}", tier=f.split('-')[0], title=ti, summary=su, features=fe, darkSafe=False, layout=layout) for f, ti, su, fe in ex]))

t("dot", "Hierarchical (dot)", "rectangle.connected.to.line.below",
  "Directed graphs drawn in layers, with edges flowing one way.", "dot", [
  ("simple-brew-tea.dot", "Brewing tea", "Five steps and one side question, with Graphviz's default styling.", ["digraph", "edge chain", "dashed edge", "edge label"]),
  ("advanced-pull-request-review.dot", "Pull request review", "A review loop with decisions, back edges and same-rank pairs.", ["node and edge defaults", "diamond decisions", "back edges", "rank=same", "graph label"]),
  ("showcase-seed-to-cup.dot", "From seed to cup", "A coffee supply chain left to right with gradient-filled stages in four palette colors.", ["rankdir=LR", "gradient fills", "HTML-like title", "constraint=false", "palette colors"]),
])
t("clusters", "Clusters and subgraphs", "rectangle.dashed",
  "Group nodes into labelled boxes, nested as deep as you need.", "dot", [
  ("simple-web-app.dot", "Browser and server", "Two clusters and one labelled edge between them.", ["subgraph cluster", "cluster label", "edge between clusters"]),
  ("advanced-delivery-pipeline.dot", "Delivery pipeline", "Build, verify and ship stages as filled clusters, with an edge from cluster to cluster.", ["filled clusters", "compound=true", "lhead and ltail", "per-cluster node defaults"]),
  ("showcase-airport-journey.dot", "Through the airport", "Landside, security and airside zones with a nested cluster and gradient backgrounds.", ["nested clusters", "gradient cluster fills", "labeljust", "newrank=true", "edges to and from clusters"]),
])
t("node-shapes", "Node shapes and styles", "square.on.circle",
  "The built-in shapes and fill styles, from box and cylinder to wedged and striped.", "dot", [
  ("simple-basic-shapes.dot", "Five basic shapes", "A form flow that uses circle, box, diamond, cylinder and double circle.", ["shape", "circle", "diamond", "cylinder", "doublecircle"]),
  ("advanced-shape-sampler.dot", "Shape sampler", "Twenty-four shapes and styles in a grid held by rank=same rows.", ["polygon shapes", "special shapes", "style=striped", "style=wedged", "invisible edges"]),
  ("showcase-greenhouse-controller.dot", "Greenhouse controller", "Sensors, controller and actuators, each kind of part with its own shape and color.", ["semantic shapes", "component and note", "star and rarrow", "fixedsize", "palette colors"]),
])
t("edge-styles", "Edge styles and arrowheads", "arrow.up.right",
  "Line styles, arrowheads, directions and multi-colored edges.", "dot", [
  ("simple-line-styles.dot", "Line styles", "Solid, dashed, bold and dotted edges between four people.", ["style=dashed", "style=bold", "style=dotted", "arrowhead=empty"]),
  ("advanced-arrowhead-sampler.dot", "Arrowhead sampler", "Eighteen edges showing arrowheads, modifiers, dir and parallel colors.", ["arrowhead", "arrowtail", "dir=both and back", "arrow modifiers", "color lists"]),
  ("showcase-archipelago-routes.dot", "Archipelago routes", "Island routes where line style, width, color and arrowheads each carry meaning, with a legend.", ["penwidth", "parallel colors", "headlabel and taillabel", "HTML-like legend", "palette colors"]),
])
t("html-labels", "HTML-like labels", "chevron.left.forwardslash.chevron.right",
  "Tables, fonts and colors inside nodes with Graphviz's HTML-like labels.", "dot", [
  ("simple-recipe-card.dot", "Recipe card", "A table with a bold header and an italic plain label.", ["TABLE", "B and I", "shape=plaintext"]),
  ("advanced-ticketing-schema.dot", "Ticketing schema", "Four database tables joined by crow's-foot edges between cell ports.", ["table cells", "PORT", "BGCOLOR", "crow and tee arrows", "dir=both"]),
  ("showcase-mission-telemetry.dot", "Rover telemetry", "Rounded dashboard cards with gradient headers, status swatches and ports.", ["STYLE=rounded", "gradient BGCOLOR", "ROWSPAN and COLSPAN", "FONT sizes and colors", "palette colors"]),
])
t("record-shapes", "Record shapes", "tablecells",
  "Fields in rows and columns, with ports for edges, using record and Mrecord.", "dot", [
  ("simple-book-record.dot", "Book and author", "Two records joined from a named field.", ["shape=record", "vertical fields", "port"]),
  ("advanced-hash-table.dot", "Hash table", "Buckets and chained entries with edges from field centres.", ["nested fields", "ports with compass c", "tailclip=false", "shape=note"]),
  ("showcase-playlist-linked-list.dot", "Playlist linked list", "A doubly linked list of tracks in rounded Mrecords, with next, prev and cursor pointers.", ["shape=Mrecord", "dir=back", "headclip and tailclip", "compass ports", "palette colors"]),
])
t("ranks", "Ranks and ordering", "list.number",
  "Control which nodes share a level with rank=same and newrank.", "dot", [
  ("simple-same-rank.dot", "Garden growth", "Seeds and water held on the same level.", ["rank=same", "subgraph"]),
  ("advanced-release-timeline.dot", "Release timeline", "Releases pinned to a year axis with rank=same groups.", ["time axis", "rank=same groups", "newrank=true", "plaintext labels"]),
  ("showcase-cup-bracket.dot", "Cup bracket", "A knockout bracket, one round per rank, with winners in team colors and a gradient champion.", ["rankdir=LR", "rank=same columns", "ordering=out", "invisible header chain", "gradient fill"]),
])
t("ports-splines", "Ports and splines", "point.topleft.down.to.point.bottomright.curvepath",
  "Where edges attach and how they are routed: compass ports, cell ports and spline modes.", "dot", [
  ("simple-ortho-network.dot", "Home network", "A router and four devices with right-angled edges.", ["splines=ortho", "shape=box"]),
  ("advanced-mixing-desk.dot", "Mixing desk", "Signal flow between record fields with compass points and polyline routing.", ["splines=polyline", "record ports", "compass points", "edge labels"]),
  ("showcase-synth-patch.dot", "Synth patch", "Colored cables between named ports on HTML-like synthesizer modules.", ["HTML ports", "port:compass", "splines=true", "radial gradient", "palette colors"]),
])
t("neato", "Spring model (neato)", "point.3.filled.connected.trianglepath.dotted",
  "Undirected graphs laid out by a spring model; edge lengths and pinned positions shape it.", "neato", [
  ("simple-book-club.dot", "Book club", "Six friends and who talks to whom.", ["layout=neato", "undirected graph"]),
  ("advanced-island-ferries.dot", "Island ferries", "Ferry crossings where each edge's len follows the sailing time.", ["len", "splines=true", "edge labels", "styled hub"]),
  ("showcase-tram-map.dot", "Tram map", "A schematic tram map with four colored lines, interchanges and pinned stops.", ["pos with !", "xlabel", "colored lines", "penwidth", "palette colors"]),
])
t("fdp", "Force-directed (fdp)", "circle.hexagongrid",
  "Force-directed layouts that keep clusters together and can join whole clusters.", "fdp", [
  ("simple-kitchen-stations.dot", "Kitchen stations", "A pass, a hot line cluster and three stations.", ["layout=fdp", "cluster"]),
  ("advanced-team-communities.dot", "Team communities", "Three teams as filled clusters with dashed links between them.", ["K", "filled clusters", "fixedsize circles", "dashed cross links"]),
  ("showcase-food-coop.dot", "Food co-op", "Four gradient clusters and a shared compost heap, with edges that join whole clusters.", ["edges to clusters", "gradient clusters", "HTML-like labels", "K", "palette colors"]),
])
t("sfdp", "Large graphs (sfdp)", "circle.grid.3x3",
  "Multiscale force-directed layouts for graphs with hundreds of nodes.", "sfdp", [
  ("simple-star-cluster.dot", "Star chart", "Nine stars joined in two small loops.", ["layout=sfdp", "undirected graph"]),
  ("advanced-recipe-wiki.dot", "Recipe wiki", "Fourteen dishes linked to their ingredients and techniques.", ["overlap=prism", "K", "shapes by category", "edge groups"]),
  ("showcase-pollinator-network.dot", "Pollinator network", "A 155-node network across five habitats, node size by number of partners.", ["repulsiveforce", "outputorder=edgesfirst", "sized nodes", "community colors", "palette colors"]),
])
t("twopi", "Radial (twopi)", "target",
  "Rings around a root node, one ring per step away from it.", "twopi", [
  ("simple-home-wifi.dot", "Home Wi-Fi", "A router with six devices around it.", ["layout=twopi", "root"]),
  ("advanced-music-genres.dot", "Music genres", "A radial family tree of music genres in three tiers.", ["root", "ranksep", "overlap=false", "tiered colors"]),
  ("showcase-coffee-tasting-wheel.dot", "Coffee tasting wheel", "Six flavour families, their groups and single notes on three rings.", ["ranksep list", "style=radial", "plaintext leaves", "per-family colors", "palette colors"]),
])
t("circo", "Circular (circo)", "circle.dashed",
  "Each cycle drawn as a circle, with its branches around it.", "circo", [
  ("simple-water-cycle.dot", "Water cycle", "Four stages of the water cycle on one circle.", ["layout=circo", "directed cycle"]),
  ("advanced-hash-ring.dot", "Hash ring", "A consistent-hashing ring with virtual nodes and keys.", ["mindist", "ring of nodes", "attached leaves", "fixedsize circles"]),
  ("showcase-board-game-turn.dot", "Board game turn", "The phases of a turn on one circle, each with its own loop of steps.", ["biconnected blocks", "mindist", "dashed loops", "palette colors"]),
])
t("osage", "Packed clusters (osage)", "square.grid.2x2",
  "Clusters packed into rectangles, nested inside each other.", "osage", [
  ("simple-pantry-shelves.dot", "Pantry shelves", "Three shelves of jars packed side by side.", ["layout=osage", "clusters"]),
  ("advanced-office-floors.dot", "Office floors", "Floors, teams and desks as nested packed clusters.", ["nested clusters", "pack", "filled clusters"]),
  ("showcase-festival-site.dot", "Festival site", "Festival zones packed three to a row in a chosen order, each area sized to scale.", ["packmode=array_u3", "sortv", "fixedsize areas", "gradient clusters", "palette colors"]),
])
t("patchwork", "Treemaps (patchwork)", "rectangle.split.3x3",
  "Squarified treemaps where each node's area is its size.", "patchwork", [
  ("simple-monthly-budget.dot", "Monthly budget", "Six budget lines as tiles of proportional area.", ["layout=patchwork", "area"]),
  ("advanced-disk-usage.dot", "Disk usage", "Four groups of folders as colored clusters, labelled with their sizes.", ["clusters", "area", "per-cluster colors", "multi-line labels"]),
  ("showcase-photo-editor-codebase.dot", "Photo editor codebase", "A two-level treemap of 421 thousand lines of code with captioned tiles.", ["nested clusters", "HTML-like labels", "area", "palette colors"]),
])

doc = {"schemaVersion": 1, "engine": "graphviz", "tiers": ["simple", "advanced", "showcase"], "types": T}
listed = set()
for ty in T:
    for e in ty["examples"]:
        assert os.path.exists(os.path.join(root, e["file"])), e["file"]
        listed.add(e["file"])
on_disk = {os.path.relpath(os.path.join(d, f), root) for d, _, fs in os.walk(root) for f in fs if f.endswith(".dot")}
assert on_disk == listed, (on_disk ^ listed)
open(os.path.join(root, "catalog.json"), "w", encoding="utf-8").write(json.dumps(doc, indent=2, ensure_ascii=False) + "\n")
with open("/tmp/claude-0/s/705305749224/scratchpad/gv_catalog_args.txt", "w") as f:
    for ty in T:
        for e in ty["examples"]:
            f.write(f'{root}/{e["file"]}@{e["layout"]}\n')
print(len(T), sum(len(t["examples"]) for t in T))
