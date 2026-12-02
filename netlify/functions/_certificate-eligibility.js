// Both assessment results and new certificate issuance use the same rules.
async function hasActiveMembership(db, userId) {
  const uid = encodeURIComponent(userId);
  const now = encodeURIComponent(new Date().toISOString());
  const rows = await db('subscriptions?select=user_id&user_id=eq.'+uid+
    '&status=in.(active,trialing)&current_period_end=gt.'+now+'&limit=1');
  return rows.length > 0;
}

async function certificateEligibility(db, userId, level) {
  const uid = encodeURIComponent(userId);
  const [passed, modules, links, catalogue, published, progress, practical] = await Promise.all([
    db('academy_attempts?select=id&user_id=eq.'+uid+'&level=eq.'+level+'&passed=eq.true&limit=1'),
    db('academy_modules?select=slug&level=eq.'+level),
    db('academy_module_lessons?select=module_slug,lesson_id'),
    db('academy_catalogue?select=lesson_id'),
    db('lessons?select=id&status=eq.published'),
    db('academy_progress?select=lesson_id&user_id=eq.'+uid),
    db('rpc/academy_practical_eligible', {
      method: 'POST',
      body: JSON.stringify({p_user:userId,p_level:level}),
    }),
  ]);

  const moduleSlugs = new Set(modules.map(row=>row.slug));
  const publishedIds = new Set(published.map(row=>row.id));
  const available = new Set(catalogue.map(row=>row.lesson_id).filter(id=>publishedIds.has(id)));
  const required = links.filter(row=>moduleSlugs.has(row.module_slug)&&available.has(row.lesson_id));
  const coveredModules = new Set(required.map(row=>row.module_slug));
  const completed = new Set(progress.map(row=>row.lesson_id));
  const lessonsAvailable = moduleSlugs.size>0&&[...moduleSlugs].every(slug=>coveredModules.has(slug));
  const requirements = {
    theory: passed.length>0,
    lessons: lessonsAvailable&&required.every(row=>completed.has(row.lesson_id)),
    practical: practical===true,
  };
  return {eligible:Object.values(requirements).every(Boolean),requirements,lessonsAvailable};
}

module.exports = {hasActiveMembership,certificateEligibility};
