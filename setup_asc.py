import jwt, time, requests, json, os

p8_path = os.environ.get('ASC_KEY_PATH', 'C:/Users/Windows/Downloads/AuthKey_WDXGY9WX55.p8')
p8 = open(p8_path).read()
def tok():
    return jwt.encode({'iss': '2be0734f-943a-4d61-9dc9-5d9045c46fec', 'iat': int(time.time()) - 30, 'exp': int(time.time()) + 1200, 'aud': 'appstoreconnect-v1'}, p8, algorithm='ES256', headers={'kid': 'WDXGY9WX55'})
def h():
    return {'Authorization': 'Bearer ' + tok(), 'Content-Type': 'application/json'}

BASE = 'https://api.appstoreconnect.apple.com/v1'

def req(method, path, ok=(200, 201, 204), tries=6, **kw):
    url = path if path.startswith('http') else BASE + path
    r = None
    for i in range(tries):
        r = requests.request(method, url, headers=h(), **kw)
        if r.status_code in ok or r.status_code == 409:
            return r
        if r.status_code == 401:
            time.sleep(2)
            continue
        return r
    return r

APP_ID = os.environ.get('APP_ID', '')
if not APP_ID:
    raise SystemExit('Set APP_ID env to the SuperCameraAddress ASC app id')

# Resolve the editable IOS version
VERSION_ID = req('GET', f'/apps/{APP_ID}/appStoreVersions?filter[platform]=IOS&limit=1').json()['data'][0]['id']
print(f'Version: {VERSION_ID}')

# 1. Category (PHOTO_AND_VIDEO)
info_id = req('GET', f'/apps/{APP_ID}/appInfos').json()['data'][0]['id']
r = req('PATCH', f'/appInfos/{info_id}',
    json={'data': {'type': 'appInfos', 'id': info_id, 'relationships': {
        'primaryCategory': {'data': {'type': 'appCategories', 'id': 'PHOTO_AND_VIDEO'}}
    }}})
print(f'Category: {r.status_code}')

# 2. Age rating
ard = req('GET', f'/appInfos/{info_id}/ageRatingDeclaration').json()
if ard.get('data'):
    ar_id = ard['data']['id']
    r = req('PATCH', f'/ageRatingDeclarations/{ar_id}',
        json={'data': {'type': 'ageRatingDeclarations', 'id': ar_id, 'attributes': {
            'alcoholTobaccoOrDrugUseOrReferences': 'NONE', 'contests': 'NONE',
            'gamblingSimulated': 'NONE', 'horrorOrFearThemes': 'NONE',
            'matureOrSuggestiveThemes': 'NONE', 'medicalOrTreatmentInformation': 'NONE',
            'profanityOrCrudeHumor': 'NONE', 'sexualContentGraphicAndNudity': 'NONE',
            'sexualContentOrNudity': 'NONE', 'violenceCartoonOrFantasy': 'NONE',
            'violenceRealistic': 'NONE', 'violenceRealisticProlongedGraphicOrSadistic': 'NONE',
            'gunsOrOtherWeapons': 'NONE',
            'gambling': False, 'unrestrictedWebAccess': False, 'lootBox': False,
            'ageAssurance': False, 'healthOrWellnessTopics': False,
            'messagingAndChat': False, 'parentalControls': False,
            'advertising': False, 'userGeneratedContent': False
        }}})
    print(f'Age rating: {r.status_code}')
    if r.status_code not in (200, 204): print(r.text[:300])

# 3. Content rights
r = req('PATCH', f'/apps/{APP_ID}',
    json={'data': {'type': 'apps', 'id': APP_ID, 'attributes': {'contentRightsDeclaration': 'DOES_NOT_USE_THIRD_PARTY_CONTENT'}}})
print(f'Content rights: {r.status_code}')

# 4. Pricing (paid, JPY 400)
pp = None
for item in req('GET', f'/apps/{APP_ID}/appPricePoints?filter[territory]=JPN&limit=200').json().get('data', []):
    if item['attributes'].get('customerPrice') in ('400', '400.00', 400):
        pp = item['id']
        break
if not pp:
    raise SystemExit('Could not find JPY 400 price point')
print(f'JPY 400 price point: {pp}')
r = req('POST', '/appPriceSchedules',
    json={'data': {'type': 'appPriceSchedules', 'relationships': {
        'app': {'data': {'type': 'apps', 'id': APP_ID}},
        'baseTerritory': {'data': {'type': 'territories', 'id': 'JPN'}},
        'manualPrices': {'data': [{'type': 'appPrices', 'id': '${price1}'}]}
    }}, 'included': [{'type': 'appPrices', 'id': '${price1}', 'attributes': {'startDate': None},
        'relationships': {'appPricePoint': {'data': {'type': 'appPricePoints', 'id': pp}}}}]})
print(f'Pricing: {r.status_code}')
if r.status_code not in (200, 201): print(r.text[:200])

# 5. Review detail
r = req('POST', '/appStoreReviewDetails',
    data=json.dumps({'data': {'type': 'appStoreReviewDetails', 'attributes': {
        'contactFirstName': 'Tokyo', 'contactLastName': 'Nasu',
        'contactEmail': 'tokyonasu@yahoo.co.jp', 'contactPhone': '+81 80-2368-9194',
        'demoAccountRequired': False
    }, 'relationships': {'appStoreVersion': {'data': {'type': 'appStoreVersions', 'id': VERSION_ID}}}}}))
print(f'Review detail: {r.status_code}')
if r.status_code not in (200, 201, 409): print(r.text[:200])

# 6. Ensure ja + en-US localizations exist
for lc in ('ja', 'en-US'):
    req('POST', '/appStoreVersionLocalizations',
        json={'data': {'type': 'appStoreVersionLocalizations', 'attributes': {'locale': lc},
            'relationships': {'appStoreVersion': {'data': {'type': 'appStoreVersions', 'id': VERSION_ID}}}}})

ja_loc_id = None
en_loc_id = None
for loc in req('GET', f'/appStoreVersions/{VERSION_ID}/appStoreVersionLocalizations').json()['data']:
    if loc['attributes']['locale'] == 'ja':
        ja_loc_id = loc['id']
    if loc['attributes']['locale'] == 'en-US':
        en_loc_id = loc['id']
print(f'JA loc: {ja_loc_id}')
print(f'EN loc: {en_loc_id}')

# 7. JA description
ja_desc = ("写真に「全部入り」スタンプを焼き込むカメラアプリ。\n\n"
    "撮った写真に、住所・緯度経度・標高・方位・天候・最寄り施設・ミニ地図をまとめて重ねて保存します。"
    "用途に合わせてスタンプを切り替えられます。\n\n"
    "【4つのプリセット】\n"
    "・事故：日時・秒・緯度経度（高精度）・方位・改ざん検証ハッシュ\n"
    "・不動産：住所・最寄り駅・緯度経度・ミニ地図\n"
    "・防犯：日時・秒・住所・方位・ハッシュ\n"
    "・観光：住所・ランドマーク・天候・標高\n\n"
    "現場写真・物件確認・記録・旅行に。撮影場所を写真そのものに残せます。\n\n"
    "【主な機能】\n"
    "・住所＋緯度経度＋標高＋方位＋天候の自動オーバーレイ\n"
    "・最寄り施設（駅・公園・学校・病院など）を自動検出\n"
    "・撮影地点のミニ地図を焼き込み\n"
    "・改ざん検証用ハッシュ付き\n"
    "・広告なし・追跡なし")
ja_kw = "カメラ,住所,写真,GPS,位置情報,現場写真,標高,方位,天候,地図,ランドマーク,不動産"
if ja_loc_id:
    r = req('PATCH', f'/appStoreVersionLocalizations/{ja_loc_id}',
        json={'data': {'type': 'appStoreVersionLocalizations', 'id': ja_loc_id, 'attributes': {
            'description': ja_desc, 'keywords': ja_kw,
            'supportUrl': 'https://snarfnet.github.io/',
            'marketingUrl': 'https://snarfnet.github.io/',
            'promotionalText': '住所・緯度経度・標高・方位・天候・地図を写真に焼き込む全部入りカメラ。'
        }}})
    print(f'JA desc: {r.status_code}')
    if r.status_code not in (200, 204): print(r.text[:200])

# 8. EN description
en_desc = ("A camera app that stamps an all-in-one overlay onto your photos.\n\n"
    "Burns address, coordinates, altitude, compass heading, weather, nearby landmark "
    "and a mini map into every shot. Switch the stamp to match how you use it.\n\n"
    "[Four presets]\n"
    "- Accident: date, seconds, precise coordinates, heading, tamper-check hash\n"
    "- Real estate: address, nearest station, coordinates, mini map\n"
    "- Security: date, seconds, address, heading, hash\n"
    "- Tourism: address, landmark, weather, altitude\n\n"
    "Great for site documentation, property inspection, records and travel. "
    "Keep the location right inside the photo.\n\n"
    "[Features]\n"
    "- Auto overlay of address, coordinates, altitude, heading and weather\n"
    "- Nearby facility detection (stations, parks, schools, hospitals)\n"
    "- Mini map of the capture spot burned in\n"
    "- Tamper-check hash included\n"
    "- No ads, no tracking")
en_kw = "camera,address,photo,GPS,location,site,altitude,compass,weather,map,landmark,real estate"
if en_loc_id:
    r = req('PATCH', f'/appStoreVersionLocalizations/{en_loc_id}',
        json={'data': {'type': 'appStoreVersionLocalizations', 'id': en_loc_id, 'attributes': {
            'description': en_desc, 'keywords': en_kw,
            'supportUrl': 'https://snarfnet.github.io/',
            'marketingUrl': 'https://snarfnet.github.io/',
            'promotionalText': 'Stamp address, coordinates, altitude, heading, weather and a map onto your photos.'
        }}})
    print(f'EN desc: {r.status_code}')
    if r.status_code not in (200, 204): print(r.text[:200])

print('Done.')
