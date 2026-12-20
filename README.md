# CampusMarket | CS310 Group 14

## Step 3 · Authentication and seller listings

This branch connects the Step 2.2 account screens and listing forms to
Firebase Authentication, Cloud Firestore and optional Firebase Storage.
Verified campus members can browse active listings and manage their own
items. Home reflects changes through Provider. Search retains the Step 2.2
interface, and Messages still uses the local Step 2.2 demo.

Firebase preserves the signed-in session and Firestore stores the listings.
The Home category filter lasts only for the current session in this branch.
The final group version must also save and restore a user setting with
Shared Preferences. The Home and Search contribution covers that requirement
by remembering the selected category for each user.

**Keep these rules local.** This branch covers user profiles, listings and
listing photos. Its Firestore rules omit conversations and messages.
Deploying them on their own to the shared project would block chat access.
Merge and test the complete group rules before any deployment.

### Run on an Android emulator

Use **Flutter 3.47.9 stable**, **Dart 3.13.7**, **Java 21 or newer** and the
[Firebase CLI](https://firebase.google.com/docs/cli). Start an Android virtual
device in Android Studio. Open two terminals at the repository root.

In the first terminal, start the local Firebase emulators. The checked-in
configuration works without cloud credentials or a billing account.

```sh
firebase emulators:start --project demo-campusmarket-step3 --only auth,firestore,storage --export-on-exit=./firebase-export
```

In the second terminal, start the Flutter app in debug mode.

```sh
flutter pub get
flutter devices
flutter run
```

If several devices appear, add `-d` and the Android emulator ID to the run
command. Keep the Firebase emulators running. The app reaches the host via
`10.0.2.2` on ports 9099 (Auth), 8180 (Firestore) and 9199 (Storage).
Inspect local data in the [Emulator UI](http://127.0.0.1:4000). A graceful
stop saves emulator data to `firebase-export`. On subsequent starts, add
`--import=./firebase-export` to the Firebase command to restore that data.

For a local rehearsal without photos, use
`flutter run --dart-define=TEXT_ONLY_DEMO=true`. In the default local mode,
add a sample image from `assets/images/` to the Android gallery before
creating a listing.

### Try the seller workflow

1. Select **Create an account**. Use a made-up address ending in
   `@sabanciuniv.edu` for the local demo. Open the verification link printed
   by the Auth emulator on the host, then tap **I have verified my email**.
2. Log out and try an incorrect password. Check the error message, sign in
   again and open **+ Sell**.
3. Enter the title, price, description, category and condition. Use a positive
   price with at most two decimal places, such as `125,50`. Add a photo when
   enabled. Select **Publish listing** and confirm **Publish**.
4. In **My listings**, edit the price and confirm **Save**. Check Home, then
   close and reopen the app without clearing Android app data. The verified
   session and the updated listing should still be available.
5. Mark the item sold. It leaves the active feed and stays in **My listings**.
   Delete it and check that the record disappears. Log out and press Back to
   verify that protected screens stay closed.

### Data flow

- `AuthService` exposes the Firebase session as a stream of `MarketUser`
  objects. The app routes users to login, email verification or Home.
  A verified session saves the profile at `users/{uid}`.
- `MarketService` maps Firestore documents from `listings/{listingId}` to
  `Listing` objects. `MarketState` listens to the listing stream and notifies
  Provider consumers. The seller UID determines ownership. Only the seller
  can edit, mark sold or delete an item.
- Listing writes use online transactions. If confirmation takes longer than
  15 seconds, check **My listings** before retrying. The write may still
  complete. The form keeps the inputs and reuses the same document ID.
- Storage holds the uploaded images. Removing a photo from a draft or deleting
  a listing leaves the uploaded file in Storage. Use non-sensitive sample
  images because anyone with a download link can view them.

### Optional shared Firebase setup

Use a separate Android emulator for the shared project. It needs the Android
app `edu.sabanci.campus_market`, Email/Password authentication, the default
Firestore database and the group's complete security rules. For the Spark
setup, leave `FIREBASE_STORAGE_BUCKET` unset to use text-only listings.
Obtain the client settings from the project owner and replace the placeholders
in a local `firebase-local.json` file at the repository root.

```json
{
  "FIREBASE_PROJECT_ID": "your-project-id",
  "FIREBASE_API_KEY": "your-client-api-key",
  "FIREBASE_APP_ID": "your-android-app-id",
  "FIREBASE_SENDER_ID": "your-project-number"
}
```

```sh
flutter run --dart-define-from-file=firebase-local.json
```

Use an accessible university email address for cloud verification. Keep the
local settings file, emulator exports, passwords and service account files
out of version control.

### Checks

Run the integration test on a disposable Android emulator with the local
Firebase services running. Replace `emulator-5554` with the device ID from
`flutter devices`.

```sh
flutter analyze
flutter test
flutter test integration_test/firebase_flow_test.dart -d emulator-5554
```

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
