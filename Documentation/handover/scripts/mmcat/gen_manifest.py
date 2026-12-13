# Generates Examples/Catalog/catalog.json from the metadata below and the files on disk.
import json, os, re, sys
ROOT = '/home/user/Swift-Mermaid/Examples/Catalog'
T = [
 ('flowchart','Flowchart','point.3.connected.trianglepath.dotted','Steps and decisions connected by arrows.',[
  ('simple-morning-coffee','Morning coffee','Five steps and one decision, in the default theme.',['decision','edge labels','loop back']),
  ('advanced-bakery-orders','Bakery orders','An online order flowing through the kitchen and the counter.',['subgraphs','subgraph direction','node shapes','dotted and thick links','multi-target links']),
  ('showcase-library-release','Releasing a library','Four stages of an open-source release on a soft indigo, teal, amber and coral palette.',['base theme with themeVariables','classDef','expanded node shapes (@{ shape })','markdown labels','subgraph styles','links between subgraphs'])]),
 ('sequence','Sequence diagram','arrow.left.arrow.right','Messages exchanged between participants over time.',[
  ('simple-cafe-order','Café order','A guest and a barista exchange four messages.',['participants','solid and dashed messages']),
  ('advanced-bike-share-unlock','Unlocking a shared bike','An app, two cloud services and a dock coordinate a rental.',['autonumber','actor and boxes','alt/else','loop and opt','activation','notes']),
  ('showcase-greenhouse-watering','Greenhouse watering','Sensors, a hub and a gardener, highlighted with soft background bands.',['base theme with themeVariables','rect highlights','critical/option','par/and','async messages','sequence config'])]),
 ('class','Class diagram','square.stack.3d.up','Types, their members and how they relate.',[
  ('simple-library-loans','Library loans','Three classes with attributes, a method and two associations.',['attributes and methods','multiplicity','association labels']),
  ('advanced-recipe-app','Recipe app model','Recipes, steps and ingredients with inheritance and an interface.',['namespace','generics','abstract and interface annotations','enumeration','composition and aggregation','note']),
  ('showcase-story-studio','Story studio','Seven classes in the neutral theme with palette-coloured groups.',['neutral theme','classDef with :::','hideEmptyMembersBox','composition','direction LR'])]),
 ('state','State diagram','arrow.triangle.2.circlepath','States of a thing and the events that move it between them.',[
  ('simple-kettle','Electric kettle','Three states and their transitions.',['start state','transition labels']),
  ('advanced-parcel-delivery','Parcel delivery','A parcel moving through hubs, lockers and delivery.',['composite states','choice','concurrent regions','notes','end states']),
  ('showcase-sourdough','Baking sourdough','A loaf from starter to slice, drawn in the forest theme.',['forest theme','composite state with direction','fork and join','classDef','transition labels'])]),
 ('er','Entity relationship','tablecells','Entities, their attributes and the relationships between them.',[
  ('simple-online-shop','Online shop','Four entities with one-to-many relationships.',['cardinality','relationship labels']),
  ('advanced-community-garden','Community garden','Plots, members, crops and harvests with keys and comments.',['attributes','PK, FK and UK keys','attribute comments','identifying and non-identifying relationships','direction LR']),
  ('showcase-music-festival','Music festival','Stages, artists, tickets and visitors, each entity in its own palette colour.',['base theme with themeVariables','style per entity','many-to-many','attribute comments'])]),
 ('gantt','Gantt chart','chart.bar.doc.horizontal','Tasks laid out on a calendar.',[
  ('simple-weekend-trip','Weekend trip','Four tasks with a dependency, in the default theme.',['dateFormat','after dependencies']),
  ('advanced-open-source-release','Open-source release','Planning, building and releasing version 2.0 on working days.',['sections','milestones','crit, done and active','excludes weekends','axisFormat','multiple dependencies']),
  ('showcase-bakery-opening','Opening a bakery','Four tracks towards an opening day on the shared palette.',['base theme with themeVariables','section colours','gantt config','tickInterval','milestone'])]),
 ('pie','Pie chart','chart.pie','Parts of a whole as slices.',[
  ('simple-trail-mix','Trail mix','Four slices with a title.',['title','slices']),
  ('advanced-household-water','Household water use','Seven slices with values shown in the legend.',['showData','textPosition']),
  ('showcase-joyful-week','A joyful week','Six palette slices with white separators and large labels.',['base theme with themeVariables','pie colours','stroke and opacity','showData'])]),
 ('mindmap','Mindmap','brain','Ideas branching out from a central topic.',[
  ('simple-picnic','Picnic','A root with three branches.',['indentation','root shape']),
  ('advanced-learning-to-sail','Learning to sail','Five branches, each with a different node shape.',['square, rounded, hexagon shapes','bang and cloud shapes','nested levels']),
  ('showcase-creative-life','A creative life','Five colour-coded branches around a bold centre.',['base theme with themeVariables','branch colour scale','markdown label'])]),
 ('journey','User journey','figure.walk','How people feel at each step of an experience.',[
  ('simple-first-library-visit','First library visit','Two sections with scores and actors.',['sections','scores','actors']),
  ('advanced-moving-house','Moving house','Four stages of a move with several people involved.',['multiple actors','sections','scores from 1 to 5']),
  ('showcase-first-marathon','First marathon','The ups and downs of training, in the forest theme.',['forest theme','journey config','multiple actors'])]),
 ('timeline','Timeline','calendar.day.timeline.left','Events in order along a line.',[
  ('simple-tea-history','Day at the tea house','Four periods with one or two events each.',['periods','multiple events']),
  ('advanced-observatory','Town observatory','Twenty-six years of a club observatory in three sections.',['sections','multi-line events','title']),
  ('showcase-year-of-making','A year of making','Four seasons of making a picture book in palette colours.',['base theme with themeVariables','colour scale','sections'])]),
 ('gitgraph','Git graph','arrow.triangle.merge','Commits, branches and merges of a repository.',[
  ('simple-first-feature','First feature','One branch and one merge.',['commit ids','branch','merge']),
  ('advanced-release-train','Release train','Feature, release and hotfix branches with tags.',['tags','commit types','hotfix','merging main back']),
  ('showcase-story-in-branches','A story in branches','A story written on four branches, top to bottom in the dark theme.',['dark theme with themeVariables','TB orientation','custom main branch name','branch colours','tags'])]),
 ('quadrant','Quadrant chart','square.grid.2x2','Items placed on two axes and four quadrants.',[
  ('simple-weekend-chores','Weekend chores','Four chores on two axes.',['axes','points']),
  ('advanced-feature-triage','Feature triage','Eight features sorted by effort and value.',['quadrant labels','axis labels','title']),
  ('showcase-coffee-beans','Coffee beans','Coffees placed by taste, with coloured and sized points.',['base theme with themeVariables','point radius and colour','quadrant fills','chart config'])]),
 ('xychart','XY chart','chart.xyaxis.line','Bars and lines on x and y axes.',[
  ('simple-cups-of-tea','Cups of tea','One bar series over five days.',['bar series','y-axis range']),
  ('advanced-cafe-sales','Café sales','Monthly sales as bars with a target line.',['bar and line','axis titles','categorical x-axis']),
  ('showcase-solar-garden','Solar garden','A year of solar energy with two lines on palette colours.',['base theme with xyChart variables','plotColorPalette','several series','chart size'])]),
 ('c4','C4 diagram','square.3.layers.3d','Software architecture at context, container and deployment level.',[
  ('simple-bike-shop-context','Bike repair booking','A system context with a person and two systems.',['C4Context','Person and System','relationships']),
  ('advanced-library-containers','Library containers','Containers of a library platform inside a system boundary.',['C4Container','System_Boundary','ContainerDb and ContainerQueue','technology labels','layout config']),
  ('showcase-ferry-deployment','Ferry deployment','Where the parts of a ferry ticket system run, with palette element styles.',['C4Deployment','nested Deployment_Node','UpdateElementStyle','UpdateRelStyle'])]),
 ('requirement','Requirement diagram','checkmark.seal','Requirements and the elements that satisfy or verify them.',[
  ('simple-kettle-safety','Kettle safety','One requirement satisfied by one element.',['requirement','element','satisfies']),
  ('advanced-reading-app','Reading app','Four kinds of requirements traced to code and tests.',['requirement types','contains, traces, verifies','docref','direction LR']),
  ('showcase-rover-safety','Garden rover safety','Safety requirements of a garden robot with palette classes.',['base theme with themeVariables','classDef','risk and verification','contains'])]),
 ('sankey','Sankey diagram','water.waves','Flows whose width shows their size.',[
  ('simple-pocket-money','Pocket money','One source split into three flows.',['source, target, value rows','sankey-beta header']),
  ('advanced-city-energy','City energy','Energy from four sources to its uses, in two stages.',['multi-stage flows','comments']),
  ('showcase-creative-energy','Creative energy','Hours flowing from inspiration to finished work, with gradient links.',['gradient links','value suffix','node alignment','sankey config'])]),
 ('block','Block diagram','square.grid.3x3','Blocks placed in columns, nested and connected.',[
  ('simple-home-network','Home network','Five devices in a three-column grid.',['columns','space','arrow']),
  ('advanced-weather-station','Weather station','Sensors, power and outputs of a garden weather station.',['nested block','block widths','block shapes','space rows']),
  ('showcase-thoughtful-system','A thoughtful system','People, app and storage layers in palette colours.',['base theme with themeVariables','classDef','block styles','links between groups'])]),
 ('architecture','Architecture diagram','server.rack','Services and groups connected at their sides.',[
  ('simple-blog','Blog','A browser, a server and a database.',['services','icons','edge sides']),
  ('advanced-photo-sharing','Photo sharing','Edge, service and storage groups with a junction.',['nested groups','junction','undirected and directed edges']),
  ('showcase-place-for-stories','A place for stories','A story platform with large icons and indigo groups.',['base theme with themeVariables','architecture config','nested groups'])]),
 ('kanban','Kanban board','rectangle.split.3x1','Tasks in columns by status.',[
  ('simple-garden-tasks','Garden tasks','Three columns of garden work.',['columns','cards']),
  ('advanced-podcast-season','Podcast season','Episodes moving through production with owners and priorities.',['assigned','ticket','priority']),
  ('showcase-gentle-plan','A gentle plan','Four palette-coloured columns for a small creative project.',['base theme with themeVariables','column colour scale','card metadata'])]),
 ('packet','Packet diagram','rectangle.split.3x3','The bit layout of a binary message.',[
  ('simple-sensor-reading','Sensor reading','Three fields in 32 bits.',['bit ranges','title']),
  ('advanced-game-message','Game message','A 128-bit multiplayer message with ten fields.',['bit ranges','multi-row fields']),
  ('showcase-friendly-message','A friendly message','Sixteen bits per row with palette blocks styled through theme CSS.',['themeCSS','relative bit counts (+n)','bitsPerRow','packet config'])]),
 ('radar','Radar chart','hexagon','Several values compared on axes around a centre.',[
  ('simple-pizza-review','Pizza review','One curve on four axes.',['axes','curve','max']),
  ('advanced-hiking-boots','Hiking boots','Three boots compared on six qualities.',['several curves','polygon graticule','ticks','legend','margins']),
  ('showcase-balanced-practice','A balanced practice','Two smooth palette curves on a circular grid.',['base theme with radar variables','curve tension','circle graticule','chart size and margins'])]),
 ('treemap','Treemap','square.grid.3x1.below.line.grid.1x2','Nested rectangles sized by value.',[
  ('simple-pantry','Pantry','Four items in one group.',['group','values']),
  ('advanced-club-budget','Club budget','A cycling club budget in three groups.',['nested groups','values']),
  ('showcase-creative-week','A creative week','Four colour-coded groups with formatted values.',['base theme with themeVariables','colour scale','valueFormat','padding'])]),
 ('venn','Venn diagram','circle.lefthalf.filled','Sets and the regions where they overlap.',[
  ('simple-pets','Pets','Two sets and their overlap.',['sets','union','style']),
  ('advanced-language-skills','Language skills','Three sets sized by count, with labelled overlaps.',['set labels','set sizes','three-way union','style per set']),
  ('showcase-sweet-spot','A creative sweet spot','Three palette sets with labelled overlaps and inner text.',['base theme with themeVariables','text in sets','style per set'])]),
 ('swimlane','Swimlane diagram','rectangle.split.1x2','A flowchart whose steps sit in lanes for each role.',[
  ('simple-lost-and-found','Lost and found','Three steps in two lanes.',['lanes','links between lanes']),
  ('advanced-repair-cafe','Repair café','A repair moving between visitor, host and fixer.',['decisions','edge labels','loops','TB lanes']),
  ('showcase-story-studio','Story studio','Four roles making a picture book, coloured by lane.',['base theme with themeVariables','classDef','TB lanes','node shapes'])]),
 ('usecase','Use case diagram','person.2','What people can do with a system.',[
  ('simple-vending-machine','Vending machine','One actor and two use cases.',['actor','system boundary']),
  ('advanced-tool-library','Tool library','Members, volunteers and a payment service around a tool library.',['several actors','external actor','extend relationship','direction LR']),
  ('showcase-reader-meets-story','A reader meets a story','Readers and editors in an indigo-themed story studio.',['base theme with themeVariables','include relationship','direction LR'])]),
 ('ishikawa','Ishikawa diagram','fish','Causes of a problem grouped on a fishbone.',[
  ('simple-burnt-toast','Burnt toast','Three causes of one problem.',['effect','categories','causes']),
  ('advanced-late-trains','Late trains','Five categories of causes, some nested.',['five categories','nested causes']),
  ('showcase-calmer-day','A calmer creative day','Four groups of conditions in indigo.',['base theme with themeVariables','nested causes','font size'])]),
 ('treeview','Tree view','list.bullet.indent','A folder and file hierarchy.',[
  ('simple-recipe-folder','Recipe folder','Two folders with three files.',['folders','files','indentation']),
  ('advanced-swift-package','Swift package','The layout of a small Swift package with descriptions.',['nested folders','descriptions (##)']),
  ('showcase-story-library','Story library','A studio folder with quoted names, notes and softened colours.',['base theme with treeView variables','quoted names','descriptions'])]),
 ('eventmodeling','Event modeling','rectangle.stack','Screens, commands, events and views along a timeline.',[
  ('simple-save-story','Saving a story','A screen, a command, an event and a read model.',['time frames','ui, cmd, evt, rmo']),
  ('advanced-table-booking','Table booking','Booking and seating guests with namespaced lanes.',['namespaces as lanes','source frames (->>)','read model fed by two events']),
  ('showcase-library-loans','Library loans','Holds, loans and reminders across members, librarians and an automation.',['processor (pcr)','several streams','multiple sources'])]),
 ('railroad','Railroad diagram','point.topleft.down.to.point.bottomright.curvepath','A grammar drawn as tracks to follow.',[
  ('simple-greeting','Greeting','One rule with a choice and an optional word.',['railroad-beta','sequence, choice, optional']),
  ('advanced-recipe-quantity','Recipe quantity','An EBNF grammar for quantities such as "2 cups of flour".',['railroad-ebnf-beta','repetition','optional','alternatives']),
  ('showcase-train-ticket-code','Train ticket code','An ABNF grammar for ticket codes, in indigo.',['railroad-abnf-beta','base theme with themeVariables','repetition counts','value ranges'])]),
 ('wardley','Wardley map','map','Components placed by visibility and evolution.',[
  ('simple-tea-stall','Tea stall','An anchor and three components.',['anchor','components','links']),
  ('advanced-bike-share','Bike share','A city bike service with strategies, inertia and an evolution.',['evolution stages','build, buy, outsource','inertia','evolve','note','size']),
  ('showcase-publishing-studio','Publishing studio','A picture-book studio with a pipeline and an annotation.',['pipeline','annotations','evolve','label offsets','base theme with themeVariables'])]),
 ('cynefin','Cynefin framework','square.split.2x2','Situations sorted into the five Cynefin domains.',[
  ('simple-kitchen','Running a kitchen','One example in each of four domains.',['domains','items']),
  ('advanced-product-team','Product team','Team situations in all five domains with transitions.',['confusion domain','transitions','transition labels']),
  ('showcase-project-in-motion','A project in motion','A creative project with palette colours and outlined labels.',['base theme with cynefin variables','themeCSS','cynefin config','transitions'])]),
 ('agentflow','Agent flow','sparkles','The steps, tools and decisions of an AI assistant.',[
  ('simple-summarise','Summarise a note','An input and one task.',['flow','input and task shapes']),
  ('advanced-trip-planner','Trip planner','An assistant that drafts a trip, calls tools and checks a budget.',['tool shape','decision','reference document','action','fan-out with &']),
  ('showcase-thoughtful-review','A thoughtful review','A story review assistant with tools, a loop and a hand-off.',['all agent shapes','labelled links','review loop'])]),
]
DARK_UNSAFE_TYPES = {'treeview', 'wardley', 'eventmodeling', 'venn'}
def dark_safe(tid, src):
    if tid in DARK_UNSAFE_TYPES: return False
    m = re.search(r'"theme":\s*"(\w+)"', src)
    if m and m.group(1) != 'dark': return False
    if re.search(r'classDef|^\s*style |themeCSS|UpdateElementStyle|cssClass|:::', src, re.M): return False
    return True
types = []
listed = set()
for tid, title, sym, summ, exs in T:
    examples = []
    for slug, et, es, feats in exs:
        f = f'{tid}/{slug}.mmd'
        src = open(os.path.join(ROOT, f), encoding='utf-8').read()
        assert 2 <= len(feats) <= 6, f
        examples.append({'file': f, 'tier': slug.split('-')[0], 'title': et, 'summary': es, 'features': feats, 'darkSafe': dark_safe(tid, src)})
        listed.add(f)
    types.append({'id': tid, 'title': title, 'symbol': sym, 'summary': summ, 'examples': examples})
on_disk = {os.path.relpath(os.path.join(d, n), ROOT) for d, _, fs in os.walk(ROOT) for n in fs if n.endswith('.mmd')}
assert on_disk == listed, (on_disk ^ listed)
doc = {'schemaVersion': 1, 'engine': 'mermaid', 'tiers': ['simple', 'advanced', 'showcase'], 'types': types}
open(os.path.join(ROOT, 'catalog.json'), 'w', encoding='utf-8').write(json.dumps(doc, indent=2, ensure_ascii=False) + '\n')
print(len(types), 'types', len(listed), 'examples', sum(e['darkSafe'] for t in types for e in t['examples']), 'dark-safe')
