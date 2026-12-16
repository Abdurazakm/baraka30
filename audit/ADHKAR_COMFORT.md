# Comfort readings and bedtime · internal preview

## Finding a reading

Choose **What are you feeling?** from Home or Adhkar. The [27 labels and reading links](../lib/features/adhkar/feeling_data.dart) and [verse and report associations](../lib/features/adhkar/comfort.dart) are editorial choices for browsing. They are not prescribed readings for particular feelings. No outcome is promised. The selection lives only in the open sheet. A bookmark stores the reading identifier in the local saved collection. Opening a verse, playing audio or using an existing reader still uses that feature’s ordinary history and cache.

The Quran card uses the installed Quran edition, its English or Amharic meaning and the existing quarantine checks. **Ibn Kathir** opens the commentary reader. Availability depends on the catalog and saved resources. **Listen** uses the existing Alafasy verse audio verifier. [Quran 13:28](https://quran.com/13/28), [2:153](https://quran.com/2/153), [39:53](https://quran.com/39/53), [3:134](https://quran.com/3/134), [2:156](https://quran.com/2/156) and [14:7](https://quran.com/14/7) illustrate several topics. Review the context of every selection independently before release.

Hadith links use the bundled Bukhari edition’s identifiers. The [tests](../test/adhkar_comfort_test.dart) check short identifying phrases to detect numbering drift. Never substitute a number from another publication without checking both texts. For instance, the self-control narration is bundled as 5882 and is [Bukhari 6114 on Sunnah.com](https://sunnah.com/bukhari:6114). The report on grief in the bundled edition is 1261 and corresponds to [Bukhari 1303](https://sunnah.com/bukhari:1303). These checks do not establish a new grade.

## Bedtime

Open **Before sleep** and use **Reading settings** to enable **Night reading**. The sky animation runs once and respects reduced motion. **Simple reading** increases the minimum text scale and hides decorative elements. The personal checklist uses a 4 am device-local date boundary to keep an evening together across midnight. This is a scheduling choice with no religious significance. It is independent of counted readings and daily completion.

| Optional reminder | Bundled Bukhari identifier | Reference for comparison |
|---|---|---|
| Ablution and resting on the right side | 247 | [Bukhari 247](https://sunnah.com/bukhari:247) |
| Reciting the final three surahs | 4810 | [Bukhari 5017](https://sunnah.com/bukhari:5017) |
| Remembrance before sleep | 3547 | [Bukhari 6318](https://sunnah.com/bukhari:6318) |

## Playback, widgets and sharing

From Morning, Evening or Before sleep, **Hands-free listening** plays available OpenDua recordings in order, once per recorded step, with an adjustable gap. It never adds a count. The sleep timer starts when selected. Keep the player route open for background listening. It uses the existing Android foreground playback service and media session. The notification shows the session and recording position. Test lock-screen controls, headphone removal, pauses, call interruptions, screen locking, service denial, timer expiry and switching from Quran playback on physical Android devices. No support is claimed after force-stop.

The Android launcher widget exposes direct shortcuts to these three chapters. It does not display private progress. **Entry options → Share dua card** presents a preview and opens the Android chooser only after a user tap. A multipart entry has a selector. The source and pending-review notice stay on the card. Only the card cache directory is shared through a read grant. Older temporary cards are cleared on a later share. Test the recipient preview and long passages before release.

## Amharic

Amharic Quran meanings and Adhkar pronunciation are separate resources. A [published Amharic edition](https://hisnulmuslim.org/hisnul-muslim/amharic/) is a lead for editorial review. Its availability does not establish matching entry IDs, permission for redistribution or a reviewed pronunciation guide.

No Amharic Adhkar text has been generated or approved. The [loader](../lib/features/adhkar/amharic.dart) requires the separately approved digest for `assets/data/adhkar_amharic.json`. Each object is indexed by the exact item ID and includes `item`, `arabic`, `source`, and the independently reviewed `meaning` or `pronunciation` fields. Bind only the reviewed fields and retain evidence for both translation and pronunciation. An Arabic mismatch or missing source withholds that row.
