const {test} = require('node:test');
const assert = require('node:assert/strict');
const {readFileSync} = require('node:fs');
const {createRequire} = require('node:module');
const {runInNewContext} = require('node:vm');

const filename = require.resolve('../netlify/functions/academy-video');
const source = readFileSync(filename, 'utf8');
const lesson = '11111111-1111-4111-8111-111111111111';
const objectPath = lesson + '/22222222-2222-4222-8222-222222222222.mp4';
const captions = 'WEBVTT\n\n00:00.000 --> 00:01.750\nWash and dry your hands.\n';

function fixture({signedIn = true, paid = true, listed = true, published = true, attached = true,
  mfa = false, isAdmin = false, captionPath, saved = true} = {}) {
  const requests = [];
  const writes = [];
  const signedURL = '/object/sign/academy-videos/' + objectPath + '?token=fixture';
  const shared = {
    currentUser: async () => {
      if (!signedIn) throw new Error('No session');
      return {id: 'fixture-learner'};
    },
    hasMfa: async () => mfa,
    json: (statusCode, data) => ({statusCode, body: JSON.stringify(data)}),
    db: async (path, options) => {
      requests.push(path);
      if (path.startsWith('academy_admins?')) return isAdmin ? [{user_id: 'fixture-learner'}] : [];
      if (path === 'lessons?select=id,status&id=eq.' + lesson) return [{status: published ? 'published' : 'draft'}];
      if (path.startsWith('subscriptions?')) {
        const query = new URLSearchParams(path.split('?')[1]);
        assert.equal(query.get('user_id'), 'eq.fixture-learner');
        assert.equal(query.get('status'), 'in.(active,trialing)');
        assert.match(query.get('current_period_end'), /^gt\.\d{4}-\d{2}-\d{2}T/);
        return paid ? [{user_id: 'fixture-learner'}] : [];
      }
      if (path === 'academy_catalogue?select=lesson_id&lesson_id=eq.' + lesson) return listed ? [{lesson_id: lesson}] : [];
      if (path === 'academy_lesson_videos?select=*&lesson_id=eq.' + lesson) {
        if (!attached) return [];
        return [{object_path: objectPath, ...(captionPath && {captioned_object_path: captionPath, captions_vtt: captions})}];
      }
      if (path === 'rpc/academy_attach_video_captions') {
        assert.equal(options.method, 'POST');
        writes.push(JSON.parse(options.body));
        return saved;
      }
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
  const request = fields => exports.handler({httpMethod: 'POST', body: JSON.stringify({lesson_id: lesson, ...fields}), headers: {}});
  const play = () => request({action: 'play'});
  const attachCaptions = text => request({action: 'attachCaptions', captions: text});
  return {play, attachCaptions, requests, writes, signedURL};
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
  const {play, requests} = fixture({...options, captionPath: objectPath});
    const response = await play();
    assert.equal(response.statusCode, expected);
    assert.ok(!requests.some(path => path.includes('academy_lesson_videos') || path.includes('/storage/')));
    assert.ok(!Object.hasOwn(JSON.parse(response.body), 'url'));
    assert.ok(!Object.hasOwn(JSON.parse(response.body), 'captions'));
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

test('playback includes only captions for the currently attached video', async () => {
  const active = fixture({captionPath: objectPath});
  assert.deepEqual(JSON.parse((await active.play()).body), {url: active.signedURL, captions});
  const replaced = fixture({captionPath: lesson + '/old.mp4'});
  assert.deepEqual(JSON.parse((await replaced.play()).body), {url: replaced.signedURL});
});

test('only an administrator with MFA can save captions', async () => {
  for (const options of [{}, {mfa: true}, {isAdmin: true}]) {
    const {attachCaptions, writes} = fixture(options);
    assert.equal((await attachCaptions(captions)).statusCode, 403);
    assert.deepEqual(writes, []);
  }
  const {attachCaptions, writes} = fixture({mfa: true, isAdmin: true});
  assert.equal((await attachCaptions('\uFEFF' + captions.replaceAll('\n', '\r\n'))).statusCode, 200);
  assert.deepEqual(writes, [{p_actor: 'fixture-learner', p_lesson: lesson, p_object_path: objectPath, p_captions: captions}]);
});

test('caption upload rejects invalid files and reports video attachment conflicts', async () => {
  const admin = {mfa: true, isAdmin: true};
  const {attachCaptions, writes} = fixture(admin);
  for (const invalid of ['No header', 'WEBVTT\n\nNo timings.', captions + '\0', captions + 'é'.repeat(33000)]) {
    assert.equal((await attachCaptions(invalid)).statusCode, 400);
  }
  assert.deepEqual(writes, []);
  assert.equal((await fixture({...admin, attached: false}).attachCaptions(captions)).statusCode, 409);
  assert.equal((await fixture({...admin, saved: false}).attachCaptions(captions)).statusCode, 409);
});
