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
    # 공통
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
    "답 제출": "Submit answer",
    "지우기": "Delete",
    "다음 문제": "Next problem",
    "네모 %lld / %lld": "Box %lld / %lld",
    "만들 수 있는 네모가 없습니다": "No box makes the target",
    # 홈
    "네모 몇 개": "Count Boxes",
    "합이 타깃 넘버가 되는 네모를 모두 세어 보세요": "Count every box that adds up to the target",
    "규칙 보기": "Rules",
    "한 장으로 끝나는 규칙": "One page, that's all",
    "혼자 풀기": "Solo",
    "5분 안에, 답은 한 번만": "Five minutes, one answer",
    "온라인 대전": "Online",
    "방코드로 친구와 버저 대결": "Buzzer duel with a friend",
    "%lld / %lld 정답 · 최고 연속 %lld": "%lld / %lld correct · best streak %lld",
    "문제마다 5분 · 빈칸은 0 · 크기가 다르면 다른 네모":
        "5 minutes a problem · blanks are 0 · a different size is a different box",
    # 혼자 풀기
    "합이 %lld인 네모는 모두 몇 개일까요?": "How many boxes add up to %lld?",
    "정답! 네모는 %lld개": "Correct! %lld boxes",
    "오답. 네모는 %lld개입니다": "Wrong. There are %lld boxes",
    "시간 종료. 네모는 %lld개입니다": "Time's up. There are %lld boxes",
    "내 답 %lld": "Your answer %lld",
    "%lld / %lld 정답 · 연속 %lld": "%lld / %lld correct · streak %lld",
    # 대결
    "나": "You",
    "상대": "Opponent",
    "오답": "Wrong",
    "버저": "Buzz",
    "네모를 다 세었으면 버저를 누르세요": "Buzz in when you've counted them all",
    "틀렸습니다. 이 문제에는 다시 답할 수 없습니다": "Wrong. You can't answer this problem again",
    "상대가 틀렸습니다. 천천히 세어 보세요": "Your opponent got it wrong. Take your time",
    "%lld초 안에 답하세요": "Answer within %lld seconds",
    "상대가 답하는 중 · %lld초": "Opponent is answering · %llds",
    "상대가 맞혔습니다. 네모는 %lld개": "Your opponent got it. %lld boxes",
    "둘 다 틀렸습니다. 네모는 %lld개입니다": "Both wrong. There are %lld boxes",
    "승리! 먼저 두 문제를 맞혔습니다": "You win! First to two correct answers",
    "패배. 상대가 먼저 두 문제를 맞혔습니다": "You lose. Your opponent got two first",
    "내 답: %lld": "Your answer: %lld",
    "상대의 답: %lld": "Opponent's answer: %lld",
    "내 답: 시간 초과": "Your answer: out of time",
    "상대의 답: 시간 초과": "Opponent's answer: out of time",
    "상대가 나가서 대결이 끝났습니다": "Your opponent left. The duel is over",
    "상대를 기다리는 중…": "Waiting for your opponent…",
    "한 판 더": "Play again",
    # 온라인 로비
    "친구와 버저 대결": "Buzzer duel",
    "방을 만들어 코드를 공유하거나, 받은 코드로 입장하세요. 같은 문제를 보고 먼저 버저를 눌러 맞히는 대결입니다. 두 문제를 먼저 맞히면 이깁니다.":
        "Create a room and share the code, or join with one. You both see the same problem and race to buzz in with the right count. First to two wins.",
    "난이도": "Level",
    "방 만들기": "Create room",
    "방코드로 입장": "Join with a code",
    "입장": "Join",
    "입장하면 방을 만든 사람이 고른 난이도로 시작합니다.": "You'll play at the level the host picked.",
    "방이 열렸습니다": "Room is open",
    "친구에게 이 코드를 보내주세요. 입장하는 즉시 첫 문제가 나옵니다.":
        "Send this code to a friend. The first problem appears as soon as they join.",
    "코드 공유하기": "Share code",
    "네모 몇 개에서 버저 대결 하자! 방코드: %@": "Buzzer duel in Count Boxes! Room code: %@",
    "연결 중…": "Connecting…",
    "서버가 잠들어 있으면 깨우는 데 최대 1분 정도 걸릴 수 있어요.": "If the server is asleep it can take up to a minute to wake.",
    "매칭 완료": "Matched",
    "첫 문제를 받는 중입니다.": "Getting the first problem.",
    "서버에 연결할 수 없습니다. 잠시 후 다시 시도해 주세요.": "Can't reach the server. Please try again in a moment.",
    "서버와 연결이 끊어졌습니다.": "Lost the connection to the server.",
    "존재하지 않는 방 코드입니다.": "No room has that code.",
    "방이 가득 찼습니다.": "That room is full.",
    "알 수 없는 오류가 발생했습니다.": "Something went wrong.",
    # 규칙
    "숫자를 더해 타깃 넘버가 되는 네모가 모두 몇 개인지 맞히는 게임입니다.":
        "Work out how many boxes on the board add up to the target number.",
    "예시 · 타깃 넘버 5 → 네모 %lld개": "Example · target 5 → %lld boxes",
    "문제 판과 타깃 넘버": "Board and target",
    "정사각형 칸으로 된 판이 나옵니다. 일부 칸에는 숫자가 적혀 있고, 판 위에 타깃 넘버가 주어집니다.":
        "You get a grid of square cells. Some hold a number, and a target number is shown above.",
    "네모 찾기": "Finding boxes",
    "격자선을 따라 만든 네모(정사각형과 직사각형 모두) 가운데, 안에 든 숫자를 더하면 타깃 넘버가 되는 네모가 몇 개인지 셉니다. 빈칸은 0입니다.":
        "Among all boxes drawn along the grid lines (squares and rectangles alike), count the ones whose numbers add up to the target. Blank cells are 0.",
    "다르면 다른 네모": "Different means different",
    "같은 숫자를 품고 있어도 위치나 크기가 다르면 다른 네모입니다. 빈칸 쪽으로 넓힌 네모도 따로 셉니다.":
        "Boxes holding the same numbers still count separately if their position or size differs — including ones stretched over blank cells.",
    "제한 시간": "Time limit",
    "문제마다 5분입니다. 혼자 풀기에서는 답을 한 번만 낼 수 있습니다.": "Five minutes a problem. In Solo you get one answer.",
    "버저 대결": "Buzzer duel",
    "온라인 대전에서는 다 센 사람이 버저를 누르고 10초 안에 답합니다. 틀리면 그 문제에는 다시 답할 수 없고, 먼저 두 문제를 맞히면 이깁니다.":
        "Online, whoever finishes counting buzzes in and has 10 seconds to answer. Get it wrong and you're out of that problem. First to two correct answers wins.",
    "요령": "Tips",
    "숫자 하나짜리 네모부터 찾고, 두 칸, 세 칸으로 넓혀 가면 빠뜨리지 않습니다.":
        "Start with single-number boxes, then two cells, then three — you'll miss fewer.",
    "타깃 넘버를 만든 네모 옆에 빈 줄이 있으면, 그 줄까지 넓힌 네모도 정답입니다. 가장 많이 놓치는 곳입니다.":
        "If a matching box has a blank row or column beside it, the box stretched over that line counts too. That's the one people miss.",
    "버저는 신중하게. 틀리면 상대는 남은 시간 동안 혼자 천천히 셀 수 있습니다.":
        "Buzz carefully. If you're wrong, your opponent gets the rest of the clock alone.",
}


# 문구에 끼워 넣는 변수 중 문자열인 것
STRING_VARIABLES = {"code"}


def catalog(entries):
    strings = {}
    for ko in sorted(entries):
        strings[ko] = {"localizations": {
            "en": {"stringUnit": {"state": "translated", "value": entries[ko]}},
            "ko": {"stringUnit": {"state": "translated", "value": ko if ko != "CFBundleDisplayName" else "네모 몇 개"}},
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
    (APP / "InfoPlist.xcstrings").write_text(catalog({"CFBundleDisplayName": "Count Boxes"}))
    print(f"{len(STRINGS)}개 문구를 썼습니다")
