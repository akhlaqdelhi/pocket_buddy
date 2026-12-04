const DAY = 86_400_000;

export const reminderDays = Object.freeze({
  weekly: [1],
  monthly: [7, 1],
  quarterly: [21, 7, 1],
  yearly: [21, 7, 1],
});

export function parseDate(value) {
  if (typeof value !== 'string' || !/^\d{4}-\d{2}-\d{2}$/.test(value)) {
    throw new Error('Invalid calendar date');
  }
  const date = new Date(`${value}T00:00:00.000Z`);
  if (!Number.isFinite(date.getTime()) || date.toISOString().slice(0, 10) !== value) {
    throw new Error('Invalid calendar date');
  }
  return date;
}

export function addDays(date, days) {
  return new Date(date.getTime() + days * DAY);
}

export function dateString(date) {
  return date.toISOString().slice(0, 10);
}

export function localToday(now = new Date()) {
  const parts = new Intl.DateTimeFormat('en-CA', {
    timeZone: 'Asia/Kolkata',
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
  }).formatToParts(now);
  const get = (type) => parts.find((part) => part.type === type).value;
  return parseDate(`${get('year')}-${get('month')}-${get('day')}`);
}

export function isOccurrence(biller, date) {
  if (!Object.hasOwn(reminderDays, biller.frequency)) {
    throw new Error('Invalid biller frequency');
  }
  if (!Number.isInteger(biller.billDate) ||
      biller.billDate < 1 ||
      biller.billDate > (biller.frequency === 'weekly' ? 7 : 30)) {
    throw new Error('Invalid biller date');
  }
  if (biller.frequency === 'weekly') {
    return (date.getUTCDay() || 7) === biller.billDate;
  }
  const lastDay = new Date(Date.UTC(date.getUTCFullYear(), date.getUTCMonth() + 1, 0)).getUTCDate();
  if (date.getUTCDate() !== Math.min(biller.billDate, lastDay)) return false;
  if (biller.frequency === 'monthly') return true;
  if (!biller.startDate) return false;
  const start = parseDate(biller.startDate);
  if (start.getUTCDate() !== biller.billDate) {
    throw new Error('Biller start date does not match bill date');
  }
  const months = (date.getUTCFullYear() - start.getUTCFullYear()) * 12 +
    date.getUTCMonth() - start.getUTCMonth();
  return months >= 0 && months % (biller.frequency === 'quarterly' ? 3 : 12) === 0;
}

export function upcomingOccurrences(biller, today) {
  return Array.from({ length: 22 }, (_, days) => ({
    date: addDays(today, days),
    days,
  })).filter(({ date }) => isOccurrence(biller, date));
}
