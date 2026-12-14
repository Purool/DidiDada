import Foundation
import UIKit
import RxSwift

struct DanmakuItem: Hashable {
    let time: TimeInterval
    let mode: Int
    let color: UIColor
    let text: String
}

final class DanmakuService {
    func load(cid: Int64) -> Single<[DanmakuItem]> {
        AppContext.shared.client.getData(
            url: "https://api.bilibili.com/x/v1/dm/list.so?oid=\(cid)",
            referer: "https://www.bilibili.com/"
        )
        .map { data in
            guard let xml = String(data: data, encoding: .utf8) else { return [] }
            return Self.parse(xml)
        }
    }

    private static func parse(_ xml: String) -> [DanmakuItem] {
        let parser = DanmakuParser()
        let xmlParser = XMLParser(data: Data(xml.utf8))
        xmlParser.delegate = parser
        xmlParser.parse()
        return parser.items
    }
}

private final class DanmakuParser: NSObject, XMLParserDelegate {
    var items: [DanmakuItem] = []
    private var currentText = ""
    private var currentAttributes: [String: String] = [:]
    private var inside = false

    func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?, qualifiedName qName: String?, attributes attributeDict: [String: String] = [:]) {
        guard elementName == "d" else { return }
        inside = true
        currentText = ""
        currentAttributes = attributeDict
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        if inside { currentText += string }
    }

    func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?, qualifiedName qName: String?) {
        guard elementName == "d", inside else { return }
        inside = false
        guard let p = currentAttributes["p"] else { return }
        let parts = p.split(separator: ",").map(String.init)
        guard parts.count >= 4,
              let time = Double(parts[0]) else { return }
        let mode = Int(parts[1]) ?? 1
        let colorValue = Int(parts[3]) ?? 0xFFFFFF
        let text = currentText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        items.append(DanmakuItem(time: time, mode: mode, color: UIColor(rgb: colorValue), text: text))
    }
}

private extension UIColor {
    convenience init(rgb: Int) {
        self.init(
            red: CGFloat((rgb >> 16) & 0xFF) / 255.0,
            green: CGFloat((rgb >> 8) & 0xFF) / 255.0,
            blue: CGFloat(rgb & 0xFF) / 255.0,
            alpha: 1
        )
    }
}
