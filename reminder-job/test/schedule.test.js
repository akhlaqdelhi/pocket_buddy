import test from 'node:test';
import assert from 'node:assert/strict';
import {
  dateString,
  isOccurrence,
  localToday,
  parseDate,
  reminderDays,
  upcomingOccurrences,
} from '../src/schedule.js';

test('specified offsets generate only the intended reminders', () => {
  assert.deepEqual(reminderDays, {
    weekly: [1],
    monthly: [7, 1],
    quarterly: [21, 7, 1],
    yearly: [21, 7, 1],
  });
  const biller = { frequency: 'weekly', billDate: 1 };
  const occurrences = upcomingOccurrences(biller, parseDate('2026-12-01'));
  assert.deepEqual(occurrences.map(({ days }) => days), [6, 13, 20]);
  assert.deepEqual(
    upcomingOccurrences(biller, parseDate('2026-12-06'))
      .filter(({ days }) => reminderDays.weekly.includes(days))
      .map(({ days }) => days),
    [1],
  );
});

test('all schedules match their offsets and reject other days', () => {
  const billers = [
    { frequency: 'weekly', billDate: 1, due: '2026-12-28' },
    { frequency: 'monthly', billDate: 30, due: '2026-12-30' },
    { frequency: 'quarterly', billDate: 30, startDate: '2026-03-30', due: '2026-12-30' },
    { frequency: 'yearly', billDate: 30, startDate: '2025-12-30', due: '2026-12-30' },
  ];
  for (const biller of billers) {
    const due = parseDate(biller.due);
    for (let days = 1; days <= 21; days++) {
      const today = new Date(due.getTime() - days * 86_400_000);
      const generated = upcomingOccurrences(biller, today)
        .some((item) => dateString(item.date) === biller.due &&
          reminderDays[biller.frequency].includes(item.days));
      assert.equal(generated, reminderDays[biller.frequency].includes(days),
        `${biller.frequency} at ${days} days`);
    }
  }
});

test('quarterly and yearly dates use the first occurrence and clamp short months', () => {
  const quarterly = { frequency: 'quarterly', billDate: 30, startDate: '2025-11-30' };
  assert.equal(isOccurrence(quarterly, parseDate('2026-02-28')), true);
  assert.equal(isOccurrence(quarterly, parseDate('2026-03-30')), false);
  assert.equal(isOccurrence(quarterly, parseDate('2025-08-30')), false);
  const yearly = { frequency: 'yearly', billDate: 29, startDate: '2024-02-29' };
  assert.equal(isOccurrence(yearly, parseDate('2025-02-28')), true);
  assert.equal(isOccurrence(yearly, parseDate('2028-02-29')), true);
  assert.equal(isOccurrence({ ...yearly, startDate: null }, parseDate('2025-02-28')), false);
});

test('monthly and weekly schedules cross month and year boundaries', () => {
  const monthly = { frequency: 'monthly', billDate: 30 };
  assert.equal(isOccurrence(monthly, parseDate('2028-02-29')), true);
  assert.equal(isOccurrence(monthly, parseDate('2027-02-28')), true);
  const weekly = { frequency: 'weekly', billDate: 1 };
  assert.equal(isOccurrence(weekly, parseDate('2026-12-28')), true);
  assert.equal(isOccurrence(weekly, parseDate('2027-01-04')), true);
});

test('calendar dates and India timezone are validated', () => {
  assert.throws(() => parseDate('2026-02-30'));
  assert.throws(() => isOccurrence({ frequency: 'other', billDate: 1 }, parseDate('2026-01-01')));
  assert.equal(dateString(localToday(new Date('2026-12-01T18:29:59Z'))), '2026-12-01');
  assert.equal(dateString(localToday(new Date('2026-12-01T18:30:00Z'))), '2026-12-02');
});
