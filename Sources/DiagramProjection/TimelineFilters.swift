// SPDX-License-Identifier: Apache-2.0
import DiagramCatalog
import Foundation
import Liquid

/// The filter for events at their dates, which finds a free place for each label.
enum TimelineFilters {
    static let all = [eventLayout]

    /// `rows | event_layout: laneOrder, width, height, fontSize`: rows with a `date`, a `label` and
    /// perhaps `lane` and `size` on an area of this size.
    ///
    /// Returns `from` and `to`, the ends of the time axis; `lanes` with their `lane` and `y`, its middle; and `events`:
    /// each row with its `time`, `y` and `r`, and for its label `labelTime`, `labelY`, `anchor` (`start`, `middle`
    /// or `end`) and `leader`, whether a line has to join the two. Times are milliseconds since 1970, the rest is
    /// pixels from the top left.
    static let eventLayout = LiquidFilter("event_layout") { value, arguments, _ in
        guard arguments.count == 4 else { throw LiquidFilterFailure("event_layout: needs the lanes, the width, the height and the font size") }
        let json = try ([value] + arguments).map { try JSONValue(json: JSONFilter.encode($0)) }
        guard let rows = json[0].arrayValue, let width = json[2].numberValue, let height = json[3].numberValue, let size = json[4].numberValue else {
            throw LiquidFilterFailure("event_layout: needs rows, the lanes, the width, the height and the font size")
        }
        return try Projector.liquid(try layout(rows, order: json[1].arrayValue?.compactMap(\.stringValue), width: width, height: height, fontSize: size))
    }

    private struct Rectangle {
        var left, top, right, bottom: Double

        func shared(with other: Rectangle) -> Double {
            max(0, min(right, other.right) - max(left, other.left)) * max(0, min(bottom, other.bottom) - max(top, other.top))
        }
    }

    private struct Event {
        var row: [String: JSONValue]
        var time: Double
        var lane: Int
        var x = 0.0, y = 0.0, r = 5.0
    }

    /// The widest that a label gets, as a share of the width.
    static let labelShare = 0.6
    private static let day = 86_400_000.0
    private static let gap = 4.0

    static func layout(_ rows: [JSONValue], order: [String]?, width: Double, height: Double, fontSize: Double) throws -> JSONValue {
        var names = order ?? []
        for case .string(let lane) in rows.compactMap({ $0["lane"] }) where !names.contains(lane) { names.append(lane) }
        let band = height / Double(max(names.count, 1))
        let largest = rows.compactMap { $0["size"]?.numberValue }.max() ?? 0
        let widest = min(band * 0.3, width / 16, 24)
        var events = try rows.map { row in
            guard let text = row["date"]?.stringValue, let date = try? Date(text, strategy: .iso8601.year().month().day()) else {
                throw LiquidFilterFailure("event_layout: a row has no date")
            }
            var event = Event(row: row.objectValue ?? [:], time: (date.timeIntervalSince1970 * 1000).rounded(),
                              lane: row["lane"]?.stringValue.flatMap(names.firstIndex) ?? 0)
            event.y = band * (Double(event.lane) + 0.5)
            if let size = row["size"]?.numberValue { event.r = largest > 0 ? (size / largest).squareRoot() * widest : 0 }
            return event
        }
        guard let first = events.map(\.time).min(), let last = events.map(\.time).max() else { return .object(["events": .array([]), "lanes": .array([])]) }
        // Every circle lies inside. A single day gets a month around it.
        let margin = min((events.map(\.r).max() ?? 0) + gap, width / 4)
        let scale = last > first ? (last - first) / (width - 2 * margin) : 30 * day / width
        let from = last > first ? first - margin * scale : first - 15 * day
        for index in events.indices { events[index].x = (events[index].time - from) / scale }

        func pixels(_ value: Double) -> JSONValue { .number((value * 10).rounded() / 10) }
        var placed = events.map(\.row)
        var taken = events.map { Rectangle(left: $0.x - $0.r, top: $0.y - $0.r, right: $0.x + $0.r, bottom: $0.y + $0.r) }
        for lane in 0..<max(names.count, 1) {
            let members = events.indices.filter { events[$0].lane == lane }.sorted { (events[$0].x, $0) < (events[$1].x, $1) }
            let room = Rectangle(left: 0, top: band * Double(lane) + 1, right: width, bottom: band * Double(lane + 1) - 1)
            for index in members {
                let event = events[index]
                let label = event.row["label"]?.stringValue ?? ""
                let place = place(event, width: min(LayoutFilters.ems(label) * fontSize, width * labelShare), height: fontSize * 1.25,
                                  in: room, of: Rectangle(left: 0, top: 0, right: width, bottom: height), beside: taken)
                taken.append(place.box)
                if place.leader {
                    let above = place.box.bottom < event.y
                    taken.append(Rectangle(left: event.x - 1, top: above ? place.box.bottom : event.y + event.r,
                                           right: event.x + 1, bottom: above ? event.y - event.r : place.box.top))
                }
                let edge = switch place.anchor {
                case "start": place.box.left
                case "end": place.box.right
                default: (place.box.left + place.box.right) / 2
                }
                placed[index].merge([
                    "time": .number(event.time), "y": pixels(event.y), "r": .number((event.r * 1000).rounded() / 1000),
                    "labelTime": .number((from + edge * scale).rounded()), "labelY": pixels((place.box.top + place.box.bottom) / 2),
                    "anchor": .string(place.anchor), "leader": .bool(place.leader),
                    // Where the line to the label starts and ends.
                    "leaderFrom": pixels(place.box.bottom < event.y ? event.y - event.r : event.y + event.r),
                    "leaderTo": pixels(place.box.bottom < event.y ? place.box.bottom : place.box.top),
                ]) { $1 }
            }
        }
        return .object([
            "from": .number(from.rounded()), "to": .number((from + width * scale).rounded()),
            "lanes": .array(names.enumerated().map { .object(["lane": .string($1), "y": pixels(band * (Double($0) + 0.5))]) }),
            "events": .array(placed.map { .object($0) }),
        ])
    }

    /// The first free place: above, below, right, left, then farther above and
    /// below. If none is free in the lane, the one that covers least.
    private static func place(_ event: Event, width: Double, height: Double, in room: Rectangle, of page: Rectangle,
                              beside taken: [Rectangle]) -> (box: Rectangle, anchor: String, leader: Bool) {
        var choices: [(box: Rectangle, anchor: String, leader: Bool)] = []
        func add(at middle: Double, leader: Bool) {
            for (anchor, left) in [("middle", event.x - width / 2), ("start", event.x - 2), ("end", event.x + 2 - width)] {
                choices.append((Rectangle(left: left, top: middle - height / 2, right: left + width, bottom: middle + height / 2), anchor, leader))
            }
        }
        let near = event.r + gap / 2 + height / 2
        add(at: event.y - near, leader: false)
        add(at: event.y + near, leader: false)
        for (anchor, left) in [("start", event.x + event.r + gap), ("end", event.x - event.r - gap - width)] {
            choices.append((Rectangle(left: left, top: event.y - height / 2, right: left + width, bottom: event.y + height / 2), anchor, false))
        }
        var step = near + height
        while event.y - step - height / 2 >= room.top {
            add(at: event.y - step, leader: true)
            add(at: event.y + step, leader: true)
            step += height
        }
        let area = width * height
        var best = (choice: choices[0], cost: Double.infinity)
        for choice in choices {
            // A label may enter another lane if it has to; one that leaves the drawing can't be read.
            let covered = taken.reduce(0) { $0 + $1.shared(with: choice.box) }
            let outside = area - choice.box.shared(with: room), lost = area - choice.box.shared(with: page)
            if covered + outside < 0.01 { return choice }
            let cost = covered * 10 + lost * 40 + outside
            if cost < best.cost { best = (choice, cost) }
        }
        return best.choice
    }
}
