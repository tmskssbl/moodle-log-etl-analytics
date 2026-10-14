--
-- Name: complete_batch(bigint); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.complete_batch(p_batch_id bigint) RETURNS bigint
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_batch_id bigint;
BEGIN
    UPDATE public.batches
    SET
        load_finished_at = now(),
        status = 'completed',
        current_step = 'completed',
        updated_at = now()
    WHERE batch_id = p_batch_id
    RETURNING batch_id INTO v_batch_id;

    RETURN v_batch_id;
END;
$$;


--
-- Name: create_batch(bigint); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.create_batch(p_source_file_id bigint) RETURNS TABLE(created_batch_id bigint, created_source_file text, created_source_file_id bigint)
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_batch_id bigint;
    v_source_file text;
BEGIN
    -- Validate source file ID.
    IF p_source_file_id IS NULL THEN
        RAISE EXCEPTION
            USING
                MESSAGE = 'source_file_id must not be NULL',
                ERRCODE = '22023';
    END IF;

    -- Retrieve the filename and verify that RAW ingestion
    -- has completed successfully.
    SELECT rsf.original_filename
    INTO v_source_file
    FROM public.raw_source_files rsf
    WHERE rsf.source_file_id = p_source_file_id
      AND rsf.ingestion_status = 'completed';

    IF NOT FOUND THEN
        RAISE EXCEPTION
            USING
                MESSAGE = format(
                    'Source file %s does not exist or ingestion is incomplete',
                    p_source_file_id
                ),
                ERRCODE = '22023';
    END IF;

    -- Create a new ETL processing batch.
    INSERT INTO public.batches (
        source_file_id,
        source_file,
        status,
        current_step,
        load_started_at,
        updated_at
    )
    VALUES (
        p_source_file_id,
        v_source_file,
        'created',
        'batch_created',
        clock_timestamp(),
        clock_timestamp()
    )
    RETURNING batch_id
    INTO v_batch_id;

    RETURN QUERY
    SELECT
        v_batch_id,
        v_source_file,
        p_source_file_id;
END;
$$;


--
-- Name: create_batch(text); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.create_batch(p_source_file text) RETURNS TABLE(created_batch_id bigint, created_source_file text)
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_batch_id bigint;
BEGIN
    IF p_source_file IS NULL OR btrim(p_source_file) = '' THEN
        RAISE EXCEPTION
            USING
                MESSAGE = 'source_file must not be empty',
                ERRCODE = '22023';
    END IF;

    INSERT INTO public.batches (
        source_file,
        status,
        current_step,
        load_started_at,
        updated_at
    )
    VALUES (
        p_source_file,
        'created',
        'batch_created',
        clock_timestamp(),
        clock_timestamp()
    )
    RETURNING batch_id
    INTO v_batch_id;

    RETURN QUERY
    SELECT
        v_batch_id,
        p_source_file;
END;
$$;


--
-- Name: fail_batch(bigint, text, text, text, text, text, text); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.fail_batch(p_batch_id bigint, p_current_step text, p_error_message text, p_error_sqlstate text DEFAULT NULL::text, p_error_detail text DEFAULT NULL::text, p_error_hint text DEFAULT NULL::text, p_error_context text DEFAULT NULL::text) RETURNS bigint
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_batch_id bigint;
BEGIN
    UPDATE public.batches
    SET
        load_finished_at = now(),
        status = 'failed',
        current_step = p_current_step,
        error_message = p_error_message,
        error_sqlstate = p_error_sqlstate,
        error_detail = p_error_detail,
        error_hint = p_error_hint,
        error_context = p_error_context,
        updated_at = now()
    WHERE batch_id = p_batch_id
    RETURNING batch_id INTO v_batch_id;

    RETURN v_batch_id;
END;
$$;


--
-- Name: run_schema_load(bigint); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.run_schema_load(p_batch_id bigint) RETURNS bigint
    LANGUAGE plpgsql
    AS $$
BEGIN
	CALL ingest_alteryx_clean(p_batch_id);
    CALL public.load_schema(p_batch_id);
    RETURN p_batch_id;
END;
$$;


--
-- Name: update_batch_statistics(bigint, integer, integer, integer); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.update_batch_statistics(p_batch_id bigint, p_raw_row_count integer, p_clean_row_count integer, p_invalid_row_count integer) RETURNS bigint
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_status text;
BEGIN
    IF p_batch_id IS NULL THEN
        RAISE EXCEPTION 'Batch ID must not be NULL'
            USING ERRCODE = '22004';
    END IF;

    IF p_raw_row_count IS NULL OR p_raw_row_count < 0 THEN
        RAISE EXCEPTION 'raw_row_count must be a non-negative integer'
            USING ERRCODE = '22023';
    END IF;

    IF p_clean_row_count IS NULL OR p_clean_row_count < 0 THEN
        RAISE EXCEPTION 'clean_row_count must be a non-negative integer'
            USING ERRCODE = '22023';
    END IF;

    IF p_invalid_row_count IS NULL OR p_invalid_row_count < 0 THEN
        RAISE EXCEPTION 'invalid_row_count must be a non-negative integer'
            USING ERRCODE = '22023';
    END IF;

    IF p_clean_row_count > p_raw_row_count THEN
        RAISE EXCEPTION
            'clean_row_count (%) cannot exceed raw_row_count (%)',
            p_clean_row_count,
            p_raw_row_count
            USING ERRCODE = '22023';
    END IF;

    SELECT status
    INTO v_status
    FROM public.batches
    WHERE batch_id = p_batch_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Batch % does not exist', p_batch_id
            USING ERRCODE = 'P0002';
    END IF;

    IF v_status = 'completed' THEN
        RAISE EXCEPTION
            'Batch % has already been completed',
            p_batch_id
            USING ERRCODE = '55000';
    END IF;

    IF v_status = 'failed' THEN
        RAISE EXCEPTION
            'Batch % is marked as failed and cannot be updated',
            p_batch_id
            USING ERRCODE = '55000';
    END IF;

    UPDATE public.batches
    SET raw_row_count     = p_raw_row_count,
        clean_row_count   = p_clean_row_count,
        invalid_row_count = p_invalid_row_count,
        status            = 'processing',
        current_step      = 'statistics_updated',
        updated_at        = now()
    WHERE batch_id = p_batch_id;

    RETURN p_batch_id;
END;
$$;


