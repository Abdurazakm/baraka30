This is a local adaptation of quran_flutter 1.0.3 by Waqar Ali Siyal. The MIT software license is retained in LICENSE. The Quran and translation assets are unchanged. Existing edition review and publication restrictions still apply.

Baraka30 loads English and Amharic sequentially for the study screens. Use Quran.loadTranslation when a reader selects an additional language. The next selected edition replaces the previous optional edition. Asset strings are released after parsing. This avoids loading all 43 translations before the first frame. The shared package cache is unchanged.
