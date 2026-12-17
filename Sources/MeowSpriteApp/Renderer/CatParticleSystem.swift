import SwiftUI
import MeowSpriteCore

public enum CatParticleKind: Equatable {
    case heart
    case zzz
    case raindrop
    case snowflake
    case confetti
    case steam
    case sparkle
}

public struct CatParticle: Identifiable {
    public let id = UUID()
    public var kind: CatParticleKind
    public var x: Double
    public var y: Double
    public var vx: Double
    public var vy: Double
    public var age: Double
    public var lifetime: Double
    public var size: Double
    public var hueIndex: Int
}

public final class CatParticleSystem {
    public private(set) var particles: [CatParticle] = []
    private var spawnAccumulator: Double = 0.0
    private let maxParticles = 28

    public init() {}

    public func clear() {
        particles.removeAll()
        spawnAccumulator = 0.0
    }

    public func update(deltaTime dt: Double, state: CatAnimationState, origin: CGPoint) {
        // Age & move existing particles
        for i in particles.indices {
            particles[i].age += dt
            particles[i].x += particles[i].vx * dt
            particles[i].y += particles[i].vy * dt
            if particles[i].kind == .confetti {
                particles[i].vy += 90.0 * dt
            }
        }
        particles.removeAll { $0.age >= $0.lifetime }

        guard let desired = particleSpec(for: state) else { return }
        spawnAccumulator += dt
        if spawnAccumulator >= desired.interval && particles.count < maxParticles {
            spawnAccumulator = 0.0
            spawn(kind: desired.kind, origin: origin)
        }
    }

    public func burst(kind: CatParticleKind, count: Int, origin: CGPoint) {
        for _ in 0..<count where particles.count < maxParticles {
            spawn(kind: kind, origin: origin)
        }
    }

    private func particleSpec(for state: CatAnimationState) -> (kind: CatParticleKind, interval: Double)? {
        switch state {
        case .pettedPurr: return (.heart, 0.28)
        case .sleepZzz: return (.zzz, 0.9)
        case .weatherRainy, .weatherStormy: return (.raindrop, 0.14)
        case .weatherSnowy: return (.snowflake, 0.24)
        case .celebrateConfetti, .happyHop, .guestWave: return (.confetti, 0.16)
        case .cpuOverheat: return (.steam, 0.35)
        case .batteryCharging, .quoteBubble: return (.sparkle, 0.32)
        default: return nil
        }
    }

    private func spawn(kind: CatParticleKind, origin: CGPoint) {
        let jitterX = Double.random(in: -38...38)
        switch kind {
        case .heart:
            particles.append(CatParticle(
                kind: .heart,
                x: Double(origin.x) + jitterX * 0.65,
                y: Double(origin.y) - 36,
                vx: Double.random(in: -14...14),
                vy: Double.random(in: -44 ... -26),
                age: 0,
                lifetime: 1.4,
                size: Double.random(in: 10...15),
                hueIndex: Int.random(in: 0...2)
            ))
        case .zzz:
            particles.append(CatParticle(
                kind: .zzz,
                x: Double(origin.x) + 22,
                y: Double(origin.y) - 20,
                vx: Double.random(in: 8...18),
                vy: Double.random(in: -28 ... -18),
                age: 0,
                lifetime: 2.0,
                size: Double.random(in: 11...16),
                hueIndex: 0
            ))
        case .raindrop:
            particles.append(CatParticle(
                kind: .raindrop,
                x: Double(origin.x) + Double.random(in: -55...55),
                y: Double(origin.y) - 66,
                vx: -18,
                vy: 145,
                age: 0,
                lifetime: 0.75,
                size: 8,
                hueIndex: 0
            ))
        case .snowflake:
            particles.append(CatParticle(
                kind: .snowflake,
                x: Double(origin.x) + Double.random(in: -55...55),
                y: Double(origin.y) - 64,
                vx: Double.random(in: -12...12),
                vy: Double.random(in: 24...42),
                age: 0,
                lifetime: 2.1,
                size: Double.random(in: 6...10),
                hueIndex: 0
            ))
        case .confetti:
            particles.append(CatParticle(
                kind: .confetti,
                x: Double(origin.x) + jitterX * 0.4,
                y: Double(origin.y) - 38,
                vx: Double.random(in: -52...52),
                vy: Double.random(in: -95 ... -48),
                age: 0,
                lifetime: 1.35,
                size: Double.random(in: 6...9),
                hueIndex: Int.random(in: 0...4)
            ))
        case .steam:
            particles.append(CatParticle(
                kind: .steam,
                x: Double(origin.x) + Double.random(in: -18...18),
                y: Double(origin.y) - 46,
                vx: Double.random(in: -10...10),
                vy: Double.random(in: -34 ... -20),
                age: 0,
                lifetime: 1.2,
                size: Double.random(in: 9...14),
                hueIndex: 0
            ))
        case .sparkle:
            particles.append(CatParticle(
                kind: .sparkle,
                x: Double(origin.x) + jitterX,
                y: Double(origin.y) - Double.random(in: 12...52),
                vx: Double.random(in: -8...8),
                vy: Double.random(in: -22 ... -10),
                age: 0,
                lifetime: 1.1,
                size: Double.random(in: 8...13),
                hueIndex: Int.random(in: 0...2)
            ))
        }
    }

    public func draw(in context: inout GraphicsContext) {
        for p in particles {
            let progress = min(1.0, max(0.0, p.age / p.lifetime))
            let alpha = progress < 0.2 ? (progress / 0.2) : (1.0 - (progress - 0.2) / 0.8)
            context.opacity = max(0.0, min(1.0, alpha))

            switch p.kind {
            case .heart:
                let heartText = Text("♥").font(.system(size: p.size, weight: .bold))
                    .foregroundColor(p.hueIndex == 0 ? Color(red: 1.0, green: 0.38, blue: 0.56) : Color(red: 1.0, green: 0.58, blue: 0.72))
                context.draw(heartText, at: CGPoint(x: p.x, y: p.y))
            case .zzz:
                let zText = Text("Z").font(.system(size: p.size, weight: .heavy, design: .rounded))
                    .foregroundColor(Color(red: 0.45, green: 0.56, blue: 0.92))
                context.draw(zText, at: CGPoint(x: p.x, y: p.y))
            case .raindrop:
                var drop = Path()
                drop.move(to: CGPoint(x: p.x, y: p.y))
                drop.addLine(to: CGPoint(x: p.x - 2.5, y: p.y + p.size))
                context.stroke(drop, with: .color(Color(red: 0.35, green: 0.68, blue: 1.0)), lineWidth: 2.0)
            case .snowflake:
                let flake = Text("❄").font(.system(size: p.size)).foregroundColor(.white)
                context.draw(flake, at: CGPoint(x: p.x, y: p.y))
            case .confetti:
                let colors: [Color] = [.pink, .orange, .yellow, .mint, .cyan]
                let rect = CGRect(x: p.x - p.size * 0.5, y: p.y - p.size * 0.35, width: p.size, height: p.size * 0.7)
                context.fill(Path(roundedRect: rect, cornerRadius: 2), with: .color(colors[p.hueIndex % colors.count]))
            case .steam:
                let circle = Path(ellipseIn: CGRect(x: p.x - p.size * 0.5, y: p.y - p.size * 0.5, width: p.size, height: p.size))
                context.fill(circle, with: .color(Color.white.opacity(0.75)))
            case .sparkle:
                let star = Text("✦").font(.system(size: p.size, weight: .bold))
                    .foregroundColor(Color(red: 1.0, green: 0.82, blue: 0.25))
                context.draw(star, at: CGPoint(x: p.x, y: p.y))
            }
        }
        context.opacity = 1.0
    }
}
