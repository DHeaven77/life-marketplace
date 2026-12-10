# Проследимост на заданието

| Секция | Реализация | Статус |
|---|---|---|
| 1 | Native Qbox, citizenid, без bridge, неделими item lots | Код; live тест остава |
| 2 | 6 изгледа, филтри, страници, snapshot, bank debit, fee terms | Код + UI fixture; native slot и SQL не са проверени live |
| 3 | step, full/delta deposit, refund, extension, expiry, push | Pure rules тест + код; истински concurrency/notifications остават |
| 4 | Claims, уникални origins, lock, журнал | Код; fault injection и full inventory live остават |
| 5 | persistent intent/applied/review, guards, rate, citizenid | Код; ограничения на външна устойчивост описани |
| 6 | Собствен NUI, 2 резолюции, ESC, ACE и admin cancel | Chromium fixture PASS; CEF/resmon/admin live остават |
| 7 | Git история, миграция, config, build, BG docs, тестов план | Предоставени; GitHub push от потребителя, точни реално изпитани зависимости и live протокол остават |
| Опционални | watchlist, price stats, Discord logs | Не са реализирани; няма симулиращи бутони |

Решения без изрично зададена стойност: фиксирани срокове 1ч/24ч/72ч; max lot price $100M; max 100 items; max 20 active lots; 12 на страница; комисионата се изважда от икономиката; един FXServer writer; налични права се виждат при повторно влизане, без отделна система за unread офлайн известия. Категории и allowlist са примерни и се настройват. Публичният интерфейс показва имена на персонажи, не временни server IDs. Дизайнът следва референцията с реалните правила (5/15/30 мин, $100), бутон за нова обява и без непредвидени опционални функции. Не е гарантирана pixel-perfect идентичност с AI изображението.
