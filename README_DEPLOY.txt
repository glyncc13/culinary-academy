Culinary Academy release candidate

This repository is the invitation-only, organisation-based training portal.
Use the matching Culinary Academy Supabase project. The Culinary Academy V2
Test project has a different schema and cannot run this portal.

For a fresh Supabase staging project, run sql/staging/training_schema.sql
before step 1. It creates the invitation-only training schema without
importing production records. Use a separate staging project.

1. In the matching Supabase project, run sql/checks/release_preflight.sql
   before applying the migrations. Investigate missing tables, missing
   functions, or disabled row-level security before proceeding. Review and run
   sql/002_training_data_api_grants.sql. It restores the authenticated Data API
   privileges required by the portal. The existing RLS policies govern which
   rows each account can access. Then apply sql/003_fix_quiz_row_assignment.sql
   to fix quiz retrieval and submission. Rerun the preflight after both
   migrations and confirm it returns no findings. Administrators provision invited
   accounts and organisation memberships. On staging, run
   sql/checks/training_workflow.sql to verify the database workflow with
   synthetic accounts in a transaction that rolls back.
2. Connect the repository to Netlify. The included netlify.toml runs
   npm run build, publishes dist, and bundles netlify/functions separately.
   For local verification use npm ci and npm run build.
3. In Supabase Auth, configure the site URL and any invitation redirect URLs
   for the intended deployment. Open the deployed app and connect using the
   project URL and a publishable or legacy anon key.
4. Before release, sign in with an Owner, Instructor, and Learner. Verify their
   dashboards, access boundaries across organisations, lesson completion, quiz
   submission, certificate issuance, and report printing. Check Android Chrome
   installation and sign-out on a shared device.
5. Leave ENABLE_TEST_BILLING unset for the training release. See
   SETUP_TEST_MODE.md for an isolated Stripe sandbox. A public paid launch
   requires learner onboarding and server-side paid lesson access.
