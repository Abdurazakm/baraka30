package com.example.baraka30;

import android.appwidget.AppWidgetManager;
import android.appwidget.AppWidgetProvider;
import android.content.Context;
import android.widget.RemoteViews;

/** Static shortcuts expose no saved reading activity or mood on the launcher. */
public final class AdhkarWidget extends AppWidgetProvider {
    @Override public void onUpdate(Context context, AppWidgetManager manager, int[] ids) {
        RemoteViews views = new RemoteViews(context.getPackageName(), R.layout.adhkar_widget);
        org.json.JSONObject labels = PrayerWidget.labels(context);
        String title = labels.optString("Adhkar", "Adhkar");
        views.setTextViewText(R.id.adhkar_hub, labels.optString("Baraka", "Baraka") + " · " + title);
        int[] buttons = {R.id.adhkar_am, R.id.adhkar_pm, R.id.adhkar_sleep};
        String[] periods = {"Morning", "Evening", "Before sleep"};
        String[] icons = {"☀", "◐", "☾"};
        for (int i = 0; i < periods.length; i++) {
            String text = labels.optString(periods[i], periods[i]);
            views.setTextViewText(buttons[i], icons[i] + "\n" + text);
            views.setContentDescription(buttons[i], text + " · " + title);
        }
        views.setOnClickPendingIntent(R.id.adhkar_hub, PrayerWidget.jump(context, 3));
        views.setOnClickPendingIntent(R.id.adhkar_am, PrayerWidget.jump(context, 133));
        views.setOnClickPendingIntent(R.id.adhkar_pm, PrayerWidget.jump(context, 134));
        views.setOnClickPendingIntent(R.id.adhkar_sleep, PrayerWidget.jump(context, 28));
        manager.updateAppWidget(ids, views);
    }
}
