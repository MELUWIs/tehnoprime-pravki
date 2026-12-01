# Техно Прайм — правки

Общая доска замечаний с планёрок: правки со скриншотами, три статуса, история доработок, синхронизация между участниками.

- Страница: GitHub Pages (бесплатно).
- Данные и скриншоты: Supabase, бесплатный тариф (база PostgreSQL, приватное хранилище файлов, живые обновления).
- Вход по почте и паролю. Регистрация закрыта: аккаунты создаёт владелец, посторонний со ссылкой ничего не увидит.

## Настройка (один раз)

1. Зайти на supabase.com, создать проект (регион — Frankfurt / eu-central-1).
2. SQL Editor → New query → вставить содержимое `supabase/schema.sql` → Run.
3. Authentication → Sign In / Providers → Email: выключить «Allow new users to sign up».
4. Authentication → Users → Add user → Create new user: два аккаунта (вы и руководитель), галочка «Auto Confirm User».
5. Project Settings → API: скопировать Project URL и anon public key в `config.js`.

Бесплатный проект Supabase засыпает после 7 дней без единого открытия доски. Разбудить: открыть проект на supabase.com и нажать Restore — данные не теряются.

## Файлы

- `index.html` — вся доска.
- `config.js` — адрес проекта и публичный ключ.
- `supabase/schema.sql` — таблицы, правила доступа, хранилище скриншотов.
