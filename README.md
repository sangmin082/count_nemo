# 네모 몇 개 — iOS

숫자가 적힌 판에서, 안의 숫자를 더하면 타깃 넘버가 되는 네모가 모두 몇 개인지 세는 퍼즐. SwiftUI로 만든 네이티브 iOS 게임.

- Bundle ID: `com.countnemo.game`
- 데이터 수집 없음 · 한국어/영어 · 온라인 대전만 네트워크 사용

## 게임 규칙

- 정사각형 칸으로 된 문제 판과 **타깃 넘버**가 나온다. 일부 칸에만 숫자가 적혀 있다.
- 격자선을 따라 만든 네모 가운데, 안에 든 숫자의 합이 타깃 넘버인 네모의 **개수**를 맞힌다.
- 문제마다 제한 시간은 5분.

규칙에 적혀 있지 않아 이 앱에서 정한 것:

- 네모는 정사각형과 직사각형을 모두 센다
- 빈칸은 0. 그래서 같은 숫자를 품고 있어도 빈칸 쪽으로 넓힌 네모는 다른 네모로 센다
- 숫자는 모두 양수(1~9)
- 버저를 누른 사람이 답하는 10초 동안 문제의 5분 시계는 멈춘다

| 난이도 | 판 | 숫자 | 타깃 넘버 | 정답 범위 |
|---|---|---|---|---|
| 쉬움 | 4×4 | 1~5 | 3 이상 | 3~7개 |
| 보통 | 5×5 | 1~9 | 10 이상 | 5~11개 |
| 어려움 | 6×6 | 1~9 | 12 이상 | 8~16개 |

## 앱 구성

```
CountNemo/
  App/      CountNemoApp.swift
  Engine/   Puzzle.swift(판·네모 세기·문제 생성) Duel.swift(버저 대결 진행)
  Online/   RoomClient(WebSocket 클라이언트) OnlineConfig(서버 주소·게임 이름)
  Views/    HomeView / SoloScreen + SoloModel / OnlineScreen / DuelScreen + DuelModel
            PuzzleBoardView / Components(숫자판·시계·정답 넘겨 보기) / RulesView / Theme / Haptics / Stats
Tests/CountNemoCoreTests/   엔진 단위 테스트 (Package.swift)
CountNemoUITests/           시뮬레이터에서 눌러 보는 테스트 + 스크린샷
scripts/                    strings.py(번역표 → xcstrings) icon.py(아이콘) asc.py(App Store Connect)
```

- **혼자 풀기**: 쉬움/보통/어려움. 5분 안에 답을 한 번만 낼 수 있다. 끝나면 정답인 네모를 하나씩 넘겨 볼 수 있고,
  난이도별로 정답 수와 연속 정답을 기록한다
- **온라인 대전**: 방을 만들면 6자리 방코드 발급, 친구가 코드로 입장하면 시작. 같은 문제를 보고 다 센 사람이
  버저를 누르고 10초 안에 답한다. 틀리면 그 문제에는 다시 답할 수 없고, 둘 다 틀리거나 5분이 지나면 다음 문제로
  넘어간다. 먼저 두 문제를 맞히면 승리

### 문제 만들기

문제는 씨앗(seed) 하나로 정해진다. 직접 만든 난수기(SplitMix64)로 칸을 채우고, 판 위의 모든 네모의 합을 구한 뒤
(`n×n` 판에 네모는 `(n(n+1)/2)²`개 — 6×6이면 441개) 정답 개수가 난이도 범위에 드는 합 가운데 하나를 타깃 넘버로 뽑는다.
범위에 드는 합이 없으면 판을 다시 채운다. 씨앗이 같으면 어느 기기에서나 같은 문제가 나오므로 온라인에서는 씨앗만 오간다.

### 온라인 대전 서버

리버스 체스의 릴레이 서버(`sangmin082/reverse_chess`의 `server/`, Render 배포
`wss://reverse-chess-server.onrender.com`)를 함께 쓴다. 서버는 내용을 해석하지 않고 전달만 하고, 방은 2인용이다.

버저는 누가 먼저 눌렀는지 한 곳에서 정해야 하므로 **방장(방을 만든 쪽)** 이 대결(`Duel`)을 굴린다.
모두 `move`에 담는다:

- 방장 → 참가자: `{"state":{…}}` 상태가 바뀔 때마다 `Duel` 전체(문제 씨앗·점수·누가 답하는 중인지·남은 시간…)
- 참가자 → 방장: `{"buzz":true}` 버저 · `{"answer":7}` 답 · `{"ready":true}` 다음 문제 준비

참가자의 버저와 답은 네트워크를 건너가므로 방장이 근소하게 유리하다(답 시간은 1초 더 기다려 준다).
친구끼리의 대결이라 속임수 방지는 하지 않는다 — 문제의 정답은 씨앗만 알면 양쪽 모두 계산할 수 있다.
씨앗은 JSON 숫자로 오가므로 32비트 범위에서 뽑는다.

### 문구 고치기

화면 문구는 코드에 한국어로 쓰고, 영어는 `scripts/strings.py`의 표에 둔다.
문구를 바꾸면 `python3 scripts/strings.py`로 xcstrings를 다시 쓴다 (`--check`로 빠진 문구 확인).

## 빌드

로컬(Mac): `CountNemo.xcodeproj`를 Xcode 26+로 열고 실행.
엔진 테스트는 Mac 없이도 가능: `swift test` (리눅스 Swift 툴체인 OK).

CI (GitHub Actions):

- `.github/workflows/ios.yml` — push/PR 시 엔진 테스트 + 서명 없이 컴파일 검증
- `.github/workflows/ui-tests.yml` — 시뮬레이터에서 주요 흐름을 눌러 보고 스크린샷을 아티팩트로 남김
- `.github/workflows/testflight.yml` — Actions 탭 Run workflow 또는 `v*` 태그 푸시 시 TestFlight 업로드

시크릿과 첫 배포 절차는 [docs/RELEASE.md](./docs/RELEASE.md) 참고.
