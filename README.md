# CampusMarket | CS310 Group 14

## Step 3 · Data integration and core functionality

Verified Sabancı University members can publish and manage listings, search
active items and message sellers. The default Android demo uses local Firebase
emulators with photo uploads. The shared Spark project supports text listings
and chat. **Use the shared setup below for the TA account in the SUCourse PDF.**

### Run the local demo

Use **Flutter 3.47.9 stable**, **Dart 3.13.7**, **Java 21 or newer** and the
[Firebase CLI](https://firebase.google.com/docs/cli). Start an Android emulator
in Android Studio and open two terminals at the project root.

In the first terminal, start the local services and keep them running.

```sh
firebase emulators:start --project demo-campusmarket-step3 --only auth,firestore,storage --export-on-exit=./firebase-export
```

In the second terminal, run the app in debug mode.

```sh
flutter pub get
flutter devices
flutter run
```

If several devices are connected, append `-d` and the Android emulator ID.
The Android app uses `10.0.2.2` to reach Auth on port 9099, Firestore on 8180
and Storage on 9199. Inspect records in the [Emulator UI](http://127.0.0.1:4000).
A graceful shutdown exports the local data. Add `--import=./firebase-export`
to the Firebase command on later runs to restore it.

Create two local accounts for a seller and buyer. For each one, use a made-up
address ending in `@sabanciuniv.edu`, open the Auth emulator's verification
link on the host and tap **I have verified my email** in the app. Copy a
sample photo from `assets/images/` to the Android gallery for the seller.
To rehearse without photos locally, use `flutter run --dart-define=TEXT_ONLY_DEMO=true`.

### Use the shared Spark project for grading

The shared TA account only works with the cloud configuration. Use a separate
Android emulator. Save the client configuration from the private SUCourse PDF
as `firebase-local.json` outside the repository, for example in its parent
directory. Leave `FIREBASE_STORAGE_BUCKET` unset. Run from the project root.

```sh
flutter pub get
flutter run --dart-define-from-file=../firebase-local.json
```

If you already have an ignored local copy in the project root, the equivalent
command is `flutter run --dart-define-from-file=firebase-local.json`.
Sign in with the test credentials from the PDF. The shared Android client uses
Email/Password authentication and the default Firestore database. Listings
and messages written in this mode are visible to the relevant users.
Keep the PDF, local settings, credentials, service accounts and emulator
exports out of version control.

### Walk through the main features

1. Sign in as the seller. Open **+ Sell** and enter a title, positive price
   such as `125,50`, description, category and condition. Add a photo in the
   default demo. Confirm **Publish** and edit the price in **My listings**.
2. Check the new price on Home and Search. Select a category, close the app
   and reopen it without clearing app data. Check the session and category.
   Try a keyword with no matches to see the empty state.
3. Sign in as a different buyer on the same backend. Open the listing, tap
   **Message seller** and send a question. Return to the seller's account,
   open **Messages** and reply.
4. Mark the item sold. It leaves Home and Search but stays in **My listings**.
   Delete the item, log out and press Back to check that protected screens
   stay closed. Try an incorrect password to see the login error.

### Data and architecture

- **Authentication.** `AuthService` maps Firebase sessions to `MarketUser`.
  The app routes users to login, verification or Home. A verified session
  saves the user's own profile at `users/{uid}`.
- **Listings.** `MarketService` converts `listings/{id}` documents to `Listing`
  objects. `MarketState` exposes updates through Provider to Home, Search,
  Details and My listings. Only the seller can edit, mark sold or delete.
  Storage retains uploaded photos after a listing is deleted. Use sample
  images because anyone with a download link can view them.
- **Filters.** Shared Preferences saves the category per Firebase UID on this
  device. Keyword and price filters stay local to Search. Publishing through
  **+ Sell** selects **All items**. See the [Home and Search walkthrough](ALPER_DEMO_TR.md).
- **Messaging.** `MarketState` streams the participant's `Conversation` inbox.
  The chat screen listens to ordered `ChatMessage` records under
  `conversations/{id}/messages/{messageId}`. One Firestore transaction saves
  each message and updates the inbox preview. Only participants can read it.

If a listing, inbox or message stream takes over 10 seconds to return its
first confirmed snapshot, the screen offers a retry. Listing and chat writes
wait up to 15 seconds for confirmation. A timed-out write may still complete.
Check **My listings** before retrying a save. For chat, the service remembers
the last unconfirmed draft in memory per sender and thread. Retrying that
same text reuses its message ID. Restarting the app clears this retry state.

### Checks

Use a disposable Android emulator for device tests. Replace `emulator-5554`
with its ID. Keep the local Firebase services running for the first device
test, which creates demo accounts and exercises authentication, photos,
listing changes, messaging and access rules. The second checks per-user
category storage on the device.

```sh
flutter analyze
flutter test
flutter test integration_test/firebase_flow_test.dart -d emulator-5554
flutter test integration_test/category_preferences_test.dart -d emulator-5554
```

Only debug builds launched with `--dart-define=DEMO_STATES=true` show the
Home and Search preview menu. For submission screenshots, use live app data.

### Interface and image credits

The interface follows [Sabancı University's color guide](https://www.sabanciuniv.edu/sites/default/files/2026-01/kurumsal-iletisim-kilavuzu-2025.pdf)
and uses the bundled [Roboto font](assets/fonts/OFL-Roboto.txt). The earlier
Step 2.2 headphones gallery also featured a
[photo by C D-X](https://unsplash.com/photos/flatlay-photography-of-wireless-headphones-PDX_a_82obo).

<details>
<summary>Demo photo assets</summary>

The four `*-photo.jpg` files in `assets/images/` were created with the built-in image generator. The shared prompt asked for realistic editorial resale photos, tactile surfaces, soft side light, a university blue and neutral palette, a centered product in a 4:3 frame, and no people, logos, text, or watermarks.

- `textbook-photo.jpg`: a worn indigo calculus hardcover with an ivory page block and a faint geometry diagram on a pale blue table.
- `desk-lamp-photo.jpg`: a used navy anglepoise lamp, lit gently on a sandstone desktop with a cream wall.
- `dorm-chair-photo.jpg`: a compact used chair with a bent birch seat and navy legs on pale concrete.
- `headphones-photo.jpg`: a pair of matte navy wireless headphones on a pale smoky blue surface.

</details>

## Step 1 proposal

**Course:** CS310 Mobile Application Development  
**Project Title:** CampusMarket – Sabancı University Second-Hand Marketplace  
**Group Number:** Group 14 
**GitHub Repository Link:** https://github.com/ulasalpandiner/CS310_Project  

---

### Group Members
* **Ulas Alpandiner** (Student ID: 33831)
* **Ramazan Yucel** (Student ID: 34056)
* **Alper Kaan Gozubuyuk** (Student ID: 26625 )


---

## 1. Project Overview

### What the App Does
**CampusMarket** is a mobile application built using Flutter. It helps Sabancı University students buy and sell second-hand items (textbooks, electronics, dorm items, clothing) easily and safely on campus.

### Problem Addressed
Sabancı University students currently use the old "MySU" marketplace interface or informal WhatsApp and Telegram groups.
* **Outdated UI:** MySU is hard to navigate and search.
* **No Direct Messaging:** Communicating on MySU is slow.
* **Privacy Concerns:** Social media groups require sharing personal phone numbers.

### Intended Users
Sabancı University undergraduate and graduate students living on or commuting to the campus.

---

## 2. Features & Scope

### Core Features (Main MVP)
* **Student Authentication:** Registration and sign-in using verified @sabanciuniv.edu email addresses.
* **In-App Messaging:** Buyers and sellers exchange messages to arrange on-campus meetups. Messages are stored in the database and loaded when a conversation is opened or manually refreshed.
* **Item Listing & Management:** Sellers can post photos, titles, prices, descriptions, categories, and item conditions. They can also edit or delete listings.
* **Search & Category Filters:** Buyers can search for items by keywords and filter by price or category.
* **Home Feed:** Visual list showing active listings with photos and prices.

### Optional Features (Stretch Goals)
* **Boosted Listings:** Highlight or pin posts to the top of category feeds.
* **User Ratings:** Allow buyers and sellers to rate each other after trades.

---

## 3. Data Requirements & Backend

* **User Data:** Name, Sabancı email, student ID status, and profile image.
* **Listing Data:** Title, price, description, images, category, condition, status (Active/Sold), and date.
* **Chat Data:** Messages, sender/receiver IDs, and timestamps.
* **Backend Services:**
  * **Firebase Cloud Firestore:** Database for listings, user profiles, and chat messages.
  * **Firebase Storage:** Cloud storage for uploaded product photos.
  * **Firebase Authentication:** For account registration, email verification, and sign-in.

---

## 4. Potential Technical Challenges

* **Messaging and Error Handling:** Saving and retrieving messages in the correct order, and handling connection failures without losing user input.
* **Image Optimization:** Compressing high-resolution photos taken on mobile phones before uploading to conserve bandwidth.
* **State Management:** Managing login state and search filters smoothly across different Flutter screens.

---

## 5. Team Coordination and Contributions

**Step 1 Coordinator:** Ulaş Alpandiner

| Member | Step 1 tasks | Planned development responsibilities |
| :--- | :--- | :--- |
| **Ulaş Alpandiner** | Set up the repository, add collaborators, prepare the README and Flutter .gitignore, and coordinate Step 1. | Develop authentication and listing management; review code changes and resolve integration issues. |
| **Ramazan Yücel** | Describe data requirements, Firebase services, and potential technical challenges. | Implement database operations and messaging; check error handling and debug backend-related issues. |
| **Alper Kaan Gözübüyük** | Prepare the app overview, target users, and feature scope; prepare and format the proposal PDF. | Develop the home feed and search/filter screens; test user flows, identify bugs, and check UI consistency. |

*Shared responsibilities: All members will contribute to coding, review each other's work, test the application, and review each submission. Development assignments are preliminary and may be adjusted as the project progresses.*
