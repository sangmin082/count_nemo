#!/usr/bin/env python3
"""App Store 출시 준비: 스토어 정보·가격·판매 지역·스크린샷·미리보기/심사용 영상을 App Store Connect에 올린다.

심사 제출 자체는 하지 않는다. 끝나면 사람이 해야 할 일을 요약으로 남긴다.

    python3 scripts/release.py --bundle-id com.countnemo.game [--media DIR]

DIR에는 release 워크플로가 만든 screenshots/(xcresult 첨부)와 preview.mp4가 들어 있다.
환경 변수: ASC_KEY_ID, ASC_ISSUER_ID, ASC_KEY_PATH
"""

import argparse
import base64
import hashlib
import json
import pathlib
import re
import urllib.error
import urllib.request

import asc
from asc import ApiError

REPO = "https://github.com/sangmin082/count_nemo"
DOCS = REPO + "/blob/claude/laughing-rubin-gwu7o7/docs"
PRIVACY_URL = DOCS + "/privacy.md"
SUPPORT_URL = DOCS + "/support.md"
# 스토어의 '개발자 웹사이트'. AdMob이 이 도메인 루트의 app-ads.txt로 앱을 인증한다
MARKETING_URL = "https://sangmin082.github.io/"
COPYRIGHT = "2026 sangmin082"
# 팔지 않는 지역 (중국 본토)
EXCLUDED_TERRITORIES = {"CHN"}

LOCALES = {
    "ko": {
        "subtitle": "합이 맞는 네모를 모두 찾는 숫자 퍼즐",
        "promotionalText": "판을 끌어 네모를 만들고, 더 없으면 '없음'! 혼자서도, 친구와 온라인으로도.",
        "keywords": "퍼즐,숫자,네모,직사각형,두뇌,암산,수학,대전,온라인,두뇌훈련,사각형,덧셈",
        "description": """숫자가 적힌 판에서, 안에 든 숫자의 합이 '타깃 넘버'가 되는 네모를 모두 찾아 만드는 퍼즐입니다.

■ 규칙은 한 장
· 판을 손가락으로 끌면 네모가 만들어집니다.
· 네모 안 숫자의 합이 타깃 넘버와 같으면 성공. 빈칸은 0입니다.
· 크기나 위치가 다르면 다른 네모입니다.
· 더 만들 네모가 없다고 생각되면 '없음'을 누르세요. 남아 있었다면 오답!

■ 오늘의 문제
· 날마다 모두에게 같은 문제 하나, 매일 맞히면 연속 기록

■ 혼자 풀기
· 쉬움(4×4) · 보통(5×5) · 어려움(6×6)
· 문제마다 5분, 정답 수·연속 정답·최단 기록
· 막히면 힌트로 네모 하나를 확인할 수 있습니다.

■ 온라인 대전
· 방코드를 만들어 친구에게 알려 주면 바로 시작
· 같은 문제를 동시에 풀고, 먼저 다 만들고 '없음'을 맞힌 쪽이 문제를 가져갑니다.
· 두 문제를 먼저 따내면 승리

■ 광고와 결제
· 광고가 표시됩니다. '광고 제거'를 한 번 구매하면 모든 광고가 사라지고 힌트도 광고 없이 볼 수 있습니다.
· 계정 가입이 필요 없습니다.""",
    },
    "en-US": {
        "name": "Make Boxes",
        "subtitle": "Find every box that adds up",
        "promotionalText": "Drag to make boxes, then call None when there are no more. Play solo or race a friend online.",
        "keywords": "puzzle,number,rectangle,box,math,sum,brain,logic,grid,versus,online,addition",
        "description": """A number puzzle: on a grid of numbers, find and make every box whose numbers add up to the target.

RULES ON ONE PAGE
· Drag across the board to make a box.
· If the numbers inside add up to the target, you found one. Blanks count as 0.
· A different size or position is a different box.
· When you think there are no more, press None. If any were left, you're wrong!

DAILY PUZZLE
· The same puzzle for everyone each day — keep your streak going

SOLO
· Easy (4×4), Normal (5×5), Hard (6×6)
· 5 minutes a problem, with your record, streak and fastest time
· Stuck? A hint shows you one box.

ONLINE
· Make a room code and share it with a friend
· Both solve the same board; whoever makes them all and calls None first takes the problem.
· First to two problems wins

ADS AND PURCHASE
· The app shows ads. A one-time Remove Ads purchase removes all ads and gives hints without an ad.
· No account needed.""",
    },
}

REVIEW_NOTES = """No account or login is needed.

How to play: on the home screen tap "혼자 풀기" (Solo). Drag across the board to make a rectangle whose numbers add up to the target number (blank cells count as 0). Press "없음" (None) when there are no more rectangles.

Online ("온라인 대전"): two devices join the same room code. It needs a second device; solo play shows the same mechanic.

In-app purchase: "광고 제거" (Remove Ads, non-consumable) at the bottom of the home screen, with "구매 복원" (Restore purchase) next to it. Ads: a banner on the home screen, an interstitial every few problems, and a rewarded ad for the "힌트" (Hint) button in solo play.

The attached video shows a full solo round."""

# 스토어에 올릴 스크린샷 (UI 테스트가 남긴 이름), 보여 줄 순서대로
SCREENSHOTS = ["04-solo-making", "05-solo-complete", "09-daily", "07-solo-hard", "14-duel-making", "01-home"]
IAP_SCREENSHOT = "01-home"

AGE_RATING = {
    "alcoholTobaccoOrDrugUseOrReferences": "NONE", "contests": "NONE", "gamblingSimulated": "NONE",
    "gunsOrOtherWeapons": "NONE", "medicalOrTreatmentInformation": "NONE", "profanityOrCrudeHumor": "NONE",
    "sexualContentGraphicAndNudity": "NONE", "sexualContentOrNudity": "NONE", "horrorOrFearThemes": "NONE",
    "matureOrSuggestiveThemes": "NONE", "violenceCartoonOrFantasy": "NONE", "violenceRealistic": "NONE",
    "violenceRealisticProlongedGraphicOrSadistic": "NONE",
    "gambling": False, "unrestrictedWebAccess": False, "lootBox": False, "advertising": True,
    "ageAssurance": False, "healthOrWellnessTopics": False, "messagingAndChat": False,
    "parentalControls": False, "userGeneratedContent": False,
}

done, failed = [], []


def call(method, path, params=None, body=None):
    return asc.call(method, path, params, body, soft=True)


def step(label, fn):
    try:
        result = fn()
        done.append(label)
        print(f"완료: {label}")
        return result
    except ApiError as e:
        failed.append(label)
        print(f"::warning::{label} 실패: {str(e)[:500]}")
        if "associated" in str(e):
            for found in sorted(set(re.findall(r'"(?:code|detail)" : "([^"]+)"', str(e)))):
                print(f"  원인: {found}")
    except Exception as e:  # 한 단계가 죽어도 나머지는 계속한다
        failed.append(label)
        print(f"::warning::{label} 실패: {type(e).__name__}: {str(e)[:300]}")
    return None


def ref(kind, ident):
    return {"data": {"type": kind, "id": ident}}


# ---------------------------------------------------------------- 파일 올리기

def upload(kind, attributes, relationships, path):
    """예약 → 조각 올리기 → 확정"""
    data = path.read_bytes()
    made = call("POST", f"/v1/{kind}", body={"data": {
        "type": kind,
        "attributes": {"fileName": path.name, "fileSize": len(data), **attributes},
        "relationships": relationships,
    }})["data"]
    for op in made["attributes"]["uploadOperations"]:
        req = urllib.request.Request(op["url"], data=data[op["offset"]:op["offset"] + op["length"]],
                                     method=op["method"])
        for header in op.get("requestHeaders") or []:
            req.add_header(header["name"], header["value"])
        try:
            urllib.request.urlopen(req).read()
        except urllib.error.HTTPError as e:
            raise ApiError(f"{path.name} 올리기 실패 ({e.code})")
    call("PATCH", f"/v1/{kind}/{made['id']}", body={"data": {
        "type": kind, "id": made["id"],
        "attributes": {"uploaded": True, "sourceFileChecksum": hashlib.md5(data).hexdigest()},
    }})
    return made["id"]


def find_screenshot(media, name):
    """xcresult 첨부에서 이름이 name으로 시작하는 PNG"""
    folder = media / "screenshots"
    manifest = folder / "manifest.json"
    if manifest.exists():
        for test in json.loads(manifest.read_text()):
            for item in test.get("attachments", []):
                if (item.get("suggestedHumanReadableName") or "").startswith(name):
                    return folder / item["exportedFileName"]
    for path in sorted(folder.glob(f"{name}*.png")):
        return path
    return None


# ---------------------------------------------------------------- 단계들

def project_version():
    """Xcode 프로젝트의 MARKETING_VERSION"""
    text = (pathlib.Path(__file__).resolve().parent.parent / "CountNemo.xcodeproj/project.pbxproj").read_text()
    return re.search(r"MARKETING_VERSION = ([0-9.]+);", text).group(1)


WHATS_NEW = {
    "ko": "· 오늘의 문제: 날마다 모두에게 같은 한 문제, 연속 기록\n"
          "· 다 만든 시간과 난이도별 최단 기록\n"
          "· 네모를 만들 때 판에 바로 보이는 효과 (찾은 네모는 반짝, 틀린 합은 점선)\n"
          "· 광고 제거 구매",
    "en-US": "· Daily puzzle: the same puzzle for everyone each day, with a streak\n"
             "· Clear time and your fastest time for each level\n"
             "· Instant feedback on the board (found boxes flash, wrong sums show dashed)\n"
             "· Remove Ads purchase",
}


def editable_version(app_id):
    wanted = project_version()
    versions = call("GET", f"/v1/apps/{app_id}/appStoreVersions",
                    {"filter[platform]": "IOS", "limit": 20})["data"]
    live = ("READY_FOR_SALE", "READY_FOR_DISTRIBUTION")
    if versions and all((v["attributes"].get("appVersionState") or v["attributes"].get("appStoreState")) in live
                        or v["attributes"].get("versionString") != wanted for v in versions) \
            and not any(v["attributes"].get("versionString") == wanted for v in versions):
        # 판매 중인 버전만 있으면 프로젝트 버전으로 새 버전을 연다
        print(f"새 버전 {wanted}을(를) 만듭니다")
        return call("POST", "/v1/appStoreVersions", body={"data": {
            "type": "appStoreVersions",
            "attributes": {"platform": "IOS", "versionString": wanted},
            "relationships": {"app": ref("apps", app_id)},
        }})["data"]
    states = ("PREPARE_FOR_SUBMISSION", "DEVELOPER_REJECTED", "REJECTED", "METADATA_REJECTED", "INVALID_BINARY")
    for version in versions:
        state = version["attributes"].get("appVersionState") or version["attributes"].get("appStoreState")
        if state in states:
            return version
    if versions:
        raise ApiError(f"고칠 수 있는 버전이 없습니다 (상태 {versions[0]['attributes'].get('appStoreState')})")
    return call("POST", "/v1/appStoreVersions", body={"data": {
        "type": "appStoreVersions",
        "attributes": {"platform": "IOS", "versionString": wanted},
        "relationships": {"app": ref("apps", app_id)},
    }})["data"]


def set_marketing_url(app_id):
    """개발자 웹사이트 URL만 넣는다. 심사 중이거나 판매 중인 버전에도 시도한다"""
    versions = call("GET", f"/v1/apps/{app_id}/appStoreVersions", {"filter[platform]": "IOS", "limit": 20})["data"]
    for version in versions:
        state = version["attributes"].get("appVersionState") or version["attributes"].get("appStoreState")
        if state in ("READY_FOR_SALE", "READY_FOR_DISTRIBUTION", "WAITING_FOR_REVIEW", "IN_REVIEW",
                     "PENDING_DEVELOPER_RELEASE", "REPLACED_WITH_NEW_VERSION", "REMOVED_FROM_SALE"):
            continue  # 판매·심사 중인 버전은 바꿀 수 없다
        locs = call("GET", f"/v1/appStoreVersions/{version['id']}/appStoreVersionLocalizations", {"limit": 50})["data"]
        for loc in locs:
            if loc["attributes"].get("marketingUrl") == MARKETING_URL:
                continue
            call("PATCH", f"/v1/appStoreVersionLocalizations/{loc['id']}", body={"data": {
                "type": "appStoreVersionLocalizations", "id": loc["id"],
                "attributes": {"marketingUrl": MARKETING_URL}}})
        urls = {loc["attributes"]["locale"]: loc["attributes"].get("marketingUrl") for loc in call(
            "GET", f"/v1/appStoreVersions/{version['id']}/appStoreVersionLocalizations", {"limit": 50})["data"]}
        print(f"버전 {version['attributes'].get('versionString')} ({state}): 개발자 웹사이트 {urls}")


def set_version_texts(version_id, is_update=False):
    """버전 현지화(설명·키워드·지원 URL). 돌려주는 값: locale → 현지화 ID"""
    existing = {loc["attributes"]["locale"]: loc["id"] for loc in call(
        "GET", f"/v1/appStoreVersions/{version_id}/appStoreVersionLocalizations", {"limit": 50})["data"]}
    ids = {}
    for locale, text in LOCALES.items():
        attributes = {"description": text["description"], "keywords": text["keywords"],
                      **({"whatsNew": WHATS_NEW[locale]} if is_update else {}),
                      "promotionalText": text["promotionalText"], "supportUrl": SUPPORT_URL,
                      "marketingUrl": MARKETING_URL}
        # 계정의 기본 한국어 로케일이 ko가 아니라 ko-KR로 잡혀 있을 수도 있다
        match = next((key for key in existing if key == locale or key.split("-")[0] == locale), None)

        def apply(locale=locale, attributes=attributes, match=match):
            if match:
                call("PATCH", f"/v1/appStoreVersionLocalizations/{existing[match]}", body={"data": {
                    "type": "appStoreVersionLocalizations", "id": existing[match], "attributes": attributes}})
                return existing[match]
            return call("POST", "/v1/appStoreVersionLocalizations", body={"data": {
                "type": "appStoreVersionLocalizations",
                "attributes": {"locale": locale, **attributes},
                "relationships": {"appStoreVersion": ref("appStoreVersions", version_id)},
            }})["data"]["id"]

        ids[locale] = step(f"스토어 설명({locale})", apply)
    return ids


def set_app_info(app_id):
    infos = call("GET", f"/v1/apps/{app_id}/appInfos")["data"]
    info = next((i for i in infos if (i["attributes"].get("state") or i["attributes"].get("appStoreState"))
                 not in ("READY_FOR_DISTRIBUTION", "READY_FOR_SALE")), infos[0])
    info_id = info["id"]

    step("카테고리(게임 › 퍼즐·보드)", lambda: call("PATCH", f"/v1/appInfos/{info_id}", body={"data": {
        "type": "appInfos", "id": info_id,
        "relationships": {
            "primaryCategory": ref("appCategories", "GAMES"),
            "primarySubcategoryOne": ref("appCategories", "GAMES_PUZZLE"),
            "primarySubcategoryTwo": ref("appCategories", "GAMES_BOARD"),
        }}}))

    def localizations():
        locs = call("GET", f"/v1/appInfos/{info_id}/appInfoLocalizations", {"limit": 50})["data"]
        for loc in locs:
            locale = loc["attributes"]["locale"]
            text = LOCALES.get(locale) or LOCALES.get(locale.split("-")[0])
            if not text:
                continue
            attributes = {"subtitle": text["subtitle"], "privacyPolicyUrl": PRIVACY_URL}
            if "name" in text:
                attributes["name"] = text["name"]
            try:
                call("PATCH", f"/v1/appInfoLocalizations/{loc['id']}", body={"data": {
                    "type": "appInfoLocalizations", "id": loc["id"], "attributes": attributes}})
            except ApiError:
                # 영어 이름이 이미 쓰이고 있으면 이름만 빼고 다시
                if "name" not in attributes:
                    raise
                attributes.pop("name")
                call("PATCH", f"/v1/appInfoLocalizations/{loc['id']}", body={"data": {
                    "type": "appInfoLocalizations", "id": loc["id"], "attributes": attributes}})
                print(f"::warning::{locale} 앱 이름 '{text['name']}'은 쓸 수 없어 기존 이름을 둡니다")
    step("부제·개인정보 처리방침 URL", localizations)

    def age_rating():
        declaration = call("GET", f"/v1/appInfos/{info_id}/ageRatingDeclaration")["data"]
        attributes = dict(AGE_RATING)
        for _ in range(len(AGE_RATING) + 20):
            try:
                call("PATCH", f"/v1/ageRatingDeclarations/{declaration['id']}", body={"data": {
                    "type": "ageRatingDeclarations", "id": declaration["id"], "attributes": attributes}})
                return
            except ApiError as e:
                text = str(e)
                # 새로 생긴 필수 항목은 '아니오'로 채우고, 이 API 버전에 없는 항목은 빼고 다시 보낸다
                required = [key for key in re.findall(r"value for the attribute '(\w+)'", text)
                            if key not in attributes]
                unknown = [key for key in attributes if re.search(rf"['\"/]{key}['\"]", text)]
                if required:
                    for key in required:
                        attributes[key] = False
                elif unknown:
                    for key in unknown:
                        # 예/아니오로 넣었는데 틀렸다면 단계형 항목이다
                        if attributes[key] is False and key not in AGE_RATING:
                            attributes[key] = "NONE"
                        else:
                            attributes.pop(key)
                else:
                    raise
        raise ApiError("연령 등급 항목을 맞추지 못했습니다")
    step("연령 등급 설문(해당 없음, 광고 있음)", age_rating)


def set_free_price(app_id):
    points = call("GET", f"/v1/apps/{app_id}/appPricePoints", {"filter[territory]": "KOR", "limit": 200})["data"]
    free = next(p for p in points if float(p["attributes"]["customerPrice"]) == 0)
    call("POST", "/v1/appPriceSchedules", body={
        "data": {"type": "appPriceSchedules", "relationships": {
            "app": ref("apps", app_id),
            "baseTerritory": ref("territories", "KOR"),
            "manualPrices": {"data": [{"type": "appPrices", "id": "${price}"}]},
        }},
        "included": [{"type": "appPrices", "id": "${price}", "attributes": {"startDate": None},
                      "relationships": {"appPricePoint": ref("appPricePoints", free["id"])}}],
    })


def territory_of(item):
    """territoryAvailability가 가리키는 지역 코드"""
    linked = ((item.get("relationships") or {}).get("territory") or {}).get("data")
    if linked:
        return linked["id"]
    try:
        raw = item["id"] + "=" * (-len(item["id"]) % 4)
        return json.loads(base64.b64decode(raw)).get("t")
    except Exception:
        return None


def set_availability(app_id, territories):
    """전 지역에서 팔되 EXCLUDED_TERRITORIES는 뺀다"""
    try:
        call("GET", f"/v1/apps/{app_id}/appAvailabilityV2")
        exists = True
    except ApiError:
        exists = False
    if not exists:
        call("POST", "/v2/appAvailabilities", body={
            "data": {"type": "appAvailabilities", "attributes": {"availableInNewTerritories": True},
                     "relationships": {
                         "app": ref("apps", app_id),
                         "territoryAvailabilities": {"data": [
                             {"type": "territoryAvailabilities", "id": "${" + t + "}"} for t in territories]},
                     }},
            "included": [{"type": "territoryAvailabilities", "id": "${" + t + "}",
                          "attributes": {"available": t not in EXCLUDED_TERRITORIES},
                          "relationships": {"territory": ref("territories", t)}} for t in territories],
        })
    # 만들어진 뒤의 실제 상태를 읽어서, 빠져야 할 지역이 켜져 있으면 끈다
    items = call("GET", f"/v2/appAvailabilities/{app_id}/territoryAvailabilities",
                 {"limit": 200, "include": "territory"})["data"]
    seen = set()
    for item in items:
        code = territory_of(item)
        if code in EXCLUDED_TERRITORIES:
            seen.add(code)
            if item["attributes"].get("available"):
                call("PATCH", f"/v1/territoryAvailabilities/{item['id']}", body={"data": {
                    "type": "territoryAvailabilities", "id": item["id"], "attributes": {"available": False}}})
    missing = EXCLUDED_TERRITORIES - seen
    if missing:
        raise ApiError(f"판매 지역 목록에서 {sorted(missing)}을(를) 확인하지 못했습니다 — 웹에서 확인해 주세요")
    after = call("GET", f"/v2/appAvailabilities/{app_id}/territoryAvailabilities",
                 {"limit": 200, "include": "territory"})["data"]
    on = [territory_of(i) for i in after if i["attributes"].get("available")]
    if EXCLUDED_TERRITORIES & set(on):
        raise ApiError("중국 본토가 아직 판매 지역에 있습니다")
    print(f"판매 지역 {len(on)}곳, 제외: {sorted(EXCLUDED_TERRITORIES)}")


def find_iap(app_id, bundle_id):
    found = call("GET", f"/v1/apps/{app_id}/inAppPurchasesV2",
                 {"filter[productId]": bundle_id + asc.REMOVE_ADS_ID_SUFFIX, "limit": 10})["data"]
    if not found:
        raise ApiError("광고 제거 인앱결제가 없습니다 (TestFlight 워크플로가 만든다)")
    return found[0]["id"]


def set_iap_availability(iap, territories):
    call("POST", "/v1/inAppPurchaseAvailabilities", body={"data": {
        "type": "inAppPurchaseAvailabilities",
        "attributes": {"availableInNewTerritories": True},
        "relationships": {
            "inAppPurchase": ref("inAppPurchases", iap),
            "availableTerritories": {"data": [{"type": "territories", "id": t}
                                              for t in territories if t not in EXCLUDED_TERRITORIES]},
        }}})


def set_iap_review(iap, media):
    call("PATCH", f"/v2/inAppPurchases/{iap}", body={"data": {
        "type": "inAppPurchases", "id": iap,
        "attributes": {"reviewNote": "The purchase button \"광고 제거\" (Remove Ads) is at the bottom of the home "
                                     "screen, next to \"구매 복원\" (Restore purchase). It removes all ads."}}})
    if media is None:
        return
    shot = find_screenshot(media, IAP_SCREENSHOT)
    if shot is None:
        raise ApiError(f"스크린샷 {IAP_SCREENSHOT}이 없습니다")
    try:
        old = call("GET", f"/v2/inAppPurchases/{iap}/appStoreReviewScreenshot")["data"]
        if old:
            call("DELETE", f"/v1/inAppPurchaseAppStoreReviewScreenshots/{old['id']}")
    except ApiError:
        pass
    upload("inAppPurchaseAppStoreReviewScreenshots", {},
           {"inAppPurchaseV2": ref("inAppPurchases", iap)}, shot)


def attach_build(app_id, version_id):
    wanted = call("GET", f"/v1/appStoreVersions/{version_id}")["data"]["attributes"]["versionString"]
    builds = call("GET", "/v1/builds", {"filter[app]": app_id, "filter[processingState]": "VALID",
                                        "filter[preReleaseVersion.version]": wanted,
                                        "sort": "-uploadedDate", "limit": 5})["data"]
    if not builds:
        raise ApiError("처리가 끝난 빌드가 없습니다")
    build = builds[0]
    call("PATCH", f"/v1/appStoreVersions/{version_id}/relationships/build", body=ref("builds", build["id"]))
    print(f"빌드 {build['attributes'].get('version')}을 붙였습니다")


def contact_from_other_apps(version_id):
    """같은 계정의 다른 앱에 저장된 심사 연락처를 가져온다(로그에는 찍지 않는다)"""
    keys = ("contactFirstName", "contactLastName", "contactPhone", "contactEmail")
    try:
        for app in call("GET", "/v1/apps", {"limit": 50})["data"]:
            for version in call("GET", f"/v1/apps/{app['id']}/appStoreVersions", {"limit": 5})["data"]:
                if version["id"] == version_id:
                    continue
                try:
                    found = call("GET", f"/v1/appStoreVersions/{version['id']}/appStoreReviewDetail")["data"]
                except ApiError:
                    continue
                if found and found["attributes"].get("contactPhone"):
                    print("심사 연락처는 계정의 다른 앱에 저장된 것을 그대로 씁니다")
                    return {key: found["attributes"][key] for key in keys if found["attributes"].get(key)}
    except ApiError:
        pass
    return {}


def set_review_detail(version_id, media):
    try:
        detail = call("GET", f"/v1/appStoreVersions/{version_id}/appStoreReviewDetail")["data"]
    except ApiError:
        detail = None
    attributes = {"demoAccountRequired": False, "notes": REVIEW_NOTES}
    if detail:
        call("PATCH", f"/v1/appStoreReviewDetails/{detail['id']}", body={"data": {
            "type": "appStoreReviewDetails", "id": detail["id"], "attributes": attributes}})
        detail_id = detail["id"]
    else:
        # 연락처의 이름·이메일은 계정 소유자 것으로 채운다(로그에는 찍지 않는다). 전화번호는 웹에서 넣어야 한다
        users = call("GET", "/v1/users", {"limit": 200})["data"]
        owner = next((u["attributes"] for u in users if "ACCOUNT_HOLDER" in (u["attributes"].get("roles") or [])),
                     None)
        if owner:
            attributes.update({"contactFirstName": owner.get("firstName"), "contactLastName": owner.get("lastName"),
                               "contactEmail": owner.get("username")})
        attributes.update(contact_from_other_apps(version_id))
        if not attributes.get("contactPhone"):
            raise ApiError("심사 연락처 전화번호가 필요합니다 — App Store Connect의 '앱 심사 정보'에 연락처를 "
                           "한 번 저장한 뒤 이 워크플로를 다시 실행하면 메모와 영상이 첨부됩니다")
        detail_id = call("POST", "/v1/appStoreReviewDetails", body={"data": {
            "type": "appStoreReviewDetails", "attributes": attributes,
            "relationships": {"appStoreVersion": ref("appStoreVersions", version_id)},
        }})["data"]["id"]
    video = media / "preview.mp4" if media else None
    if video and video.exists():
        for old in call("GET", f"/v1/appStoreReviewDetails/{detail_id}/appStoreReviewAttachments")["data"]:
            call("DELETE", f"/v1/appStoreReviewAttachments/{old['id']}")
        upload("appStoreReviewAttachments", {},
               {"appStoreReviewDetail": ref("appStoreReviewDetails", detail_id)}, video)
        print("심사용 영상을 심사 메모에 첨부했습니다")


def media_set(localization_id, kind, type_key, type_value, child):
    """스크린샷/미리보기 세트를 찾거나 만들고, 안에 든 것을 비운다"""
    sets = call("GET", f"/v1/appStoreVersionLocalizations/{localization_id}/{kind}", {"limit": 50})["data"]
    current = next((s for s in sets if s["attributes"].get(type_key) == type_value), None)
    if current is None:
        return call("POST", f"/v1/{kind}", body={"data": {
            "type": kind, "attributes": {type_key: type_value},
            "relationships": {"appStoreVersionLocalization": ref("appStoreVersionLocalizations", localization_id)},
        }})["data"]["id"]
    for old in call("GET", f"/v1/{kind}/{current['id']}/{child}", {"limit": 50})["data"]:
        call("DELETE", f"/v1/{child}/{old['id']}")
    return current["id"]


def upload_screenshots(localization_id, media):
    set_id = media_set(localization_id, "appScreenshotSets", "screenshotDisplayType", "APP_IPHONE_67",
                       "appScreenshots")
    count = 0
    for name in SCREENSHOTS:
        shot = find_screenshot(media, name)
        if shot is None:
            print(f"::warning::스크린샷 {name}이 없어 건너뜁니다")
            continue
        upload("appScreenshots", {}, {"appScreenshotSet": ref("appScreenshotSets", set_id)}, shot)
        count += 1
    if count == 0:
        raise ApiError("올릴 스크린샷이 없습니다")
    print(f"스크린샷 {count}장")


def upload_preview(localization_id, media):
    video = media / "preview.mp4"
    if not video.exists():
        raise ApiError("preview.mp4가 없습니다")
    set_id = media_set(localization_id, "appPreviewSets", "previewType", "IPHONE_67", "appPreviews")
    upload("appPreviews", {"mimeType": "video/mp4"}, {"appPreviewSet": ref("appPreviewSets", set_id)}, video)


def report_media(localization_id):
    """올린 스크린샷·미리보기를 애플이 처리했는지 본다"""
    for kind, child in (("appScreenshotSets", "appScreenshots"), ("appPreviewSets", "appPreviews")):
        for group in call("GET", f"/v1/appStoreVersionLocalizations/{localization_id}/{kind}", {"limit": 50})["data"]:
            states = []
            for item in call("GET", f"/v1/{kind}/{group['id']}/{child}", {"limit": 50})["data"]:
                delivery = item["attributes"].get("assetDeliveryState") or {}
                states.append(delivery.get("state") or "?")
                for error in delivery.get("errors") or []:
                    print(f"::warning::{child} 처리 오류: {error}")
            print(f"{child}: {states}")


def submit_iap(iap):
    state = call("GET", f"/v2/inAppPurchases/{iap}")["data"]["attributes"].get("state")
    print(f"인앱결제 상태: {state}")
    if state in ("WAITING_FOR_REVIEW", "IN_REVIEW", "APPROVED"):
        return
    call("POST", "/v1/inAppPurchaseSubmissions", body={"data": {
        "type": "inAppPurchaseSubmissions",
        "relationships": {"inAppPurchaseV2": ref("inAppPurchases", iap)}}})


def submit_version(app_id, version_id):
    open_states = "READY_FOR_REVIEW,UNRESOLVED_ISSUES"
    current = call("GET", "/v1/reviewSubmissions",
                   {"filter[app]": app_id, "filter[state]": open_states, "filter[platform]": "IOS"})["data"]
    if current:
        submission = current[0]["id"]
    else:
        submission = call("POST", "/v1/reviewSubmissions", body={"data": {
            "type": "reviewSubmissions", "attributes": {"platform": "IOS"},
            "relationships": {"app": ref("apps", app_id)}}})["data"]["id"]
    items = call("GET", f"/v1/reviewSubmissions/{submission}/items", {"limit": 50})["data"]
    if not items:
        call("POST", "/v1/reviewSubmissionItems", body={"data": {
            "type": "reviewSubmissionItems",
            "relationships": {"reviewSubmission": ref("reviewSubmissions", submission),
                              "appStoreVersion": ref("appStoreVersions", version_id)}}})
    result = call("PATCH", f"/v1/reviewSubmissions/{submission}", body={"data": {
        "type": "reviewSubmissions", "id": submission, "attributes": {"submitted": True}}})
    print(f"심사 제출 상태: {result['data']['attributes'].get('state')}")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--bundle-id", required=True)
    parser.add_argument("--media", help="screenshots/와 preview.mp4가 든 폴더")
    parser.add_argument("--submit", action="store_true", help="준비가 끝나면 심사에 제출한다")
    args = parser.parse_args()
    media = pathlib.Path(args.media) if args.media else None

    app = asc.find_app(args.bundle_id)
    if app is None:
        raise SystemExit("::error::App Store Connect에 앱이 없습니다")
    app_id = app["id"]

    step("개발자 웹사이트 URL(app-ads.txt 인증용)", lambda: set_marketing_url(app_id))
    version = step(f"버전 {project_version()} 준비", lambda: editable_version(app_id))
    territories = step("지역 목록", lambda: [t["id"] for t in call("GET", "/v1/territories", {"limit": 200})["data"]])

    step("콘텐츠 권리(제3자 콘텐츠 없음)", lambda: call("PATCH", f"/v1/apps/{app_id}", body={"data": {
        "type": "apps", "id": app_id,
        "attributes": {"contentRightsDeclaration": "DOES_NOT_USE_THIRD_PARTY_CONTENT"}}}))
    step("가격(무료)", lambda: set_free_price(app_id))
    if territories:
        step("판매 지역(중국 본토 제외)", lambda: set_availability(app_id, territories))
    set_app_info(app_id)

    iap = step("광고 제거 인앱결제 찾기", lambda: find_iap(app_id, args.bundle_id))
    if iap and territories:
        step("인앱결제 판매 지역(중국 본토 제외)", lambda: set_iap_availability(iap, territories))
    if iap:
        step("인앱결제 심사 메모·스크린샷", lambda: set_iap_review(iap, media))

    if version:
        version_id = version["id"]
        step("저작권 표시", lambda: call("PATCH", f"/v1/appStoreVersions/{version_id}", body={"data": {
            "type": "appStoreVersions", "id": version_id, "attributes": {"copyright": COPYRIGHT}}}))
        is_update = version["attributes"].get("versionString") != "1.0"
        localizations = set_version_texts(version_id, is_update)
        step("빌드 연결", lambda: attach_build(app_id, version_id))
        step("개발자 웹사이트 확인", lambda: set_marketing_url(app_id))
        step("심사 메모·심사용 영상 첨부", lambda: set_review_detail(version_id, media))
        # 스크린샷과 미리보기는 기본 언어(한국어)에만 올린다. 다른 언어는 기본 언어 것을 그대로 쓴다
        if media and localizations.get("ko"):
            step("스크린샷(6.9형)", lambda: upload_screenshots(localizations["ko"], media))
            step("앱 미리보기 영상", lambda: upload_preview(localizations["ko"], media))

    if version:
        ko = localizations.get("ko")
        if ko:
            step("스크린샷·미리보기 처리 상태", lambda: report_media(ko))
        if args.submit:
            if iap:
                step("인앱결제 심사 제출", lambda: submit_iap(iap))
            step("앱 버전 심사 제출", lambda: submit_version(app_id, version_id))

    lines = ["## App Store 출시 준비", "", f"앱 ID {app_id}", "", "### 끝난 것"]
    lines += [f"- {label}" for label in done]
    if failed:
        lines += ["", "### 실패한 것 (로그의 경고 참고)"] + [f"- {label}" for label in failed]
    lines += [
        "", "### 웹에서 직접 해야 하는 것 (API로 못 함)",
        "- **앱이 수집하는 개인정보**(App Privacy) 설문 — 광고 SDK 항목 표시",
        "- **심사 연락처 전화번호** (앱 심사 정보)",
        "- **유료 앱 계약·세금·은행 정보** (인앱결제를 팔려면 필요)",
        "- 내용을 확인한 뒤 **심사에 추가 → 제출** (인앱결제도 함께 선택)",
    ]
    asc.summary("\n".join(lines))


if __name__ == "__main__":
    main()
