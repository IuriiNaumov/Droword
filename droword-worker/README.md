# Droword API Worker

Cloudflare Worker, проксирующий запросы к Anthropic Claude и OpenAI TTS.

## Эндпоинты

| Метод | Путь | Описание |
|-------|------|----------|
| POST | `/translate` | Перевод слова через Claude |
| POST | `/suggest` | Подсказки слов через Claude |
| POST | `/tts` | Озвучка через OpenAI TTS |
| GET | `/w/<token>` | Веб-карточка слова, которым поделились (кнопки «Добавить в мой словарь» и App Store) |
| GET | `/l/<token>` | Веб-список до 20 слов, которыми поделились (кнопка «Добавить в мой словарь» → `droword://list/<token>`) |
| GET | `/.well-known/apple-app-site-association` | Универсальные ссылки `/w/*` и `/l/*` для `587TJ8A7UX.com.droword` |
| POST | `/events` | Анонимные события приложения → Cloudflare Analytics Engine (binding `EVENTS`, dataset `droword_events`; без привязки ответ `stored: 0`) |
| POST | `/check-sentence` | Проверка предложения ученика со словом: `usesWord`, `ok`, `corrected`, `note` |
| POST | `/conjugate` | Спряжение глагола: `isVerb`, `tenses[{name, original, rows[{person, form}]}]` (20/мин, 150/день на IP) |
| POST | `/path` | Путь из 12 шагов под язык и уровень (`steps[{id, kind, title, goal}]`, 6/мин, 30/день) |
| POST | `/step` | Мини-урок шага: объяснение, примеры, диалог, 4 упражнения, слова, вопрос (10/мин, 80/день) |
| POST | `/check-answer` | Проверка свободного ответа: `ok`, `corrected`, `note`, `mistakes[{label, fix}]` (12/мин, 80/день) |
| POST | `/level-check` | 12 вопросов A1–C2 для проверки уровня (4/мин, 10/день) |

## Установка

```bash
cd droword-worker
npm install
```

## Локальная разработка

```bash
npm run dev
```

Worker будет доступен на `http://localhost:8787`.

Для локальной разработки создай файл `.dev.vars`:

```
ANTHROPIC_API_KEY=sk-ant-...
OPENAI_API_KEY=sk-proj-...
APP_KEY=...
AZURE_SPEECH_KEY=...
AZURE_SPEECH_REGION=swedencentral
```

## Деплой

### 1. Залогинься в Cloudflare

```bash
npx wrangler login
```

### 2. Установи секреты

```bash
npx wrangler secret put ANTHROPIC_API_KEY
npx wrangler secret put OPENAI_API_KEY
npx wrangler secret put APP_KEY
npx wrangler secret put AZURE_SPEECH_KEY
npx wrangler secret put AZURE_SPEECH_REGION
```

### 3. Задеплой

```bash
npm run deploy
```

Worker будет доступен на `https://droword-api.<твой-аккаунт>.workers.dev`.

## Защита

Ключ в приложении не секрет: его достают из IPA. На воркере это компенсируется лимитами, а не «прятанием» ключа.

- `X-App-Key` обязателен. Без него — 401.
- CORS закрыт: браузерный `fetch` с сайта не пройдёт. Нативное iOS-приложение CORS не использует.
- Тело больше ~1.8 MB — 413. TTS/слова/списки обрезаются.
- Лимиты по IP (минута / день): translate 40/250, suggest 12/40, tts 12/80, extract-words 6/20, story 8/30. Счётчик — Cache API, небольшой овершут возможен.
- Ошибки Anthropic/OpenAI наружу не светятся.

Лимиты free/PRO по-прежнему живут в приложении. Обогнать paywall прямым вызовом API всё ещё можно, но жечь Claude пачкой запросов — уже нет.

## Формат запросов

### /translate

```json
{
  "word": "hello",
  "learningLanguage": "English",
  "nativeLanguage": "Русский"
}
```

### /suggest

```json
{
  "words": ["hello", "world", "cat"],
  "learningLanguage": "English",
  "nativeLanguage": "Русский"
}
```

### /tts

```json
{
  "text": "Hello world",
  "voice": "coral",
  "format": "mp3"
}
```

Возвращает `audio/mpeg` данные.
