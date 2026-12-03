# Garden Planner — лабораторна №6

Flutter-застосунок для Android: ділянки, рослини, планування догляду та фото.

- **Firebase Auth** — email/password, відновлення сеансу, профіль.
- **Cloud Firestore** — особисті колекції ділянок, рослин і завдань; кеш SDK.
- **Supabase Storage** — поточне фото рослини та профілю; галерея або готові HTTPS-зображення.
- **Provider** — AuthState, GardenState, PhotoState. Збережено інтерфейс лабораторної №5.

Моделі: [lib/core/models/](lib/core/models/). Доступ до сервісів:
[GardenRepository](lib/core/repositories/garden_repository.dart) і
[PhotoRepository](lib/core/repositories/photo_repository.dart).

Налаштування, структура документів і сценарій захисту: [LAB6_DEMO.md](LAB6_DEMO.md).

```sh
flutter pub get
flutter run
flutter analyze --no-pub
flutter test --no-pub
```

Дані кожного користувача зберігаються в `users/{uid}`. Правила доступу:
[firestore.rules](firestore.rules). Для фото виконати
[supabase_storage.sql](supabase_storage.sql) у SQL Editor власного Supabase-проєкту.
Це навчальна конфігурація публічного bucket; облікові записи залишаються у Firebase.

Попередня локальна реалізація збережена в гілці `feature/lab5`, складніша lab6 —
у `backup/lab6-before-rework`.
