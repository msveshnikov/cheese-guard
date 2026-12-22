# Google Play listing — Cheese Guard (com.maxsoft.cheeseguard)

## en-US
**Title (≤30):** Cheese Guard: Squash the Mice
**Short description (≤80):** Mice are after the Maasdam! Grab the slipper and squash them before it's gone.
**Full description:**
A big wedge of Maasdam sits on a plate in the middle of a cosy kitchen table, and mice climb over the edge from every side to eat it. Grab the house slipper and squash them before they gnaw the cheese away!

Tap where the mice are and the slipper slams down. Squash several at once for a combo: Double, Triple, MEGA SQUASH! Every mouse that reaches the cheese starts eating, and the bites are real: they cut into the 3D wedge and open up the holes inside.

Clear a wave to win back some cheese and pick an upgrade: a bigger slipper, a quicker hand, fresh cheese, a mousetrap that works by itself or a shockwave that stuns the mice around every slam.

• Grey mice, zig-zagging runners, mice in hard hats, fat rats and a King Rat boss every 5th wave
• Cheese that really gets eaten, bite by bite
• A warm 3D kitchen with a teapot, a jam jar, a sleeping ginger cat and mice weaving around the crockery
• Your run is saved: come back to the same wave with your score and upgrades
• Online leaderboards (today, this week, all time) and 31 achievements
• Ran out of cheese? Watch an ad to bring the cheese back and go on
• No blood: squashed mice go flat as a pancake, see stars and float away as little ghosts
• Landscape and portrait, cheerful music, English and Russian

## ru-RU
**Название (≤30):** Сырная оборона: шлёпни мышь
**Краткое описание (≤80):** Мыши лезут к маасдаму! Хватай тапок и шлёпай их, пока они не съели сыр.
**Полное описание:**
На уютном кухонном столе лежит здоровенный кусок маасдама, и со всех сторон к нему лезут мыши. Хватай домашний тапок и шлёпай их, пока они не сгрызли сыр!

Нажми туда, где бегут мыши, — и тапок с размаху опустится на стол. Прихлопни нескольких сразу ради комбо: Двойной шлёп, Тройной шлёп, МЕГАШЛЁП! Каждая мышь, добравшаяся до сыра, начинает его грызть, и укусы настоящие: они вгрызаются в 3D-кусок и открывают дырки внутри.

Отбей волну — получи немного сыра обратно и выбери улучшение: тапок побольше, руку побыстрее, свежий сыр, мышеловку, которая ловит сама, или ударную волну, оглушающую мышей вокруг каждого шлепка.

• Обычные мыши, юркие бегуны, мыши в касках, толстые крысы и Король Крыс каждую пятую волну
• Сыр, который по-настоящему съедают кусочек за кусочком
• Тёплая 3D-кухня: чайник, банка варенья, спящий рыжий кот и мыши, петляющие между посудой
• Игра сохраняется: вернёшься на ту же волну с теми же очками и улучшениями
• Онлайн-таблицы рекордов (сегодня, за неделю, за всё время) и 31 достижение
• Сыр закончился? Посмотри рекламу — и сыр вернётся
• Без крови: прихлопнутые мыши становятся плоскими как блин, видят звёздочки и улетают маленькими привидениями
• Альбомная и портретная ориентация, весёлая музыка, русский и английский

## Release notes 1.2.3
<en-US>
The ad for bringing the cheese back is now a proper rewarded ad, and players in Europe can choose how their data is used for ads.
</en-US>
<ru-RU>
Реклама за возвращение сыра теперь в формате с вознаграждением, а игроки из Европы могут выбрать, как их данные используются для рекламы.
</ru-RU>

## Store settings
- App category: Game → Arcade. Tags: Arcade, Casual, Action.
- Contact email: msveshnikov@gmail.com. Website: https://maxims.top/cheese/
- Privacy policy: https://maxims.top/cheese/privacy.html (source: store/privacy.html)
- Ads: yes (AdMob, rewarded ad, only on request to revive; GDPR consent form). Advertising ID: yes (play-services-ads adds AD_ID).
  In-app purchases: none.
- Target audience: 13+. Content: cartoon slapstick, no blood (mice flatten and float away as ghosts). Users can see each
  other's nicknames in the leaderboards (no chat).
- Data safety:
  - Leaderboard server (maxims.top): name (nickname, public), user IDs (random player key), app interactions (scores,
    waves, achievements); encrypted in transit; not shared; deletion by e-mail (privacy.html#delete).
  - AdMob SDK: device or other IDs (advertising ID), approximate location, app interactions/diagnostics, used for
    advertising; shared with Google for ads.

## Graphics
store/play: icon_512.png, feature_en.png / feature_ru.png (1024×500), en_1..8.png / ru_1..8.png (1920×1080).
Made with `python tools/play_store.py` from autotest shots (`-- --autotest --lang=en|ru` at 1920×1080, copied to
renders/store_en|ru). All graphics are rendered from the game (procedural 3D), not AI-generated images.
