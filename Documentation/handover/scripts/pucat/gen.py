import json
T = []
def t(id, title, symbol, summary, *ex):
    T.append(dict(id=id, title=title, symbol=symbol, summary=summary, examples=[dict(file=f"{id}/{tier}-{slug}.puml", tier=tier, title=ti, summary=su, features=fe, darkSafe=ds) for tier, slug, ti, su, fe, ds in ex]))
S, A, W = "simple", "advanced", "showcase"
t("sequence", "Sequence diagram", "arrow.left.arrow.right", "Messages exchanged between participants over time.",
  (S, "coffee-order", "Ordering a flat white", "An actor and two participants trading four messages.", ["actor", "messages", "replies", "title"], True),
  (A, "password-reset", "Password reset", "A realistic reset flow with boxes, alternatives, notes and activations.", ["autonumber", "alt and opt", "activation", "box", "notes", "dividers"], True),
  (W, "telescope-night", "Booking a telescope night", "A styled flow with icons, groups, separators and a reference, with light and dark palettes.", ["style block", "@media dark", "OpenIconic icons", "group and ref", "custom autonumber"], True))
t("class", "Class diagram", "square.stack.3d.up", "Classes, their members and how they relate.",
  (S, "library-books", "Lending library", "Three classes with attributes, an aggregation and multiplicities.", ["attributes", "operations", "aggregation", "multiplicity"], True),
  (A, "music-streaming", "Music streaming catalogue", "Packages, an abstract class, an interface, an enum and a generic class.", ["packages", "abstract and interface", "enum", "generics", "composition", "notes"], False),
  (W, "editor-plugins", "Editor plugin system", "Stereotype-coloured layers drawn with orthogonal lines and palette styles.", ["style block", "stereotype styles", "@media dark", "orthogonal lines", "packages"], True))
t("activity", "Activity diagram", "arrow.triangle.branch", "Workflows with steps, decisions and parallel branches.",
  (S, "brew-tea", "Brewing tea", "Five steps and one decision from start to stop.", ["start and stop", "if/else", "actions"], True),
  (A, "bike-repair", "Bicycle repair ticket", "Swimlanes with a fork, a repeat loop, a switch and a note.", ["swimlanes", "fork", "repeat loop", "switch", "notes"], True),
  (W, "release-pipeline", "Release pipeline", "A partitioned pipeline with parallel checks, an early exit and styled actions.", ["partitions", "fork", "style block", "stereotype styles", "OpenIconic icons", "@media dark"], True))
t("usecase", "Use case diagram", "person.2.circle", "Actors and the goals a system offers them.",
  (S, "library-kiosk", "Library kiosk", "One actor and three use cases inside a system boundary.", ["actor", "use cases", "system boundary"], True),
  (A, "community-garden", "Community garden app", "Actor generalisation, include and extend, and a system actor.", ["generalisation", "include", "extend", "stereotypes", "notes"], True),
  (W, "space-museum", "Space museum visits", "Awesome-style actors and use cases coloured by stereotype.", ["actorStyle awesome", "stereotype styles", "OpenIconic icons", "@media dark"], True))
t("component", "Component diagram", "puzzlepiece.extension", "Software components, interfaces and their dependencies.",
  (S, "weather-station", "Backyard weather station", "Three components and a database with labelled links.", ["components", "database", "labelled links"], True),
  (A, "recipe-platform", "Recipe platform", "Packages, provided and required interfaces, and the bundled bluegray theme.", ["!theme bluegray", "packages", "interfaces", "storage", "notes"], True),
  (W, "home-hub", "Home automation hub", "Frames and packages of components coloured by role.", ["style block", "stereotype styles", "frames", "OpenIconic icons", "@media dark"], True))
t("state", "State diagram", "circle.dashed.inset.filled", "States of a system and the events that move between them.",
  (S, "traffic-light", "Pedestrian crossing light", "Three states in a cycle and a self-transition.", ["initial state", "transitions", "self-transition"], True),
  (A, "washing-machine", "Washing machine controller", "Composite states, history, concurrent regions and a note.", ["composite states", "history", "concurrent regions", "guards", "notes"], True),
  (W, "rover-mission", "Lunar rover modes", "Nested, concurrent and stereotype-coloured states with icons.", ["style block", "stereotype styles", "nested states", "concurrent regions", "@media dark"], True))
t("deployment", "Deployment diagram", "server.rack", "Where software runs: nodes, artifacts and networks.",
  (S, "photo-blog", "Photo blog hosting", "A node with an artifact, a database and a cloud.", ["node", "artifact", "database", "cloud"], True),
  (A, "ticket-shop", "Concert ticket shop", "Nested nodes, containers, a queue and replication.", ["nested nodes", "stereotypes", "queue", "dashed links", "notes"], True),
  (W, "observatory-network", "Radio observatory data path", "Sites, compute and storage coloured by role, with explicit link directions.", ["style block", "stereotype styles", "link directions", "OpenIconic icons", "@media dark"], True))
t("object", "Object diagram", "cube.transparent", "A snapshot of objects and their field values.",
  (S, "pizza-order", "One pizza order", "Three objects with fields and links.", ["objects", "fields", "links"], True),
  (A, "tournament-snapshot", "Chess tournament snapshot", "Objects, a map, compositions, link labels and a note.", ["map", "composition", "link labels", "notes"], True),
  (W, "kitchen-inventory", "Saturday dinner service", "Dishes and stock maps coloured by stereotype.", ["style block", "stereotype styles", "maps", "dependencies", "@media dark"], True))
t("er", "Entity relationship (IE)", "tablecells", "Database tables and relationships in crow's foot notation.",
  (S, "blog", "Blog database", "Two entities and a one-to-many relationship.", ["entities", "mandatory fields", "one-to-many"], True),
  (A, "bike-share", "Bike-share schema", "Five tables with keys and optional and mandatory cardinalities.", ["primary and foreign keys", "cardinalities", "zero or one", "labels"], True),
  (W, "seed-library", "Seed library", "Entities coloured by domain, with icons and a join table.", ["style block", "stereotype styles", "OpenIconic icons", "@media dark"], True))
t("mindmap", "Mind map", "brain.head.profile", "Ideas branching out from a central topic.",
  (S, "weekend-trip", "Weekend trip", "A root with three branches and leaves.", ["root", "branches", "leaves"], True),
  (A, "podcast-launch", "Podcast launch", "Branches on both sides, a boxless node, a styled node, a caption and a legend.", ["left side", "boxless node", "stereotype style", "legend", "caption"], True),
  (W, "language-learning", "Learning Portuguese", "Four colour-coded branches around a bold root.", ["style block", "depth selector", "stereotype styles", "OpenIconic icons", "@media dark"], True))
t("gantt", "Gantt chart", "calendar.day.timeline.left", "Tasks and milestones laid out on a calendar.",
  (S, "garden-shed", "Building a garden shed", "Three tasks that follow each other.", ["tasks", "durations", "dependencies"], True),
  (A, "app-release", "App release plan", "Separators, closed days, progress, milestones, today and a note.", ["separators", "closed days", "completion", "milestones", "today", "notes"], False),
  (W, "film-festival", "Short film festival", "A weekly-scale plan with styled tasks, separators and milestones.", ["style block", "printscale weekly", "milestones", "@media dark"], True))
t("timing", "Timing diagram", "waveform.path", "How signals and states change over time.",
  (S, "doorbell", "Smart doorbell", "A robust and a concise signal over twelve ticks.", ["robust", "concise", "time points"], True),
  (A, "greenhouse-controller", "Greenhouse controller", "A clock, a binary signal, ordered states, a message, a constraint and a highlight.", ["clock", "binary", "state order", "messages", "constraints", "highlight"], True),
  (W, "subway-signals", "Platform at rush hour", "Styled signals with icons, a dwell constraint and a highlighted interval.", ["style block", "scale", "constraint", "highlight", "@media dark"], True))
t("wbs", "Work breakdown structure", "list.bullet.indent", "A project broken down into deliverables and tasks.",
  (S, "bake-sale", "School bake sale", "Three work packages with tasks.", ["levels", "work packages"], True),
  (A, "museum-exhibit", "Travelling exhibit", "Numbered packages, a left-side branch and a boxless node.", ["numbering", "left side", "boxless node", "title"], True),
  (W, "community-radio", "Community radio launch", "Colour-coded work packages under a bold root.", ["style block", "depth selector", "stereotype styles", "OpenIconic icons", "@media dark"], True))
t("json", "JSON data", "curlybraces", "A JSON document drawn as nested tables.",
  (S, "book", "Book record", "A flat object with an array.", ["object", "array", "boolean"], True),
  (A, "weather-api", "Weather API response", "Nested objects and arrays, null and highlighted paths.", ["nested objects", "arrays", "null", "#highlight", "style block"], True),
  (W, "game-save", "Game save file", "A styled save file with highlighted fields.", ["style block", "#highlight", "@media dark", "separator style"], True))
t("yaml", "YAML data", "doc.plaintext", "A YAML document drawn as nested tables.",
  (S, "recipe", "Pancake recipe", "Keys, numbers and a list.", ["mappings", "lists", "scalars"], True),
  (A, "ci-config", "CI configuration", "A pipeline config with nested mappings, flow lists and a highlight.", ["nested mappings", "flow lists", "#highlight", "style block"], True),
  (W, "trail-guide", "Hiking trail guide", "A teal-styled trail description with highlighted warnings.", ["style block", "#highlight", "@media dark", "lists of mappings"], True))
t("salt", "Wireframe (Salt)", "macwindow", "Sketches of user interfaces built from text.",
  (S, "login", "Sign-in form", "Text fields, a checkbox and two buttons.", ["text fields", "checkbox", "buttons"], True),
  (A, "trip-planner", "Trip planner window", "Menu, tabs, a droplist, radio buttons, a table and separators.", ["menu bar", "tabs", "droplist", "radio buttons", "table", "separators"], True),
  (W, "music-player", "Music player", "A tree, a track table, icons, rich text and a control bar.", ["tree", "table", "OpenIconic icons", "creole text", "colour"], True))
t("nwdiag", "Network diagram", "network", "Networks, their addresses and the hosts on them.",
  (S, "home-network", "Home network", "One network with three hosts and addresses.", ["network", "addresses", "hosts"], True),
  (A, "school-lab", "School computer lab", "Several networks joined by a switch, a cloud, shapes and a group.", ["multiple networks", "shapes", "descriptions", "group", "title"], True),
  (W, "bakery-chain", "Bakery chain network", "A styled multi-site network with icons and a group.", ["style block", "OpenIconic icons", "group", "@media dark"], True))
t("archimate", "ArchiMate", "building.columns", "Enterprise architecture across business, application and technology layers.",
  (S, "bike-rental", "Bike rental layers", "One element per layer with serving relations.", ["layer colours", "archimate stereotypes", "relations"], True),
  (A, "library-services", "City library services", "Motivation, business, application and technology groups.", ["layer colours", "grouping", "realisation", "motivation elements"], True),
  (W, "solar-cooperative", "Solar co-operative", "A four-layer view with palette fills and styled groups.", ["style block", "custom fills", "OpenIconic icons", "@media dark"], True))
t("chart", "Chart", "chart.bar.xaxis", "Bar, line and stacked charts drawn by PlantUML.",
  (S, "library-visits", "Library visits", "One bar series over six months.", ["bar", "categories", "axis range"], True),
  (A, "cafe-weather", "Ice-cream café sales", "Bars and a line on a secondary axis, with axis titles and a legend.", ["bar and line", "secondary axis", "axis titles", "legend"], True),
  (W, "solar-garden", "Solar garden energy", "Three stacked series, a demand line, a grid and an annotation.", ["stacked bars", "line", "grid", "annotation", "legend", "palette colours"], True))
t("chen", "Entity relationship (Chen)", "diamond", "Entities, relationships and attributes in Chen notation.",
  (S, "music-school", "Music school", "Two entities, a many-to-many relationship and attributes.", ["entities", "relationship", "key attribute", "cardinality"], True),
  (A, "airline", "Airline bookings", "Composite, multi-valued and derived attributes, a weak entity and total participation.", ["composite attribute", "multi-valued", "derived", "weak entity", "total participation"], True),
  (W, "zoo-keepers", "Hillside zoo", "Min-max cardinalities, a specialisation and styled shapes.", ["style block", "(min,max) cardinality", "specialisation", "@media dark"], True))
t("ebnf", "EBNF grammar", "textformat.alt", "Grammar rules drawn as railroad diagrams.",
  (S, "greeting", "Greeting", "One rule with a choice and an optional part.", ["choice", "optional", "sequence"], True),
  (A, "recipe-format", "Recipe file format", "Several rules with repetition, special sequences and a comment.", ["repetition", "one or more", "special sequence", "comments", "title"], True),
  (W, "dice-notation", "Dice notation", "A styled grammar for tabletop dice rolls.", ["style block", "@media dark", "nested choices", "comments"], True))
t("regex", "Regular expression", "text.magnifyingglass", "A regular expression drawn as a railroad diagram.",
  (S, "hex-colour", "Hex colour", "A literal, a character class and a fixed repeat.", ["character class", "quantifier"], True),
  (A, "flight-code", "Flight booking reference", "Anchors, named groups, an optional group and ranges.", ["anchors", "named groups", "optional group", "quantifier ranges"], False),
  (W, "time-range", "Opening hours", "Alternations, nested groups and escapes for opening hours.", ["alternation", "non-capturing groups", "escapes", "title"], True))
t("packetdiag", "Packet diagram", "rectangle.split.3x1", "The bit layout of a message or file header.",
  (S, "sensor-frame", "Sensor frame", "Three fields on a 16-bit grid.", ["bit ranges", "column width"], True),
  (A, "drone-telemetry", "Drone telemetry packet", "A 160-bit packet on a 32-bit grid.", ["32-bit columns", "node height", "multi-row fields", "title"], True),
  (W, "midi-message", "Synth note-on message", "Single-bit flags and fields with palette colours.", ["single bits", "style block", "@media dark", "node height"], True))
t("creole", "Creole text", "text.alignleft", "Rich text with headings, lists and tables.",
  (S, "shopping-note", "Market list", "A heading and a bulleted list.", ["heading", "bullets", "bold"], True),
  (A, "release-notes", "Release notes", "Headings, bullets, numbered lists, inline styles and a table.", ["headings", "numbered list", "inline styles", "table"], True),
  (W, "trail-card", "Trail card", "A coloured title, a stats table, icons and emoji.", ["colour", "OpenIconic icons", "emoji", "table", "sizes"], True))
doc = {"schemaVersion": 1, "engine": "plantuml", "tiers": ["simple", "advanced", "showcase"], "types": T}
open("/home/user/swift-plantuml/Examples/Catalog/catalog.json", "w", encoding="utf-8").write(json.dumps(doc, indent=2, ensure_ascii=False) + "\n")
import os
files = {e["file"] for x in T for e in x["examples"]}
disk = {os.path.relpath(os.path.join(r, f), "/home/user/swift-plantuml/Examples/Catalog") for r, _, fs in os.walk("/home/user/swift-plantuml/Examples/Catalog") for f in fs if f.endswith(".puml")}
print(len(files), files ^ disk)
