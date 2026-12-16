# Baraka30 mobile design review

## What the evidence supports

| Evidence | Decision for Baraka30 |
|---|---|
| [WCAG 2.2 contrast and use of color](https://www.w3.org/TR/WCAG22/#contrast-minimum) and [Flutter accessibility guidance](https://docs.flutter.dev/ui/accessibility/ui-design-and-styling) | Target at least 4.5 to 1 for regular text and 3 to 1 for large text. Test common text pairs in each palette. Pair selected colors with checks, text, or a filled navigation indicator. |
| [Android touch target guidance](https://developer.android.com/codelabs/jetpack-compose-accessibility) | Aim for at least 48 logical pixels per tap target. Give the small printed verse regions an alternative list with large rows and spoken references. Expose the reading map directly. |
| [Android navigation patterns](https://developer.android.com/design/ui/mobile/guides/layout-and-content/layout-and-nav-patterns) | Keep five labeled top-level tabs in a stable order on phones. Continue Quran should switch to the existing reader instead of opening another copy. |
| [W3C pause and stop guidance](https://www.w3.org/WAI/WCAG22/Understanding/pause-stop-hide.html) | Daily reading cards should stay still until the reader moves them. Avoid timers changing text mid-reading. |
| [Quran.com reader and study updates](https://quran.com/product-updates) | Keep reading progress distinct from study and expose a single action to continue. Preserve printed pages and offer a separate text view for selection. |
| [Muslim Pro Android home widget](https://support.muslimpro.com/help/sw/articles/homescreen-updated-widget-android) | Give the next prayer and local time a prominent position. An elapsed prayer or fasting window does not establish personal completion. |

## Visual choices

Use deep blue for navigation, a soft sky background in light mode, peach for the main prayer action and restrained custom skyline artwork. Keep body copy on plain surfaces. Use system typography and respect the device text size. Offer the device theme, light, dark and black. Keep the original printed artwork on white in every theme. Simple Home hides secondary material without deleting checklist records.

These choices are hypotheses to test. The references establish usability practices and examples of common tasks. They do not demonstrate a majority preference for a particular palette.

## Evaluation before publication

Test a small Android phone and a larger device in English and Amharic at default and doubled text sizes with TalkBack and reduced motion. Ask first-time and returning readers to choose a city without GPS, locate the next prayer, resume a page, select a verse, check a meaning, and return without moving their bookmark. Record completion, missed taps, unintended actions and comfort in bright and dim rooms. Check translated labels with language reviewers. Screen captures and palette tests alone do not establish accessibility compliance or religious approval.
