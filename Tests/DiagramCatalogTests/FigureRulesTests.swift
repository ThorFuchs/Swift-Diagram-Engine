// SPDX-License-Identifier: Apache-2.0
import Testing
@testable import DiagramCatalog

extension ConditionRulesTests {
    static let two = #"[{"source":"a","target":"b"}]"#

    /// The twelve graphs of catalogue 1.6.0.
    static let figures: [Case] = [
        ("bipartite-network", #"[{"left":"a","right":"a"},{"left":"b","right":"a"},{"left":"a","right":"b"}]"#, nil, []),
        ("bipartite-network", #"[{"left":"a","right":"b"},{"left":"a","right":"b","weight":2}]"#, nil, [.duplicateKey]),
        ("bundled-network", two, #"{"nodes":[{"node":"a","group":"G"}]}"#, [.unknownReference]),
        ("bundled-network", #"[{"source":"a","target":"b"},{"source":"b","target":"a"},{"source":"a","target":"b"}]"#, #"{"nodes":[{"node":"a","group":"G"},{"node":"b","group":"G"}]}"#, [.duplicateKey]),
        ("bundled-network", two, #"{"nodes":[{"node":"a","group":"G"},{"node":"b","group":"H"}],"groups":[{"group":"G","parent":"H"},{"group":"H","parent":"G"}]}"#, [.cycle, .cycle]),
        ("causal-loop", #"[{"source":"a","target":"b","effect":"same"},{"source":"b","target":"a","effect":"opposite"}]"#, #"{"loops":[{"nodes":["b","a"]}]}"#, []),
        ("causal-loop", #"[{"source":"a","target":"b","effect":"same"}]"#, #"{"loops":[{"nodes":["a","b"]}]}"#, [.contradiction]),
        ("causal-loop", #"[{"source":"a","target":"b","effect":"same"},{"source":"a","target":"b","effect":"opposite"}]"#, "{}", [.duplicateKey]),
        ("concept-map", #"[{"source":"a","label":"eats","target":"b"},{"source":"a","label":"fears","target":"b"},{"source":"a","label":"eats","target":"b"}]"#, "{}", [.duplicateKey]),
        ("neural-network", #"[{"layer":"a","nodes":2},{"layer":"a","nodes":3}]"#, "{}", [.duplicateKey]),
        ("neural-network", #"[{"layer":"a","nodes":2}]"#, "{}", [.contradiction]),
        ("ring-network", two, #"{"nodes":[{"node":"a","value":2},{"node":"b","value":1}],"rings":[{"from":1},{"from":2}]}"#, [.outOfOrder]),
        ("ring-network", two, #"{"nodes":[{"node":"a","value":2},{"node":"b","value":1}],"rings":[{"from":2}]}"#, [.incompleteRange]),
        ("ring-network", two, #"{"nodes":[{"node":"a","value":2},{"node":"b","value":1}],"rings":[{"from":2},{"from":1}]}"#, []),
        ("valued-network", two, #"{"nodes":[{"node":"a","value":2},{"node":"b"}]}"#, [.contradiction]),
        ("valued-network", #"[{"source":"a","target":"b"},{"source":"b","target":"a"}]"#, #"{"nodes":[{"node":"a"},{"node":"b"}]}"#, [.duplicateKey]),
        ("valued-network", #"[{"source":"a","target":"b"},{"source":"b","target":"a"}]"#, #"{"directed":true,"nodes":[{"node":"a"},{"node":"b"}]}"#, []),
        ("data-lineage", #"[{"dataset":"A","column":"x"},{"dataset":"B","column":"x"}]"#, #"{"links":[{"source":{"dataset":"A","column":"y"},"target":{"dataset":"C"}}]}"#, [.unknownReference, .unknownReference]),
        ("data-lineage", #"[{"dataset":"A","column":"x"},{"dataset":"A","column":"x"},{"dataset":"B","column":"x"}]"#, #"{"links":[{"source":{"dataset":"A"},"target":{"dataset":"B"}}]}"#, [.duplicateKey]),
        ("bow-tie", #"[{"side":"threat","path":"a"}]"#, nil, [.contradiction]),
        ("bow-tie", #"[{"side":"threat","path":"a"},{"side":"consequence","path":"a","barrier":"b"},{"side":"consequence","path":"a"}]"#, nil, [.contradiction]),
        ("fault-tree", #"[{"node":"a","gate":"or"},{"node":"b","parent":"a","probability":0.5},{"node":"c","parent":"a"}]"#, "{}", [.contradiction]),
        ("fault-tree", #"[{"node":"a"},{"node":"b","parent":"a","gate":"and"}]"#, "{}", [.contradiction, .contradiction]),
        ("decision-tree", #"[{"node":"a","kind":"chance"},{"node":"b","kind":"result","parent":"a","value":1,"probability":0.5},{"node":"c","kind":"result","parent":"a","value":1,"probability":0.4}]"#, "{}", [.contradiction]),
        ("decision-tree", #"[{"node":"a","kind":"decision"},{"node":"b","kind":"result","parent":"a"}]"#, "{}", [.contradiction]),
        ("family-tree", #"[{"person":"a","parents":["b"]},{"person":"c","parents":["a"]}]"#, "{}", [.unknownReference]),
        ("family-tree", #"[{"person":"a"},{"person":"b","parents":["a"]}]"#, #"{"partnerships":[{"partners":["b","a"]}]}"#, [.contradiction]),
    ]
}
