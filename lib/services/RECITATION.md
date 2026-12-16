# Reader recitation

Long-press an ayah and choose Play Audio or Continue audio from here. The internal debug build streams Mishary Rashid Alafasy (128 kbps) from [EveryAyah](https://everyayah.com/). The provider receives the requested verse path. Played verses are saved automatically in app-private storage. Open Offline downloads and select Recitation downloads to save entire Surahs, exact Juz ranges or the whole recitation. Files are checked on every replay. Previously streamed audio from older versions must be fetched once. Removing audio or clearing app data removes offline access.

[The Maqra metadata](https://huggingface.co/datasets/maqra-project/mishari-alafasy-128kbps) supplies per-file SHA-256 checksums for the 6,236 verse keys. The importer checks the pinned manifest revision and coverage against the local Madani index, excluding unnumbered files. Run `python tool/import_recitation_pins.py` to reproduce the generated file. [MIT notice for the metadata](MAQRA_LICENSE.txt). The recordings have separate [rights information](https://github.com/Abdalla-Eldoumani/maqra/blob/main/RIGHTS.md).

For 37:152 and 78:40 the old upstream MD5 list disagrees with Maqra. The current EveryAyah files matched the Maqra SHA-256 values during testing. Include both in manual review. File identity alone does not establish correct recitation or distribution rights.

Only debug builds may use the preview list for playback and dedicated recitation storage. Approved IDs always use the reviewed path. Withdrawals take precedence. Profile and release playback, legacy downloads and existing audio packs require the independent review manifest. No approval records have been added.

Run `flutter test --no-pub test/recitation_test.dart` to check coverage, wrong files, single play and automatic advance with a fake player. Run `flutter test --no-pub tool/verify_recitation.dart` to test the live provider including both historical discrepancies. Verify output, pause, repeat, interruptions and Bluetooth routing on a physical Android phone before publication.
