# Contributing

What you build here is meant for IIT Roorkee's placement app, so think about how it will look to a student checking their next OA.

## Setup

You need Flutter 3.24 or newer.

```sh
flutter pub get
flutter test
cd example && flutter run -d chrome
```

To run the example on your phone, run `flutter create --platforms android .` (or `ios`) inside `example/` first. Don't commit the generated folders.

Import Material through `lib/src/material.dart` instead of `package:flutter/material.dart`, or `flutter analyze` will complain on newer Flutter versions.

## Picking an issue

Comment on an open issue to ask for it, and wait to be assigned before starting. If the issue asks for a proposal, post your plan as a comment first and wait for a maintainer to agree.

## Pull requests

- One issue per pull request, from a branch in your fork. The pull request must close that issue (`Closes #12`), and you must be assigned to it.
- The title says what the pull request does, e.g. "Add a Today button to the header". It becomes the commit message when merged, so leave out issue numbers and prefixes like `feat:`.
- If it isn't finished yet, open it as a draft. You still get a preview link.
- Add or update tests in `test/` if you change how the calendar behaves.
- Run `dart format .`, `flutter analyze` and `flutter test` before pushing.

Every pull request needs screenshots of your change (before and after, if you changed existing UI), and a screen recording if it involves tapping, swiping or animation. Screenshots from a phone, emulator or browser are all fine.

A bot comments a preview link on your pull request a few minutes after you open it. It's the example app built from your branch, so check that your change shows up there.

You can use AI tools, but say which ones in the pull request, and be ready to explain your code.
