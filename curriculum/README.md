# Curriculum import contract
The three JSON files contain 50 draft lessons (17/18/15). Each row contains level, module, title, objectives, equipment, ingredients, method, commonMistakes, practical, knowledgeChecks and status. Knowledge checks are formative open questions, not private graded question-bank entries.
Before importing, review food safety, recipes, allergens and teaching quality. References for review: https://www.food.gov.uk/business-guidance/safer-food-better-business and https://www.food.gov.uk/business-guidance/allergen-guidance-for-food-businesses.
Map level to category and module to existing module slug. Match existing lessons by reviewed ID/title and preserve their IDs, progress, catalogue and certificate records. Do not blindly insert duplicates. Fresh databases lack three original starter lessons; importer must handle both cases. Store structured fields separately or render into existing steps JSON with headings; preview and validate before publishing. New content remains draft. No hosted import or migration is authorised.

## Owner review resources

Serve the repository root locally over HTTP, for example with `python -m http.server --bind 127.0.0.1`, and open `/review/level-1-interactive.html` or `/review/level-2-practice.html`. These pages read the repository drafts directly. The membership build excludes the review pages and practice answers.

- `level-1-practical-review.json` adds observation criteria, a stop condition and follow-up revision for all 17 lessons.
- `level-2-practice-bank.json` adds a kitchen decision, suggested response and practical evidence prompt for each of the 18 intermediate lessons. Draft a response before opening the suggested response. Draft responses last for the current page session.

The Level 2 practice page also includes a draft observation rubric for every lesson. A critical safety stop requires reassessment, even when technique scores are high. Reviewers must record the safety decision and three observed ratings. A draft competent outcome requires at least 2 out of 3 on every criterion. Ratings remain in page memory and carry no assessment or certificate credit.

The [Level 2 presenter drafts](../docs/WORKED-LESSON-PACKS.md#level-2-presenter-drafts) pair spoken copy and shot notes for all 18 lessons. Confirm recipes, food-safety controls, allergens and accessible visual descriptions during professional review before recording.

The Level 3 review at `/review/level-2-practice.html?level=3` uses the same safety scoring workflow. All 15 draft cases include a kitchen decision, suggested response, practical evidence and a safety-gated rubric. They span advanced cookery, menu development, costing, sustainability and service leadership.

## Qualification planning

Use the [Level 2 qualification crosswalk](../docs/QUALIFICATION-CROSSWALK.md) to review the gap between the Academy draft activities and the candidate 7100-12 route. The [assessor and IQA guide](../docs/ASSESSOR-IQA-GUIDE.md) provides draft observation, sampling and corrective-action records for internal use.

Open `/review/level-2-practice.html?packs=1` for the internal employability (702), workplace health and safety (703), healthier foods and special diets (704), catering operations and menu costing (705), and biscuit, cake and sponge production (715) practice packs. The reviewer supports instructions, feedback, evidence prompts and reassessment. These drafts do not form part of the regulated assessment.

Use the [pilot review record](../docs/PRACTICAL-PILOT-RECORD.md) to review the pack versions, recipe approvals, evidence and follow-up actions before an internal pilot.

The qualification practice reviewer also includes **Timed two-course cookery service**, a supervised exercise spanning benchmark units 707, 708, 710 and 712. Agree recipes, timings and release controls with the reviewer before a kitchen pilot.

The same reviewer includes **Producing and comparing two kitchen stocks** (707) and **Preparing fruit for fresh and cooked service** (708). These packs add observed preparation, yield and quality comparisons, and safe storage or handover decisions.

The reviewer includes **Preparing meat and offal for service** (709) and **Preparing and cooking fish and shellfish** (711). The packs use supervised approved recipes and record portion yields, cooking checks, quality and handover.

The reviewer also includes **Portioning and cooking poultry two ways** (710) and **Finishing rice, pasta, grains and egg dishes** (712). These are supervised draft exercises with recipe-specific cooking and release checks.

The reviewer also includes **Producing hot and cold desserts for service** (713), which compares two production schedules and uses a supervised service decision.

The reviewer also includes **Preparing shortcrust and choux pastry for service** (714), with an observation rubric and a decision on whether to hold a failed batch.

The qualification reviewer also includes **Producing and comparing fermented breads** (716), with a supervised lean roll and enriched bun comparison.

The Level 2 and Level 3 reviewer also displays each lesson's equipment, ingredients, method and common mistakes. The Level 3 reviewer has draft presenter scripts and visual directions for all 15 lessons. Source scripts are in `level-3-presenter-scripts.json`. Review scripts and recipe trials with a chef before recording.

Approved, published member lessons can show the corresponding Level 2 or Level 3 guided exercise when `ACADEMY_ENABLE_ADVANCED_PRACTICE=true` is explicitly enabled. The learner's reflection stays on the page and carries no assessment or certificate credit. Leave the flag off until the exercises are reviewed in the private test environment.
