-- Not a migration. Run this by hand in the SQL editor after deploying
-- send-trip-reminders and setting the CRON_SECRET function secret.
--
-- The live job currently calls net.http_post with only Content-Type.
-- The function returns 401 until the request also sends x-cron-secret
-- with the same value as CRON_SECRET. Do not commit that value.

-- 1. Find the current job.
select jobid, jobname, schedule, command
from cron.job
order by jobid;

-- 2. Replace <JOBID> and <CRON_SECRET>, then run one of the following.
--    Prefer alter_job so the schedule stays whatever is already live.
-- select cron.alter_job(
--   job_id := <JOBID>,
--   command := $cron$
--     select net.http_post(
--       url := 'https://wbdmfjxozwxetninqiew.supabase.co/functions/v1/send-trip-reminders',
--       headers := jsonb_build_object(
--         'Content-Type', 'application/json',
--         'x-cron-secret', '<CRON_SECRET>'
--       ),
--       body := '{}'::jsonb
--     ) as request_id;
--   $cron$
-- );

-- If alter_job is unavailable, unschedule the old job and schedule a new one:
-- select cron.unschedule(<JOBID>);
-- select cron.schedule(
--   'send-trip-reminders',
--   '0 6 * * *',
--   $cron$
--   select net.http_post(
--     url := 'https://wbdmfjxozwxetninqiew.supabase.co/functions/v1/send-trip-reminders',
--     headers := jsonb_build_object(
--       'Content-Type', 'application/json',
--       'x-cron-secret', '<CRON_SECRET>'
--     ),
--     body := '{}'::jsonb
--   ) as request_id;
--   $cron$
-- );
