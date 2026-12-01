const {test} = require('node:test');
const assert = require('node:assert/strict');
const {readFileSync} = require('node:fs');
const {createRequire} = require('node:module');
const {runInNewContext} = require('node:vm');

const filename = require.resolve('../netlify/functions/academy-video');
const source = readFileSync(filename, 'utf8');
const lesson = '11111111-1111-4111-8111-111111111111';
const objectPath = lesson + '/22222222-2222-4222-8222-222222222222.mp4';

function fixture({signedIn = true, paid = true, listed = true, published = true, attached = true} = {}) {
  const requests = [];
  const signedURL = '/object/sign/academy-videos/' + objectPath + '?token=fixture';
  const shared = {
    currentUser: async () => {
      if (!signedIn) throw new Error('No session');
      return {id: 'fixture-learner'};
    },
    hasMfa: async () => false,
    json: (statusCode, data) => ({statusCode, body: JSON.stringify(data)}),
    db: async path => {
      requests.push(path);
      if (path === 'lessons?select=id,status&id=eq.' + lesson) return [{status: published ? 'published' : 'draft'}];
      if (path.startsWith('subscriptions?')) {
        const query = new URLSearchParams(path.split('?')[1]);
        assert.equal(query.get('user_id'), 'eq.fixture-learner');
        assert.equal(query.get('status'), 'in.(active,trialing)');
        assert.match(query.get('current_period_end'), /^gt\.\d{4}-\d{2}-\d{2}T/);
        return paid ? [{user_id: 'fixture-learner'}] : [];
      }
      if (path === 'academy_catalogue?select=lesson_id&lesson_id=eq.' + lesson) return listed ? [{lesson_id: lesson}] : [];
      if (path === 'academy_lesson_videos?select=object_path&lesson_id=eq.' + lesson) return attached ? [{object_path: objectPath}] : [];
      assert.fail('Unexpected database request ' + path);
    },
  };
  const exports = {};
  runInNewContext(source, {
    exports,
    require: name => name === './_shared' ? shared : createRequire(filename)(name),
    process: {env: {SUPABASE_URL: 'https://fixture.invalid', SUPABASE_SERVICE_ROLE_KEY: 'fixture'}},
    fetch: async (url, options) => {
      requests.push(url);
      assert.equal(url, 'https://fixture.invalid/storage/v1/object/sign/academy-videos/' + objectPath);
      assert.equal(options.method, 'POST');
      assert.deepEqual(JSON.parse(options.body), {expiresIn: 900});
      return {ok: true, json: async () => ({signedURL})};
    },
  }, {filename});
  const play = () => exports.handler({httpMethod: 'POST', body: JSON.stringify({action: 'play', lesson_id: lesson}), headers: {}});
  return {play, requests, signedURL};
}

test('an active learner gets a short-lived private link for a published catalogue lesson', async () => {
  const {play, requests, signedURL} = fixture();
  const response = await play();
  assert.equal(response.statusCode, 200);
  assert.deepEqual(JSON.parse(response.body), {url: signedURL});
  assert.equal(requests.filter(path => path.includes('/storage/')).length, 1);
});

for (const [name, options, expected] of [
  ['signed-out learner', {signedIn: false}, 401],
  ['learner without a current membership', {paid: false}, 403],
  ['lesson outside the catalogue', {listed: false}, 403],
  ['draft lesson', {published: false}, 403],
]) {
  test(name + ' cannot request a private media link', async () => {
    const {play, requests} = fixture(options);
    const response = await play();
    assert.equal(response.statusCode, expected);
    assert.ok(!requests.some(path => path.includes('academy_lesson_videos') || path.includes('/storage/')));
    assert.ok(!Object.hasOwn(JSON.parse(response.body), 'url'));
    if (expected === 401) assert.deepEqual(requests, []);
  });
}

test('an authorised lesson with no attachment returns no link', async () => {
  const {play, requests} = fixture({attached: false});
  const response = await play();
  assert.equal(response.statusCode, 200);
  assert.deepEqual(JSON.parse(response.body), {url: null});
  assert.ok(!requests.some(path => path.includes('/storage/')));
});
