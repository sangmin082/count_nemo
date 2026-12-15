# 네모 만들기 — iOS

숫자가 적힌 판을 손가락으로 끌어, 안의 숫자를 더하면 타깃 넘버가 되는 네모를 빠짐없이 만드는 퍼즐. SwiftUI로 만든 네이티브 iOS 게임.

- Bundle ID: `com.countnemo.game`
- 한국어/영어 · 온라인 대전과 광고만 네트워크 사용
- 광고(Google Mobile Ads): 홈 화면 배너, 혼자 풀기 3문제마다·온라인 한 판 뒤 전면 광고, 혼자 풀기의 힌트는 보상형 광고.
  디버그 빌드는 구글의 테스트 광고, 배포 빌드는 AdMob에 등록한 실제 광고 단위를 쓴다(`CountNemo/Ads/AdManager.swift`)
- 인앱결제 `com.countnemo.game.removeads`(비소모성, ₩3,300): 광고를 모두 없애고 힌트를 광고 없이 준다.
  TestFlight 워크플로가 App Store Connect에 상품이 없으면 만든다(심사용 스크린샷은 웹에서 올려야 한다)

## 게임 규칙

- 정사각형 칸으로 된 문제 판과 **타깃 넘버**가 나온다. 일부 칸에만 숫자가 적혀 있다.
- 판을 끌어 네모를 만든다. 안에 든 숫자의 합이 타깃 넘버면 찾은 네모로 남는다.
- 더 만들 네모가 없다고 생각하면 **없음**을 누른다. 정말 다 만들었으면 정답, 하나라도 남아 있었으면 오답.
- 문제마다 제한 시간은 5분.
- **오늘의 문제**: 날짜에서 뽑은 씨앗으로 날마다 모두에게 같은 보통 문제 하나. 하루 한 번만 풀 수 있고 연속 일수를 기록한다.
- 혼자 풀기는 다 만든 시간을 보여 주고 난이도별 최단 기록을 남긴다.

이 앱에서 정한 것:

- 네모는 정사각형과 직사각형을 모두 친다
- 빈칸은 0. 그래서 같은 숫자를 품고 있어도 빈칸 쪽으로 넓힌 네모는 다른 네모다
- 숫자는 모두 양수(1~9)
- 합이 틀린 네모나 이미 찾은 네모를 만드는 것은 벌점이 없다
- 없음은 문제마다 한 번만 누를 수 있다

| 난이도 | 판 | 숫자 | 타깃 넘버 | 정답 범위 |
|---|---|---|---|---|
| 쉬움 | 4×4 | 1~5 | 3 이상 | 3~7개 |
| 보통 | 5×5 | 1~9 | 10 이상 | 5~11개 |
| 어려움 | 6×6 | 1~9 | 12 이상 | 8~16개 |

## 앱 구성

```
CountNemo/
  App/      CountNemoApp.swift
  Engine/   Puzzle.swift(판·네모·문제 생성) Hunt.swift(만든 네모 판정) Duel.swift(온라인 대결 진행)
  Online/   RoomClient(WebSocket 클라이언트) OnlineConfig(서버 주소·게임 이름)
  Views/    HomeView / SoloScreen + SoloModel / OnlineScreen / DuelScreen + DuelModel
            PuzzleBoardView(끌어서 네모 만들기) / Components(시계·없음 버튼·네모 넘겨 보기) / RulesView / Theme / Haptics / Stats
Tests/CountNemoCoreTests/   엔진 단위 테스트 (Package.swift)
CountNemoUITests/           시뮬레이터에서 눌러 보는 테스트 + 스크린샷
scripts/                    strings.py(번역표 → xcstrings) icon.py(아이콘) asc.py(App Store Connect)
```

- **혼자 풀기**: 쉬움/보통/어려움. 5분 안에 네모를 모두 만들고 없음을 누른다. 끝나면 놓친 네모(다 찾았으면 전부)를
  하나씩 넘겨 볼 수 있고, 난이도별로 정답 수와 연속 정답을 기록한다
- **온라인 대전**: 방을 만들면 6자리 방코드 발급, 친구가 코드로 입장하면 시작. 같은 문제를 각자 풀고, 먼저 모두 만들고
  없음을 누른 사람이 그 문제를 가져간다. 남아 있는데 없음을 누르면 그 문제에서 빠진다. 둘 다 빠지거나 5분이 지나면
  다음 문제로 넘어간다. 먼저 두 문제를 가져가면 승리. 상대가 지금까지 몇 개 찾았는지 서로 보인다

### 문제 만들기

문제는 씨앗(seed) 하나로 정해진다. 직접 만든 난수기(SplitMix64)로 칸을 채우고, 판 위의 모든 네모의 합을 구한 뒤
(`n×n` 판에 네모는 `(n(n+1)/2)²`개 — 6×6이면 441개) 정답 개수가 난이도 범위에 드는 합 가운데 하나를 타깃 넘버로 뽑는다.
범위에 드는 합이 없으면 판을 다시 채운다. 씨앗이 같으면 어느 기기에서나 같은 문제가 나오므로 온라인에서는 씨앗만 오간다.

### 온라인 대전 서버

리버스 체스의 릴레이 서버(`sangmin082/reverse_chess`의 `server/`, Render 배포
`wss://reverse-chess-server.onrender.com`)를 함께 쓴다. 서버는 내용을 해석하지 않고 전달만 하고, 방은 2인용이다.

누가 먼저 끝냈는지 한 곳에서 정해야 하므로 **방장(방을 만든 쪽)** 이 대결(`Duel`)을 굴린다.
모두 `move`에 담는다:

- 방장 → 참가자: `{"state":{…}}` 상태가 바뀔 때마다 `Duel` 전체(문제 씨앗·점수·각자 찾은 개수·남은 시간…)
- 참가자 → 방장: `{"count":3}` 찾은 개수 · `{"done":5}` 없음(5개 찾고 끝) · `{"ready":true}` 다음 문제 준비

어떤 네모를 찾았는지는 각자 기기에서 판정하고 개수만 오간다. 참가자의 없음은 네트워크를 건너가므로
방장이 근소하게 유리하다. 친구끼리의 대결이라 속임수 방지는 하지 않는다 — 문제의 정답은 씨앗만 알면
양쪽 모두 계산할 수 있다. 씨앗은 JSON 숫자로 오가므로 32비트 범위에서 뽑는다.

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
