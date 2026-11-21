# Garden Planner — лабораторна робота №6

Тема: «Синхронізація даних із хмарним сховищем. Робота з файлами та медіа».

## 1. Аудит і межі змін

До змін: Flutter + Provider, Firebase Authentication/Analytics/Crashlytics,
ділянки/рослини/завдання у `Map`, локальний JSON у SQLite або SharedPreferences.
Дата на головній була статичною, фото рослини — демонстраційним, дедлайни — текстом.

Збережено Flutter/Provider, авторизацію, профіль, відновлення пароля,
Analytics і Crashlytics, основні чотири вкладки та зелену Material 3 тему.
Не створювалися платні ресурси, не змінювався тариф, не публікувалися правила
в бойовий Firebase. Файли платформ, видалені до початку роботи, не відновлювались.
Головні ризики старих даних: відсутні ID, текстові дати, завдання без надійного
зв’язку з рослиною. Вони обробляються міграцією без видалення оригіналу.

## 2. Функціональні вимоги FR1–FR5

Статус «код реалізовано» не є підтвердженням проходження ручного E2E у Firebase.
Попередня нумерація лабораторних для функцій, крім відомої ЛР4, не припускається.

| № | Назва | Фактичний статус | Лабораторна |
|---|---|---|---|
| FR1 | Реєстрація, вхід, відновлення пароля | Наявний функціонал збережено; додано session gate. Ручна перевірка реального акаунта потрібна | ЛР4, інтеграція сесій — ЛР6 |
| FR2 | Головний екран і роботи на сьогодні | Код реалізовано: Firestore streams, поточна дата, фільтр дня; автоматизовані перевірки стану/UI | ЛР6 — хмарна частина |
| FR3 | CRUD ділянок і рослин | Код реалізовано; автоматизовані тести репозиторіїв і зв’язків; реальний Firebase E2E потрібен | Базова версія до ЛР6; Firestore — ЛР6 |
| FR4 | Планування і календар робіт | Код реалізовано: дата, тип, plantId, редагування/видалення/виконання, календар; автоматизовані перевірки | ЛР6 — оновлена реалізація |
| FR5 | Фото з галереї/камери та хмарне зберігання | Код реалізовано; ручний сценарій камера → Storage → Firestore ще потребує пристрою й налаштованого Storage | ЛР6 |

### Що не підтверджено або потребує налаштування

- Реєстрація/відновлення пароля через реальні email та робота з реальним проєктом Firebase.
- Синхронізація між двома фізичними пристроями.
- Дозволи галереї/камери на Android/iOS, вибір файлу у браузері.
- Доступність Storage bucket і тариф конкретного Firebase-проєкту; тариф не змінено.
- Ручний тест відновлення мережі на пристрої; код обробляє помилки транзакцій.
- Відсутні push-сповіщення та Cloud Functions: вони не додавались і не є підставою пропускати календар/CRUD/медіа.

## 3. Структура Cloud Firestore

```text
users/{firebaseAuthUid}                 # метадані синхронізації, не паролі
  plots/{plotId}
  plants/{plantId}
  tasks/{taskId}
```

ID нових сутностей генерується `collection.doc().id` один раз під час відкриття
форми. Назви та індекси списку не використовуються як ID. Firebase Auth сам
керує паролями; поле `PasswordHash` не створюється.

### users/{uid}

| Поле | Тип | Призначення |
|---|---|---|
| revision | integer | Версія саду, збільшується атомарно кожною операцією репозиторію |
| migrationCompleted | boolean, необов’язкове | Прапорець успішної міграції |
| migrationFingerprint | string, необов’язкове | SHA-256 початкового JSON |
| migrationCompletedAt | Timestamp, необов’язкове | Серверний час завершення міграції |

### plots/{plotId}

| Поле | Тип | Призначення |
|---|---|---|
| name | string | Назва ділянки |
| description | string | Опис/розмір |
| legacyData | map, необов’язкове | Незмінений оригінал старого запису після перенесення |

### plants/{plantId}

| Поле | Тип | Призначення |
|---|---|---|
| name | string | Назва рослини |
| species | string | Вид/сорт |
| quantity | integer ≥ 0 | Кількість |
| plotId | string або null | Стабільний ID ділянки; null означає «Без ділянки» |
| plantedAt | Timestamp або null | Дата посадки; у Dart — DateTime? |
| photoUrl | string або null | URL фотографії |
| photoPath | string або null | Шлях для заміни/видалення об’єкта Storage |
| legacyData | map, необов’язкове | Початкові дані, включно з нерозпізнаною датою/кількістю |

### tasks/{taskId}

| Поле | Тип | Призначення |
|---|---|---|
| title | string | Назва роботи |
| type | string | Полив, обрізка, збір врожаю, підживлення, догляд |
| plantId | string або null | ID рослини; null допустимий після видалення рослини або для старого завдання |
| dueAt | Timestamp або null | Дата виконання; null лише для перенесеного/історичного запису |
| done | boolean | Стан виконання |
| legacyData | map, необов’язкове | Початковий запис, зокрема place/deadline/plantIndex/iconType |

Для нової роботи UI вимагає наявну рослину та дату. Роботи без дати після
міграції показуються окремо, щоб не загубитися у фільтрі «на сьогодні».
Дата з календаря — локальна дата користувача; Timestamp відновлюється у DateTime.

## 4. Моделі та репозиторії

Моделі: [Plot](lib/core/models/plot.dart), [Plant](lib/core/models/plant.dart),
[GardenTask](lib/core/models/garden_task.dart). Кожна має `fromFirestore` і
`toFirestore`; ID береться з документа, дата кодується через `Timestamp`.

Репозиторії:

- [PlotRepository](lib/core/repositories/plot_repository.dart).
- [PlantRepository](lib/core/repositories/plant_repository.dart).
- [GardenTaskRepository](lib/core/repositories/garden_task_repository.dart).
- Спільні CRUD-операції: [FirestoreRepository](lib/core/repositories/firestore_repository.dart).
- [GardenMigration](lib/core/repositories/garden_migration.dart).
- [GardenStorage](lib/core/repositories/garden_storage.dart) залишено для читання старого JSON.
- [PhotoRepository / FirebasePhotoRepository](lib/core/repositories/photo_repository.dart).

Приклад завантаження списку (реальний принцип спільного репозиторію):

```dart
Stream<List<T>> watchAll() => documents.snapshots().map(
  (snapshot) => snapshot.docs
      .map((doc) => decode(doc.id, doc.data()))
      .toList(),
);

Future<List<T>> getAll() async => (await documents.get()).docs
    .map((doc) => decode(doc.id, doc.data()))
    .toList();
```

Кожен репозиторій прив’язаний до одного UID. Є getAll, getById, watchAll,
create, update, delete. UI не містить Firestore-запитів.
Створення/оновлення перевіряє існування батьківського запису у транзакції.
Видалення ділянки атомарно очищує plotId рослин і залишає самі рослини.
Видалення рослини очищує plantId завдань, залишаючи історію робіт.
Усі зміни репозиторіїв збільшують revision для перевірки конкурентних операцій.

Безпечна межа масового видалення — 400 пов’язаних записів; перевищення дає
помилку до запису, а не часткове видалення. Конкурентне редагування з іншого
клієнта, що змінило revision під час підготовки видалення, вимагає повтору.

## 5. Provider та стани інтерфейсу

[GardenState](lib/core/providers/garden_state.dart) зберігає типізовані списки,
керує підписками на три колекції та забезпечує пошук/фільтрацію/CRUD.
Є loading, error, empty і стан виконання операції. Помилки Firestore
перетворюються на зрозумілі повідомлення з можливістю повтору.

Під час виходу/зміни UID підписки скасовуються, списки очищуються синхронно.
Лічильник поколінь ігнорує пізні події старих запитів. Session gate також
закриває маршрути деталей і форми попереднього користувача.
Автовідновлення Firebase-сесії після перезапуску обробляється `authStateChanges`.

Два окремі менеджери створення й редагування:

```dart
enum OperationStatus { idle, loading, success, error }

class CreateRecordState extends RecordOperationState {}
class UpdateRecordState extends RecordOperationState {}
```

Це два окремі ChangeNotifier, що успадковують спільну реалізацію переходів,
а не BLoC. Кожна форма створює власний відповідний notifier через Provider.
Спільний код із [record_operation_state.dart](lib/core/providers/record_operation_state.dart):

```dart
Future<bool> run(Future<void> Function() action) async {
  if (isLoading || _disposed) return false;
  status = OperationStatus.loading;
  error = null;
  notifyListeners();
  try {
    await action();
    status = OperationStatus.success;
    return true;
  } catch (e) {
    error = readableError(e);
    status = OperationStatus.error;
    return false;
  } finally {
    if (!_disposed) notifyListeners();
  }
}
```

Повторне натискання блокується. Форма закривається лише після успіху;
помилка залишається у формі. Контролери звільняються. Під час збереження
закриття форми блокується. Firestore-транзакції потребують мережі: застосунок
не заявляє про успішний запис до підтвердження сервера. Наявні snapshot-дані
можуть відображатися з SDK cache, але повний автономний режим не заявляється.

## 6. Безпечна міграція

1. Після входу читається старий JSON лише для поточного UID.
2. Наявність хмарних записів перевіряється на сервері, не лише в кеші.
3. Якщо сад порожній, на головній пропонується перенесення з попередженнями.
4. ID утворюються з SHA-256 UID + типу + вмісту старого запису. Лічильник
   використовується лише для розрізнення повністю однакових дублів, не як ID списку.
5. Старі назви ділянок перетворюються на plotId; старий plantIndex використовується
   виключно для відновлення зв’язку з новим plantId.
6. Нерозпізнані дати, кількості та відсутні зв’язки показуються в попередженнях;
   вихідний запис повністю зберігається у legacyData.
7. Неоднозначні дублікати назв ділянок зупиняють перенесення, щоб не вгадувати зв’язок.
8. Дані та marker завершення записуються однією транзакцією після повторної
   перевірки порожнього саду/revision. Відмова — жодних часткових записів.
9. Повторний запуск бачить marker, не створює дублі. У разі втрати відповіді
   сервера повторна перевірка marker визначає результат.
10. Локальна копія не видаляється й не перезаписується новою версією.

Автоматична міграція обмежена 400 документами для атомарності. Більші набори
залишаються локально з явною помилкою; потрібне окреме узгоджене порційне
перенесення. Уже наявний непорожній/частково вручну імпортований хмарний сад
автоматично не об’єднується і не перезаписується. Нові акаунти порожні:
демонстраційні дані більше автоматично не завантажуються у хмару.

## 7. Firestore Security Rules

Повні готові правила: [firestore.rules](firestore.rules).

Основна перевірка власника для users і кожної підколекції:

```text
function owner(uid) {
  return request.auth != null && request.auth.uid == uid;
}
```

Додатково перевіряються поля/типи сутностей, невід’ємна кількість, Timestamp
для дат, відсутність сторонніх полів. Невказані шляхи закриті за замовчуванням.
Немає `allow read, write: if true`. Правило документа users не успадковується
підколекціями: для plots/plants/tasks є окремі match-блоки.

Правила ізолюють власників і перевіряють базову схему; цілісність зв’язків та
бізнес-операції забезпечують транзакції репозиторіїв. Адміністративні записи
через Console/Admin SDK можуть обійти цю логіку — їх не слід робити паралельно
з міграцією. ID зв’язків завжди інтерпретуються в межах поточного users/{uid}.

## 8. Фото рослин і Cloud Storage

[PhotoUploadState](lib/core/providers/photo_upload_state.dart) керує вибором,
попереднім переглядом, upload/progress/save/error/retry. Галерея доступна через
image_picker; камера — Android/iOS та підтримуваний браузером сценарій Web.
Desktop без camera delegate не показує кнопку камери.
Додано iOS описи дозволів камери/фотобібліотеки й Android INTERNET.

Шлях: `users/{uid}/plants/{plantId}/{uniqueFileName}`.
Завантаження використовує Uint8List і putData, не універсальний dart:io File.
Приклад ключової операції:

```dart
final task = reference.putData(
  bytes,
  SettableMetadata(contentType: contentType, cacheControl: 'private,max-age=3600'),
);
await task;
final url = await reference.getDownloadURL();
await garden.updatePlantPhoto(plantId, url, reference.fullPath);
```

Нове фото не перезаписує старий об’єкт. Старе фото залишається до успішного
оновлення документа Plant. Якщо запис метаданих не вдався, можна повторити
збереження. Невдала очистка зайвого об’єкта не приховується.
При видаленні рослини фото не видаляються автоматично: це не блокує CRUD,
але власнику може знадобитися ручне очищення невикористовуваних об’єктів.

Повні правила: [storage.rules](storage.rules). Читання/запис/видалення лише
власнику UID; upload лише JPEG/PNG/GIF/WebP до 5 MiB. Інші шляхи закриті.
Download URL Firebase містить capability token: той, кому власник передасть
цей URL, може прочитати відповідний файл. Не публікуйте URL приватних фото.

### Storage без зміни тарифу

За замовчуванням реалізовано Firebase Storage. Bucket має бути налаштований
власником. Якщо Console вимагає Blaze, код не змінює тариф автоматично.
Для такого випадку підготовлено [SupabasePhotoRepository](lib/core/repositories/supabase_photo_repository.dart),
сумісний приватний backend; [інструкція](tools/supabase/README.md) і
[SQL-політики](tools/supabase/storage.sql) містять налаштування та обмеження.
Потрібні Firebase third-party integration у Supabase і trusted Admin-призначення
custom claim `role: authenticated` користувачам. Для навчального проєкту
це можна адмініструвати вручну без Cloud Functions. Публічний bucket не потрібний.
Вибір backend: обидва `--dart-define=SUPABASE_URL=...` і
`--dart-define=SUPABASE_ANON_KEY=...`; без цих параметрів використовується Firebase.
Приватні signed URLs Supabase оновлює [PlantPhoto](lib/core/widgets/plant_photo.dart)
з довготривалого photoPath: це працює у картці й у списку рослин.
Ключ service_role не повинен потрапляти до Flutter або репозиторію.

## 9. REST API

У початковому застосунку не було стороннього садівничого REST API.
Додавати сторонній API лише для формального виконання пункту №9 не потрібно.
Якщо обрано альтернативний Supabase Storage backend, його HTTP-виклики є
транспортом медіасховища, а не новим джерелом бізнес-даних. Використовується
прямий пакет http без додавання садівничого API:

| Метод | Шлях | Призначення |
|---|---|---|
| POST | /storage/v1/object/{bucket}/{path} | Upload байтів, x-upsert=false |
| POST | /storage/v1/object/sign/{bucket}/{path} | Тимчасовий URL приватного файла |
| DELETE | /storage/v1/object/{bucket} | Видалення конкретного шляху через prefixes |

Кожен запит передає публічний apikey і Firebase ID token у Bearer-заголовку.
Є timeout, перевірка HTTP-кодів, JSON-відповіді й валідація підписаного URL;
секретні ключі/тіла помилок не логуються. Поведінка перевіряється HTTP-моками,
але не в реальному Supabase-проєкті. Подробиці — [у налаштуванні backend](tools/supabase/README.md).

## 10. Налаштування Firebase вручну

1. Відкрити наявний проєкт `fb-garden-planer` у Firebase Console.
2. Authentication → Sign-in method: переконатися, що Email/Password увімкнено.
3. Firestore Database → Create database, якщо бази ще немає. Вибрати регіон
   свідомо; не створювати базу повторно, якщо вона вже є.
4. Firestore → Rules: вставити весь вміст firestore.rules і Publish.
5. Storage: перевірити наявний bucket і тариф. Не переходити на платний план
   без окремого рішення власника. Якщо bucket доступний, опублікувати storage.rules.
6. Перевірити storageBucket у наявному firebase_options.dart. Він уже містить
   параметри проєкту; повторний flutterfire configure не обов’язковий без змін конфігурації.
7. За потреби CLI: `firebase deploy --only firestore:rules,storage --project fb-garden-planer`.
   Цю команду під час реалізації не виконували.
8. Для iOS встановити pods на macOS, перевірити deployment target відповідно
   до поточних Firebase/image_picker та перевірити системні дозволи на пристрої.
9. Не створювати в users паролі. Всі записи користувача — лише під його Auth UID.

Додаткових composite indexes поточні списки не потребують: завантаження за
колекцією користувача, фільтри дня/пошуку локальні; cleanup використовує
рівність одного поля.

## 11. Перевірки та запуск

Команди:

```powershell
flutter pub get
flutter analyze
flutter test
flutter devices
flutter run -d <device-id>
```

Dart-файли форматуються Dart formatter через інтеграцію редактора, щоб
не втратити незбережені зміни. Фактичні результати наведені нижче;
незапущені перевірки не вважаються успішними.

### Правила в емуляторі

Тести: [tools/security/rules.test.mjs](tools/security/rules.test.mjs).
Використовується лише `demo-garden-planner`, не production-проєкт.

```powershell
npm.cmd --prefix tools/security ci
# Java 21+ має бути доступна через JAVA_HOME/PATH.
firebase emulators:exec --project demo-garden-planner --only firestore,storage "npm.cmd --prefix tools/security test"
```

Для ручної перевірки UI з емуляторами:

```powershell
firebase emulators:start --project fb-garden-planer --only auth,firestore,storage
# В іншому терміналі; для Android Emulator host = 10.0.2.2.
flutter run --dart-define=FIREBASE_EMULATOR_HOST=10.0.2.2
```

Порожнє FIREBASE_EMULATOR_HOST означає звичайний Firebase.
Для ручного UI-запуску project ID емуляторів збігається з наявним
firebase_options.dart; --dart-define спрямовує Auth/Firestore/Storage на локальні
порти. Облікові записи емулятора окремі від реальних. Автоматизовані Node-тести
натомість використовують виключно demo-garden-planner.
Платформні каталоги Web/Windows/Linux/macOS частково видалені у вихідній
робочій копії; вони не відновлювалися автоматично. Реальний запуск на цих
платформах потребує окремого відновлення їхніх runner-файлів.

### Результати

Середовище: Flutter 3.47.4 stable, Dart 3.13.3, Windows; Firebase CLI 15.35.0.

| Перевірка | Фактичний результат |
|---|---|
| flutter pub get | exit 0; залежності отримано |
| Dart format | Виконано через dart_format редактора для доданих/змінених Dart-файлів |
| flutter analyze --no-pub | exit 0, No issues found |
| flutter test --no-pub --reporter expanded | exit 0, **84/84** тести пройшли |
| Firestore + Storage Emulator / Node tests | exit 0, **6/6** тестів пройшли |
| git diff --check | exit 0; whitespace-помилок немає; є стандартні попередження Git LF/CRLF |
| npm audit тестових інструментів | 0 vulnerabilities після сумісного override @grpc/grpc-js |
| flutter devices | Windows, Chrome, Edge; Android/iOS пристрій не підключений |
| Production Firebase, реальні фото, два пристрої | Не запускалося; потрібні ручні налаштування/пристрої |
| Реальний Supabase RLS | Не запускалося; перевірено HTTP-поведінку моками, політики підготовлено |

Flutter-тести перевіряють roundtrip моделей/Timestamp/null, репозиторії CRUD,
пошук і зв’язки, очищення/зміну користувача та пізні події старих підписок,
міграцію/повтор/наявні хмарні дані/ліміти/помилки, неможливі ISO-дати,
високосний день і часові поля, форми й блокування double-submit, loading/error/retry,
збереження новішого done/фото при редагуванні старої моделі, роботи без дати,
медіа-upload/cleanup/retry і HTTP-контракт Supabase.

У fake_cloud_firestore 4.5.0 виявлено обмеження тестового transaction adapter:
він ігнорує SetOptions та не очікує завершення записів. Тому
[TestFirestore](test/support/test_firestore.dart) використовує його in-memory batch
із коректним merge/await. Це не симулює серверні transaction retries або Rules.
Rules перевірено окремим реальним Firebase Emulator, не цим fake.

Шість Node-тестів: owner CRUD/foreign+anonymous denied для кожної з трьох
колекцій; перевірка схеми/заборони PasswordHash; Storage owner/foreign/guest;
Storage MIME/розмір. Повідомлення PERMISSION_DENIED у логах цих негативних
тестів очікувані, а не помилки запуску.

## 12. Скриншоти та ручні сценарії для звіту

Скриншоти не створювалися й не підмінялися макетами. Зробити вручну:

1. Вхід/реєстрація, відновлення пароля.
2. Головна з реальною датою, ділянками та роботами лише поточного дня.
3. Створена ділянка та рослина з прив’язкою до неї.
4. Перейменована ділянка: рослина залишилась на ній.
5. Видалена ділянка: рослина збережена як «Без ділянки».
6. Календар з роботами обраної дати, форма створення/редагування завдання.
7. Виконане завдання та видалення завдання.
8. Вибір галереї/камери, preview, progress, фото в картці після перезапуску.
9. Firebase Console: users/{uid}/plots, plants, tasks, Timestamp, photoUrl.
10. Вкладки Firestore Rules і Storage Rules або Supabase Policies.
11. Пропозиція міграції/попередження і результат; старий JSON залишається.
12. Другий пристрій з тим самим акаунтом бачить ті самі зміни.
13. Вихід і вхід іншого акаунта без попередніх даних.
14. Помилка мережі та відмова доступу; повтор після відновлення з’єднання.
15. Результат автоматизованих тестів, окремо правила в Emulator.

## 13. Завдання методички №1–9

| № | Результат |
|---|---|
| 1 | Таблиця FR1–FR5 вище; код і E2E-статус розділено |
| 2 | Невиконані/непідтверджені сценарії та причини наведено |
| 3 | Firestore SDK, typed models, структура і поля реалізовані; Console налаштовує власник |
| 4 | Firestore/Storage rules перевірено: 6/6 Emulator-тестів; production deployment не виконувався |
| 5 | Окремі репозиторії з Future/Stream і CRUD реалізовані |
| 6 | Списки переведено на Firestore, loading/error/empty, пошук і зміна акаунта реалізовані |
| 7 | Provider з двома notifier створення/редагування, стани й захист від double-submit |
| 8 | Галерея/камера, preview, upload, URL у Plant, правила; реальний bucket/пристрій потребують ручної перевірки |
| 9 | Початковий сторонній REST API відсутній; HTTP-транспорт опційного Supabase Storage задокументовано |

## 14. Офіційні джерела

- [Cloud Firestore Flutter](https://firebase.google.com/docs/firestore/quickstart?platform=flutter).
- [Firestore transactions](https://firebase.google.com/docs/firestore/manage-data/transactions).
- [Flutter Storage uploads / putData](https://firebase.google.com/docs/storage/flutter/upload-files).
- [image_picker platform setup](https://pub.dev/packages/image_picker).

## 15. Створені та змінені файли

### Створені

- Моделі: [plot.dart](lib/core/models/plot.dart), [plant.dart](lib/core/models/plant.dart), [garden_task.dart](lib/core/models/garden_task.dart).
- Репозиторії: [firestore_repository.dart](lib/core/repositories/firestore_repository.dart), [plot_repository.dart](lib/core/repositories/plot_repository.dart), [plant_repository.dart](lib/core/repositories/plant_repository.dart), [garden_task_repository.dart](lib/core/repositories/garden_task_repository.dart), [garden_migration.dart](lib/core/repositories/garden_migration.dart), [photo_repository.dart](lib/core/repositories/photo_repository.dart), [supabase_photo_repository.dart](lib/core/repositories/supabase_photo_repository.dart).
- Provider: [record_operation_state.dart](lib/core/providers/record_operation_state.dart), [photo_upload_state.dart](lib/core/providers/photo_upload_state.dart).
- Віджети: [record_forms.dart](lib/core/widgets/record_forms.dart), [garden_status.dart](lib/core/widgets/garden_status.dart), [plant_photo.dart](lib/core/widgets/plant_photo.dart), [plant_photo_editor.dart](lib/core/widgets/plant_photo_editor.dart).
- Правила: [firestore.rules](firestore.rules), [storage.rules](storage.rules).
- Тести: [models_test.dart](test/models_test.dart), [repositories_test.dart](test/repositories_test.dart), [garden_migration_test.dart](test/garden_migration_test.dart), [garden_status_test.dart](test/garden_status_test.dart), [photo_upload_state_test.dart](test/photo_upload_state_test.dart), [supabase_photo_repository_test.dart](test/supabase_photo_repository_test.dart).
- Тестові helpers: [memory_garden_storage.dart](test/support/memory_garden_storage.dart), [delayed_firestore.dart](test/support/delayed_firestore.dart), [test_firestore.dart](test/support/test_firestore.dart).
- Emulator-тести: [package.json](tools/security/package.json), [package-lock.json](tools/security/package-lock.json), [.gitignore](tools/security/.gitignore), [rules.test.mjs](tools/security/rules.test.mjs).
- Supabase: [README.md](tools/supabase/README.md), [storage.sql](tools/supabase/storage.sql).
- Звіт: цей документ.

### Змінені

- [pubspec.yaml](pubspec.yaml), [pubspec.lock](pubspec.lock): нові SDK/медіа/HTTP/тестові залежності без довільного major upgrade наявних Firebase-пакетів.
- [analysis_options.yaml](analysis_options.yaml): виключено node_modules інструментів із Dart-аналізу.
- [firebase.json](firebase.json): правила й порти емуляторів; попередня FlutterFire-конфігурація збережена.
- [main.dart](lib/main.dart): intl, session gate, opt-in емулятори.
- [garden_state.dart](lib/core/providers/garden_state.dart): typed дані/streams/CRUD/міграція/account isolation.
- [task_actions.dart](lib/core/widgets/task_actions.dart): typed дії завдань і спільна картка.
- Екрани: [auth_screen.dart](lib/screens/auth_screen.dart), [home_screen.dart](lib/screens/home_screen.dart), [plots_screen.dart](lib/screens/plots_screen.dart), [plot_details_screen.dart](lib/screens/plot_details_screen.dart), [plants_screen.dart](lib/screens/plants_screen.dart), [plant_details_screen.dart](lib/screens/plant_details_screen.dart), [profile_screen.dart](lib/screens/profile_screen.dart).
- [AndroidManifest.xml](android/app/src/main/AndroidManifest.xml), [Info.plist](ios/Runner/Info.plist): INTERNET/описи доступу до камери й галереї.
- [garden_state_test.dart](test/garden_state_test.dart), [widget_test.dart](test/widget_test.dart): старі Map/smoke-тести замінено змістовними перевірками.
- Flutter pub get автоматично оновив реєстрацію плагінів у [GeneratedPluginRegistrant.swift](macos/Flutter/GeneratedPluginRegistrant.swift); цей файл уже мав незакомічені зміни до роботи. Старі сторонні видалення runner-файлів не належать цій реалізації.

Локальний [garden_storage.dart](lib/core/repositories/garden_storage.dart) навмисно
не змінено: його формат/ключі залишилися сумісними зі старими даними.
