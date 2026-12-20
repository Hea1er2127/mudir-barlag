# Mudir barlag

An exam app for one school that works **without the internet**. One school
computer runs the exam server; students' phones and the admin panel connect to
it over the school Wi-Fi. Languages: Turkmen, Russian and English (temporary).

```
app/      Flutter app: Android, iOS, and the web admin panel
server/   Exam server: a small Dart program and one database file (exams.db)
```

## How it fits together

- The **server** keeps everything in `exams.db` next to it. It enforces the
  rules: who can do what, the exam time window, the timer (using the server's
  clock, so changing the time on a phone does not help), shuffling and
  grading. Students never receive the answer key.
- The **admin panel** is the same app. Open the server's address in a browser
  on any computer in the school, or use the app on a phone or tablet.
- **Students** use the Android app. The first time, they type the server's
  address (for example `192.168.1.10`); the app remembers it.
- If Wi-Fi drops during an exam, answers stay on the phone and are sent when
  the connection is back.

## Download ready-made builds

Every push to GitHub builds the app and the server (see `.github/workflows/build.yml`).
On GitHub open **Actions → Build → the latest run → Artifacts**:
- `mudir-barlag-android`: the Android app (`mudir-barlag.apk`).
- `mudir-barlag-server-windows`: the server for Windows, with the web admin
  panel inside. Unzip it on the school computer.

The APK is signed with a test key, which is fine for installing it directly on
school phones but not for Google Play.

## Set up the server (school computer)

1. Unzip `mudir-barlag-server-windows` into a folder, for example `C:\MudirBarlag`.
   (Without it, install the Dart SDK from https://dart.dev/get-dart and run the
   server from the `server` source folder the same way.)
2. Give the computer a fixed address on the school network (in the router's
   settings, reserve its IP), so phones always find it.
3. Double-click `server/start-server.bat`. The window shows lines like
   `Server address for the app: 192.168.1.10:8080`. Keep the window open.
   Windows may ask whether to allow network access: allow it for private networks.
4. Open `http://localhost:8080` in a browser on that computer. The first
   time, it asks you to create the admin account.

**Back up `exams.db`** regularly (copy it while the server is stopped). It
holds all students, questions and results.

## Build the app

Requires Flutter 3.50 or newer.

- Android: in `app/`, run `flutter build apk --release`, then install
  `build/app/outputs/flutter-apk/app-release.apk` on the phones.
- Web admin panel: in `app/`, run
  `flutter build web --release --no-web-resources-cdn`, then copy
  `build/web` to `server/web`. (`--no-web-resources-cdn` keeps everything
  local instead of loading files from Google's servers.)

## Using it

**Admin:** classes and students (one by one, or an Excel file with columns
full name, username, password), subjects, a question bank (multiple choice,
true/false, short answer), exams (subject, classes, opening and closing time,
time limit, shuffling, questions), results with the average and Excel export.
"Visible to students" and "Results released" switches on each exam.

**Students:** a list of their exams, a countdown, answers saved as they go,
resume if the app closes, automatic sending when time runs out, and their
answers next to the correct ones once results are released.

Everyone signs in with a username and password. Admins can reset a
student's password.

## Languages

Strings live in `app/lib/l10n/tk.dart`, `ru.dart` and `en.dart`.
- **Remove English:** delete its line in `app/lib/l10n/languages.dart`.
- **Add a language:** copy `en.dart`, translate it, add one line to `languages.dart`.
- `flutter test` checks that every language has every string.

Flutter has no Turkmen for its built-in widgets (date picker, copy/paste
menu), so those show in Russian when the app is in Turkmen. The Turkmen text
was written by Claude and should be checked by a native speaker.

## Moving online later

The screens only talk to `ExamBackend` (`app/lib/services/backend.dart`).
Today `HttpBackend` connects to the school server. The same server can be put
on the internet later, or another backend can implement `ExamBackend`.

## Tests

- Server: in `server/`, `dart test` (sign in, roles, full exam, timer, time
  window, grading, restart).
- App: in `app/`, `flutter test` (translations).

Security note: the connection on the school network is plain HTTP, not
encrypted. That is fine on a closed school Wi-Fi; add HTTPS before putting the
server on the internet.
