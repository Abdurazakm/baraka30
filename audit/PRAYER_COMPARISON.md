# Prayer calculation comparison · December 2026

The [310 observations](prayer_comparison.csv) cover five prayers per day for 31 days in two cities. Both sides used the Muslim World League preset and standard Asr. A positive difference means Baraka30 displayed the later time. All differences are in whole minutes at display precision.

| City | One minute earlier | Same minute | One minute later |
|---|---:|---:|---:|
| Addis Ababa | 3 | 114 | 38 |
| Riyadh | 8 | 114 | 33 |
| Total | 11 | 228 | 71 |

Dhuhr was one minute later on all 62 city-days. The other 20 differences occurred at Fajr (1), Asr (10), Maghrib (2) and Isha (7). No offsets were applied to force agreement. Before approving a location, check the local authority's timetable and method, including rounding, noon adjustments and seasonal rules. Record the decision for each discrepancy. These observations do not certify either calculation. They do not cover other methods, high latitudes, daylight saving transitions, location accuracy or alarm delivery.

## Reproduction

Save the raw [Addis Ababa response](https://api.aladhan.com/v1/calendar/2026/12?latitude=9.03&longitude=38.74&method=3&school=0) as `build/addis-test.json` and the [Riyadh response](https://api.aladhan.com/v1/calendar/2026/12?latitude=24.71&longitude=46.68&method=3&school=0) as `build/riyadh-test.json`. These are external comparison fixtures only. The mobile app does not contact this endpoint for the comparison. Responses can change. The observed SHA-256 digests follow.

| File | SHA-256 |
|---|---|
| addis-test.json | `ad5f55504e5105d338ffa21fb374487135934b8b04225ecc15160323507e46c4` |
| riyadh-test.json | `2199d1c2a6a23ec317a5286164ddc73f640f9ef39cf7c2c247511aede75936b4` |

Run `flutter test --no-pub tool/prayer_comparison.dart` from the repository root. The [comparison tool](../tool/prayer_comparison.dart) checks the month, day order, coordinates, calculation method and Asr school before exporting the displayed times. Compare the regenerated CSV against the reviewed copy before accepting updates.
