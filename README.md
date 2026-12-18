# Практична робота 11 (Частина 2): Система авторизації з JWT

## Варіант: 1

## API: https://reqres.in (ReqRes API)

> **Допоможи на основі цього коду сформувати звіт в README.md**

## Опис

Flutter-додаток з повноцінною JWT авторизацією через Dio. Реалізовано реєстрацію,
логін, автологін після перезапуску, захищені запити з Bearer токеном, автоматичний
refresh при 401, secure storage для токенів, Provider для state management.

## Архітектура
```markdown
lib/
├── main.dart
├── core/
│ ├── network/
│ │ ├── dio_client.dart
│ │ └── interceptors/
│ │ ├── auth_interceptor.dart
│ │ ├── error_interceptor.dart
│ │ └── logging_interceptor.dart
│ └── storage/
│ └── token_storage.dart
├── features/
│ ├── auth/
│ │ ├── auth_provider.dart
│ │ ├── login_screen.dart
│ │ └── register_screen.dart
│ └── main/
│ └── profile_screen.dart
└── shared/
└── models/
└── user.dart
```

## Реалізовані функції

- [x] Dio з BaseOptions (timeout 10s, validateStatus < 500)
- [x] AuthInterceptor (QueuedInterceptor) - додає Bearer token + x-api-key
- [x] Автоматичний refresh токена при 401 + retry запиту
- [x] ErrorInterceptor - централізована обробка DioException
- [x] SimpleLoggingInterceptor - логи тільки в debug mode
- [x] TokenStorage - flutter_secure_storage для токенів
- [x] AuthProvider (Provider) - стан: unknown / authenticated / unauthenticated
- [x] POST /api/register - з формою валідації
- [x] POST /api/login - з "Remember me"
- [x] GET /api/users/2 - захищений endpoint
- [x] Логін: валідація email regex + пароль мін. 8 символів
- [x] Реєстрація: email + password + confirm password
- [x] Auto-login при перезапуску (bootstrap зберігає токен)
- [x] Logout: очищення токенів + редирект на login
- [x] AuthGate - автоматичне перемикання екранів за статусом
- [x] SnackBar для помилок логіну/реєстрації

## Як працює JWT авторизація

### 1. Логін

1. Користувач вводить email + password
2. POST /api/login повертає `{token: "..."}`
3. Токен зберігається в `flutter_secure_storage`
4. `AuthProvider` оновлює статус на authenticated
5. `AuthGate` переключає UI на ProfileScreen

### 2. Автологін при перезапуску

1. `main()` викликає `authProvider.bootstrap()`
2. Перевірка: чи є токен у secure storage
3. Якщо є - виконується GET /api/users/2 з Bearer
4. Успіх - статус authenticated, показати профіль
5. Помилка - очистити токени, статус unauthenticated, показати login

### 3. Автоматичний refresh при 401

1. Запит виконується з простроченим токеном
2. Сервер повертає 401
3. `AuthInterceptor.onError` ловить DioException
4. Викликається `_tryRefresh()` - отримати новий токен
5. Якщо новий токен є - повтор запиту з новим Authorization header
6. Якщо refresh не вдався - очистити токени, повернути помилку в UI

### 4. Logout

1. Користувач натискає "Вийти"
2. Confirmation dialog
3. `tokenStorage.clear()` - видалення токенів
4. `AuthProvider._status = unauthenticated`
5. `AuthGate` показує LoginScreen

## Interceptors

### AuthInterceptor (QueuedInterceptor)

**Чому `QueuedInterceptor`?** - щоб паралельні запити не робили refresh одночасно.
Черга обробки гарантує, що тільки один запит оновить токен, інші чекають.

- `onRequest`: додає `Authorization: Bearer <token>` (крім `/api/login` і `/api/register`)
- `onRequest`: додає `x-api-key: reqres-free-v1` (вимога ReqRes)
- `onError`: при 401 - refresh + retry запиту (тільки один раз, через флаг `__retried`)

### ErrorInterceptor

Мапить `DioExceptionType` → `AppException` з українським повідомленням:
- `connectionTimeout` → "Час з'єднання вичерпано"
- `sendTimeout` → "Час відправки вичерпано"
- `receiveTimeout` → "Час отримання вичерпано"
- `badResponse` → залежно від статусу (401 "Невірний email або пароль", 422 "Помилка валідації", 500+ "Помилка сервера")
- `connectionError` → "Немає з'єднання з сервером"
- `cancel` → "Запит скасовано"

### SimpleLoggingInterceptor

Логи тільки в `kDebugMode`. Показує метод, URI, статус, помилку.

## Валідація

### Email

Regex: `^[\w.+-]+@[\w-]+\.[\w.-]+$`
Перевіряється на обох формах (login, register).

### Пароль

Мінімум 8 символів. У формі реєстрації додатково `confirmPassword` -
перевірка `v == _passwordCtrl.text`.

## State Management через Provider

```dart
enum AuthStatus { unknown, authenticated, unauthenticated }

class AuthProvider extends ChangeNotifier {
  AuthStatus _status = AuthStatus.unknown;
  User? _user;
  bool _loading = false;
  String? _error;
  // ...
}
```

- bootstrap() - виклик при старті

- login() / register() - повертає bool (успіх/невдача)

- logout() - очищає все

- refreshProfile() - повторно GET /api/users/2

ChangeNotifierProvider.value на верхньому рівні. AuthGate через
context.watch<AuthProvider>() реагує на зміну статусу.

## Виклики та рішення
ReqRes API вимагає x-api-key
Сучасний ReqRes без API-ключа повертає 401 на всі endpoints.
Рішення: у AuthInterceptor.onRequest додано options.headers['x-api-key'] = 'reqres-free-v1'.

Refresh токена в ReqRes немає
ReqRes не має окремого /api/refresh. Токен просто повертається при логіні.
Рішення: _tryRefresh() повертає поточний токен як "refresh". У продакшені тут
був би окремий HTTP запит на /refresh endpoint.

Множинні 401 одночасно
Якщо декілька запитів у флайті отримали 401, кожен може запустити refresh.
Рішення: QueuedInterceptor обробляє onError послідовно - тільки перший запит
робить refresh, решта бачать оновлений токен через tokenStorage.

Нескінченний цикл refresh
Якщо після refresh сервер знову повертає 401 - запит буде retry безкінечно.
Рішення: прапорець options.extra['__retried'] = true перед retry. Другий 401
вже не тригерить refresh.

Auto-login при перезапуску
Потрібно, щоб користувач залишався залогіненим після закриття додатку.
Рішення: bootstrap() читає токен з secure storage. Якщо є - робить GET /api/users/2
для перевірки валідності. Тільки після успіху статус authenticated.

"Remember me" не впливає на зберігання
У ReqRes токен завжди однаковий, тому просто зберігаємо прапорець у secure storage
для логічної сумісності. У продакшені при rememberMe = false зберігали б токен
тільки в пам'яті (Provider), а не в storage.

Profile з Response ReqRes
ReqRes повертає {data: {id: 2, email: ..., ...}} (обгортка). Треба витягти.
Рішення: body['data'] as Map<String, dynamic>? ?? body - якщо є обгортка,
беремо з data, інакше - весь body.

# Декларація використання ШІ
Під час виконання роботи використано інструмент Deepseek.
Мета: отримати структуру проєкту, шаблони DioClient і interceptors для JWT.
Промпт: «Створи Flutter-додаток за варіантом 1 практичної роботи 11 (Частина 2):
Система авторизації з JWT на ReqRes API з Dio, QueuedInterceptor, flutter_secure_storage
і Provider».
Згенерований код перевірено, запущено локально, виправлено помилки
(x-api-key для ReqRes, QueuedInterceptor для множинних 401, флаг retry,
обгортка data в response), та переписано більшу частину коду власноруч.