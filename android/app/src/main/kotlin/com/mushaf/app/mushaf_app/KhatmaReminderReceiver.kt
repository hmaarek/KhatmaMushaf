package com.mushaf.app.mushaf_app

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import java.util.Calendar

class KhatmaReminderReceiver : BroadcastReceiver() {
    companion object {
        const val ACTION_FIRE_SURAH = "com.alqalamsoftware.khatmamushaf.ACTION_FIRE_SURAH"
        const val ACTION_SNOOZE_SURAH = "com.alqalamsoftware.khatmamushaf.ACTION_SNOOZE_SURAH"
        const val EXTRA_TARGET_PAGE = "target_page"
        const val EXTRA_SURAH_ID = "surah_id"

        private fun baseRequestCode(reminderId: String): Int {
            return when (reminderId) {
                "surah_mulk_nightly" -> 2500
                "surah_kahf_friday" -> 2600
                else -> 2700 + (reminderId.hashCode() and 0x7F)
            }
        }

        private fun pendingFlags(): Int {
            return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            } else {
                PendingIntent.FLAG_UPDATE_CURRENT
            }
        }

        fun computeNextTriggerMillis(hour: Int, minute: Int, weekday: Int): Long {
            val now = Calendar.getInstance()
            val target = Calendar.getInstance().apply {
                set(Calendar.HOUR_OF_DAY, hour.coerceIn(0, 23))
                set(Calendar.MINUTE, minute.coerceIn(0, 59))
                set(Calendar.SECOND, 0)
                set(Calendar.MILLISECOND, 0)
            }
            if (weekday in 1..7) {
                val currentDow = target.get(Calendar.DAY_OF_WEEK)
                var daysAhead = (weekday - currentDow + 7) % 7
                if (daysAhead == 0 && target.timeInMillis <= now.timeInMillis + 15_000L) {
                    daysAhead = 7
                }
                target.add(Calendar.DAY_OF_YEAR, daysAhead)
            } else if (target.timeInMillis <= now.timeInMillis + 15_000L) {
                target.add(Calendar.DAY_OF_YEAR, 1)
            }
            return target.timeInMillis
        }

        fun scheduleSurahAlarm(
            context: Context,
            reminderId: String,
            title: String,
            body: String,
            hour: Int,
            minute: Int,
            weekday: Int,
            targetPage: Int,
            surahId: Int,
            snooze30Label: String,
            snooze60Label: String
        ) {
            try {
                val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
                val intent = Intent(context, KhatmaReminderReceiver::class.java).apply {
                    action = ACTION_FIRE_SURAH
                    putExtra("reminderId", reminderId)
                    putExtra("title", title)
                    putExtra("body", body)
                    putExtra("hour", hour)
                    putExtra("minute", minute)
                    putExtra("weekday", weekday)
                    putExtra("isRecurring", true)
                    putExtra(EXTRA_TARGET_PAGE, targetPage)
                    putExtra(EXTRA_SURAH_ID, surahId)
                    putExtra("snooze30Label", snooze30Label)
                    putExtra("snooze60Label", snooze60Label)
                }
                val reqCode = baseRequestCode(reminderId)
                val pi = PendingIntent.getBroadcast(context, reqCode, intent, pendingFlags())
                val triggerAt = computeNextTriggerMillis(hour, minute, weekday)
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                    am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAt, pi)
                } else {
                    am.set(AlarmManager.RTC_WAKEUP, triggerAt, pi)
                }
            } catch (_: Exception) {}
        }

        fun scheduleSurahSnooze(
            context: Context,
            reminderId: String,
            title: String,
            body: String,
            delayMinutes: Int,
            targetPage: Int,
            surahId: Int,
            snooze30Label: String,
            snooze60Label: String
        ) {
            try {
                val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
                val intent = Intent(context, KhatmaReminderReceiver::class.java).apply {
                    action = ACTION_FIRE_SURAH
                    putExtra("reminderId", reminderId)
                    putExtra("title", title)
                    putExtra("body", body)
                    putExtra("isRecurring", false)
                    putExtra(EXTRA_TARGET_PAGE, targetPage)
                    putExtra(EXTRA_SURAH_ID, surahId)
                    putExtra("snooze30Label", snooze30Label)
                    putExtra("snooze60Label", snooze60Label)
                }
                val reqCode = baseRequestCode(reminderId) + 1
                val pi = PendingIntent.getBroadcast(context, reqCode, intent, pendingFlags())
                val triggerAt = System.currentTimeMillis() + (delayMinutes.coerceAtLeast(1).toLong() * 60_000L)
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                    am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAt, pi)
                } else {
                    am.set(AlarmManager.RTC_WAKEUP, triggerAt, pi)
                }
            } catch (_: Exception) {}
        }

        fun cancelSurahAlarm(context: Context, reminderId: String) {
            try {
                val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
                val baseCode = baseRequestCode(reminderId)
                for (offset in 0..1) {
                    val intent = Intent(context, KhatmaReminderReceiver::class.java).apply {
                        action = ACTION_FIRE_SURAH
                    }
                    val pi = PendingIntent.getBroadcast(context, baseCode + offset, intent, pendingFlags())
                    am.cancel(pi)
                }
                val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                nm.cancel(baseCode)
            } catch (_: Exception) {}
        }
    }

    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            ACTION_SNOOZE_SURAH -> {
                val reminderId = intent.getStringExtra("reminderId") ?: return
                val title = intent.getStringExtra("title") ?: "مصحف الختمة"
                val body = intent.getStringExtra("body") ?: ""
                val delayMinutes = intent.getIntExtra("snoozeMinutes", 30)
                val targetPage = intent.getIntExtra(EXTRA_TARGET_PAGE, 1)
                val surahId = intent.getIntExtra(EXTRA_SURAH_ID, 0)
                val snooze30Label = intent.getStringExtra("snooze30Label") ?: "Snooze 30m"
                val snooze60Label = intent.getStringExtra("snooze60Label") ?: "Snooze 1h"

                val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                nm.cancel(baseRequestCode(reminderId))
                scheduleSurahSnooze(
                    context = context,
                    reminderId = reminderId,
                    title = title,
                    body = body,
                    delayMinutes = delayMinutes,
                    targetPage = targetPage,
                    surahId = surahId,
                    snooze30Label = snooze30Label,
                    snooze60Label = snooze60Label
                )
                return
            }

            ACTION_FIRE_SURAH -> {
                val reminderId = intent.getStringExtra("reminderId") ?: "surah_reminder"
                val title = intent.getStringExtra("title") ?: "مصحف الختمة"
                val body = intent.getStringExtra("body") ?: ""
                val targetPage = intent.getIntExtra(EXTRA_TARGET_PAGE, 1)
                val surahId = intent.getIntExtra(EXTRA_SURAH_ID, 0)
                val snooze30Label = intent.getStringExtra("snooze30Label") ?: "Snooze 30m"
                val snooze60Label = intent.getStringExtra("snooze60Label") ?: "Snooze 1h"
                val isRecurring = intent.getBooleanExtra("isRecurring", false)

                if (isRecurring) {
                    val hour = intent.getIntExtra("hour", 22)
                    val minute = intent.getIntExtra("minute", 0)
                    val weekday = intent.getIntExtra("weekday", -1)
                    scheduleSurahAlarm(
                        context = context,
                        reminderId = reminderId,
                        title = title,
                        body = body,
                        hour = hour,
                        minute = minute,
                        weekday = weekday,
                        targetPage = targetPage,
                        surahId = surahId,
                        snooze30Label = snooze30Label,
                        snooze60Label = snooze60Label
                    )
                }

                showSurahNotification(
                    context = context,
                    reminderId = reminderId,
                    title = title,
                    body = body,
                    targetPage = targetPage,
                    surahId = surahId,
                    snooze30Label = snooze30Label,
                    snooze60Label = snooze60Label
                )
                return
            }
        }

        // Default: existing Khatma 24h inactivity reminder
        val title = intent.getStringExtra("title") ?: "مصحف الختمة"
        val body = intent.getStringExtra("body") ?: ""
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val channelId = "khatma_24h_channel"

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                channelId,
                "Khatma Reminders",
                NotificationManager.IMPORTANCE_DEFAULT
            )
            nm.createNotificationChannel(channel)
        }

        val launchIntent = context.packageManager.getLaunchIntentForPackage(context.packageName)
        val contentIntent = launchIntent?.let {
            PendingIntent.getActivity(context, 1002, it, pendingFlags())
        }

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(context, channelId)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context)
        }
        builder.setSmallIcon(R.drawable.ic_stat_khatma)
            .setColor(0xFF174D3C.toInt())
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(Notification.BigTextStyle().bigText(body))
            .setAutoCancel(true)
        if (contentIntent != null) {
            builder.setContentIntent(contentIntent)
        }

        nm.notify(2401, builder.build())
    }

    private fun showSurahNotification(
        context: Context,
        reminderId: String,
        title: String,
        body: String,
        targetPage: Int,
        surahId: Int,
        snooze30Label: String,
        snooze60Label: String
    ) {
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val channelId = "surah_reminders_channel"

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                channelId,
                "Surah Reminders",
                NotificationManager.IMPORTANCE_DEFAULT
            )
            nm.createNotificationChannel(channel)
        }

        val baseCode = baseRequestCode(reminderId)
        val launchIntent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
            putExtra(EXTRA_TARGET_PAGE, targetPage)
            putExtra(EXTRA_SURAH_ID, surahId)
        }
        val contentIntent = PendingIntent.getActivity(
            context,
            baseCode + 10,
            launchIntent,
            pendingFlags()
        )

        fun buildSnoozePending(minutes: Int, offset: Int): PendingIntent {
            val snoozeIntent = Intent(context, KhatmaReminderReceiver::class.java).apply {
                action = ACTION_SNOOZE_SURAH
                putExtra("reminderId", reminderId)
                putExtra("title", title)
                putExtra("body", body)
                putExtra("snoozeMinutes", minutes)
                putExtra(EXTRA_TARGET_PAGE, targetPage)
                putExtra(EXTRA_SURAH_ID, surahId)
                putExtra("snooze30Label", snooze30Label)
                putExtra("snooze60Label", snooze60Label)
            }
            return PendingIntent.getBroadcast(
                context,
                baseCode + offset,
                snoozeIntent,
                pendingFlags()
            )
        }

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(context, channelId)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context)
        }
        builder.setSmallIcon(R.drawable.ic_stat_khatma)
            .setColor(0xFF174D3C.toInt())
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(Notification.BigTextStyle().bigText(body))
            .setAutoCancel(true)
            .setContentIntent(contentIntent)

        @Suppress("DEPRECATION")
        builder.addAction(0, snooze30Label, buildSnoozePending(30, 20))
        @Suppress("DEPRECATION")
        builder.addAction(0, snooze60Label, buildSnoozePending(60, 21))

        nm.notify(baseCode, builder.build())
    }
}
