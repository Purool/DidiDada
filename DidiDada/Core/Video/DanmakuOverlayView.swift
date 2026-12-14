import UIKit
import AVFoundation

final class DanmakuOverlayView: UIView {
    private var items: [DanmakuItem] = []
    private var nextIndex = 0
    private weak var player: AVPlayer?
    private var displayLink: CADisplayLink?
    private var active: [(label: UILabel, item: DanmakuItem, lane: Int, startTime: TimeInterval)] = []
    private var laneFreeAt: [TimeInterval] = Array(repeating: 0, count: 9)
    private var lastTime: TimeInterval = 0

    var isEnabled = true {
        didSet {
            isHidden = !isEnabled
            if !isEnabled { clearActive() }
        }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isUserInteractionEnabled = false
        clipsToBounds = true
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window == nil { stop() }
    }

    func attach(player: AVPlayer) {
        self.player = player
        start()
    }

    func set(items: [DanmakuItem]) {
        self.items = items.sorted { $0.time < $1.time }
        let current = player?.currentTime().seconds ?? 0
        nextIndex = 0
        while nextIndex < self.items.count, self.items[nextIndex].time < current - 5 {
            nextIndex += 1
        }
        clearActive()
        laneFreeAt = Array(repeating: 0, count: 9)
        lastTime = current
    }

    func clear() {
        items = []
        nextIndex = 0
        clearActive()
    }

    private func start() {
        stop()
        let link = CADisplayLink(target: self, selector: #selector(tick))
        link.preferredFramesPerSecond = 30
        link.add(to: .main, forMode: .common)
        displayLink = link
    }

    private func stop() {
        displayLink?.invalidate()
        displayLink = nil
    }

    private func clearActive() {
        active.forEach { $0.label.removeFromSuperview() }
        active.removeAll()
    }

    @objc private func tick() {
        guard isEnabled, let seconds = player?.currentTime().seconds, seconds.isFinite else { return }
        if abs(seconds - lastTime) > 5 {
            clearActive()
            nextIndex = 0
            while nextIndex < items.count && items[nextIndex].time < seconds - 5 { nextIndex += 1 }
        }
        lastTime = seconds

        while nextIndex < items.count, items[nextIndex].time <= seconds {
            let item = items[nextIndex]
            nextIndex += 1
            spawn(item, at: seconds)
        }

        for entry in active {
            let elapsed = seconds - entry.startTime
            let width = entry.label.bounds.width
            let progress = min(1, max(0, elapsed / 8.0))
            let x = bounds.width - progress * (bounds.width + width)
            entry.label.frame.origin.x = x
        }
        active.removeAll { $0.label.frame.maxX < 0 }
    }

    private func spawn(_ item: DanmakuItem, at seconds: TimeInterval) {
        guard active.count < 80 else { return }
        let lane = (0..<laneFreeAt.count).first { laneFreeAt[$0] <= seconds } ?? 0
        laneFreeAt[lane] = seconds + 3.5

        let label = UILabel()
        label.text = item.text
        label.font = UIFont.systemFont(ofSize: 17, weight: .medium)
        label.textColor = item.color
        label.layer.shadowColor = UIColor.black.cgColor
        label.layer.shadowRadius = 1
        label.layer.shadowOpacity = 0.9
        label.layer.shadowOffset = .zero
        label.sizeToFit()
        let laneHeight = max(24, bounds.height / CGFloat(laneFreeAt.count))
        label.frame.origin = CGPoint(x: bounds.width, y: CGFloat(lane) * laneHeight + 4)
        addSubview(label)
        active.append((label, item, lane, seconds))
    }
}
