const {chromium, devices} = require('playwright');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const root = path.resolve(__dirname, '..');
const lessons = require('../curriculum/level-1.json');
const videos = require('../curriculum/level-1-video-review-manifest.json');
const advanced = require('../curriculum/level-3.json');
const origin = 'http://academy.test';

async function run() {
  const browser = await chromium.launch({executablePath: process.env.CHROMIUM_PATH});
  try {
    for (const device of ['Desktop Chrome', 'Pixel 5']) {
      const context = await browser.newContext(devices[device]);
      try {
        await context.route('**/*', async route => {
          const url = new URL(route.request().url());
          if (url.origin !== origin || !/^\/(review\/[a-z0-9-]+\.(html|mjs)|curriculum\/[a-z0-9-]+\.json)$/.test(url.pathname)) {
            return route.abort();
          }
          const file = path.join(root, url.pathname);
          return route.fulfill({path: file});
        });
        const page = await context.newPage();
        const errors = [];
        page.on('pageerror', error => errors.push(error.message));
        await page.goto(origin + '/review/level-1-interactive.html');
        const heading = page.locator('#lesson h2');
        await heading.waitFor();
        const menu = page.locator('#menu button');
        assert.equal(await menu.count(), 17);
        for (const [i, lesson] of lessons.entries()) {
          await menu.nth(i).press('Enter');
          assert.equal(await heading.textContent(), lesson.title);
          assert.equal(await heading.evaluate(element => element === document.activeElement), true);
          const video = videos.find(video => video.lesson_title === lesson.title);
          const presenterLink = page.getByRole('link', {name: /Review presenter video/});
          if (video.heygen_item_id) {
            assert.equal(await page.getByText('Approved video in HeyGen Library: ' + video.heygen_item_name, {exact: true}).isVisible(), true);
            assert.equal(await presenterLink.count(), 0);
          } else {
            assert.equal(await presenterLink.getAttribute('href'), 'https://app.heygen.com/videos/' + video.video_id);
          }
          assert.equal(await page.locator('#lesson input[type=radio]').count(), 15);
          assert.equal(await page.getByText('Practical observation and feedback').isVisible(), true);
          assert.equal(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth + 1), true);
        }

        await menu.first().press('Enter');
        const sequence = page.getByRole('group', {name: 'Arrange the method in order'});
        await sequence.getByRole('button', {name: lessons[0].method[0], exact: true}).click();
        assert.equal(await sequence.locator('ol li').count(), 1);
        await sequence.getByRole('button', {name: 'Undo last step'}).press('Enter');
        assert.equal(await sequence.locator('ol li').count(), 0);
        await page.getByRole('radio', {name: 'Put on gloves without washing'}).check();
        await page.getByText(/Try again.*Gloves can pick up contamination/).waitFor();
        await page.getByRole('button', {name: 'Learning dashboard & revision'}).press('Enter');
        await page.getByRole('button', {name: /Kitchen hygiene fundamentals.*to revisit/}).waitFor();

        await page.getByRole('link', {name: 'Level 2 practice review'}).click();
        const selector = page.getByLabel('Lesson');
        await page.getByRole('heading', {name: 'Stocks and reduction sauces'}).waitFor();
        assert.equal(await selector.locator('option').count(), 18);
        await selector.selectOption({label: 'Soup production and finishing'});
        await page.getByText('Equipment, ingredients and method',{exact:true}).press('Enter');
        await page.getByText('400 g prepared carrots',{exact:true}).waitFor();
        await page.getByText(/Filling a blender above/).waitFor();
        await selector.selectOption({label: 'Stocks and reduction sauces'});
        const response = page.getByLabel('Your response');
        await response.fill('Check the seasoning before reducing further.');
        await selector.selectOption({label: 'Roux and thickened sauces'});
        await page.getByText('Reveal suggested response').press('Enter');
        await page.getByText(/Pause the addition/).waitFor();
        await selector.selectOption({label: 'Stocks and reduction sauces'});
        assert.equal(await response.inputValue(), 'Check the seasoning before reducing further.');

        const rubric = page.locator('details').filter({has: page.getByText('Practical observation rubric')});
        await rubric.locator('summary').press('Enter');
        const safety = rubric.getByLabel(/^Safety check/);
        await safety.selectOption('met');
        await rubric.getByText(/Record the safety check/).waitFor();
        for (const control of (await rubric.getByRole('combobox').all()).slice(1)) {
          await control.selectOption('2');
        }
        await rubric.getByText(/Draft outcome: competent/).waitFor();
        await safety.selectOption('stop');
        await rubric.getByText(/Stop and reassess/).waitFor();
        await selector.selectOption({label: 'Roux and thickened sauces'});
        await selector.selectOption({label: 'Stocks and reduction sauces'});
        await rubric.locator('summary').press('Enter');
        await rubric.getByText(/Stop and reassess/).waitFor();
        assert.equal(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth + 1), true);
        await page.getByRole('link', {name: 'Level 3 practice review'}).click();
        await page.getByText('15 of 15 lessons have practice activities ready for review.').waitFor();
        assert.equal(await selector.locator('option').count(), advanced.length);
        for (const lesson of advanced) {
          await selector.selectOption({label: lesson.title});
          const lessonHeading = page.locator('#practice h2');
          assert.equal(await lessonHeading.textContent(), lesson.title);
          assert.equal(await page.getByText('Draft presenter script', {exact:true}).count(),1);
          assert.equal(await lessonHeading.evaluate(element => element === document.activeElement), true);
          await page.getByText('Practical observation rubric').press('Enter');
          assert.equal(await page.getByLabel(/^Safety check/).isVisible(), true);
          assert.equal(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth + 1), true);
        }
        await selector.selectOption({label: 'Recipe costing and yield'});
        await page.getByText('Draft presenter script', {exact: true}).press('Enter');
        await page.getByText(/The batch costs nine pounds sixty/).waitFor();
        const costing = page.getByRole('group', {name: 'Recipe costing calculator'});
        await costing.getByRole('button', {name: 'Calculate recipe cost'}).press('Enter');
        await costing.getByRole('status').getByText(/75.0%.*£4.00 per kg.*£9.60.*£1.20/).waitFor();
        await costing.getByLabel('Saleable portions').fill('6');
        await costing.getByRole('button', {name: 'Calculate recipe cost'}).press('Enter');
        await costing.getByRole('status').getByText(/Cost per saleable portion: £1.60/).waitFor();
        await costing.getByLabel('Usable weight (g)', {exact: true}).fill('2001');
        await costing.getByRole('button', {name: 'Calculate recipe cost'}).press('Enter');
        await costing.getByRole('status').getByText(/Usable weight cannot exceed purchase weight/).waitFor();
        await page.getByText('Reveal suggested response').press('Enter');
        await page.getByText(/£1.20 per plate/).waitFor();
        await page.getByText('Practical observation rubric').press('Enter');
        assert.equal(await page.locator('details').filter({has: page.getByText('Practical observation rubric')})
          .getByRole('combobox').count(), 4);
        assert.equal(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth + 1), true);
        await page.getByRole('link', {name: 'Qualification practice packs'}).click();
        await page.getByText('15 internal packs available.').waitFor();
        assert.equal(await selector.locator('option').count(), 15);
        await page.getByText('Practical observation rubric').press('Enter');
        const conduct = page.getByLabel(/^Professional conduct check/);
        await conduct.selectOption('stop');
        await page.getByText(/Stop and reassess/).waitFor();
        await selector.selectOption({label: 'Managing workplace risks in a kitchen'});
        await page.getByText('Benchmark unit 703 · Draft internal practice').waitFor();
        await page.getByText('Reveal suggested response').press('Enter');
        await page.getByText(/summon the designated first aider/).waitFor();
        await page.getByText('Practical observation rubric').press('Enter');
        await page.getByLabel(/^Safety check/).selectOption('stop');
        await page.getByText(/Stop and reassess/).waitFor();
        await selector.selectOption({label: 'Planning a balanced menu and adapting a dish'});
        await page.getByText('Benchmark unit 704 · Draft internal practice').waitFor();
        await page.getByText('Reveal suggested response').press('Enter');
        await page.getByText(/1.08 g salt.*0.42 g/).waitFor();
        await page.getByText('Practical observation rubric').press('Enter');
        await page.getByLabel(/^Safety check/).selectOption('stop');
        await page.getByText(/Stop and reassess/).waitFor();
        await selector.selectOption({label: 'Planning and costing a 32-cover lunch'});
        await page.getByText('Benchmark unit 705 · Draft internal practice').waitFor();
        await page.getByText('Reveal suggested response').press('Enter');
        await page.getByText(/40 minutes of oven access.*£77.20.*75.9%.*£142.80/).waitFor();
        await page.getByText('Practical observation rubric').press('Enter');
        await page.getByLabel(/^Safety check/).selectOption('stop');
        await page.getByText(/Stop and reassess/).waitFor();
        await selector.selectOption({label: 'Timed two-course cookery service'});
        await page.getByText('Benchmark unit 707 · Draft internal practice').waitFor();
        await page.getByText('Related benchmark units: 708, 710, 712').waitFor();
        await page.getByText(/starter pickup at minute 80 and main pickup at minute 100/).waitFor();
        await page.getByText('Reveal suggested response').press('Enter');
        await page.getByText(/Hold the affected main course/).waitFor();
        await page.getByText('Practical observation rubric').press('Enter');
        await page.getByLabel(/^Safety check/).selectOption('stop');
        await page.getByText(/Stop and reassess/).waitFor();
        await selector.selectOption({label: 'Producing and comparing two kitchen stocks'});
        await page.getByText('Benchmark unit 707 · Draft internal practice').waitFor();
        await page.getByText('Reveal suggested response').press('Enter');
        await page.getByText(/75% of the starting water volume/).waitFor();
        await page.getByText('Practical observation rubric').press('Enter');
        await page.getByLabel(/^Safety check/).selectOption('stop');
        await page.getByText(/Stop and reassess/).waitFor();

        await selector.selectOption({label: 'Preparing fruit for fresh and cooked service'});
        await page.getByText('Benchmark unit 708 · Draft internal practice').waitFor();
        await page.getByText('Reveal suggested response').press('Enter');
        await page.getByText(/Prepared yield is 80%, with 40 g/).waitFor();
        await page.getByText('Practical observation rubric').press('Enter');
        assert.equal(await page.getByLabel(/^Safety check/).isVisible(), true);
        await selector.selectOption({label: 'Preparing meat and offal for service'});
        await page.getByText('Benchmark unit 709 · Draft internal practice').waitFor();
        await page.getByText('Reveal suggested response').press('Enter');
        await page.getByText(/prepared yield is 80%.*four 120 g portions/).waitFor();

        await selector.selectOption({label: 'Preparing and cooking fish and shellfish'});
        await page.getByText('Benchmark unit 711 · Draft internal practice').waitFor();
        await page.getByText('Reveal suggested response').press('Enter');
        await page.getByText(/Hold the order and inform the responsible person/).waitFor();
        await page.getByText('Practical observation rubric').press('Enter');
        await page.getByLabel(/^Safety check/).selectOption('stop');
        await page.getByText(/Stop and reassess/).waitFor();
        await selector.selectOption({label: 'Portioning and cooking poultry two ways'});
        await page.getByText('Benchmark unit 710 · Draft internal practice').waitFor();
        await page.getByText('Reveal suggested response').press('Enter');
        await page.getByText(/Browning alone does not verify cooking/).waitFor();

        await selector.selectOption({label: 'Finishing rice, pasta, grains and egg dishes'});
        await page.getByText('Benchmark unit 712 · Draft internal practice').waitFor();
        await page.getByText('Reveal suggested response').press('Enter');
        await page.getByText(/six 120 g portions.*approved rice time and temperature controls/).waitFor();
        await page.getByText('Practical observation rubric').press('Enter');
        await page.getByLabel(/^Safety check/).selectOption('stop');
        await page.getByText(/Stop and reassess/).waitFor();
        await selector.selectOption({label: 'Producing hot and cold desserts for service'});
        await page.getByText('Benchmark unit 713 · Draft internal practice').waitFor();
        await page.getByText('Reveal suggested response').press('Enter');
        await page.getByText(/Hold the panna cotta and tell the supervisor/).waitFor();
        await page.getByText('Practical observation rubric').press('Enter');
        await page.getByLabel(/^Safety check/).selectOption('stop');
        await page.getByText(/Stop and reassess/).waitFor();
        await selector.selectOption({label: 'Preparing shortcrust and choux pastry for service'});
        await page.getByText('Benchmark unit 714 · Draft internal practice').waitFor();
        await page.getByText('Reveal suggested response').press('Enter');
        await page.getByText(/Hold the collapsed buns and tell the supervisor/).waitFor();
        await page.getByText('Practical observation rubric').press('Enter');
        await page.getByLabel(/^Safety check/).selectOption('stop');
        await page.getByText(/Stop and reassess/).waitFor();
        await selector.selectOption({label: 'Producing biscuits, cakes and sponges'});
        await page.getByText('Benchmark unit 715 · Draft internal practice').waitFor();
        await page.getByText('Reveal suggested response').press('Enter');
        await page.getByText(/240 g flour/).waitFor();
        await page.getByText('Practical observation rubric').press('Enter');
        assert.equal(await page.getByLabel(/^Safety check/).isVisible(), true);
        assert.equal(await page.getByRole('heading', {name: 'Reassessment'}).isVisible(), true);
        await selector.selectOption({label: 'Producing and comparing fermented breads'});
        await page.getByText('Benchmark unit 716 · Draft internal practice').waitFor();
        await page.getByText('Reveal suggested response').press('Enter');
        await page.getByText(/Hold the enriched buns and tell the supervisor/).waitFor();
        await page.getByText('Practical observation rubric').press('Enter');
        await page.getByLabel(/^Safety check/).selectOption('stop');
        await page.getByText(/Stop and reassess/).waitFor();
        assert.equal(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth + 1), true);
        assert.deepEqual(errors, []);
        console.log(device + ': Level 1, 2 and 3 review checks passed');
      } finally {
        await context.close();
      }
    }
  } finally {
    await browser.close();
  }
}

run().catch(error => {
  console.error(error);
  process.exitCode = 1;
});
