# flutter_local_notifications 17 uses Gson for persisted, scheduled notifications.
-keepattributes Signature,InnerClasses,EnclosingMethod
-keep class com.dexterous.flutterlocalnotifications.models.** { *; }
-keep class * extends com.google.gson.reflect.TypeToken { *; }
-keep class com.google.gson.reflect.TypeToken { *; }
