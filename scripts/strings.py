#!/usr/bin/env python3
"""화면 문구의 영어 번역표. 실행하면 CountNemo/Localizable.xcstrings와 InfoPlist.xcstrings를 다시 쓴다.

    python3 scripts/strings.py          # 다시 쓰기
    python3 scripts/strings.py --check  # 코드에 있는데 표에 없는 문구 찾기
"""
import json
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
APP = ROOT / "CountNemo"

STRINGS = {
    "힌트": "Hint",
    "힌트: 더 만들 네모가 없습니다": "Hint: there are no more boxes",
    "힌트: 표시된 네모를 만들어 보세요": "Hint: make the box shown",
    "광고 제거됨": "Ads removed",
    "광고 제거": "Remove ads",
    "구매 복원": "Restore purchase",
    "확인": "OK",
    "광고를 제거했습니다. 고맙습니다!": "Ads removed. Thank you!",
    "구매를 복원했습니다": "Purchase restored",
    "복원할 구매가 없습니다": "Nothing to restore",
    "지금은 상품 정보를 불러올 수 없습니다. 잠시 뒤에 다시 시도해 주세요":
        "The product isn't available right now. Please try again later",
    "승인을 기다리는 중입니다. 승인되면 광고가 사라집니다":
        "Waiting for approval. Ads go away once it's approved",
    "결제를 마치지 못했습니다": "The purchase didn't go through",
    "쉬움": "Easy",
    "보통": "Normal",
    "어려움": "Hard",
    "나가기": "Leave",
    "규칙": "Rules",
    "닫기": "Close",
    "취소": "Cancel",
    "타깃 넘버": "Target number",
    "남은 시간": "Time left",
    "문제 판": "Board",
    "문제 %lld": "Problem %lld",
    "다음 문제": "Next problem",
    "네모 %lld / %lld": "Box %lld / %lld",
    "만들 수 있는 네모가 없습니다": "No box makes the target",
    "네모 만들기": "Make Boxes",
    "규칙 보기": "Rules",
    "한 장으로 끝나는 규칙": "One page, that's all",
    "혼자 풀기": "Solo",
    "온라인 대전": "Online",
    "%lld / %lld 정답 · 최고 연속 %lld · 최단 %@": "%lld / %lld correct · best streak %lld · fastest %@",
    "문제마다 5분 · 빈칸은 0 · 크기가 다르면 다른 네모":
        "5 minutes a problem · blanks are 0 · a different size is a different box",
    "시간 종료. 네모는 %lld개입니다": "Time's up. There are %lld boxes",
    "%lld / %lld 정답 · 연속 %lld": "%lld / %lld correct · streak %lld",
    "나": "You",
    "상대": "Opponent",
    "둘 다 틀렸습니다. 네모는 %lld개입니다": "Both wrong. There are %lld boxes",
    "상대가 나가서 대결이 끝났습니다": "Your opponent left. The duel is over",
    "상대를 기다리는 중…": "Waiting for your opponent…",
    "한 판 더": "Play again",
    "난이도": "Level",
    "방 만들기": "Create room",
    "방코드로 입장": "Join with a code",
    "입장": "Join",
    "입장하면 방을 만든 사람이 고른 난이도로 시작합니다.": "You'll play at the level the host picked.",
    "방이 열렸습니다": "Room is open",
    "친구에게 이 코드를 보내주세요. 입장하는 즉시 첫 문제가 나옵니다.":
        "Send this code to a friend. The first problem appears as soon as they join.",
    "코드 공유하기": "Share code",
    "연결 중…": "Connecting…",
    "서버가 잠들어 있으면 깨우는 데 최대 1분 정도 걸릴 수 있어요.": "If the server is asleep it can take up to a minute to wake.",
    "매칭 완료": "Matched",
    "첫 문제를 받는 중입니다.": "Getting the first problem.",
    "서버에 연결할 수 없습니다. 잠시 후 다시 시도해 주세요.": "Can't reach the server. Please try again in a moment.",
    "서버와 연결이 끊어졌습니다.": "Lost the connection to the server.",
    "존재하지 않는 방 코드입니다.": "No room has that code.",
    "방이 가득 찼습니다.": "That room is full.",
    "알 수 없는 오류가 발생했습니다.": "Something went wrong.",
    "예시 · 타깃 넘버 5 → 네모 %lld개": "Example · target 5 → %lld boxes",
    "문제 판과 타깃 넘버": "Board and target",
    "정사각형 칸으로 된 판이 나옵니다. 일부 칸에는 숫자가 적혀 있고, 판 위에 타깃 넘버가 주어집니다.":
        "You get a grid of square cells. Some hold a number, and a target number is shown above.",
    "다르면 다른 네모": "Different means different",
    "제한 시간": "Time limit",
    "요령": "Tips",
    "숫자 하나짜리 네모부터 찾고, 두 칸, 세 칸으로 넓혀 가면 빠뜨리지 않습니다.":
        "Start with single-number boxes, then two cells, then three — you'll miss fewer.",
    "타깃 넘버를 만든 네모 옆에 빈 줄이 있으면, 그 줄까지 넓힌 네모도 정답입니다. 가장 많이 놓치는 곳입니다.":
        "If a matching box has a blank row or column beside it, the box stretched over that line counts too. That's the one people miss.",
    "%lld개": "%lld",
    "같은 문제를 각자 풉니다. 먼저 모두 만들고 없음을 누른 사람이 그 문제를 가져갑니다. 남아 있는데 없음을 누르면 그 문제에서 빠지고, 먼저 두 문제를 가져가면 이깁니다.":
        "You each work on the same problem. Whoever makes every box first and taps No more takes it. Tap No more while some are left and you're out of that problem. First to take two wins.",
    "같은 숫자를 품고 있어도 위치나 크기가 다르면 다른 네모입니다. 빈칸 쪽으로 넓힌 네모도 따로 만들어야 합니다.":
        "Boxes holding the same numbers are still different if their position or size differs — you need the ones stretched over blank cells too.",
    "네모 만들기에서 한 판 하자! 방코드: %@": "Play me in Make Boxes! Room code: %@",
    "놓친 네모": "Boxes you missed",
    "다 만들었으면 없음": "Make them all, then No more",
    "더 만들 네모가 없다고 생각하면 없음을 누릅니다. 정말 다 만들었으면 정답, 하나라도 남아 있었으면 오답입니다. 합이 틀린 네모를 만드는 것은 벌점이 없습니다.":
        "When you think there are none left, tap No more. If you really made them all you're right; if even one was left you're wrong. Making a box with the wrong sum costs nothing.",
    "더 만들 네모가 없으면 누르세요": "Tap when there are none left to make",
    "만든 네모 다시 보기": "Review your boxes",
    "문제마다 5분입니다. 없음은 한 번만 누를 수 있습니다.": "Five minutes a problem. You can tap No more only once.",
    "방을 만들어 코드를 공유하거나, 받은 코드로 입장하세요. 같은 문제에서 네모를 먼저 모두 만들고 없음을 누르면 그 문제를 가져갑니다. 두 문제를 먼저 가져가면 이깁니다.":
        "Create a room and share the code, or join with one. On the same problem, make every box first and tap No more to take it. First to take two wins.",
    "방코드로 친구와 빨리 만들기": "Race a friend with a room code",
    "상대가 %lld개에서 없음을 눌렀지만 더 있었습니다": "Your opponent tapped No more at %lld, but there were more",
    "상대가 먼저 모두 만들었습니다. 네모는 %lld개": "Your opponent made them all first. %lld boxes",
    "상대가 틀렸습니다. 천천히 찾아보세요": "Your opponent got it wrong. Take your time",
    "숫자를 더해 타깃 넘버가 되는 네모를 하나도 빠짐없이 만드는 게임입니다.":
        "Make every box whose numbers add up to the target, without missing one.",
    "승리! 먼저 두 문제를 가져갔습니다": "You win! First to take two problems",
    "시간 종료. %lld개를 못 만들었습니다": "Time's up. You missed %lld",
    "아직 %lld개가 남아 있었습니다": "There were still %lld left",
    "아직 %lld개가 남아 있었습니다. 이 문제에서는 빠집니다": "There were still %lld left. You're out of this problem",
    "없음": "No more",
    "없음으로 끝내기": "Finish with No more",
    "없음은 신중하게. 틀리면 상대는 남은 시간 동안 혼자 천천히 찾을 수 있습니다.":
        "Be careful with No more. If you're wrong, your opponent gets the rest of the clock alone.",
    "이미 찾은 네모입니다": "You already made that box",
    "정답! 네모 %lld개를 먼저 모두 만들었습니다": "Correct! You made all %lld boxes first",
    "정답! 네모 %lld개를 %@에 모두 만들었습니다": "Correct! You made all %lld boxes in %@",
    "오늘의 문제": "Daily puzzle",
    "모두에게 같은 한 문제 · 연속 %lld일": "Same puzzle for everyone · %lld-day streak",
    "완료 · %@ · 연속 %lld일": "Done · %@ · %lld-day streak",
    "내일 다시 도전": "Try again tomorrow",
    "내일 새 문제가 나옵니다": "A new puzzle comes tomorrow",
    "홈으로": "Home",
    "연속 %lld일": "%lld-day streak",
    "최고 기록!": "New best!",
    "날마다 모두에게 같은 보통 문제 하나가 나옵니다. 하루 한 번만 풀 수 있고, 매일 맞히면 연속 기록이 쌓입니다.":
        "Every day everyone gets the same Normal puzzle. You can play it once a day; solve it every day to build a streak.",
    "지금 네모의 합 %lld": "This box adds up to %lld",
    "찾았습니다! 지금까지 %lld개": "Got one! %lld so far",
    "찾은 네모": "Boxes made",
    "친구와 빨리 만들기": "Race a friend",
    "탈락": "Out",
    "판을 끌어서 합이 %lld인 네모를 만드세요": "Drag on the board to make boxes that add up to %lld",
    "판을 손가락으로 끌어 네모(정사각형과 직사각형 모두)를 만듭니다. 안에 든 숫자의 합이 타깃 넘버면 찾은 네모로 남습니다. 빈칸은 0이고, 한 칸은 톡 누르면 됩니다.":
        "Drag a finger across the board to make a box (square or rectangle). If its numbers add up to the target it stays as a found box. Blank cells are 0, and a single cell is just a tap.",
    "패배. 상대가 먼저 두 문제를 가져갔습니다": "You lose. Your opponent took two first",
    "합이 %lld입니다. 타깃 넘버가 아닙니다": "That adds up to %lld, not the target",
    "합이 타깃 넘버가 되는 네모를 모두 만들어 보세요": "Make every box that adds up to the target",
}


# 문구에 끼워 넣는 변수 중 문자열인 것
STRING_VARIABLES = {"code", "best", "clockText(result.seconds)", "clockText(model.clearTime ?? 0)"}


def catalog(entries):
    strings = {}
    for ko in sorted(entries):
        strings[ko] = {"localizations": {
            "en": {"stringUnit": {"state": "translated", "value": entries[ko]}},
            "ko": {"stringUnit": {"state": "translated", "value": ko if ko != "CFBundleDisplayName" else "네모 만들기"}},
        }}
    return json.dumps({"sourceLanguage": "ko", "strings": strings, "version": "1.0"},
                      ensure_ascii=False, indent=2) + "\n"


def used_keys():
    keys = set()
    for path in (APP / "Views").glob("*.swift"):
        for line in path.read_text().splitlines():
            code = line.split("//")[0]
            for literal in re.findall(r'"((?:[^"\\]|\\.)*)"', code):
                if not re.search(r"[가-힣]", literal):
                    continue
                key, depth, out, i = literal, 0, "", 0
                # \( ... ) → %lld
                while i < len(key):
                    if key.startswith("\\(", i):
                        depth, i, start = 1, i + 2, i + 2
                        while depth:
                            depth += {"(": 1, ")": -1}.get(key[i], 0)
                            i += 1
                        # 문자열 변수는 %@, 나머지(숫자)는 %lld
                        out += "%@" if key[start:i - 1] in STRING_VARIABLES else "%lld"
                    else:
                        out += key[i]
                        i += 1
                keys.add(out)
    return keys


if __name__ == "__main__":
    if "--check" in sys.argv:
        missing = sorted(used_keys() - set(STRINGS))
        unused = sorted(set(STRINGS) - used_keys())
        for key in missing:
            print("표에 없음:", key)
        for key in unused:
            print("코드에 없음:", key)
        sys.exit(1 if missing else 0)
    (APP / "Localizable.xcstrings").write_text(catalog(STRINGS))
    (APP / "InfoPlist.xcstrings").write_text(catalog({"CFBundleDisplayName": "Make Boxes"}))
    print(f"{len(STRINGS)}개 문구를 썼습니다")
