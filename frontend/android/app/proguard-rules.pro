# Keep Flutter Local Notifications receivers and models intact under R8 minification
-keep class com.dexterous.** { *; }
-keep class com.google.gson.** { *; }
-keep class com.trivon.evolio.RemainingTasksWidgetProvider { *; }
-keep class com.trivon.evolio.RemainingTasksWidgetService { *; }
-dontwarn com.google.errorprone.annotations.**
