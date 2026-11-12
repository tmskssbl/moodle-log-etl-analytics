# Activity relative to scheduled classes

Apply `migrations/001_class_timing.sql` with psql to an existing database.
In pgAdmin, run `views.sql` and then the migration's two CREATE INDEX statements.
Fresh databases get these objects from `setup.sql`.

## Main worksheet: when does Moodle activity happen around classes?

Use `public.event_class_timing` as a new Tableau logical table. Relate to
`courses` using course_id; relate courses to subjects and dim_semester using
their respective IDs. Do not physically join timetable or enrollment_groups
to event rows: those joins multiply event counts.

| Tableau shelf | Field / setting |
| --- | --- |
| Columns | hour_from_class_start, continuous dimension |
| Rows | COUNTD(event_id) |
| Marks | Bar |
| Color | class_phase |
| Filters | course_id (start with one course), semester_id, match_quality |
| Tooltip | COUNTD(user_id), COUNTD(timetable_id), COUNTD(target_id) |

Exclude `unmatched` from this timing chart. Keep course-only matches visible
initially, then compare with `exact_group` alone using the match_quality filter.
Add a constant reference line at x=0, labeled "Scheduled class start".
Each bin is one hour: -1 means [-60,0) minutes; 0 means [0,60) minutes.
Positive offsets can still be during class. `class_phase` uses the actual
end time; do not label every positive offset as "after class".

For a heatmap, move class_start_local to Rows as discrete date, keep
hour_from_class_start on Columns as a discrete dimension, choose Square,
and move COUNTD(event_id) to Color. Filter to one course. Missing combinations
are absent, not explicit zero cells; use the supporting summary for zero activity.

Optional Tableau calculated field, `Hours from class start`:

```text
[minutes_from_class_start] / 60.0
```

Use the precomputed `hour_from_class_start` for bins, especially negative values.

## Supporting class table

Use `public.student_course_class_activity` as a separate logical table/data source.
It contains every eligible student/class combination, even with no assigned events.
Put class_start_local on Rows; add SUM(before_event_count),
SUM(during_event_count), SUM(after_event_count), and COUNTD(user_id).

Active students, as a Tableau calculated field:

```text
COUNTD(IF [event_count] > 0 THEN [user_id] END)
```

Active share, with the same course/class filters:

```text
COUNTD(IF [event_count] > 0 THEN [user_id] END) / COUNTD([user_id])
```

Do not sum distinct_target_count across students to get distinct course targets;
use COUNTD(target_id) from the event-level source instead.

## Matching and interpretation

- Same course; exact enrollment group if available. Known memberships in other
  groups exclude that class. Missing class group or all student groups allows
  a labeled course-only fallback. Partial student group data can therefore
  exclude legitimate classes; inspect group coverage before interpreting results.
- Retain student-role enrollments even if currently unenrolled. Exclude global
  nonstudent accounts. As in existing aggregates, role_id=5 is the student role.
  Existing role/group snapshots cannot reconstruct historical membership or
  guarantee that assistants have been classified correctly by upstream ETL.
- Window: 24 elapsed hours before start through 48 elapsed hours after end;
  upper endpoint excluded. Conversion explicitly uses Europe/Budapest, including DST.
- Assign to the nearest class interval once. Ties prefer exact group, then nearest
  start, then lowest timetable_id. candidate_count shows overlapping candidates.
  Counts describe assigned activity, not all activity in every class window.
- Unmatched events remain in event_class_timing. Events missing a student-role
  enrollment, a course link, or a student dimension classification are outside
  this analysis. Null timestamps remain unmatched.
- Timetable rows represent scheduled classes. The schema does not confirm
  whether classes took place. Moodle events do not establish physical attendance,
  study duration, or that a resource was related to that particular lesson.
- Event volume weights frequent users/classes more heavily. Compare active
  student share in the supporting table, rather than inferring engagement from
  event totals alone. A zero means no assigned events in the available logs;
  verify log coverage before interpreting it as inactivity.
- Views read current data without refresh. For a full multi-semester Tableau
  extract, measure query time first; materialize the timing layer if necessary.

## Coverage checks

```sql
SELECT match_quality, COUNT(*) AS events
FROM public.event_class_timing
GROUP BY match_quality;

SELECT course_id, COUNT(*) AS events,
       COUNT(*) FILTER (WHERE timetable_id IS NULL) AS unmatched_events,
       COUNT(*) FILTER (WHERE candidate_count > 1) AS overlapping_candidates
FROM public.event_class_timing
GROUP BY course_id;

-- Duplicate source schedule rows can split assignments between equivalent classes.
SELECT course_id, course_group_id, start_time, end_time, COUNT(*)
FROM public.timetable
GROUP BY course_id, course_group_id, start_time, end_time
HAVING COUNT(*) > 1;
```
