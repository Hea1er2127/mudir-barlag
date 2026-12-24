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
- **Students without a phone** can use a school computer: open the server's
  address in a browser (for example `http://192.168.1.10:8080`), sign in with
  username and password, and **sign out afterwards**, or the next person at that
  computer is still signed in. No internet is needed.
- **Students** with a phone use the Android app and scan their QR card. The card also holds
  the server's address, so they type nothing. Username and password still work
  as a second way in (then the address, for example `192.168.1.10`, is typed
  once).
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

## Updating from the first version

Update the server and the phone app together. Back up `exams.db` first, and
keep it next to the new server: it is upgraded on the first start, and the
subjects and starter questions are added to it. Classes named like `9A` keep
working; open and save any other class to give it a number and letter.

## Build the app

Requires Flutter 3.50 or newer.

- Android: in `app/`, run `flutter build apk --release`, then install
  `build/app/outputs/flutter-apk/app-release.apk` on the phones.
- Web admin panel: in `app/`, run
  `flutter build web --release --no-web-resources-cdn`, then copy
  `build/web` to `server/web`. (`--no-web-resources-cdn` keeps everything
  local instead of loading files from Google's servers.)

## Using it

**Admin:**
- **Classes:** pick a number (3–12) and a Turkmen letter (A–L). Add students one
  by one, or from an Excel file with columns full name, username, password.
- **QR cards:** in the ⋮ menu beside a class, **QR cards** shows each
  student's code on screen to scan. The PDF button there (or the QR button
  inside the class) saves them for printing, eight cards to a page. "Replace QR card" on a student makes a lost card stop working.
- **Subjects:** 15 are built in, each with its grades. They cannot be added or
  removed.
- **Question bank:** multiple choice, true/false, short answer. It starts with
  10 questions per subject per grade (1,030 in all). Claude wrote them, not an
  official textbook, so **teachers should check them** and edit as needed.
- **Exams:** one or several subjects, classes of one grade, opening and closing
  time, time limit, shuffling. "Visible to students" and "Results released"
  switches on each exam.
- **All results:** after an exam closes, the school's report sheet for each
  class: marks per subject, counts of 2s to 5s, ýetişik and hil by subject and
  for the whole class. Tap a name to see that student's answers. The Excel
  export has one sheet per class, with formulas; missed lessons, boys and girls
  are left blank to fill in by hand. In this report ýetişik and hil are out of
  every student in the class, so an absent student lowers them.
- **Results:** per student and per class, with marks, average, hil and ýetişik,
  for each subject and the whole exam. Excel export has both sheets.

**Marks:** by default 5 from 85%, 4 from 70%, 3 from 50%, otherwise 2. The
admin can change these in Settings; past results are recalculated. Hil is the
share with 4 or 5, ýetişik the share with 3, 4 or 5, out of the students who
took the exam.

**Settings** (gear button): background (school, white, black), language and text
size for everyone; password and mark limits for the admin; sign out.

**Answers:** in multiple choice and true/false questions the first pick is
final. Written answers can be edited until the exam is sent.

**Screenshots:** the Android app blocks screenshots and screen recording. The
web admin panel in a browser cannot, and neither can stop a photo taken with
another phone.

**Background:** the picture button at the top switches between school (the
default), white and black.

**Students:** a list of their exams, a countdown, answers saved as they go,
resume if the app closes, automatic sending when time runs out, and their
answers next to the correct ones once results are released.

Admins can reset a student's password.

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
- App: in `app/`, `flutter test` (translations, phone sign-in, class figures,
  QR cards, Excel).

Security note: the connection on the school network is plain HTTP, not
encrypted. That is fine on a closed school Wi-Fi; add HTTPS before putting the
server on the internet.
