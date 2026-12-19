# Islamic Library and Daily Baraka Streak

[Handbook](README.md) · [Specification](NEW_FEATURES.md) · [Storage contracts](DATA_MODELS_AND_STORAGE.md#islamic-library-and-streak-records)

The Islamic Library holds Islamic Essentials, Stories of the Sahaba, Stories of the Prophets and the Seerah Library. They share one catalog, reader and download store. The streak follows saved completions across the app.

> **Nothing is published in the library yet.** The [catalog](../assets/data/library.json) is empty. No provider has given recorded permission and no edition has been reviewed. Baraka shows topics, names and questions, and says plainly that the reading is not ready. Never fill a gap with generated, shortened or unreviewed text.

## Where things are

| Part | Files | Rule |
| --- | --- | --- |
| Subjects | [subjects.dart](../lib/features/library/subjects.dart) | Curriculum topics, the eight starting questions and the 25 prophets. Titles only. No religious teaching. |
| Catalog | [catalog.dart](../lib/features/library/catalog.dart) | An edition appears only when its exact record has an approved digest, is not withdrawn, and names its rights, terms and reviewers. One changed letter removes the approval. |
| Text | [document.dart](../lib/features/library/document.dart), [files.dart](../lib/features/library/files.dart) | Chapters load on demand through [ContentStore](../lib/services/content_store.dart), which checks size and SHA-256 on every read. |
| Reader | [reader.dart](../lib/features/library/reader.dart) | Places, highlights and notes are tied to passages, so text size, theme and rotation keep them. |
| Private records | [record.dart](../lib/features/library/record.dart), [store.dart](../lib/features/library/store.dart) | One record for each edition. Removing a download never removes it. |
| Source register | [library_sources.json](../audit/library_sources.json) | Candidate works, permissions, findings and coverage for each subject and language. |

A reader sees a different language only after choosing it. When a date or note in the timeline, family tree or map has no text in that language, the English text is labelled as English. A short biography or a set of stories is always labelled as one. A work without permission to be divided downloads and opens complete.

### Reading and saved files

- **Places.** Opening a bookmark, a search result or a reference does not move the saved place until the reader scrolls. Following a reference never changes the place kept in the Quran or a Hadith collection.
- **Corrected chapters.** The catalog keeps the title, text and pictures of each earlier copy under `previous`. A saved earlier copy stays readable until the corrected text and all of its pictures are saved and verified. Then it is removed.
- **Withdrawn works.** When the library opens, it deletes downloaded files that the catalog no longer lists.
- **Verification.** Text and pictures are checked against their SHA-256 before they are shown as saved. A recording is checked when it is played. A damaged file is deleted and shown as not saved.
- **Removing a download.** Chapters that another download also uses are removed with it. The app says so first. Places, bookmarks, highlights and notes stay.

The existing Seerah feature is unchanged. Its 36 stories, 72 studies, progress and reminders stay separate. Under Muhammad ﷺ and in the Seerah Library, **Daily Stories** opens that series.

## Publishing an edition

`python tool/library.py --help` describes the folder layout.

1. **Get written permission.** Record it against the candidate in the register, separately for display, formatting, offline copies, chapters, search, audio, images and quizzes. A product listing, a free PDF or a purchased copy is not permission. Display, formatting and offline copies are required.
2. **Prepare the authorized files.** Keep the author's words, order, footnotes and doubts. Run `python tool/library.py draft FOLDER`. It prints the digest, or stops at anything the app would reject or leave out, such as a misspelled field, an unknown verse, an unused file or a picture without permission.
3. **Compare with the original.** `python tool/library.py text FOLDER` prints everything a reader can see, including references, credits and quiz answers, for a line-by-line check against the approved edition.
4. **Record the review.** A content reviewer, a second reviewer and a language reviewer approve that digest under `reviews` in [library_sources.json](../audit/library_sources.json), by edition ID, with the `candidate` that holds the permission. They must be three different people. The content and language reviewers named in `edition.json` are shown to readers and must match.
5. **Publish.** `python tool/library.py add FOLDER` copies the files, keeps earlier copies listed and updates the catalog. It stops if a permission or reviewer is missing.
6. **Pin the files and the approval.** Commit `library/`, set `revision` in the catalog to that commit, then add the printed digest to `approvedDigests` in [resource_manifest.dart](../lib/services/resource_manifest.dart).
7. **Check.** Run `python tool/library.py check`, the Flutter tests and the [release gates](TESTING_AND_RELEASE_RUNBOOK.md#release-gates).

To withdraw an edition, add its digest to `withdrawnDigests`. Phones that stay offline learn about it only from an app update.

Links between a book and the Quran or Hadith, the timeline, the family tree and map places each need their own reviewed record. A relative without a page in the app needs reviewed names in that record, or the relation is not shown. An approximate place has its own marker and label. A disputed or unknown one has no marker.

## How the streak counts

| Rule | Detail |
| --- | --- |
| Active day | One local date with at least one saved completion. More activities on that date do not add days. |
| Not counted | Opening the app or a page, viewing a reminder or starting a download. |
| Listening | 300 seconds of actual playback on one local date. Pauses, buffering and seeking add nothing. |
| Freeze | One for each seven active days in a row, two at most. Used in date order for a missed day after it ends. A protected day adds no active day. |
| Settings | Tracking and protection are kept with their dates, so a later change never rewrites an earlier day. |
| Corrections | Streaks, freezes and milestones are worked out again from the daily records. Undoing a completion removes only its own credit, on the date it was recorded. |
| Failed saves | A completion that did not reach storage is not shown as saved. It is kept while the app is open, and Home offers to try again for its original date. |

Decisions made where the specification left room:

- Tracking and protection start on. Every reminder starts off.
- Tracking starts on the first day of this version. Older history is not imported.
- A day counts toward a freeze only while protection is on.
- Tracking that stays off for a whole day ends the current streak and keeps the history.
- The bedtime reminder must fall between noon and midnight, because the day ends at midnight.
- Library activities are offered under **Choose an activity** only once something is published there.
- Deleting the private journal keeps the days it counted but removes the names of the prayers from the streak.
- Restoring a backup always combines daily records by date. It never removes a completed day.
- Days before the first recorded activity are not shown as missed.

### Reminders

Reminders are planned 14 days ahead and renewed when the app opens or a day is completed. [StreakReceiver](../android/app/src/main/kotlin/com/example/baraka30/StreakReceiver.kt) reads the saved plan again at each delivery, so a completed day, a restart or a new time zone leaves nothing to send. One that is over 90 minutes late is skipped, and so is one that would arrive on the next date, which can happen near midnight. Android delivers them at the exact minute only if exact alarms are already allowed. The app does not ask for that permission for the streak.

## Wording in six languages

[lib/services/labels](../lib/services/labels/) holds the new interface wording in Amharic, Arabic, Oromo, Tigrinya and Somali. These are drafts. A fluent reader must check each language before release. The Amharic and Somali names of the prophets follow the translations bundled with the app. Oromo and Tigrinya show the transliteration until a reviewer confirms a spelling.
