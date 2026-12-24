// BreathNudge.swift
// 어디에 대고 부는지 글 대신 보여 준다. 화면 맨 아래(아이폰 마이크가 있는 쪽)에 놓는다.
//   불기 전 — 바람 줄기가 아래 마이크로 흘러 들어가고, 그 자리가 은은하게 울린다
//   부는 동안 — 바람이 거꾸로 불꽃을 향해 솟는다. 내 입김이 닿고 있다는 뜻이다

import SwiftUI

struct BreathNudge: View {
    /// 입김의 세기 (0~1)
    let breath: Double

    static let height: CGFloat = 340
    /// 마이크 표시의 중심이 바닥에서 떨어진 거리 — 홈 막대 바로 위
    private static let micInset: CGFloat = 44

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var blowing: Double {
        #if DEBUG
        let demo = UserDefaults.standard.double(forKey: "demoBreath")
        if demo > 0 { return demo }
        #endif
        return min(max(breath, 0), 1)
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: reduceMotion)) { timeline in
            // 동작 줄이기에서는 줄기가 마이크 가까이 온 순간에 멈춰 둔다
            let time = reduceMotion ? 0.55 : timeline.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1000)
            Canvas { ctx, size in
                let mic = CGPoint(x: size.width / 2, y: size.height - Self.micInset)
                rings(ctx, mic: mic, time: time)
                streams(ctx, mic: mic, time: time, top: size.height - 150, spread: 44, rising: false, strength: 1 - blowing)
                streams(ctx, mic: mic, time: time * 1.8, top: 0, spread: 58, rising: true, strength: blowing)
            }
        }
        .overlay(alignment: .bottom) {
            Image(systemName: "mic.fill")
                .font(.body)
                .foregroundStyle(Color.onEmber)
                .frame(width: 40, height: 40)
                .background(Circle().fill(Color.ember))
                .scaleEffect(1 + blowing * 0.25)
                .animation(.easeOut(duration: 0.15), value: blowing)
                .padding(.bottom, Self.micInset - 20)
        }
        .frame(height: Self.height)
        .frame(maxWidth: 420)
        .allowsHitTesting(false)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("화면 아래 마이크에 대고 후 불어 주세요")
    }

    private func rings(_ ctx: GraphicsContext, mic: CGPoint, time: Double) {
        for i in 0..<3 {
            let c = (time * 0.45 + Double(i) / 3).truncatingRemainder(dividingBy: 1)
            let r = 20 + c * (34 + blowing * 30)
            ctx.stroke(Path(ellipseIn: CGRect(x: mic.x - r, y: mic.y - r, width: r * 2, height: r * 2)),
                       with: .color(.ember.opacity((1 - c) * 0.45)), lineWidth: 2)
        }
    }

    /// 다섯 줄기의 바람. 위에서 벌어져 있다가 마이크로 모인다 (rising 이면 마이크에서 위로 퍼진다)
    private func streams(_ ctx: GraphicsContext, mic: CGPoint, time: Double, top: CGFloat, spread: CGFloat,
                         rising: Bool, strength: Double) {
        guard strength > 0.02 else { return }
        for i in -2...2 {
            let start = CGPoint(x: mic.x + CGFloat(i) * spread, y: top + CGFloat(abs(i)) * 14)
            var line = Path()
            line.move(to: start)
            line.addCurve(to: CGPoint(x: mic.x + CGFloat(i) * 7, y: mic.y - 26),
                          control1: CGPoint(x: start.x + CGFloat(i) * 6, y: start.y + (mic.y - start.y) * 0.45),
                          control2: CGPoint(x: mic.x + CGFloat(i) * 12, y: start.y + (mic.y - start.y) * 0.6))
            let c = (time * 0.6 + Double(abs(i)) * 0.17).truncatingRemainder(dividingBy: 1)
            let head = rising ? 1 - c : c
            let piece = line.trimmedPath(from: max(0, head - 0.2), to: min(1, head + 0.2))
            ctx.stroke(piece, with: .color(.ember.opacity(sin(c * .pi) * 0.75 * strength)),
                       style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
        }
    }
}
