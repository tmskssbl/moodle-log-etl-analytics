CREATE TABLE public.semester_calendar (
    academic_year text NOT NULL,
    semester text NOT NULL,
    teaching_period_start date NOT NULL,
    teaching_period_end date NOT NULL,
    first_teaching_day date NOT NULL,
    exam_period_start date NOT NULL,
    exam_period_end date NOT NULL,
    CONSTRAINT semester_calendar_check CHECK (((first_teaching_day >= teaching_period_start) AND (first_teaching_day <= teaching_period_end))),
    CONSTRAINT semester_calendar_check1 CHECK ((exam_period_start <= exam_period_end)),
    CONSTRAINT semester_calendat_pk PRIMARY KEY (academic_year, semester)
);
