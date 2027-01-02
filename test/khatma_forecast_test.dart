import 'package:flutter_test/flutter_test.dart';
import 'package:mushaf_app/models/khatma_models.dart';
import 'package:mushaf_app/services/khatma_service.dart';

KhatmaProgressEntry _entry({
  required int page,
  required DateTime at,
  int id = 1,
  String? notes,
}) {
  return KhatmaProgressEntry(
    id: id,
    khatmaId: 1,
    ayahGlobalId: page * 10,
    surahId: 2,
    ayahNumber: 1,
    verseKey: '2:1',
    surahNameArabic: 'البقرة',
    pageNumber: page,
    juzNumber: ((page - 1) ~/ 20) + 1,
    recordedAt: at,
    notes: notes,
  );
}

void main() {
  group('KhatmaService forecast & 3:00 AM reading-day grace period', () {
    test(
      'Ramadan 5-prayer reader keeps rock-solid pace & finish date across Day 2',
      () {
        final start = DateTime(2027, 1, 1, 5, 0);
        // Day 1: 4 pages after each prayer -> 20 pages by Isha
        final day1Isha = _entry(
          id: 1,
          page: 20,
          at: DateTime(2027, 1, 1, 21, 30),
        );
        final khatmaDay1 = KhatmaRecord(
          id: 1,
          serialNumber: 1,
          title: 'ختمة رمضان',
          status: KhatmaStatus.active,
          startedAt: start,
          logs: [day1Isha],
        );

        final repDay1Isha = KhatmaService.instance.generateReport(
          khatmaDay1,
          now: DateTime(2027, 1, 1, 21, 35),
        );
        expect(repDay1Isha.averagePagesPerDay, closeTo(20.0, 0.01));
        expect(repDay1Isha.estimatedCompletionDate, DateTime(2027, 1, 31));

        // Day 2 at 12:05 AM (inside 3-hour grace window -> still Day 1)
        final repPastMidnight = KhatmaService.instance.generateReport(
          khatmaDay1,
          now: DateTime(2027, 1, 2, 0, 5),
        );
        expect(repPastMidnight.averagePagesPerDay, closeTo(20.0, 0.01));
        expect(repPastMidnight.estimatedCompletionDate, DateTime(2027, 1, 31));

        // Day 2 at 5:30 AM after reading 4 pages at Fajr (24 pages total)
        final day2Fajr = _entry(
          id: 2,
          page: 24,
          at: DateTime(2027, 1, 2, 5, 30),
        );
        final khatmaDay2Fajr = KhatmaRecord(
          id: 1,
          serialNumber: 1,
          title: 'ختمة رمضان',
          status: KhatmaStatus.active,
          startedAt: start,
          logs: [day2Fajr, day1Isha],
        );
        final repDay2Fajr = KhatmaService.instance.generateReport(
          khatmaDay2Fajr,
          now: DateTime(2027, 1, 2, 5, 35),
        );
        expect(repDay2Fajr.averagePagesPerDay, closeTo(20.0, 0.01));
        expect(repDay2Fajr.estimatedCompletionDate, DateTime(2027, 1, 31));

        // Day 2 at 9:30 PM after finishing 20 pages for Day 2 (40 pages total)
        final day2Isha = _entry(
          id: 3,
          page: 40,
          at: DateTime(2027, 1, 2, 21, 30),
        );
        final khatmaDay2Isha = KhatmaRecord(
          id: 1,
          serialNumber: 1,
          title: 'ختمة رمضان',
          status: KhatmaStatus.active,
          startedAt: start,
          logs: [day2Isha, day2Fajr, day1Isha],
        );
        final repDay2Isha = KhatmaService.instance.generateReport(
          khatmaDay2Isha,
          now: DateTime(2027, 1, 2, 21, 35),
        );
        expect(repDay2Isha.averagePagesPerDay, closeTo(20.0, 0.01));
        expect(repDay2Isha.estimatedCompletionDate, DateTime(2027, 1, 31));

        // Extra reading on Day 2 (50 pages total) immediately lifts pace & pulls finish date earlier
        final day2Extra = _entry(
          id: 4,
          page: 50,
          at: DateTime(2027, 1, 2, 22, 30),
        );
        final khatmaDay2Extra = KhatmaRecord(
          id: 1,
          serialNumber: 1,
          title: 'ختمة رمضان',
          status: KhatmaStatus.active,
          startedAt: start,
          logs: [day2Extra, day2Isha, day2Fajr, day1Isha],
        );
        final repDay2Extra = KhatmaService.instance.generateReport(
          khatmaDay2Extra,
          now: DateTime(2027, 1, 2, 22, 35),
        );
        expect(repDay2Extra.averagePagesPerDay, closeTo(25.0, 0.01));
        expect(repDay2Extra.estimatedCompletionDate, DateTime(2027, 1, 25));
      },
    );

    test(
      'Late-night sitting crossing 12:00 AM stays on Day 1 until 3:00 AM, while 3:30 AM Fajr starts Day 2',
      () {
        final start = DateTime(2027, 1, 1, 23, 30);
        final afterMidnight = _entry(
          id: 1,
          page: 20,
          at: DateTime(2027, 1, 2, 0, 30),
        );
        final khatma = KhatmaRecord(
          id: 1,
          serialNumber: 1,
          title: 'الختمة رقم ١',
          status: KhatmaStatus.active,
          startedAt: start,
          logs: [afterMidnight],
        );

        final repAt1Am = KhatmaService.instance.generateReport(
          khatma,
          now: DateTime(2027, 1, 2, 1, 0),
        );
        expect(repAt1Am.calendarDaysSpan, 1);
        expect(repAt1Am.averagePagesPerDay, closeTo(20.0, 0.01));
        expect(repAt1Am.estimatedCompletionDate, DateTime(2027, 1, 31));

        // At 3:30 AM (early summer Fajr), reading day rolls over to Jan 2
        // without dropping pace because Jan 1 is now 1 completed day with 20p.
        final repAtFajr = KhatmaService.instance.generateReport(
          khatma,
          now: DateTime(2027, 1, 2, 3, 30),
        );
        expect(repAtFajr.calendarDaysSpan, 2);
        expect(repAtFajr.averagePagesPerDay, closeTo(20.0, 0.01));
        expect(repAtFajr.estimatedCompletionDate, DateTime(2027, 1, 31));
      },
    );

    test(
      'Skipping Day 16 after 15 steady days only dips pace proportionally (300/16 = 18.75)',
      () {
        final start = DateTime(2027, 1, 1, 20, 0);
        final day15Mark = _entry(
          id: 15,
          page: 300,
          at: DateTime(2027, 1, 15, 21, 0),
        );
        final khatma = KhatmaRecord(
          id: 1,
          serialNumber: 1,
          title: 'الختمة رقم ١',
          status: KhatmaStatus.active,
          startedAt: start,
          logs: [day15Mark],
        );

        // Day 17 morning (Day 16 was skipped and has now closed)
        final repDay17 = KhatmaService.instance.generateReport(
          khatma,
          now: DateTime(2027, 1, 17, 8, 0),
        );
        expect(repDay17.averagePagesPerDay, closeTo(18.75, 0.01));
        expect(repDay17.estimatedCompletionDate, DateTime(2027, 2, 2));
      },
    );

    test(
      'Mid-Mushaf import on Today avoids artificial 300p/day spike, while backdated import preserves date',
      () {
        // Case A: Imported at page 300 with Today's date (not backdated)
        final importTodayStart = DateTime(2027, 1, 1, 10, 0);
        final initialImportLog = _entry(
          id: 1,
          page: 300,
          at: DateTime(2027, 1, 1, 10, 0),
          notes: 'موضع بدء الختمة في التطبيق',
        );
        final khatmaJustImported = KhatmaRecord(
          id: 1,
          serialNumber: 1,
          title: 'ختمة مستكملة',
          status: KhatmaStatus.active,
          startedAt: importTodayStart,
          metadata: const {'initial_page_number': 300},
          logs: [initialImportLog],
        );
        final repBeforeReading = KhatmaService.instance.generateReport(
          khatmaJustImported,
          now: DateTime(2027, 1, 1, 10, 5),
        );
        expect(repBeforeReading.averagePagesPerDay, 0.0);
        expect(repBeforeReading.estimatedCompletionDate, isNull);

        // After reading 20 new pages to page 320 on Day 1: pace is 20 p/day, 284 pages left -> 15 days
        final readLog = _entry(
          id: 2,
          page: 320,
          at: DateTime(2027, 1, 1, 21, 0),
        );
        final khatmaAfterReading = KhatmaRecord(
          id: 1,
          serialNumber: 1,
          title: 'ختمة مستكملة',
          status: KhatmaStatus.active,
          startedAt: importTodayStart,
          metadata: const {'initial_page_number': 300},
          logs: [readLog, initialImportLog],
        );
        final repAfterReading = KhatmaService.instance.generateReport(
          khatmaAfterReading,
          now: DateTime(2027, 1, 1, 21, 5),
        );
        expect(repAfterReading.averagePagesPerDay, closeTo(20.0, 0.01));
        expect(repAfterReading.estimatedRemainingDays, 15);
        expect(repAfterReading.estimatedCompletionDate, DateTime(2027, 1, 16));

        // Case B: Properly backdated via calendar picker (00:00:00) 10 days earlier
        final backdatedStart = DateTime(2026, 12, 22); // exact midnight
        final backdatedLog = _entry(
          id: 1,
          page: 220,
          at: DateTime(2027, 1, 1, 10, 0),
          notes: 'موضع بدء الختمة في التطبيق',
        );
        final khatmaBackdated = KhatmaRecord(
          id: 2,
          serialNumber: 2,
          title: 'ختمة ورقية',
          status: KhatmaStatus.active,
          startedAt: backdatedStart,
          metadata: const {'initial_page_number': 220},
          logs: [backdatedLog],
        );
        final repBackdated = KhatmaService.instance.generateReport(
          khatmaBackdated,
          now: DateTime(2027, 1, 1, 10, 5),
        );
        // Dec 22 .. Jan 1 inclusive = 11 days, 220 / 11 = 20.0 pages/day
        expect(repBackdated.calendarDaysSpan, 11);
        expect(repBackdated.averagePagesPerDay, closeTo(20.0, 0.01));
      },
    );
  });
}
