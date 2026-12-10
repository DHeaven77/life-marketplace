# life-marketplace — Marketplace & Auctions

Самостоятелен ресурс за Qbox, версия 0.1.0 (кандидат за интеграционно тестване). Собствен NUI на български, без общ фон на екрана. Не се използва QB-Core bridge, life-lib или life-bridge — изричното условие на заданието е native Qbox API. Не са променяни основните ресурси.

## Инсталация
1. Използвайте чист Qbox сървър с OneSync и MariaDB/MySQL (InnoDB, строг SQL режим). Направете архив на тестовата база. Препоръчителен кандидат за проверка: MariaDB 10.11. Не е изпълняван реален SQL integration test в тази среда.
2. Целеви версии за първоначална проверка (не гарантирано съвместими, не са изпълнявани тук): qbx_core v1.24.1, ox_inventory v2.48.2, ox_lib v3.36.4, oxmysql v2.12.3. Ако вашият Qbox recipe изисква по-нова версия, използвайте съвместимия комплект от официалните releases и запишете точните версии в тестовия протокол. Проверете `GetResourceMetadata(resource, 'version', 0)` или манифеста на всеки ресурс. Не смесвайте неподдържани forks без тестове.
3. Изпълнете `sql/001_marketplace.sql` в съществуващата Qbox база (например HeidiSQL → Query → Run). Не изтривайте таблиците при обновяване.
4. Копирайте папката `life-marketplace` в `resources/[local]/life-marketplace`. В `server.cfg` след зависимостите:

```cfg
ensure oxmysql
ensure ox_lib
ensure qbx_core
ensure ox_inventory
ensure life-marketplace
add_ace group.admin life.marketplace.admin allow
```

Запазете настройките на оригиналния Qbox recipe; `setr inventory:framework "qbx"` трябва да е настроено преди ox_inventory при стандартната Qbox интеграция. Не стартирайте второ копие на marketplace върху същата база.

5. В `shared/config.lua` проверете имената в `Config.Items`, сроковете, лимитите и комисионата. По подразбиране има малък allowlist от обикновени RP предмети. За собствени уникални предмети добавете точния ox item key след проверка на metadata и AddItem hooks. Не добавяйте контейнери с вложени активи, валути, ключове за собственост или предмети с нестандартни side effects без специален интеграционен тест.
6. Стартирайте `refresh`, `ensure life-marketplace`; очакван лог `[life-marketplace] ready`. Влезте с персонаж, `/marketplace`. За режим само на точки: `AllowCommand=false`, добавете `Points={{coords=vec3(x,y,z),radius=2.0}}` и натиснете E. Координатите се проверяват и на сървъра.
7. Готовият build е в `web/dist/`. За промени в `web/src/` изпълнете `node web/build.mjs` (Node 18+, без npm зависимости). Не се използва remote CDN; иконите са локални SVG, изображенията на предметите идват от ox_inventory с fallback.

## Администрация
- `marketadmin lot <uuid>` — лот, Claims, заключване.
- `marketadmin journal <uuid>` — операции и журнал.
- `marketadmin review` — до 100 проблемни операции.
- `marketadmin cancel <uuid> <причина>` — прекратява активен незаключен лот; връща предмет и активен депозит чрез Claims. Резултатът е в сървърната конзола. Командите изискват ACE или конзола. Заключени неясни операции не се освобождават автоматично; виж `docs/ARCHITECTURE_BG.md`.

## Документи
- `docs/ARCHITECTURE_BG.md` — архитектура, ограничения, възстановяване.
- `docs/TESTING_BG.md` — стъпки за A/B/C, откази и resmon, отчет от локалните тестове.
- `docs/GIT_BG.md` — GitHub и предаване.
- `docs/MASTER_PLAN_BG.md` — план.
- `docs/MASTER_PROMPT_BG.md` — основен технически prompt и указател към генерираната матрица.
- `docs/REQUIREMENTS_BG.md` — проследимост.

## Лицензи и документация
Кодът на ресурса е създаден за тази задача; не са вградени чужди frontend пакети. Лиценз за разпространение на собствения код не е избран от възложителя. Runtime зависимости (не са включени): [qbx_core](https://github.com/Qbox-project/qbx_core) GPL-3.0, [ox_inventory](https://github.com/overextended/ox_inventory) GPL-3.0, [oxmysql](https://github.com/overextended/oxmysql) LGPL-3.0 (проверете LICENSE в избрания release), [ox_lib](https://github.com/overextended/ox_lib) LGPL-3.0. Ако разпространявате комплекта, проверете задълженията на конкретните версии. NUI reference е предоставена от потребителя/генерирана с AI. AI е използван и за помощ при разработката, документацията и тестовите сценарии.

API: https://docs.qbox.re/resources/qbx_core/exports/server · https://overextended.dev/docs/ox_inventory/Functions/Server · https://docs.fivem.net/docs/developers/server-security/
