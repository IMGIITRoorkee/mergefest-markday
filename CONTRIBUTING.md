# Contributing

markday is a Flutter month calendar that marks the days with events, built for IIT Roorkee's placement app so students can see their next test, online assessment or interview.
It is part of MergeFest 2026 by IMG, IIT Roorkee.
Think about how it will look to a student checking their next OA.

## Setup

You need Flutter 3.24 or newer.

Fork the repo on GitHub, then clone your fork and add the original as `upstream`:

```sh
git clone https://github.com/<your-username>/mergefest-markday.git
cd mergefest-markday
git remote add upstream https://github.com/IMGIITRoorkee/mergefest-markday.git
```

Install the dependencies, run the tests, and start the example app:

```sh
flutter pub get
flutter test
cd example && flutter run -d chrome
```

The example app should open in Chrome with a month calendar, and the tests should pass.

To run the example on your phone, run `flutter create --platforms android .` (or `ios`) inside `example/` first.
Don't commit the generated folders.

Import Material through `lib/src/material.dart` instead of `package:flutter/material.dart`, or `flutter analyze` will complain on newer Flutter versions.

## Checks

```sh
dart format .
flutter analyze
flutter test
```

CI runs the same ones on your pull request.

## Picking an issue

Issues are labelled by difficulty: [easy](https://github.com/IMGIITRoorkee/mergefest-markday/labels/easy), [medium](https://github.com/IMGIITRoorkee/mergefest-markday/labels/medium) and [hard](https://github.com/IMGIITRoorkee/mergefest-markday/labels/hard).
Comment on an open issue to ask for it, and wait to be assigned before starting.
If the issue asks for a proposal, post your plan as a comment first and wait for a maintainer to agree.
Follow the MergeFest rules at https://mergefest.channeli.in.
Branch from an up-to-date `main`.

## Pull requests

- One issue per pull request, from a branch in your fork. The pull request must close that issue (`Closes #12`, CI fails without it), and you must be assigned to it.
- The title says what the pull request does, e.g. "Add a Today button to the header". It becomes the commit message when merged, so leave out issue numbers and prefixes like `feat:`.
- If it isn't finished yet, open it as a draft. You still get a preview link.
- Add or update tests in `test/` if you change how the calendar behaves.
- Run the checks above before pushing.
- Add screenshots of your change (before and after, if you changed existing UI), and a screen recording if it involves tapping, swiping or animation. Screenshots from a phone, emulator or browser are all fine.
- Fill in every section of the pull request template: a **Summary** that shows the change as a diff, tree or diagram, **Evidence** as a before and after, and the **Merge Danger** (can a revert undo it, and what could break).

A bot comments a preview link on your pull request a few minutes after you open it.
It's the example app built from your branch, so check that your change shows up there.

## Review

Every pull request needs two things before it can be merged:

- **CI passes.** The `CI passed` and `Linked issue` checks must be green.
- **A maintainer approves it.** Maintainers are listed in [`.github/CODEOWNERS`](.github/CODEOWNERS) and are asked to review automatically, along with this repo's reviewers, when you open the pull request or mark it ready.

Reviewers may ask for changes. Push new commits to the same branch instead of opening a new pull request, reply to every comment, and resolve a conversation only once you've dealt with it. A new push dismisses earlier approvals, so ask for a re-review when you're done. Maintainers squash-merge, so your pull request title becomes the commit message.

## Ground rules

- Keep the preview link working: don't commit generated platform folders in `example/`.
- Import Material through `lib/src/material.dart`, not `package:flutter/material.dart`.

## Reporting bugs and security issues

Open an issue with the steps to reproduce, what you expected, what happened, and your Flutter version and device.

Don't open a public issue for a security problem, such as a way to leak data or run code you shouldn't. Message a maintainer from [`.github/CODEOWNERS`](.github/CODEOWNERS) privately instead.

## AI tools

You can use AI tools, but say which ones in the pull request, and be ready to explain every line of your code.
