# todo

## 한국어 로케일 표기 정상화 (완료)
- [x] 원인 파악: 앱 로컬라이제이션 설정(developmentRegion/sourceLanguage = ko)은 정상,
      시각 표기에서 "AM"/"PM", "5h 24m" 이 코드에 영어로 하드코딩돼 있었음
- [x] `BurningParchment/Models/TimeFormat.swift` 추가 — 기기 언어·지역을 따르는 시각 포맷터
      (`short(hour:minute:)`, `hourLabel(_:)`), 위젯 타깃에도 공유
- [x] `BedtimeManager.formatTime` → `TimeFormat.short`
- [x] `SettingsView` 시(hour) 피커 라벨 / 추천 취침시간 프리셋 라벨 로케일 대응
- [x] `BedtimeHomeWidget` 취침시각·남은시간 문자열 로케일 대응
- [x] `BedtimeActivityAttributes.shortTimeString` → String(localized:)
- [x] `ReflectionBookView.timeString` 의 ko_KR 고정 로케일 제거
- [x] 위젯 String Catalog 에 "5시간 24분" 키 추가 (en: "5h 24m")
- [x] 시뮬레이터(ko_KR) 빌드·실행 확인 — "오전 7:00 / 오후 11:00" 정상 표시

## 1.0.9 — 항아리 선반 개편 (진행 중)
- [x] 앱 버전 1.0.9(1) — pbxproj / Info.plist(앱·위젯) / project.yml
- [x] 빈 항아리는 정말 비어 보이게 — 담은 재가 0개면 바닥 재 층도 그리지 않음
- [x] 화면 분리 — 선반(항아리) / "재의 흐름"(분포 그래프 + 잔불 달력)
- [x] 항아리 = 달. 선반 한 벌이 한 해 — 1월~12월 12개가 기본으로 놓이고,
      내가 만든 항아리는 맨 위 "내 항아리" 칸에 따로 올라간다
      달 항아리는 그달에 담긴 모든 재를 모아 보여주는 것(날짜에서 저절로 생김),
      내 항아리는 직접 골라 담는 그릇 — 두 개를 AshDetailView 하나로 연다
- [x] 항아리 선반을 진짜 나무 선반처럼 — 뒷판·기둥·상판 두께·접지 그림자,
      상판 앞면에 이름표, 마지막 칸은 점선 실루엣의 "빈 자리"
- [x] 1년보다 오래된 재 열람은 프로 (흐릿 + 자물쇠, 데이터는 보존)
      — 항아리 상세 / 잔불 달력(이전 달 이동·날짜 셀) / 회고 책 / 재의 분포 전부
      게이트 값은 BurningParchmentSpec.GateKey.historyDays = 365 한 곳에서 선언
      선반에서는 1년 넘은 달 항아리에 베일 + 자물쇠 (달 이름은 읽을 수 있게 남김)
- [x] 기록 공백 회수 — "지난 N일간의 재를 어떻게 할까요? 날려버리기 / 의미 적어 담기"
      3일 이상 비었을 때만 묻고, 실제로 담았을 때만 정리 처리 (그냥 닫으면 다시 물어봄)
- [x] 시뮬레이터(ko_KR) 확인 — 선반/빈 항아리/공백 프롬프트/잠금 베일·안내 띠 렌더링
- [x] String Catalog 에 신규 문구 23개 en 번역 추가
- [x] RELEASE_NOTES.md 1.0.9 항목
