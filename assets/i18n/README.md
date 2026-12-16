# Translation Workbench (Hybrid)

Use this flow for **auto translation + manual polish** across all pages.

## Offline interface labels

Switching languages does not require a network connection. The app ships
English, Amharic, Arabic, Afaan Oromoo, Tigrinya and Somali. The central
worksheet has one column per language. It is a review copy, not a runtime
dependency.

- The central keys and lookup order live in `lib/services/language_catalog.dart`.
- Short labels in `interface_languages.dart` and existing Arabic overrides take
  precedence over the bundled drafts in `translated_labels.g.dart`.
- The bundled table contains machine-assisted drafts and manual corrections.
  Each row follows the order Amharic, Arabic, Oromo, Tigrinya, Somali.
  Pass stable English templates to `interfaceText` with separate runtime values.
  Keep the same placeholder names in every language. Never use translated
  display labels as stored identifiers.
- Reading editions remain independent of the interface language. Preserve
  original texts and any notes, folder names, and other user-entered values.
- Run `flutter test test/interface_language_switch_test.dart test/main_tab_language_test.dart test/language_catalog_test.dart` to check the catalog and live switches.

## Generate sheets

From project root, run:

- `dart run tool/export_i18n_workbench.dart`

This creates:

- `build/i18n/translation_workbench.csv`
- `build/i18n/translation_workbench.json`

## How to use the CSV

- `key`: translation key used in app
- `english`: source text
- `amharic`, `arabic`, `oromo`, `tigrinya`, `somali`: current app translations
- `translator_draft`: machine-translated draft (paste output here)
- `manual_review`: final human-reviewed sentence
- `notes`: context/style guidance

Recommended process:

1. Export latest sheet.
2. Run machine translation for `english` into target language.
3. Paste into `translator_draft`.
4. Review phrase-by-phrase in app context and write final text in `manual_review`.
5. Copy final reviewed text into `lib/services/language_catalog.dart` map.
6. Re-run export and compare both generated files with the review copies in `assets/i18n`. Merge by key, retaining drafts, manual decisions and notes. Review any changed wording again. Keep working copies outside `build` because Flutter may clean it.

The worksheet covers only the central string catalog. Inline widget labels and religious material require separate review. A successful export checks matching keys and placeholders. It conveys no linguistic or religious approval.

## Notes

- Keep faith/prayer terms consistent across screens.
- Prefer full-sentence meaning, not word-by-word literal translations.
- Validate dynamic placeholders like `{day}`, `{pages}`, `{month}` are preserved.
