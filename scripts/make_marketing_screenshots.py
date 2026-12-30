#!/usr/bin/env python3
"""앱스토어 마케팅 스크린샷 생성 — HTML 조판 → 헤드리스 Chrome 렌더링.

    python3 scripts/make_marketing_screenshots.py ko
    python3 scripts/make_marketing_screenshots.py en
    python3 scripts/make_marketing_screenshots.py ja

원본은 docs/screenshots/raw-<lang>/ 의 시뮬레이터 캡처(1320x2868)를 쓰고,
결과는 docs/screenshots/marketing-<lang>/ (ko·en·ja) 또는 marketing/<로케일>/ (그 밖의 언어) 에 **제출 규격 1242x2688 그대로** 나온다.
리사이즈가 아니라 캔버스 자체가 그 크기라서 글자가 뭉개지지 않는다.

다음 릴리즈 때는 원본만 다시 찍어 이 스크립트를 그대로 돌리면 된다.
"""
import subprocess, sys, pathlib, tempfile

ROOT   = pathlib.Path(__file__).resolve().parent.parent
CHROME = "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
# 평소 쓰는 Chrome 이 켜져 있으면 기본 프로필을 두고 다투다 멈춘다 — 따로 쓴다
PROFILE = pathlib.Path(tempfile.gettempdir()) / "burningparchment-marketing-chrome"
W, H   = 1242, 2688          # App Store Connect 제출 규격

# 앱의 색을 그대로 쓴다 — 마케팅 이미지가 앱과 다른 세계처럼 보이면 안 된다.
CREAM, CREAM_INK, CREAM_SUB = "#f5efe2", "#241c12", "#7a6a55"
NIGHT, NIGHT_INK, NIGHT_SUB = "#100d08", "#f3ece0", "#8a7a66"
BEZEL,  BEZEL_EDGE          = "#17140f", "#3b332a"

# (파일명, 레이아웃, 어두운 배경인가, 헤드라인, 서브카피, crop)
#
# crop 은 "화면 위에서부터 이만큼만 남긴다"는 비율이다. 회고 책처럼 내용이
# 화면 위쪽에만 있고 아래가 텅 빈 화면은, 그대로 넣으면 검은 여백이 절반을
# 차지한다. 위쪽만 잘라 크게 보여주고 아랫단은 캔버스 밖으로 흘려보낸다.
SHOTS = {
 "ko": [
  ("01-week-dark.png",     "hero-bleed",  False, "취침까지 남은 시간이<br>타들어갑니다", "폰을 열면 오늘이 얼마나 남았는지 바로 보여요",        None),
  ("02-blowout-dark.png",  "close-up",     True,  "자기 전에 후,<br>하루를 불어 끄세요", "다 타지 않은 조각은 달력에 남아요",  None),
  ("03-urn-dark.png",      "left-text",   False, "하루의 끝은<br>재로 남습니다",         "적어 둔 것들이 그 주 항아리에 쌓여요", None),
  ("04-flow-light.png",    "hero-bleed",  True,  "시간을 어디에 썼는지",                 "분포 그래프와 잔불 달력으로 한눈에",  None),
  ("05-book-dark.png",     "top-crop",    False, "지난 재를 다시 읽어보세요",            "양피지 위에 남긴 한 줄들",            0.58),
  ("06-settings-dark.png", "flat-rotate", False, "취침 시간부터<br>화면 테마까지",       "당신에게 맞게 맞춰 쓰세요",           None),
  # ── 프로 ──
  ("07-theme-dark.png",    "hero-bleed",  True,  "불꽃의 빛깔을<br>골라 보세요",         "프로 테마 · 달빛 한지 · 청자 · 노을",   None),
  ("08-poster-dark.png",   "text-bottom", False, "꺼 둔 밤들을<br>한 장에",             "프로 · 모은 조각을 포스터와 카드로",     None),
  ("09-year-light.png",    "top-crop",    False, "한 해의 재를<br>한눈에",              "프로 · 열두 달이 어디로 흘렀는지",       0.62),
  ("10-book-pdf.png",      "pages",       False, "회고를<br>책 한 권으로",              "프로 · 날짜별 쪽으로 묶은 PDF",         None),
 ],
 "en": [
  ("01-week-dark.png",     "hero-bleed",  False, "Bedtime is<br>burning closer", "See how much of today is left",                      None),
  ("02-blowout-dark.png",  "close-up",     True,  "Before bed,<br>blow out your day", "The piece that did not burn is yours to keep",       None),
  ("03-urn-dark.png",      "left-text",   False, "Every day ends<br>as ash",     "What you write settles into that week's urn",  None),
  ("04-flow-light.png",    "hero-bleed",  True,  "See where<br>your time went",  "A distribution graph and an ember calendar",   None),
  ("05-book-dark.png",     "top-crop",    False, "Read your ashes again",        "The lines you left on the parchment",          0.58),
  ("06-settings-dark.png", "flat-rotate", False, "From bedtime<br>to theme",     "Set it up the way you like",                   None),
  # ── Pro ──
  ("07-theme-dark.png",    "hero-bleed",  True,  "Pick the color<br>of your flame",    "Pro themes: Moonlit Hanji, Celadon, Dusk",  None),
  ("08-poster-dark.png",   "text-bottom", False, "All your nights<br>on one page",     "Pro turns kept fragments into posters",     None),
  ("09-year-light.png",    "top-crop",    False, "A whole year<br>of ash",             "Pro shows where twelve months went",        0.62),
  ("10-book-pdf.png",      "pages",       False, "Your reflections,<br>bound as a book", "Pro exports a PDF, a page for every day", None),
 ],
 "ja": [
  ("01-week-dark.png",     "hero-bleed",  False, "寝るまでの時間が<br>燃えていく", "今日があとどれくらいか、ひと目でわかる",              None),
  ("02-blowout-dark.png",  "close-up",     True,  "寝る前に、ふーっと<br>一日を吹き消す", "燃え残ったかけらは手元に残ります",  None),
  ("03-urn-dark.png",      "left-text",   False, "一日の終わりは<br>灰になって残る", "書いたことはその週の壺に積もります",      None),
  ("04-flow-light.png",    "hero-bleed",  True,  "時間を何に<br>使ったのか",         "分布グラフと火種カレンダーでひと目で",    None),
  ("05-book-dark.png",     "top-crop",    False, "残した灰を読み返す",               "羊皮紙に残したひとことたち",              0.58),
  ("06-settings-dark.png", "flat-rotate", False, "就寝時間から<br>テーマまで",       "自分に合わせて使えます",                  None),
  # ── Pro ──
  ("07-theme-dark.png",    "hero-bleed",  True,  "炎の色合いを<br>選べます",         "Proテーマ・月明かりの韓紙・青磁・夕焼け", None),
  ("08-poster-dark.png",   "text-bottom", False, "消した夜を<br>一枚に",             "Pro・集めたかけらをポスターとカードに",   None),
  ("09-year-light.png",    "top-crop",    False, "一年の灰を<br>ひと目で",           "Pro・12か月がどこへ流れたか",             0.62),
  ("10-book-pdf.png",      "pages",       False, "ふりかえりを<br>一冊の本に",       "Pro・日付ごとのページでPDFに",            None),
 ],
 "en-GB": [
  ("01-week-dark.png",     "hero-bleed",  False, "Bedtime is<br>burning closer", "See how much of today is left", None),
  ("02-blowout-dark.png",  "close-up",    True,  "Before bed,<br>blow out your day", "The piece that did not burn is yours to keep", None),
  ("03-urn-dark.png",      "left-text",   False, "Every day ends<br>as ash",     "What you write settles into that week's urn",  None),
  ("04-flow-light.png",    "hero-bleed",  True,  "See where<br>your time went",  "A distribution graph and an ember calendar",   None),
  ("05-book-dark.png",     "top-crop",    False, "Read your ashes again",        "The lines you left on the parchment",          0.58),
  ("06-settings-dark.png", "flat-rotate", False, "From bedtime<br>to theme",     "Set it up just the way you like",              None),
  ("07-theme-dark.png",    "hero-bleed",  True,  "Pick the colour<br>of your flame",   "Pro themes: Moonlit Hanji, Celadon, Dusk",  None),
  ("08-poster-dark.png",   "text-bottom", False, "All your nights<br>on one page",     "Pro turns kept fragments into posters",     None),
  ("09-year-light.png",    "top-crop",    False, "A whole year<br>of ash",             "Pro shows where twelve months went",        0.62),
  ("10-book-pdf.png",      "pages",       False, "Your reflections,<br>bound as a book", "Pro exports a PDF, a page for every day", None),
 ],
 "es": [
  ("01-week-dark.png",     "hero-bleed",  False, "La hora de dormir<br>se acerca ardiendo", "Mira cuánto queda de hoy", None),
  ("02-blowout-dark.png",  "close-up",    True,  "Antes de dormir,<br>apaga el día de un soplo", "El trozo que no ardió se queda contigo", None),
  ("03-urn-dark.png", "left-text", False, "Cada día acaba<br>en ceniza", "Lo que escribes va a la urna de esa semana", None),
  ("04-flow-light.png", "hero-bleed", True, "Adónde se fue<br>tu tiempo", "Un gráfico y un calendario de brasas", None),
  ("05-book-dark.png", "top-crop", False, "Relee tus cenizas", "Las líneas que dejaste en el pergamino", 0.58),
  ("06-settings-dark.png", "flat-rotate", False, "De la hora de dormir<br>al tema", "Ajústala a tu manera", None),
  ("07-theme-dark.png", "hero-bleed", True, "Elige el color<br>de tu llama", "Temas Pro: hanji lunar, celadón, ocaso", None),
  ("08-poster-dark.png", "text-bottom", False, "Todas tus noches<br>en una hoja", "Pro convierte tus fragmentos en pósteres", None),
  ("09-year-light.png", "top-crop", False, "Un año<br>de ceniza", "Pro muestra adónde fueron doce meses", 0.62),
  ("10-book-pdf.png", "pages", False, "Tus reflexiones<br>en un libro", "Pro: un PDF con una página por día", None),
 ],
 "de": [
  ("01-week-dark.png",     "hero-bleed",  False, "Die Zeit bis<br>zum Schlafen verbrennt", "Sieh, wie viel von heute noch bleibt", None),
  ("02-blowout-dark.png",  "close-up",    True,  "Vor dem Schlafen<br>den Tag auspusten", "Das unverbrannte Stück bleibt dir erhalten", None),
  ("03-urn-dark.png", "left-text", False, "Jeder Tag endet<br>als Asche", "Was du schreibst, landet in der Urne der Woche", None),
  ("04-flow-light.png", "hero-bleed", True, "Wohin ist<br>deine Zeit?", "Verteilungsgrafik und Glutkalender", None),
  ("05-book-dark.png", "top-crop", False, "Lies deine Asche neu", "Die Zeilen auf deinem Pergament", 0.58),
  ("06-settings-dark.png", "flat-rotate", False, "Von der Schlafenszeit<br>bis zum Design", "Stell alles so ein, wie du willst", None),
  ("07-theme-dark.png", "hero-bleed", True, "Wähle die Farbe<br>deiner Flamme", "Pro-Designs: Mond-Hanji, Seladon, Abendrot", None),
  ("08-poster-dark.png", "text-bottom", False, "All deine Nächte<br>auf einem Blatt", "Pro macht aus Fragmenten Poster", None),
  ("09-year-light.png", "top-crop", False, "Ein ganzes Jahr<br>Asche", "Pro zeigt, wohin zwölf Monate gingen", 0.62),
  ("10-book-pdf.png", "pages", False, "Deine Rückblicke<br>als Buch", "Pro: ein PDF, eine Seite pro Tag", None),
 ],
 "zh-Hans": [
  ("01-week-dark.png",     "hero-bleed",  False, "睡前的时间<br>正在燃烧", "今天还剩多少，一眼就知道", None),
  ("02-blowout-dark.png",  "close-up",    True,  "睡前吹一口气<br>熄灭这一天", "没烧完的那一片会为你留下", None),
  ("03-urn-dark.png",      "left-text",   False, "每一天的尽头<br>都化为灰烬", "写下的内容会落进当周的灰罐",        None),
  ("04-flow-light.png",    "hero-bleed",  True,  "时间都花在<br>哪里了",       "分布图和余烬日历，一目了然",        None),
  ("05-book-dark.png",     "top-crop",    False, "重读你留下的灰烬",           "那些留在羊皮纸上的字句",            0.58),
  ("06-settings-dark.png", "flat-rotate", False, "从就寝时间<br>到主题",       "按自己的习惯来设置",                None),
  ("07-theme-dark.png",    "hero-bleed",  True,  "挑选火焰<br>的颜色",         "Pro 主题：月光韩纸、青瓷、晚霞",    None),
  ("08-poster-dark.png",   "text-bottom", False, "熄灭的夜晚<br>汇成一张",     "Pro・把收集的碎片做成海报和卡片",   None),
  ("09-year-light.png",    "top-crop",    False, "一整年的灰烬<br>一目了然",   "Pro・十二个月流向了哪里",           0.62),
  ("10-book-pdf.png",      "pages",       False, "把回顾<br>装订成一本书",     "Pro・按日期逐页导出 PDF",           None),
 ],
 "zh-Hant": [
  ("01-week-dark.png",     "hero-bleed",  False, "睡前的時間<br>正在燃燒", "今天還剩多少，一眼就知道", None),
  ("02-blowout-dark.png",  "close-up",    True,  "睡前吹一口氣<br>熄滅這一天", "沒燒完的那一片會為你留下", None),
  ("03-urn-dark.png",      "left-text",   False, "每一天的盡頭<br>都化為灰燼", "寫下的內容會落進當週的灰罐",              None),
  ("04-flow-light.png",    "hero-bleed",  True,  "時間都花在<br>哪裡了",       "分布圖與餘燼月曆，一目瞭然",              None),
  ("05-book-dark.png",     "top-crop",    False, "重讀你留下的灰燼",           "那些留在羊皮紙上的字句",                  0.58),
  ("06-settings-dark.png", "flat-rotate", False, "從就寢時間<br>到主題",       "照自己的習慣來設定",                      None),
  # ── Pro ──
  ("07-theme-dark.png",    "hero-bleed",  True,  "挑選火焰<br>的顏色",         "Pro 主題：月光韓紙、青瓷、晚霞",          None),
  ("08-poster-dark.png",   "text-bottom", False, "熄滅的夜晚<br>集成一張",     "Pro・把收集的碎片做成海報與卡片",         None),
  ("09-year-light.png",    "top-crop",    False, "一整年的灰燼<br>一目瞭然",   "Pro・十二個月流向了哪裡",                 0.62),
  ("10-book-pdf.png",      "pages",       False, "把回顧<br>裝訂成一本書",     "Pro・依日期逐頁匯出 PDF",                 None),
 ],
 "ru": [
  ("01-week-dark.png",     "hero-bleed",  False, "Время до сна<br>сгорает", "Видно, сколько осталось от сегодня", None),
  ("02-blowout-dark.png",  "close-up",    True,  "Перед сном<br>задуйте свой день", "Несгоревший кусочек останется у вас", None),
  ("03-urn-dark.png", "left-text", False, "Каждый день<br>становится пеплом", "Написанное оседает в урне этой недели", None),
  ("04-flow-light.png", "hero-bleed", True, "Куда ушло<br>ваше время", "График распределения и календарь углей", None),
  ("05-book-dark.png", "top-crop", False, "Перечитайте свой пепел", "Строки, оставленные на пергаменте", 0.58),
  ("06-settings-dark.png", "flat-rotate", False, "От времени сна<br>до темы", "Настройте всё под себя", None),
  # ── Pro ──
  ("07-theme-dark.png", "hero-bleed", True, "Выберите цвет<br>своего пламени", "Темы Pro: лунная ханджи, селадон, закат", None),
  ("08-poster-dark.png", "text-bottom", False, "Все погасшие ночи<br>на одном листе", "Pro превращает осколки в постеры", None),
  ("09-year-light.png", "top-crop", False, "Целый год<br>пепла", "Pro показывает, куда ушли двенадцать месяцев", 0.62),
  ("10-book-pdf.png", "pages", False, "Ваши записи<br>книгой", "Pro: PDF по странице на каждый день", None),
 ],
 "fr": [
  ("01-week-dark.png",     "hero-bleed",  False, "L’heure du coucher<br>approche en brûlant", "Voyez ce qu’il reste d’aujourd’hui", None),
  ("02-blowout-dark.png",  "close-up",    True,  "Avant de dormir,<br>soufflez votre journée", "Le morceau qui n’a pas brûlé reste à vous", None),
  ("03-urn-dark.png", "left-text", False, "Chaque jour finit<br>en cendres", "Ce que vous écrivez rejoint l’urne de la semaine", None),
  ("04-flow-light.png", "hero-bleed", True, "Où est passé<br>votre temps", "Un graphique et un calendrier des braises", None),
  ("05-book-dark.png", "top-crop", False, "Relisez vos cendres", "Les lignes laissées sur le parchemin", 0.58),
  ("06-settings-dark.png", "flat-rotate", False, "Du coucher<br>au thème", "Réglez-la à votre façon", None),
  # ── Pro ──
  ("07-theme-dark.png", "hero-bleed", True, "Choisissez la couleur<br>de votre flamme", "Thèmes Pro : hanji, céladon, crépuscule", None),
  ("08-poster-dark.png", "text-bottom", False, "Toutes vos nuits<br>sur une page", "Pro transforme les fragments en affiches", None),
  ("09-year-light.png", "top-crop", False, "Une année<br>de cendres", "Pro montre où sont passés douze mois", 0.62),
  ("10-book-pdf.png", "pages", False, "Vos bilans<br>reliés en livre", "Pro : un PDF, une page par jour", None),
 ],
 "it": [
  ("01-week-dark.png",     "hero-bleed",  False, "Il tempo prima<br>di dormire brucia", "Guarda quanto resta di oggi", None),
  ("02-blowout-dark.png",  "close-up",    True,  "Prima di dormire,<br>soffia via la giornata", "Il pezzo che non è bruciato resta a te", None),
  ("03-urn-dark.png", "left-text", False, "Ogni giorno finisce<br>in cenere", "Ciò che scrivi si deposita nell’urna della settimana", None),
  ("04-flow-light.png", "hero-bleed", True, "Dove è andato<br>il tuo tempo", "Un grafico e un calendario delle braci", None),
  ("05-book-dark.png", "top-crop", False, "Rileggi la tua cenere", "Le righe lasciate sulla pergamena", 0.58),
  ("06-settings-dark.png", "flat-rotate", False, "Dal riposo<br>al tema", "Impostala a modo tuo", None),
  # ── Pro ──
  ("07-theme-dark.png", "hero-bleed", True, "Scegli il colore<br>della tua fiamma", "Temi Pro: hanji, celadon, tramonto", None),
  ("08-poster-dark.png", "text-bottom", False, "Tutte le tue notti<br>su un foglio", "Pro trasforma i frammenti in poster", None),
  ("09-year-light.png", "top-crop", False, "Un anno<br>di cenere", "Pro mostra dove sono andati dodici mesi", 0.62),
  ("10-book-pdf.png", "pages", False, "Le tue riflessioni<br>in un libro", "Pro: un PDF, una pagina al giorno", None),
 ],
 "pt-BR": [
  ("01-week-dark.png",     "hero-bleed",  False, "A hora de dormir<br>chega queimando", "Veja quanto ainda resta de hoje", None),
  ("02-blowout-dark.png",  "close-up",    True,  "Antes de dormir,<br>sopre e apague o dia", "O pedaço que não queimou fica com você", None),
  ("03-urn-dark.png", "left-text", False, "Cada dia termina<br>em cinzas", "O que você escreve vai para a urna da semana", None),
  ("04-flow-light.png", "hero-bleed", True, "Para onde foi<br>o seu tempo", "Um gráfico e um calendário de brasas", None),
  ("05-book-dark.png", "top-crop", False, "Releia suas cinzas", "As linhas que você deixou no pergaminho", 0.58),
  ("06-settings-dark.png", "flat-rotate", False, "Da hora de dormir<br>ao tema", "Deixe do seu jeito", None),
  # ── Pro ──
  ("07-theme-dark.png", "hero-bleed", True, "Escolha a cor<br>da sua chama", "Temas Pro: hanji, celadon, entardecer", None),
  ("08-poster-dark.png", "text-bottom", False, "Todas as suas noites<br>em uma folha", "O Pro transforma fragmentos em pôsteres", None),
  ("09-year-light.png", "top-crop", False, "Um ano<br>de cinzas", "O Pro mostra para onde foram doze meses", 0.62),
  ("10-book-pdf.png", "pages", False, "Suas reflexões<br>em um livro", "Pro: um PDF, uma página por dia", None),
 ],
 "th": [
  ("01-week-dark.png",     "hero-bleed",  False, "เวลาก่อนนอน<br>กำลังมอดไหม้", "ดูได้ทันทีว่าวันนี้เหลืออีกเท่าไร", None),
  ("02-blowout-dark.png",  "close-up",    True,  "ก่อนนอน<br>เป่าดับวันนี้", "ชิ้นที่ยังไม่ไหม้จะถูกเก็บไว้ให้คุณ", None),
  ("03-urn-dark.png", "left-text", False, "ทุกวันจบลง<br>เป็นเถ้า", "สิ่งที่เขียนจะตกลงในโถของสัปดาห์นั้น", None),
  ("04-flow-light.png", "hero-bleed", True, "เวลาของคุณ<br>ไปอยู่ที่ไหน", "กราฟการกระจายและปฏิทินถ่านไฟ", None),
  ("05-book-dark.png", "top-crop", False, "อ่านเถ้าของคุณอีกครั้ง", "บรรทัดที่คุณทิ้งไว้บนกระดาษหนัง", 0.58),
  ("06-settings-dark.png", "flat-rotate", False, "ตั้งแต่เวลานอน<br>ถึงธีม", "ปรับให้เป็นแบบของคุณ", None),
  # ── Pro ──
  ("07-theme-dark.png", "hero-bleed", True, "เลือกสี<br>ของเปลวไฟ", "ธีม Pro: ฮันจิ เซลาดอน ยามพลบค่ำ", None),
  ("08-poster-dark.png", "text-bottom", False, "ทุกคืนที่ดับไฟ<br>ในหน้าเดียว", "Pro เปลี่ยนเศษเป็นโปสเตอร์", None),
  ("09-year-light.png", "top-crop", False, "เถ้าทั้งปี<br>ในมุมมองเดียว", "Pro แสดงว่าสิบสองเดือนไปอยู่ที่ไหน", 0.62),
  ("10-book-pdf.png", "pages", False, "บันทึกทบทวน<br>เป็นสมุดเล่มเดียว", "Pro: PDF หนึ่งหน้าต่อวัน", None),
 ],
 "vi": [
  ("01-week-dark.png",     "hero-bleed",  False, "Thời gian trước giờ ngủ<br>đang cháy dần", "Xem hôm nay còn lại bao nhiêu", None),
  ("02-blowout-dark.png",  "close-up",    True,  "Trước khi ngủ,<br>thổi tắt một ngày", "Mảnh chưa cháy sẽ được giữ lại cho bạn", None),
  ("03-urn-dark.png", "left-text", False, "Mỗi ngày kết thúc<br>bằng tro", "Điều bạn viết lắng vào bình của tuần", None),
  ("04-flow-light.png", "hero-bleed", True, "Thời gian của bạn<br>đã đi đâu", "Biểu đồ phân bố và lịch than hồng", None),
  ("05-book-dark.png", "top-crop", False, "Đọc lại đống tro", "Những dòng bạn để lại trên giấy da", 0.58),
  ("06-settings-dark.png", "flat-rotate", False, "Từ giờ ngủ<br>đến giao diện", "Cài đặt theo ý bạn", None),
  # ── Pro ──
  ("07-theme-dark.png", "hero-bleed", True, "Chọn màu<br>cho ngọn lửa", "Chủ đề Pro: hanji, men ngọc, hoàng hôn", None),
  ("08-poster-dark.png", "text-bottom", False, "Mọi đêm đã tắt lửa<br>trên một trang", "Pro biến các mảnh thành áp phích", None),
  ("09-year-light.png", "top-crop", False, "Cả năm<br>trong một tro", "Pro cho thấy mười hai tháng đã đi đâu", 0.62),
  ("10-book-pdf.png", "pages", False, "Bản nhìn lại<br>thành một cuốn sổ", "Pro: PDF, mỗi ngày một trang", None),
 ],
 "cs": [
  ("01-week-dark.png",     "hero-bleed",  False, "Čas do spaní<br>hoří", "Hned vidíte, kolik z dneška zbývá", None),
  ("02-blowout-dark.png",  "close-up",    True,  "Před spaním<br>sfoukněte svůj den", "Kousek, který neshořel, vám zůstane", None),
  ("03-urn-dark.png", "left-text", False, "Každý den skončí<br>popelem", "Co napíšete, se usadí v urně týdne", None),
  ("04-flow-light.png", "hero-bleed", True, "Kam váš čas<br>odešel", "Graf rozložení a kalendář uhlíků", None),
  ("05-book-dark.png", "top-crop", False, "Přečtěte si svůj popel", "Řádky, které jste zanechali na pergamenu", 0.58),
  ("06-settings-dark.png", "flat-rotate", False, "Od času usínání<br>po motiv", "Nastavte si to po svém", None),
  # ── Pro ──
  ("07-theme-dark.png", "hero-bleed", True, "Vyberte barvu<br>svého plamene", "Motivy Pro: hanji, celadon, soumrak", None),
  ("08-poster-dark.png", "text-bottom", False, "Všechny zhasnuté noci<br>na jednom listu", "Pro promění úlomky v plakáty", None),
  ("09-year-light.png", "top-crop", False, "Celý rok<br>popela", "Pro ukáže, kam odešlo dvanáct měsíců", 0.62),
  ("10-book-pdf.png", "pages", False, "Vaše ohlédnutí<br>jako kniha", "Pro: PDF, jedna stránka na den", None),
 ],
 "da": [
  ("01-week-dark.png",     "hero-bleed",  False, "Tiden til sengetid<br>brænder ned", "Se, hvor meget der er tilbage af i dag", None),
  ("02-blowout-dark.png",  "close-up",    True,  "Pust dagen ud,<br>før du sover", "Stykket, der ikke brændte, er dit", None),
  ("03-urn-dark.png", "left-text", False, "Hver dag ender<br>som aske", "Det, du skriver, lægger sig i ugens urne", None),
  ("04-flow-light.png", "hero-bleed", True, "Hvor blev din tid<br>af", "En fordelingsgraf og en glødekalender", None),
  ("05-book-dark.png", "top-crop", False, "Læs din aske igen", "De linjer, du efterlod på pergamentet", 0.58),
  ("06-settings-dark.png", "flat-rotate", False, "Fra sengetid<br>til tema", "Indstil det, som du vil have det", None),
  # ── Pro ──
  ("07-theme-dark.png", "hero-bleed", True, "Vælg farven<br>på din flamme", "Pro-temaer: hanji, celadon, solnedgang", None),
  ("08-poster-dark.png", "text-bottom", False, "Alle dine nætter<br>på ét ark", "Pro gør brudstykker til plakater", None),
  ("09-year-light.png", "top-crop", False, "Et helt år<br>med aske", "Pro viser, hvor tolv måneder blev af", 0.62),
  ("10-book-pdf.png", "pages", False, "Dine refleksioner<br>som en bog", "Pro: en PDF, en side pr. dag", None),
 ],
 "el": [
  ("01-week-dark.png",     "hero-bleed",  False, "Ο χρόνος ως τον ύπνο<br>καίγεται", "Δείτε πόσο μένει από το σήμερα", None),
  ("02-blowout-dark.png",  "close-up",    True,  "Πριν κοιμηθείτε,<br>φυσήξτε, σβήστε τη μέρα", "Το κομμάτι που δεν κάηκε μένει σε εσάς", None),
  ("03-urn-dark.png", "left-text", False, "Κάθε μέρα τελειώνει<br>σε στάχτη", "Όσα γράφετε κατακάθονται στο τεφροδοχείο", None),
  ("04-flow-light.png", "hero-bleed", True, "Πού πήγε<br>ο χρόνος σας", "Γράφημα κατανομής και ημερολόγιο κάρβουνων", None),
  ("05-book-dark.png", "top-crop", False, "Διαβάστε ξανά τη στάχτη σας", "Οι γραμμές που αφήσατε στην περγαμηνή", 0.58),
  ("06-settings-dark.png", "flat-rotate", False, "Από την ώρα ύπνου<br>έως το θέμα", "Ρυθμίστε το όπως θέλετε", None),
  # ── Pro ──
  ("07-theme-dark.png", "hero-bleed", True, "Διαλέξτε το χρώμα<br>της φλόγας σας", "Θέματα Pro: χάντζι, σελαντόν, δειλινό", None),
  ("08-poster-dark.png", "text-bottom", False, "Όλες οι νύχτες σας<br>σε μία σελίδα", "Το Pro κάνει τα θραύσματα αφίσες", None),
  ("09-year-light.png", "top-crop", False, "Ένα έτος<br>στάχτης", "Το Pro δείχνει πού πήγαν δώδεκα μήνες", 0.62),
  ("10-book-pdf.png", "pages", False, "Οι απολογισμοί σας<br>σε ένα βιβλίο", "Pro: PDF, μία σελίδα ανά ημέρα", None),
 ],
 "fi": [
  ("01-week-dark.png",     "hero-bleed",  False, "Aika nukkumaanmenoon<br>palaa", "Näet, paljonko tästä päivästä on jäljellä", None),
  ("02-blowout-dark.png",  "close-up",    True,  "Puhalla päivä sammuksiin<br>ennen nukkumaanmenoa", "Palamaton pala jää sinulle", None),
  ("03-urn-dark.png", "left-text", False, "Jokainen päivä<br>päättyy tuhkaan", "Kirjoittamasi laskeutuu viikon uurnaan", None),
  ("04-flow-light.png", "hero-bleed", True, "Minne aikasi<br>meni", "Jakaumakaavio ja hiilikalenteri", None),
  ("05-book-dark.png", "top-crop", False, "Lue tuhkasi uudelleen", "Rivit, jotka jätit pergamentille", 0.58),
  ("06-settings-dark.png", "flat-rotate", False, "Nukkumaanmenosta<br>teemaan", "Säädä se omaksesi", None),
  # ── Pro ──
  ("07-theme-dark.png", "hero-bleed", True, "Valitse liekkisi<br>väri", "Pro-teemat: hanji, seladoni, hämärä", None),
  ("08-poster-dark.png", "text-bottom", False, "Kaikki sammuneet yöt<br>yhdelle arkille", "Pro muuttaa sirpaleet julisteiksi", None),
  ("09-year-light.png", "top-crop", False, "Koko vuoden<br>tuhka", "Pro näyttää, minne kaksitoista kuukautta meni", 0.62),
  ("10-book-pdf.png", "pages", False, "Pohdintasi<br>kirjaksi", "Pro: PDF, yksi sivu päivässä", None),
 ],
 "id": [
  ("01-week-dark.png",     "hero-bleed",  False, "Waktu menuju tidur<br>terus terbakar", "Lihat berapa sisa hari ini", None),
  ("02-blowout-dark.png",  "close-up",    True,  "Sebelum tidur,<br>tiup padam harimu", "Potongan yang tak terbakar tetap milikmu", None),
  ("03-urn-dark.png", "left-text", False, "Setiap hari berakhir<br>menjadi abu", "Yang kamu tulis mengendap di guci minggu itu", None),
  ("04-flow-light.png", "hero-bleed", True, "Ke mana waktumu<br>pergi", "Grafik sebaran dan kalender bara", None),
  ("05-book-dark.png", "top-crop", False, "Baca lagi abumu", "Baris-baris yang kamu tinggalkan di perkamen", 0.58),
  ("06-settings-dark.png", "flat-rotate", False, "Dari waktu tidur<br>hingga tema", "Atur sesuai gayamu", None),
  # ── Pro ──
  ("07-theme-dark.png", "hero-bleed", True, "Pilih warna<br>apimu", "Tema Pro: Hanji, Celadon, Senja", None),
  ("08-poster-dark.png", "text-bottom", False, "Semua malammu<br>dalam satu lembar", "Pro mengubah pecahan menjadi poster", None),
  ("09-year-light.png", "top-crop", False, "Abu setahun<br>penuh", "Pro menunjukkan ke mana dua belas bulan pergi", 0.62),
  ("10-book-pdf.png", "pages", False, "Refleksimu<br>menjadi buku", "Pro: PDF, satu halaman per hari", None),
 ],
 "nb": [
  ("01-week-dark.png",     "hero-bleed",  False, "Tiden til leggetid<br>brenner ned", "Se hvor mye som er igjen av dagen", None),
  ("02-blowout-dark.png",  "close-up",    True,  "Blås ut dagen<br>før du sover", "Biten som ikke brant, er din", None),
  ("03-urn-dark.png", "left-text", False, "Hver dag ender<br>som aske", "Det du skriver, legger seg i ukens urne", None),
  ("04-flow-light.png", "hero-bleed", True, "Hvor ble tiden din<br>av", "En fordelingsgraf og en glødkalender", None),
  ("05-book-dark.png", "top-crop", False, "Les asken din igjen", "Linjene du la igjen på pergamentet", 0.58),
  ("06-settings-dark.png", "flat-rotate", False, "Fra leggetid<br>til tema", "Still det inn som du vil ha det", None),
  # ── Pro ──
  ("07-theme-dark.png", "hero-bleed", True, "Velg fargen<br>på flammen din", "Pro-temaer: hanji, celadon, solnedgang", None),
  ("08-poster-dark.png", "text-bottom", False, "Alle nettene dine<br>på ett ark", "Pro gjør bruddstykker til plakater", None),
  ("09-year-light.png", "top-crop", False, "Et helt år<br>med aske", "Pro viser hvor tolv måneder ble av", 0.62),
  ("10-book-pdf.png", "pages", False, "Refleksjonene dine<br>som en bok", "Pro: en PDF, én side per dag", None),
 ],
 "nl": [
  ("01-week-dark.png",     "hero-bleed",  False, "De tijd tot bedtijd<br>brandt op", "Zie hoeveel er van vandaag over is", None),
  ("02-blowout-dark.png",  "close-up",    True,  "Blaas je dag uit<br>voor het slapen", "Het stukje dat niet verbrandde blijft van jou", None),
  ("03-urn-dark.png", "left-text", False, "Elke dag eindigt<br>als as", "Wat je schrijft daalt neer in de urn van de week", None),
  ("04-flow-light.png", "hero-bleed", True, "Waar ging je tijd<br>heen", "Een verdelingsgrafiek en een gloeikalender", None),
  ("05-book-dark.png", "top-crop", False, "Lees je as terug", "De regels die je op het perkament achterliet", 0.58),
  ("06-settings-dark.png", "flat-rotate", False, "Van bedtijd<br>tot thema", "Stel het in zoals jij wilt", None),
  # ── Pro ──
  ("07-theme-dark.png", "hero-bleed", True, "Kies de kleur<br>van je vlam", "Pro-thema’s: hanji, celadon, schemering", None),
  ("08-poster-dark.png", "text-bottom", False, "Al je nachten<br>op één vel", "Met Pro worden fragmenten posters", None),
  ("09-year-light.png", "top-crop", False, "Een heel jaar<br>as", "Pro laat zien waar twaalf maanden heen gingen", 0.62),
  ("10-book-pdf.png", "pages", False, "Je reflecties<br>als boek", "Pro: een pdf, een pagina per dag", None),
 ],
 "pl": [
  ("01-week-dark.png",     "hero-bleed",  False, "Czas do snu<br>się spala", "Zobacz, ile zostało z dzisiaj", None),
  ("02-blowout-dark.png",  "close-up",    True,  "Przed snem<br>zdmuchnij swój dzień", "Kawałek, który nie spłonął, zostaje z tobą", None),
  ("03-urn-dark.png", "left-text", False, "Każdy dzień kończy się<br>popiołem", "Co napiszesz, osiada w urnie tygodnia", None),
  ("04-flow-light.png", "hero-bleed", True, "Dokąd poszedł<br>twój czas", "Wykres rozkładu i kalendarz żaru", None),
  ("05-book-dark.png", "top-crop", False, "Przeczytaj swój popiół", "Linijki zostawione na pergaminie", 0.58),
  ("06-settings-dark.png", "flat-rotate", False, "Od pory snu<br>po motyw", "Ustaw to po swojemu", None),
  # ── Pro ──
  ("07-theme-dark.png", "hero-bleed", True, "Wybierz kolor<br>swojego płomienia", "Motywy Pro: hanji, seladon, zmierzch", None),
  ("08-poster-dark.png", "text-bottom", False, "Wszystkie noce<br>na jednej kartce", "Pro zamienia okruchy w plakaty", None),
  ("09-year-light.png", "top-crop", False, "Cały rok<br>popiołu", "Pro pokazuje, dokąd odpłynęło dwanaście miesięcy", 0.62),
  ("10-book-pdf.png", "pages", False, "Twoje refleksje<br>jako książka", "Pro: PDF, jedna strona na dzień", None),
 ],
 "sv": [
  ("01-week-dark.png",     "hero-bleed",  False, "Tiden till läggdags<br>brinner ner", "Se hur mycket som är kvar av dagen", None),
  ("02-blowout-dark.png",  "close-up",    True,  "Blås ut dagen<br>innan du somnar", "Biten som inte brann är din att behålla", None),
  ("03-urn-dark.png", "left-text", False, "Varje dag slutar<br>som aska", "Det du skriver lägger sig i veckans urna", None),
  ("04-flow-light.png", "hero-bleed", True, "Vart tog din tid<br>vägen", "Ett fördelningsdiagram och en glödkalender", None),
  ("05-book-dark.png", "top-crop", False, "Läs din aska igen", "Raderna du lämnade på pergamentet", 0.58),
  ("06-settings-dark.png", "flat-rotate", False, "Från läggdags<br>till tema", "Ställ in det som du vill ha det", None),
  # ── Pro ──
  ("07-theme-dark.png", "hero-bleed", True, "Välj färgen<br>på din låga", "Pro-teman: hanji, celadon, skymning", None),
  ("08-poster-dark.png", "text-bottom", False, "Alla dina nätter<br>på ett ark", "Pro gör bitar till affischer", None),
  ("09-year-light.png", "top-crop", False, "Ett helt år<br>av aska", "Pro visar vart tolv månader tog vägen", 0.62),
  ("10-book-pdf.png", "pages", False, "Dina reflektioner<br>som en bok", "Pro: en PDF, en sida per dag", None),
 ],
 "tr": [
  ("01-week-dark.png",     "hero-bleed",  False, "Uykuya kalan süre<br>yanıyor", "Bugünden ne kadar kaldığını gör", None),
  ("02-blowout-dark.png",  "close-up",    True,  "Uyumadan önce<br>gününü üfleyip söndür", "Yanmayan parça sende kalır", None),
  ("03-urn-dark.png", "left-text", False, "Her gün külle<br>biter", "Yazdıkların haftanın kavanozuna çöker", None),
  ("04-flow-light.png", "hero-bleed", True, "Zamanın nereye<br>gitti", "Dağılım grafiği ve köz takvimi", None),
  ("05-book-dark.png", "top-crop", False, "Küllerini yeniden oku", "Parşömende bıraktığın satırlar", 0.58),
  ("06-settings-dark.png", "flat-rotate", False, "Uyku saatinden<br>temaya", "Kendine göre ayarla", None),
  # ── Pro ──
  ("07-theme-dark.png", "hero-bleed", True, "Alevinin rengini<br>seç", "Pro temaları: hanji, seladon, alacakaranlık", None),
  ("08-poster-dark.png", "text-bottom", False, "Söndürdüğün geceler<br>tek sayfada", "Pro, parçaları poster yapar", None),
  ("09-year-light.png", "top-crop", False, "Bir yıllık<br>kül", "Pro, on iki ayın nereye gittiğini gösterir", 0.62),
  ("10-book-pdf.png", "pages", False, "Değerlendirmelerin<br>bir kitap olsun", "Pro: günde bir sayfalık PDF", None),
 ],
 # 아랍어는 오른쪽에서 왼쪽으로 놓는다(RTL_CSS). 테마 · 포스터 · 한 해 · PDF 는 Plus 부터 열린다.
 "ar": [
  ("01-week-dark.png",     "hero-bleed",  False, "الوقت حتى النوم<br>يحترق", "اعرف كم بقي من يومك", None),
  ("02-blowout-dark.png",  "close-up",    True,  "قبل النوم<br>انفخ وأطفئ يومك", "القطعة التي لم تحترق تبقى لك", None),
  ("03-urn-dark.png",      "left-text",   False, "كل يوم ينتهي<br>رمادًا",           "ما تكتبه يستقر في جرّة أسبوعه",          None),
  ("04-flow-light.png",    "hero-bleed",  True,  "أين ذهب<br>وقتك",                 "رسم للتوزيع وتقويم للجمر",              None),
  ("05-book-dark.png",     "top-crop",    False, "اقرأ رمادك من جديد",              "السطور التي تركتها على الورقة",          0.58),
  ("06-settings-dark.png", "flat-rotate", False, "من موعد النوم<br>إلى المظهر",      "اضبطه كما يناسبك",                      None),
  # ── Plus ──
  ("07-theme-dark.png",    "hero-bleed",  True,  "اختر لون<br>لهبك",                 "مع Plus: ضوء القمر والسيلادون والغروب",  None),
  ("08-poster-dark.png",   "text-bottom", False, "كل لياليك<br>في صفحة واحدة",        "Plus يحوّل قصاصاتك إلى ملصقات",          None),
  ("09-year-light.png",    "top-crop",    False, "عام كامل<br>من الرماد",            "Plus يُريك أين مضت اثنا عشر شهرًا",       0.62),
  ("10-book-pdf.png",      "pages",       False, "تأملاتك<br>في كتاب واحد",          "Plus: ملف PDF بصفحة لكل يوم",            None),
 ],
}

FONTS = {
    "ko": '-apple-system, "Apple SD Gothic Neo", "Noto Sans KR", sans-serif',
    "en": '-apple-system, "SF Pro Display", Helvetica, sans-serif',
    "ja": '-apple-system, "Hiragino Sans", "Hiragino Kaku Gothic ProN", sans-serif',
    "en-GB": '-apple-system, "SF Pro Display", Helvetica, sans-serif',
    "es": '-apple-system, "SF Pro Display", Helvetica, sans-serif',
    "de": '-apple-system, "SF Pro Display", Helvetica, sans-serif',
    "zh-Hans": '-apple-system, "PingFang SC", "Heiti SC", sans-serif',
    "zh-Hant": '-apple-system, "PingFang TC", "Heiti TC", sans-serif',
    "ru": '-apple-system, "SF Pro Display", Helvetica, sans-serif',
    "fr": '-apple-system, "SF Pro Display", Helvetica, sans-serif',
    "it": '-apple-system, "SF Pro Display", Helvetica, sans-serif',
    "pt-BR": '-apple-system, "SF Pro Display", Helvetica, sans-serif',
    "th": '-apple-system, "Thonburi", "Sukhumvit Set", sans-serif',
    "vi": '-apple-system, "SF Pro Display", Helvetica, sans-serif',
    "cs": '-apple-system, "SF Pro Display", Helvetica, sans-serif',
    "da": '-apple-system, "SF Pro Display", Helvetica, sans-serif',
    "el": '-apple-system, "SF Pro Display", Helvetica, sans-serif',
    "fi": '-apple-system, "SF Pro Display", Helvetica, sans-serif',
    "id": '-apple-system, "SF Pro Display", Helvetica, sans-serif',
    "nb": '-apple-system, "SF Pro Display", Helvetica, sans-serif',
    "nl": '-apple-system, "SF Pro Display", Helvetica, sans-serif',
    "pl": '-apple-system, "SF Pro Display", Helvetica, sans-serif',
    "sv": '-apple-system, "SF Pro Display", Helvetica, sans-serif',
    "tr": '-apple-system, "SF Pro Display", Helvetica, sans-serif',
    "ar": '-apple-system, "SF Arabic", "Geeza Pro", sans-serif',
}
HEAD_SIZE = {"en-GB": 96, "es": 90, "de": 86, "zh-Hans": 84, "ko": 88, "en": 96, "ja": 84, "zh-Hant": 84, "ru": 88, "fr": 92, "it": 92, "pt-BR": 90, "th": 80, "vi": 88, "cs": 88, "da": 88, "el": 84, "fi": 88, "id": 90, "nb": 88, "nl": 90, "pl": 86, "sv": 88, "tr": 88, "ar": 92}
SUB_SIZE  = {"en-GB": 44, "es": 42, "de": 40, "zh-Hans": 40, "ko": 42, "en": 44, "ja": 40, "zh-Hant": 40, "ru": 42, "fr": 43, "it": 43, "pt-BR": 42, "th": 38, "vi": 42, "cs": 42, "da": 42, "el": 40, "fi": 42, "id": 42, "nb": 42, "nl": 42, "pl": 40, "sv": 42, "tr": 42, "ar": 44}


def base_css(lang, dark):
    ink = NIGHT_INK if dark else CREAM_INK
    sub = NIGHT_SUB if dark else CREAM_SUB
    bg  = NIGHT     if dark else CREAM
    glow = ("box-shadow: 0 0 180px rgba(214,120,44,.30), 40px 70px 110px rgba(0,0,0,.55);"
            if dark else
            "box-shadow: 50px 80px 110px rgba(60,40,20,.22), 16px 26px 44px rgba(60,40,20,.14);")
    return f"""
* {{ margin:0; padding:0; box-sizing:border-box; }}
html,body {{ width:{W}px; height:{H}px; overflow:hidden; }}
body {{ background:{bg}; font-family:{FONTS[lang]}; position:relative; }}
.headline {{ font-size:{HEAD_SIZE[lang]}px; font-weight:800; color:{ink};
             letter-spacing:-2px; line-height:1.28; }}
.sub {{ font-size:{SUB_SIZE[lang]}px; font-weight:500; color:{sub}; letter-spacing:-1px; line-height:1.4; }}
.phone {{ background:{BEZEL}; border-radius:104px; border:3px solid {BEZEL_EDGE}; padding:22px; {glow} }}
.phone img {{ width:100%; display:block; border-radius:84px; }}
"""

LAYOUTS = {
    "hero-bleed": """
.headline { text-align:center; margin-top:250px; padding:0 70px; }
.sub { text-align:center; margin-top:46px; padding:0 70px; }
.wrap { display:flex; justify-content:center; margin-top:130px; }
.phone { width:900px; }
""",
    # 화면을 크게 당겨 아랫단을 캔버스 밖으로 흘린다. 원본 맨 아래의 "취침까지 6시간" 줄은
    # "취침 30분 전부터" 라는 규칙과 어긋나 보여서 화면 밖에 둔다.
    "close-up": """
.headline { text-align:center; margin-top:200px; padding:0 70px; }
.sub { text-align:center; margin-top:40px; padding:0 70px; }
.wrap { position:absolute; left:81px; top:737px; }
.phone { width:1080px; }
""",
    "left-text": """
.headline { text-align:left; margin:260px 0 0 100px; }
.sub { text-align:left; margin:44px 100px 0 104px; }
.wrap { perspective:2600px; perspective-origin:30% 30%; position:absolute; left:250px; top:940px; }
.phone { width:790px; transform:rotateY(16deg) rotateX(2deg); }
""",
    "text-bottom": """
.wrap { perspective:2800px; perspective-origin:50% 40%; display:flex; justify-content:center; margin-top:150px; }
.phone { width:800px; transform:rotateY(-10deg) rotateX(2deg); }
.headline { text-align:center; margin-top:110px; padding:0 70px; }
.sub { text-align:center; margin-top:42px; padding:0 70px; }
""",
    "flat-rotate": """
.headline { text-align:center; margin-top:240px; padding:0 70px; }
.sub { text-align:center; margin-top:46px; padding:0 70px; }
.wrap { position:absolute; left:225px; top:850px; }
.phone { width:790px; transform:rotate(-5deg); }
""",
    # 위쪽만 잘라낸 화면을 크게 보여주고, 잘린 아랫단은 배경으로 스며들게 한다.
    # 딱 끊긴 단면이 그냥 떠 있으면 "잘못 잘린 이미지" 처럼 보인다.
    # 회고 책 PDF 의 쪽(표지 + 본문 2쪽)을 부채꼴로 펼친다. 기기 대신 종이를 보인다.
    "pages": """
.headline { text-align:center; margin-top:250px; padding:0 70px; }
.sub { text-align:center; margin-top:46px; padding:0 70px; }
.pages { position:absolute; left:0; right:0; top:880px; height:1700px; }
.page { position:absolute; width:800px; border-radius:14px; overflow:hidden;
        box-shadow: 40px 60px 100px rgba(60,40,20,.28), 10px 18px 36px rgba(60,40,20,.16); }
.page img { width:100%; display:block; }
.p2 { left:400px; top:170px; transform:rotate(8deg); }
.p1 { left:220px; top:70px;  transform:rotate(-1deg); }
.p0 { left:40px;  top:230px; transform:rotate(-9deg); }
""",
    "top-crop": """
.headline { text-align:center; margin-top:250px; padding:0 70px; }
.sub { text-align:center; margin-top:46px; padding:0 70px; }
.wrap { position:absolute; left:0; right:0; top:900px; display:flex; justify-content:center; }
.phone { width:1040px; padding-bottom:0; border-bottom:none;
         border-radius:104px 104px 0 0;
         -webkit-mask-image: linear-gradient(to bottom, #000 74%, rgba(0,0,0,0) 100%); }
.phone img { border-radius:84px 84px 0 0; }
""",
}

# 오른쪽에서 왼쪽으로 읽는 언어는 배치를 거울처럼 뒤집는다 — 글은 오른쪽에, 기기는 반대로 기운다.
# 아랍 글자는 이어 쓰는 글씨라 자간을 줄이면 끊어진다. 자간을 0 으로 둔다.
RTL_LANGS = {"ar"}
RTL_CSS = {
    "_all": ".headline, .sub { letter-spacing:0; }",
    "left-text": """
.headline { text-align:right; margin:260px 100px 0 0; }
.sub { text-align:right; margin:44px 104px 0 100px; }
.wrap { left:auto; right:250px; perspective-origin:70% 30%; }
.phone { transform:rotateY(-16deg) rotateX(2deg); }
""",
    "text-bottom": ".phone { transform:rotateY(10deg) rotateX(2deg); }",
    "flat-rotate": ".wrap { left:auto; right:225px; } .phone { transform:rotate(5deg); }",
    "pages": """
.p2 { left:auto; right:400px; transform:rotate(-8deg); }
.p1 { left:auto; right:220px; transform:rotate(1deg); }
.p0 { left:auto; right:40px;  transform:rotate(9deg); }
""",
}

TEXT_FIRST  = '<div class="headline">{h}</div><div class="sub">{s}</div><div class="wrap"><div class="phone"><img src="{img}"></div></div>'
PHONE_FIRST = '<div class="wrap"><div class="phone"><img src="{img}"></div></div><div class="headline">{h}</div><div class="sub">{s}</div>'
PAGES       = '<div class="headline">{h}</div><div class="sub">{s}</div><div class="pages">{imgs}</div>'
HTML = '<!doctype html><html{attrs}><head><meta charset="utf-8"><style>{css}</style></head><body>{body}</body></html>'


def main(lang, only=None):
    src  = ROOT / "docs" / "screenshots" / f"raw-{lang}"
    # ko · en · ja 는 예전 자리(marketing-<언어>/)를 그대로 쓰고, 그 뒤에 늘린 언어는
    # DeployBar 가 읽는 marketing/<스토어 로케일>/ 에 둔다 (marketing-en-GB 같은 이름은 못 읽는다).
    out  = (ROOT / "docs" / "screenshots" / f"marketing-{lang}" if lang in ("ko", "en", "ja")
            else ROOT / "docs" / "screenshots" / "marketing" / lang)
    work = ROOT / "docs" / "screenshots" / ".build"
    out.mkdir(parents=True, exist_ok=True)
    work.mkdir(parents=True, exist_ok=True)

    for fname, layout, dark, head, sub, crop in SHOTS[lang]:
        if only and fname != only:
            continue
        shot = src / fname
        if not shot.exists():      # 02-blowout-dark.png → raw 의 blowout-dark.png (번호는 스토어 순서일 뿐)
            shot = src / fname.split("-", 1)[1]
        if crop:
            from PIL import Image
            im = Image.open(shot)
            im = im.crop((0, 0, im.width, int(im.height * crop)))
            shot = work / f"{lang}-crop-{fname}"
            im.save(shot)
        if layout == "pages":
            # 10-book-pdf.png → raw 의 10-book-p0/p1/p2.png (PDF 쪽을 그대로 그린 것)
            stem = fname.split("-")[0]
            imgs = "".join(f'<div class="page p{i}"><img src="{(src / f"{stem}-book-p{i}.png").as_uri()}"></div>'
                           for i in (2, 1, 0))
            body = PAGES.format(h=head, s=sub, imgs=imgs)
        else:
            tpl = PHONE_FIRST if layout == "text-bottom" else TEXT_FIRST
            body = tpl.format(h=head, s=sub, img=shot.as_uri())
        css = base_css(lang, dark) + LAYOUTS[layout]
        if lang in RTL_LANGS:
            css += RTL_CSS["_all"] + RTL_CSS.get(layout, "")
        html = work / f"{lang}-{fname.replace('.png','.html')}"
        attrs = f' lang="{lang}" dir="rtl"' if lang in RTL_LANGS else ""
        html.write_text(HTML.format(attrs=attrs, css=css, body=body), encoding="utf-8")
        png = out / fname
        png.unlink(missing_ok=True)
        # 그림을 다 쓰고 나서 끝내다가 죽는 일이 잦아(종료 코드 ≠ 0) 종료 코드 대신 파일이 생겼는지를 본다
        try:
            subprocess.run([CHROME, "--headless=new", f"--user-data-dir={PROFILE}", f"--screenshot={png}",
                            f"--window-size={W},{H}", "--force-device-scale-factor=1",
                            "--hide-scrollbars", "--disable-gpu", html.as_uri()],
                           capture_output=True, timeout=300)
        except subprocess.TimeoutExpired:
            pass
        if not png.exists():
            sys.exit(f"❌ 렌더 실패: {png.relative_to(ROOT)}")
        print(f"rendered {png.relative_to(ROOT)}")


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else "ko",
         sys.argv[2] if len(sys.argv) > 2 else None)
