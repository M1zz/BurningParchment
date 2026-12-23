// BedtimeExcuse.swift
// 취침 시간을 지키지 못했을 때 사용자가 기록하는 변명/이유

import Foundation

struct BedtimeExcuse: Codable, Identifiable {
    let id: UUID
    let date: Date        // startOfDay로 정규화
    var reason: String    // 오늘 마치지 못한 이유
    var nextAction: String // 다음엔 어떻게?
    /// 골라서 답한 이유. 직접 적던 때의 기록에는 없다.
    var snag: NightSnag?
    let createdAt: Date

    init(id: UUID = UUID(),
         date: Date = Date(),
         reason: String,
         nextAction: String,
         snag: NightSnag? = nil,
         createdAt: Date = Date()) {
        self.id = id
        self.date = Calendar.current.startOfDay(for: date)
        self.reason = reason
        self.nextAction = nextAction
        self.snag = snag
        self.createdAt = createdAt
    }

    var dateString: String {
        let f = TimeFormat.formatter("MdE")
        return f.string(from: date)
    }
}

/// 어젯밤 무엇이 걸렸나. 잘못이 아니라 걸린 것을 고르고, 그에 맞는 작은 약속 둘을 권한다.
enum NightSnag: String, Codable, CaseIterable, Identifiable {
    case phone, work, awake, people, drift

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .phone:  return "iphone"
        case .work:   return "checklist"
        case .awake:  return "eye"
        case .people: return "person.2"
        case .drift:  return "clock"
        }
    }

    var label: String {
        switch self {
        case .phone:  return String(localized: "폰을 보다가")
        case .work:   return String(localized: "할 일이 남아서")
        case .awake:  return String(localized: "잠이 안 와서")
        case .people: return String(localized: "사람들과 있느라")
        case .drift:  return String(localized: "그냥 늦어졌어요")
        }
    }

    var promises: [String] {
        switch self {
        case .phone:  return [String(localized: "폰을 손 안 닿는 곳에 두기"), String(localized: "영상은 하나만 보고 끄기")]
        case .work:   return [String(localized: "남은 일은 적어 두고 닫기"), String(localized: "저녁에 끝낼 일 하나만 정하기")]
        case .awake:  return [String(localized: "오후부터 커피 안 마시기"), String(localized: "자기 전에 방을 어둡게 하기")]
        case .people: return [String(localized: "먼저 일어날 시각 말해 두기"), String(localized: "약속을 조금 일찍 잡기")]
        case .drift:  return [String(localized: "씻는 시간 앞당기기"), String(localized: "알림이 오면 바로 눕기")]
        }
    }
}
