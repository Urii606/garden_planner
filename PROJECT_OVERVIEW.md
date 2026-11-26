# Garden Planner — короткий опис проєкту

Garden Planner — Flutter-застосунок для планування садових робіт, ведення списків ділянок і рослин та збереження фотографій. Інтерфейс побудовано з використанням Material 3 і Provider.

## Можливості

- Реєстрація, вхід, вихід, профіль та відновлення пароля через Firebase Authentication.
- Створення, перегляд, редагування й видалення ділянок і рослин; прив'язка рослини до ділянки.
- Планування робіт із датою та рослиною, календар, відмітка виконання та перелік робіт на сьогодні.
- Вибір фото рослини з галереї або камери, попередній перегляд і завантаження у хмарне сховище.
- Синхронізація даних користувача через Cloud Firestore; міграція старих локальних даних.
- Інтеграція Firebase Analytics і Crashlytics.

## Як проєкт побудований

- [lib/screens/](lib/screens/) — екрани авторизації, головної сторінки, ділянок, рослин і профілю.
- [lib/core/models/](lib/core/models/) — моделі ділянки, рослини та завдання.
- [lib/core/repositories/](lib/core/repositories/) — доступ до Firebase, сховища фото і міграція даних.
- [lib/core/providers/](lib/core/providers/) — стан авторизації, саду, операцій і завантаження фото.
- [lib/core/widgets/](lib/core/widgets/) — форми, відображення та редагування фото й інші спільні компоненти.
- [test/](test/) — автоматизовані тести моделей, репозиторіїв, станів та інтерфейсу.

У Firestore дані розміщуються окремо для кожного користувача за структурою `users/{uid}/plots`, `users/{uid}/plants` і `users/{uid}/tasks`. Правила доступу описані у [firestore.rules](firestore.rules) та [storage.rules](storage.rules); їх застосування в реальному Firebase-проєкті потрібно налаштувати окремо.

## Фотографії та Supabase

За замовчуванням для фото використовується Firebase Storage. Альтернативно реалізовано приватний bucket Supabase `plant-photos`: застосунок передає Firebase ID token, завантажує файл і отримує тимчасове посилання для показу. Підтримуються JPEG, PNG, GIF і WebP розміром до 5 MiB. Шлях до фото та його URL зберігаються в даних рослини у Firestore.

Для Supabase потрібні Firebase Third-Party Auth, правила Storage та claim `role: authenticated` для кожного користувача. Автоматичного призначення claim новим акаунтам у проєкті немає. Налаштування та приклад призначення claim описані у [tools/supabase/README.md](tools/supabase/README.md), SQL — у [tools/supabase/storage.sql](tools/supabase/storage.sql).

## Запуск

Встановіть Flutter SDK та залежності командою `flutter pub get`. Firebase-проєкт і відповідні правила доступу мають бути налаштовані. Запуск із Firebase Storage:

```powershell
flutter run
```

Для Supabase вкажіть URL власного проєкту та його публічний publishable/anon key:

```powershell
flutter run --dart-define=SUPABASE_URL=https://YOUR_PROJECT.supabase.co --dart-define=SUPABASE_ANON_KEY=YOUR_PUBLISHABLE_OR_ANON_KEY
```

Обидва параметри потрібні; якщо вони відсутні, обирається Firebase Storage. Секретний або service-role key у застосунок додавати не можна. Перевірити тести можна командою `flutter test`.

## Поточні обмеження

Завантаження фото через Supabase було підтверджено користувачем для наявного акаунта із заданими параметрами запуску. Роботу для нового акаунта потрібно перевірити після призначення claim. Окрім Supabase Storage, інтеграції з окремим стороннім REST API, наприклад API погоди, у проєкті немає. Докладніший опис реалізації та перевірок наведено в [LAB6_IMPLEMENTATION.md](LAB6_IMPLEMENTATION.md).
