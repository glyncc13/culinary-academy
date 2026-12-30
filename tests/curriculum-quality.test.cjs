const {test}=require('node:test');
const assert=require('node:assert/strict');
const fs=require('node:fs');
const path=require('node:path');
const all=new Set();
for(const [level,count] of [[1,17],[2,18],[3,15]]){
 test('Level '+level+' curriculum structural quality',()=>{
  const rows=JSON.parse(fs.readFileSync(path.join(__dirname,'../curriculum/level-'+level+'.json'),'utf8'));
  assert.equal(rows.length,count);
  for(const row of rows){
   assert.equal(row.level,level);
   assert.equal(row.status,'draft');
   for(const key of ['title','module','practical']) assert.ok(typeof row[key]==='string'&&row[key].trim(),key);
   for(const key of ['objectives','equipment','method','commonMistakes','knowledgeChecks']){
    assert.ok(Array.isArray(row[key])&&row[key].length>0,row.title+': '+key);
    assert.ok(row[key].every(v=>typeof v==='string'&&v.trim()),row.title+': '+key);
    assert.equal(new Set(row[key].map(v=>v.trim().toLowerCase())).size,row[key].length,row.title+': duplicate '+key);
   }
   assert.ok(row.method.length>=2,row.title);
   assert.ok(row.knowledgeChecks.length>=2,row.title);
   assert.ok(typeof row.ingredients==='string'&&row.ingredients.trim()||Array.isArray(row.ingredients)&&row.ingredients.length>0,row.title);
   const title=row.title.trim().toLowerCase();
   assert.ok(!all.has(title),title);all.add(title);
  }
 });
}

const readCurriculum = name => require('../curriculum/' + name + '.json');

function matchesLessons(records, level) {
  const lessons = readCurriculum('level-' + level);
  assert.deepEqual(records.map(row => row.lesson_title).sort(), lessons.map(row => row.title).sort());
  assert.ok(records.every(row => row.level === level));
}

test('every Level 1 lesson maps to a distinct presenter video', () => {
  const videos = readCurriculum('level-1-video-review-manifest');
  matchesLessons(videos, 1);
  assert.equal(new Set(videos.map(row => row.heygen_item_id ?? row.video_id)).size, 17);
  for (const row of videos) {
    if (row.heygen_item_id) {
      assert.match(row.heygen_item_id, /^[a-f0-9]{8}(?:-[a-f0-9]{4}){3}-[a-f0-9]{12}$/);
      assert.ok(row.heygen_item_name?.trim());
    } else {
      assert.match(row.video_id, /^[a-f0-9]{32}$/);
    }
  }
});

test('draft practice resources cover every Level 1 and Level 2 lesson', () => {
  const practical = readCurriculum('level-1-practical-review');
  matchesLessons(practical, 1);
  for (const row of practical) {
    assert.equal(row.status, 'draft');
    assert.equal(row.observe.length, 3);
    assert.ok([...row.observe, row.stop, row.revision].every(value => typeof value === 'string' && value.trim()));
  }
  const scenarios = readCurriculum('level-2-practice-bank');
  matchesLessons(scenarios, 2);
  for (const row of scenarios) {
    assert.equal(row.status, 'draft');
    assert.ok([row.scenario, row.feedback, row.assessment_evidence].every(value => typeof value === 'string' && value.trim()));
    assert.ok(row.practical_rubric.safety.trim(), row.lesson_title);
    assert.equal(row.practical_rubric.criteria.length, 3, row.lesson_title);
    assert.equal(new Set(row.practical_rubric.criteria).size, 3, row.lesson_title);
    assert.ok(row.practical_rubric.criteria.every(value => value.trim()), row.lesson_title);

  }
});

test('the Level 1 review can load five formative questions for each lesson', () => {
  const questions = readCurriculum('level-1-formative-bank');
  for (const lesson of readCurriculum('level-1')) {
    const group = questions.filter(question => question.lesson_title === lesson.title);
    assert.equal(group.length, 5, lesson.title);
    assert.equal(new Set(group.map(question => question.prompt)).size, 5, lesson.title);
    for (const question of group) {
      assert.ok(Number.isInteger(question.correct_index) && question.options[question.correct_index]);
      assert.ok(question.feedback.trim());
    }
  }
});

test('practical rubric requires all evidence and a passed safety observation', async () => {
  const {practicalOutcome} = await import('../review/practical-rubric.mjs');
  assert.match(practicalOutcome('stop', [3, 3, 3]), /Stop and reassess/);
  assert.match(practicalOutcome('met', [3, NaN, 3]), /Record the safety check/);
  assert.match(practicalOutcome('met', []), /Record the safety check/);
  assert.match(practicalOutcome('', [3, 3, 3]), /Record the safety check/);
  assert.match(practicalOutcome('met', [2, 1, 2]), /More evidence/);
  assert.match(practicalOutcome('met', [2, 3, 2]), /Draft outcome: competent/);
});

test('every Level 2 lesson has one spoken presenter draft and visual direction', () => {
  const doc = fs.readFileSync(path.join(__dirname, '../docs/WORKED-LESSON-PACKS.md'), 'utf8');
  const section = doc.split('## Level 2 presenter drafts\n')[1];
  assert.ok(section);
  const scripts = [...section.matchAll(/^### (.+)\n([\s\S]*?)(?=^### |$)/gm)];
  const titles = [...section.matchAll(/^### (.+)$/gm)].map(match => match[1]);
  assert.deepEqual(titles.sort(), readCurriculum('level-2').map(row => row.title).sort());
  assert.equal(scripts.length, 18);
  for (const title of titles) {
    const body = section.split('### ' + title + '\n')[1].split('\n### ')[0];
    assert.match(body, /\*\*Spoken script\*\*[\s\S]+\*\*Visual direction:\*\* .+/u);
  }
});

test('Level 3 practice activities cover all lessons and all four modules', () => {
  const lessons = new Map(readCurriculum('level-3').map(lesson => [lesson.title, lesson]));
  const activities = readCurriculum('level-3-practice-bank');
  matchesLessons(activities, 3);
  assert.equal(new Set(activities.map(entry => lessons.get(entry.lesson_title).module)).size, 4);
  for (const entry of activities) {
    assert.equal(entry.level, 3);
    assert.equal(entry.status, 'draft');
    assert.equal(entry.practical_rubric.criteria.length, 3);
    assert.ok([entry.scenario, entry.feedback, entry.assessment_evidence, entry.practical_rubric.safety,
      ...entry.practical_rubric.criteria].every(text => typeof text === 'string' && text.trim()));
  }
});

test('the 7100-12 planning crosswalk covers each mandatory unit and references existing draft lessons', () => {
  const doc = fs.readFileSync(path.join(__dirname, '../docs/QUALIFICATION-CROSSWALK.md'), 'utf8');
  const titles = new Set([1, 2, 3].flatMap(level => readCurriculum('level-' + level)).map(lesson => lesson.title));
  const rows = [...doc.matchAll(/^\| (\d{3}) \| [^|]+ \| ([^|]+) \| (Partial|Gap) \| ([^|]+) \|$/gm)];
  assert.deepEqual(rows.map(row => Number(row[1])),
    [202, 702, 703, 704, 705, 707, 708, 709, 710, 711, 712, 713, 714, 715, 716]);
  for (const [, unit, references, status, action] of rows) {
    const lessons = [...references.matchAll(/`([^`]+)`/g)].map(match => match[1]);
    assert.ok(lessons.length || status === 'Gap', unit);
    for (const lesson of lessons) assert.ok(titles.has(lesson), unit + ': ' + lesson);
    assert.ok(action.trim(), unit);
  }
  assert.ok(fs.existsSync(path.join(__dirname, '../docs/ASSESSOR-IQA-GUIDE.md')));
});

test('internal bridge packs include instructions, observation criteria and reassessment for all listed benchmark units', () => {
  const packs = readCurriculum('qualification-practice-packs');
  assert.deepEqual(packs.map(pack => pack.unit), [702, 703, 704, 705, 707, 707, 708, 709, 710, 711, 712, 713, 714, 715, 716]);
  assert.equal(new Set(packs.map(pack => pack.lesson_title)).size, packs.length);
  for (const pack of packs) {
    assert.equal(pack.status, 'draft');
    assert.equal(pack.practical_rubric.criteria.length, 3);
    assert.ok(pack.objectives.length >= 3 && pack.resources.length >= 2 && pack.tasks.length >= 3);
    const text = [pack.lesson_title, pack.practical, pack.scenario, pack.feedback, pack.assessment_evidence,
      pack.reassessment, pack.practical_rubric.safety, ...pack.practical_rubric.criteria,
      ...pack.objectives, ...pack.resources, ...pack.tasks];
    assert.ok(text.every(item => typeof item === 'string' && item.trim()), pack.unit);
  }
});

test('the timed service pack references the four cookery units present in the crosswalk', () => {
  const pack = readCurriculum('qualification-practice-packs').find(entry => entry.lesson_title === 'Timed two-course cookery service');
  const crosswalk = fs.readFileSync(path.join(__dirname, '../docs/QUALIFICATION-CROSSWALK.md'), 'utf8');
  assert.deepEqual(pack.related_units, [708, 710, 712]);
  for (const unit of [pack.unit, ...pack.related_units]) assert.ok(crosswalk.includes('| ' + unit + ' |'));
  assert.match(pack.feedback, /Hold the affected main course/);
});

test('recipe costing keeps usable yield, batch cost and saleable portions separate', async () => {
  const {recipeCosting} = await import('../review/recipe-costing.mjs');
  const input = {purchaseGrams: 2000, usableGrams: 1500, purchasePence: 600, usedGrams: 1200, otherPence: 480, portions: 8};
  assert.deepEqual(recipeCosting(input), {yieldPercent: 75, usableKgPence: 400, batchPence: 960, portionPence: 120});
  assert.equal(recipeCosting({...input, portions: 6}).portionPence, 160);
  for (const invalid of [{portions: 0}, {usedGrams: 1501}, {usableGrams: 2001}, {purchasePence: 2.5}]) {
    assert.throws(() => recipeCosting({...input, ...invalid}), RangeError);
  }
});

test('every Level 3 lesson has one original draft script and a visual direction', () => {
  const scripts = readCurriculum('level-3-presenter-scripts');
  matchesLessons(scripts, 3);
  assert.equal(new Set(scripts.map(row => row.narration)).size, 15);
  for (const script of scripts) {
    assert.equal(script.status, 'draft');
    assert.ok(script.visual.trim() && script.narration.split(/\s+/).length >= 45, script.lesson_title);
  }
});
