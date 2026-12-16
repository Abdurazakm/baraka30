# Baraka30 Seerah series

## Reading paths

The Today screen has a chapter reader and a 108-episode reading path. Seven chronological groups share the original 36 chapter IDs. Each full story is followed by two new, shorter editorial readings that explore a detail or ask a question. These are separate from the 72 existing source studies.

The reader offers daily pauses after 1, 6 or 9 distinct episodes. Six is the default. Time estimates use word counts and approximate reading speeds. Completing a full story marks that chapter read and starts its recall schedule. Companion readings contribute to active days without changing chapter or quiz completion. Opening a page alone does not complete it. The small book icon opens an index with search, saved and unread filters.

## Editing and checking the text

The pinned offline edition stays in `assets/data/seerah.txt`. The chapter parser uses the expanded version of chapters 1, 5, 6, 9 and 14 from `lib/services/seerah_pilots.dart`. Keep all three paragraph anchors stable when editing. The corresponding Arabic and Amharic texts are in `seerah_narratives.dart`. They are draft narrative adaptations. The 72 added readings in `seerah_episodes.dart` each have a title and a body in all three languages. Their source paragraphs are zero-based. Cross-chapter links live in `seerah_evidence.dart`.

Run these checks from the project directory.

```sh
python tool/check_learning.py
flutter test --no-pub --no-test-assets --concurrency=1 test/seerah_pilots_test.dart test/seerah_series_test.dart test/seerah_study_test.dart test/roadmap_test.dart test/more_integration_test.dart
dart tool/series_review.dart build/Seerah-review.html
```

The HTML review copy uses the series text and reference tables. Select an episode to compare the three readings. Reviewers can write comments and export local JSON before closing the page. Every entry includes a digest of its content and references. The older chapter packet produced by `study_review.py` is a comparison for the original bundle and quizzes. It omits the episode additions.

Theological and historical review, native-language proofreading and clearance for public distribution remain open. Text links and tests cannot determine scholarly authenticity. Verify source support, chronology, the handling of disputed reports and transliterations. Separate reflections from reports when making changes. Maps and landscapes are schematic.

## Recordings

An authorized studio file for episode N goes in `assets/audio/seerah/episode-en-N.mp3`, replacing en with ar or am for the other editions. N runs from 1 through 108. For main stories only, the fallback naming scheme is en-1.mp3 through en-36.mp3, again with the language code changed as appropriate. Check narrations against the rendered reading before distributing a new edition.

On Android, readers may choose one audio file per language and episode using Listen. The picker copies a playable audio-only document of at most 32 MiB to private, no-backup storage. Removing the copy leaves the source document intact. Personal copies take precedence over packaged recordings. The device voice is explicitly separate. There is no bundled studio voice in this edition.

Before a release, verify playback, seeking, pause on backgrounding, import cancellation, unsupported files, offline voices and deletion on a physical Android device. Check RTL and Ethiopic line wrapping on the target phones and rerun the review export after changing text.
