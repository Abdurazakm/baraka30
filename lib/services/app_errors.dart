import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import 'language_catalog.dart';

/// User-facing text never includes exception details, paths or private data.
enum AppProblem {
  storage(
    'Could not save your changes. Check free space on your device and try again.',
    'ለውጦቹን ማስቀመጥ አልተቻለም። ነፃ ቦታ ያረጋግጡና ደግመው ይሞክሩ።',
    'تعذر حفظ التغييرات. تحقق من المساحة المتاحة على جهازك وحاول مرة أخرى.',
    'Jijjiirama kee ol kaaʼuu hin dandeenye. Iddoo duwwaa meeshaa kee ilaalii irra deebiʼii yaali.',
    'ለውጥታትካ ክቕመጡ ኣይከኣሉን። ነጻ ቦታ ኣረጋግጽ እሞ እንደገና ፈትን።',
    'Isbeddellada lama kaydin. Hubi booska bannaan ee qalabkaaga oo mar kale isku day.',
  ),
  load(
    'Could not open your saved data. Unlock your device and try again.',
    'የተቀመጠውን መረጃ መክፈት አልተቻለም። መሣሪያዎን ይክፈቱና ደግመው ይሞክሩ።',
    'تعذر فتح بياناتك المحفوظة. افتح قفل جهازك وحاول مرة أخرى.',
    'Odeeffannoo kee banuu hin dandeenye. Qulfii meeshaa kee baniitii irra deebiʼii yaali.',
    'ዝተቐመጠ ሓበሬታ ክኽፈት ኣይከኣለን። ቁልፊ መሳርሒኻ ክፈት እሞ እንደገና ፈትን።',
    'Xogtaadii kaydsanayd lama furi karin. Fur qufulka qalabkaaga oo mar kale isku day.',
  ),
  timeout(
    'This is taking too long. Please try again in a moment.',
    'ብዙ ጊዜ ወስዷል። ከትንሽ ቆይታ በኋላ ደግመው ይሞክሩ።',
    'استغرق الطلب وقتًا طويلًا. حاول مرة أخرى بعد قليل.',
    'Yeroo dheeraa fudhate. Yeroo muraasa booda irra deebiʼii yaali.',
    'ነዊሕ ግዜ ወሲዱ። ድሕሪ ሓጺር ግዜ እንደገና ፈትን።',
    'Waxay qaadatay waqti dheer. Wax yar ka dib mar kale isku day.',
  ),
  network(
    'Could not connect. Check your internet connection and try again.',
    'መገናኘት አልተቻለም። የበይነመረብ ግንኙነትዎን ያረጋግጡና ደግመው ይሞክሩ።',
    'تعذر الاتصال. تحقق من اتصالك بالإنترنت وحاول مرة أخرى.',
    'Wal qunnamuu hin dandeenye. Intarneetii kee ilaalii irra deebiʼii yaali.',
    'ምርኻብ ኣይተኻእለን። ምትእስሳር ኢንተርነት ኣረጋግጽ እሞ እንደገና ፈትን።',
    'Xiriirka lama samayn karin. Hubi internetkaaga oo mar kale isku day.',
  ),
  invalid(
    'Could not read this content. Try again or check for an app update.',
    'ይህን ይዘት ማንበብ አልተቻለም። ደግመው ይሞክሩ ወይም ማዘመኛ ይፈልጉ።',
    'تعذرت قراءة هذا المحتوى. حاول مرة أخرى أو تحقق من وجود تحديث للتطبيق.',
    'Qabiyyee kana dubbisuu hin dandeenye. Irra deebiʼii yaali yookaan haaromsa appii ilaali.',
    'ነዚ ትሕዝቶ ምንባብ ኣይተኻእለን። እንደገና ፈትን ወይ መተግበሪ ኣሐድስ።',
    'Qoraalkan lama akhriyi karin. Mar kale isku day ama hubi cusboonaysiinta abka.',
  ),
  unavailable(
    'This feature is unavailable on this device.',
    'ይህ አገልግሎት በዚህ መሣሪያ ላይ አይገኝም።',
    'هذه الميزة غير متاحة على هذا الجهاز.',
    'Tajaajilli kun meeshaa kana irratti hin argamu.',
    'እዚ ኣገልግሎት ኣብዚ መሳርሒ ኣይርከብን።',
    'Adeeggan lagama heli karo qalabkan.',
  ),
  permission(
    'Access was denied. Check app permissions in your device settings and try again.',
    'ፈቃድ አልተሰጠም። በመሣሪያዎ ቅንብሮች ውስጥ የመተግበሪያውን ፈቃዶች ያረጋግጡ።',
    'رُفض الوصول. تحقق من أذونات التطبيق في إعدادات الجهاز وحاول مرة أخرى.',
    'Hayyamni hin kennamne. Qindaaʼina meeshaa kee keessatti hayyama appii ilaali.',
    'ፍቓድ ኣይተዋህበን። ኣብ ቅጥዕታት መሳርሒኻ ፍቓድ መተግበሪ ኣረጋግጽ።',
    'Oggolaanshaha waa la diiday. Ka hubi oggolaanshaha abka dejimaha qalabkaaga.',
  ),
  download(
    'Could not finish the download. Check your connection and free space, then retry.',
    'ማውረዱ አልተጠናቀቀም። ግንኙነትና ነፃ ቦታ ያረጋግጡና ደግመው ይሞክሩ።',
    'تعذر إكمال التنزيل. تحقق من الاتصال والمساحة المتاحة ثم أعد المحاولة.',
    'Buusuu hin dandeenye. Intarneetii fi iddoo duwwaa ilaalii irra deebiʼii yaali.',
    'ምውራድ ኣይተዛዘመን። ኢንተርነትን ነጻ ቦታን ኣረጋግጽ እሞ እንደገና ፈትን።',
    'Soo dejintu ma dhammaan. Hubi internetka iyo booska bannaan oo mar kale isku day.',
  ),
  unexpected(
    'Could not finish that action. Try again or reopen Baraka.',
    'ድርጊቱ አልተጠናቀቀም። ደግመው ይሞክሩ ወይም Barakaን እንደገና ይክፈቱ።',
    'تعذر إكمال العملية. حاول مرة أخرى أو أعد فتح Baraka.',
    'Hojii kana xumuruu hin dandeenye. Irra deebiʼii yaali yookaan Baraka irra deebiʼii bani.',
    'እቲ ተግባር ኣይተዛዘመን። እንደገና ፈትን ወይ Baraka ዳግማይ ክፈት።',
    'Hawsha lama dhammaystiri karin. Mar kale isku day ama dib u fur Baraka.',
  );

  const AppProblem(
    this.english,
    this.amharic,
    this.arabic,
    this.oromo,
    this.tigrinya,
    this.somali,
  );
  final String english, amharic, arabic, oromo, tigrinya, somali;

  String message(AppLanguage language) => switch (language) {
    AppLanguage.amharic => amharic,
    AppLanguage.arabic => arabic,
    AppLanguage.oromo => oromo,
    AppLanguage.tigrinya => tigrinya,
    AppLanguage.somali => somali,
    AppLanguage.english => english,
  };

  static AppProblem from(Object error, {AppProblem fallback = unexpected}) =>
      switch (error) {
        SaveFailure() => storage,
        TimeoutException() => timeout,
        SocketException() ||
        HttpException() ||
        TlsException() ||
        http.ClientException() => network,
        FileSystemException() => fallback == load ? load : storage,
        FormatException() || TypeError() => invalid,
        MissingPluginException() || UnsupportedError() => unavailable,
        PlatformException(:final code)
            when const {
              'permission_denied',
              'permissiondenied',
              'access_denied',
              'denied',
            }.contains(code.toLowerCase()) =>
          permission,
        _ => fallback,
      };
}

class SaveFailure implements Exception {
  const SaveFailure();
}
