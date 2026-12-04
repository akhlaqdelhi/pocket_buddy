import test from 'node:test';
import assert from 'node:assert/strict';
import { createReminderJob } from '../src/job.js';
import { parseDate } from '../src/schedule.js';

function fakeDatabase(biller) {
  const data = new Map([
    ['users/user/settings/billers', { billers: [biller] }],
  ]);
  const ref = (path) => ({
    id: path.split('/').at(-1),
    path,
    collection: (name) => collection(`${path}/${name}`),
    async get() {
      const value = data.get(path);
      return { exists: value !== undefined, data: () => value };
    },
    async update(fields) {
      if (!data.has(path)) throw new Error('Document missing');
      data.set(path, { ...data.get(path), ...fields });
    },
  });
  const collection = (path) => ({
    doc: (id) => ref(`${path}/${id}`),
    async listDocuments() {
      return [ref('users/user')];
    },
    where(field, operator, values) {
      assert.equal(operator, 'in');
      return {
        async get() {
          return {
            docs: [...data.entries()]
              .filter(([key, value]) => key.startsWith(`${path}/`) &&
                values.includes(value[field]))
              .map(([key]) => ({ id: key.split('/').at(-1), ref: ref(key) })),
          };
        },
      };
    },
  });
  return {
    data,
    collection,
    async runTransaction(fn) {
      const changes = [];
      const result = await fn({
        get: (document) => document.get(),
        create(document, value) {
          if (data.has(document.path)) throw new Error('Document exists');
          changes.push(() => data.set(document.path, value));
        },
        update(document, value) {
          changes.push(() => data.set(document.path, {
            ...data.get(document.path), ...value,
          }));
        },
      });
      changes.forEach((change) => change());
      return result;
    },
  };
}

function setup(sendMail) {
  const db = fakeDatabase({
    id: 'internet',
    name: 'Internet',
    frequency: 'monthly',
    billDate: 30,
    reminderRequired: true,
  });
  const job = createReminderJob({
    db,
    auth: { getUser: async () => ({ email: 'user@example.test', emailVerified: true }) },
    mail: { sendMail },
    from: 'sender@example.test',
    today: parseDate('2026-12-29'),
  });
  return { db, job };
}

test('creates one notification and sends only once on repeated runs', async () => {
  const messages = [];
  const { db, job } = setup(async (message) => messages.push(message));
  assert.equal(await job.run(), 0);
  assert.equal(await job.run(), 0);
  const notice = db.data.get('users/user/notifications/internet_2026-12-30_1');
  assert.equal(notice.emailStatus, 'sent');
  assert.equal(notice.read, false);
  assert.equal(messages.length, 1);
  assert.equal(messages[0].to, 'user@example.test');
  assert.equal(db.data.get('users/user/bills/internet_2026-12-30').status, 'unpaid');
});

test('does not notify for a bill already marked paid', async () => {
  let sends = 0;
  const { db, job } = setup(async () => { sends++; });
  db.data.set('users/user/bills/internet_2026-12-30', { status: 'paid' });
  assert.equal(await job.run(), 0);
  assert.equal(sends, 0);
  assert.equal(db.data.has('users/user/notifications/internet_2026-12-30_1'), false);
});

test('retries explicit rejection but not uncertain delivery', async () => {
  let sends = 0;
  const { db, job } = setup(async () => {
    sends++;
    if (sends === 1) throw Object.assign(new Error('rejected'), { responseCode: 451 });
  });
  const path = 'users/user/notifications/internet_2026-12-30_1';
  assert.equal(await job.run(), 1);
  assert.equal(db.data.get(path).emailStatus, 'failed');
  assert.equal(await job.run(), 0);
  assert.equal(db.data.get(path).emailStatus, 'sent');
  assert.equal(sends, 2);

  db.data.get(path).emailStatus = 'sending';
  assert.equal(await job.run(), 1);
  assert.equal(db.data.get(path).emailStatus, 'unknown');
  assert.equal(await job.run(), 1);
  assert.equal(sends, 2);
});

test('cancels a rejected retry if the bill was paid', async () => {
  let sends = 0;
  const { db, job } = setup(async () => {
    sends++;
    throw Object.assign(new Error('rejected'), { responseCode: 451 });
  });
  const path = 'users/user/notifications/internet_2026-12-30_1';
  assert.equal(await job.run(), 1);
  db.data.get('users/user/bills/internet_2026-12-30').status = 'paid';
  assert.equal(await job.run(), 0);
  assert.equal(db.data.get(path).emailStatus, 'cancelled');
  assert.equal(sends, 1);
});

test('a connection failure has an unknown outcome and is not retried', async () => {
  let sends = 0;
  const { db, job } = setup(async () => {
    sends++;
    throw Object.assign(new Error('connection lost'), { code: 'ECONNRESET' });
  });
  const path = 'users/user/notifications/internet_2026-12-30_1';
  assert.equal(await job.run(), 1);
  assert.equal(db.data.get(path).emailStatus, 'unknown');
  assert.equal(await job.run(), 1);
  assert.equal(sends, 1);
});
