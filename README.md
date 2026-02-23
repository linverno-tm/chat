# ChatForge

> Production-oriented **1-to-1 Messenger** built with **Flutter + Firebase** (Android + Web)

[![Flutter](https://img.shields.io/badge/Flutter-3.x-blue?logo=flutter)](https://flutter.dev)
[![Firebase](https://img.shields.io/badge/Firebase-Backend-orange?logo=firebase)](https://firebase.google.com)
[![Riverpod](https://img.shields.io/badge/State-Riverpod-00BFA5)](https://riverpod.dev)
[![License](https://img.shields.io/badge/License-MIT-green)](#license)

A modern real-time messenger focused on clean architecture, security-first Firestore rules, and production-ready foundations.

- Real-time 1-to-1 chat
- Auth + profile + presence
- Reply / forward / edit / delete message actions
- Read receipts + unread counters
- FCM push notifications via Cloud Functions
- Android + Web support

---

## Why This Project Stands Out

**ChatForge** is not a toy chat demo. It is designed as a serious starter for a real product:

- Professional folder structure (feature-first + repository/provider separation)
- Strong security rules and data validation
- Cloud Functions for backend logic (push + username uniqueness + anti-spam guard)
- CI-ready workflow (analyze, test, build)
- Performance-aware pagination and search strategy

---

## Feature Highlights

### Core Messaging
- Deterministic chat id: `min(uid1, uid2)_max(uid1, uid2)`
- Real-time message stream with lazy pagination
- Message actions:
  - Reply
  - Forward to existing chat
  - Copy
  - Delete for me
  - Delete for everyone (sender + time-window guard)
  - Edit with `editedAt` and `version`

### Presence & UX
- Online/offline status + last seen
- Typing indicator with debounce and reliable reset
- Date grouping in chat timeline (`Today / Yesterday / Date`)
- Unread badge in chat list
- Empty states, skeleton loading, connection banner
- Light + dark theme support

### Push Notifications
- FCM token lifecycle management in `users/{uid}`
- Token refresh sync
- Cloud Function push trigger:
  - On message create
  - Targets recipient only
  - Sender never notified about own message

### Security & Backend Guards
- Firestore rules with strict ownership/participant access
- Type and key validation
- Sender spoofing protection
- Username uniqueness via Cloud Function transaction
- Anti-spam server-side guard in functions

---

## Tech Stack

**Frontend**
- Flutter
- flutter_riverpod

**Firebase**
- Firebase Auth
- Cloud Firestore
- Firebase Cloud Messaging (FCM)
- Cloud Functions
- Firebase Analytics
- Firebase Crashlytics
- Firebase Performance Monitoring

> Note: Firebase Storage is intentionally **not used** in this project.

---

## Architecture

```text
lib/
  core/
    firebase/
    services/
    errors/
  features/
    auth/
    users/
    chats/
  shared/
    widgets/
```

Pattern:
- `data` -> repositories/models
- `presentation` -> UI/screens/widgets
- `providers` -> Riverpod wiring

---

## Firestore Data Model

### `users/{uid}`
- uid
- email
- displayName
- displayNameLower
- username
- usernameLower
- bio
- isOnline
- lastSeenAt
- lastSeenVisibility
- fcmTokens
- createdAt
- updatedAt

### `chats/{chatId}`
- participants: `[uid1, uid2]`
- participantNames: `{uid1: name1, uid2: name2}`
- lastMessage
- lastMessageAt
- lastMessageSenderId
- unreadByUser: `{uid: int}`
- createdAt
- updatedAt

### `chats/{chatId}/messages/{messageId}`
- text
- searchText
- senderId
- senderName
- recipientUid
- statusByUser
- deletedFor
- replyToMessageId/replyToText/replyToSenderName
- forwardedFromName/forwardedFromChatId
- editedAt
- version
- createdAt

### `chats/{chatId}/typing/{uid}`
- uid
- isTyping
- updatedAt

---

## Cloud Functions

### `onMessageCreated`
Trigger: `chats/{chatId}/messages/{messageId}` onCreate

Responsibilities:
- Resolve recipient from chat participants
- Apply anti-spam guard
- Send targeted push notification
- Remove invalid FCM tokens

### `claimUsername` (callable)
Responsibilities:
- Enforce unique username
- Transaction-safe reservation in `usernames/{handle}`
- Keep previous username mapping clean

---

## Local Setup

### 1) Install Flutter dependencies
```bash
flutter pub get
```

### 2) Configure Firebase
```bash
flutterfire configure --project=chat-d72ac
```

### 3) Install & build functions
```bash
cd functions
npm install
npm run build
cd ..
```

### 4) Run app
```bash
flutter run -d chrome
flutter run
```

---

## Quality & CI

### Static checks
```bash
flutter analyze
```

### Tests
```bash
flutter test
flutter test integration_test
```

### GitHub Actions pipeline
This repo includes CI workflow for:
- Analyze
- Unit/widget/integration tests
- Web build
- Android debug build

Workflow file:
- `.github/workflows/flutter_ci.yml`

---

## Deploy

### Firestore rules
```bash
firebase deploy --only firestore:rules --project chat-d72ac
```

### Cloud Functions
```bash
cd functions
npm run build
cd ..
firebase deploy --only functions --project chat-d72ac
```

### Web (Firebase Hosting)
```bash
flutter build web --release
firebase deploy --only hosting --project chat-d72ac
```

---

## Required Firestore Composite Indexes

1. **Collection**: `chats`
- `participants` -> Array contains
- `lastMessageAt` -> Descending

2. **Path**: `chats/{chatId}/messages`
- `senderId` -> Ascending
- `createdAt` -> Descending

---

## Production Checklist

- Enable Email/Password in Firebase Auth
- Ensure Firestore DB is created
- Deploy Firestore rules and Cloud Functions
- Configure FCM Web Push certificate (VAPID key)
- Enable App Check for Firestore + Functions
- Verify Crashlytics and Analytics events

---

## Project Profile Link

Maintained by: **[linverno-tm](https://github.com/linverno-tm)**

If you like this project, a star on GitHub helps a lot.

---

## License

MIT
