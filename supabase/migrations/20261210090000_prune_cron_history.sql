-- Keep only a week of scheduled-job history.
--
-- pg_cron writes a row to cron.job_run_details for every run and never removes
-- them. With expire-stale-offers running every 10 seconds that is about 15,000
-- rows a day: by December 2026 the history was 168 MB of a 187 MB database, on
-- a free plan that turns read-only at 500 MB. A week is plenty to look into a
-- job that failed.
--
-- Deleting makes the space reusable but doesn't shrink the table. To hand it
-- back after a big clean-up, run `vacuum full cron.job_run_details` once by
-- hand; it can't run inside a migration's transaction.

delete from cron.job_run_details where end_time < now() - interval '7 days';

do $$ begin
  perform cron.schedule(
    'prune-cron-history', '30 3 * * *',
    $q$delete from cron.job_run_details where end_time < now() - interval '7 days'$q$
  );
end $$;
