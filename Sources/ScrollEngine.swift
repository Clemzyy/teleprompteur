import QuartzCore
import SwiftUI

/// Fait défiler le texte à vitesse constante (points par seconde), synchronisé sur l'écran.
final class ScrollEngine: NSObject, ObservableObject {
    @Published var offset: CGFloat = 0
    @Published private(set) var isRunning = false

    var speed: CGFloat = 45
    var maxOffset: CGFloat = .greatestFiniteMagnitude

    private var link: CADisplayLink?
    private var lastTimestamp: CFTimeInterval = 0

    func start() {
        guard !isRunning else { return }
        if offset >= maxOffset { offset = 0 }
        isRunning = true
        lastTimestamp = 0
        let link = CADisplayLink(target: self, selector: #selector(tick(_:)))
        link.add(to: .main, forMode: .common)
        self.link = link
    }

    func pause() {
        isRunning = false
        link?.invalidate()
        link = nil
    }

    func toggle() {
        isRunning ? pause() : start()
    }

    func rewind() {
        offset = 0
    }

    func setOffset(_ value: CGFloat) {
        offset = min(max(0, value), maxOffset)
    }

    @objc private func tick(_ link: CADisplayLink) {
        if lastTimestamp == 0 {
            lastTimestamp = link.timestamp
            return
        }
        let dt = link.timestamp - lastTimestamp
        lastTimestamp = link.timestamp
        let next = offset + speed * CGFloat(dt)
        if next >= maxOffset {
            offset = maxOffset
            pause()
        } else {
            offset = next
        }
    }
}
