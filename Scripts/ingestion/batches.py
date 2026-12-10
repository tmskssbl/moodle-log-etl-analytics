"""Claim typed processing batches inside the caller's ingestion transaction."""


def claim_batch(conn, file_id, source_type):
    if source_type == "moodle_logs":
        claim_query = "SELECT public.claim_moodle_batch(%s::bigint)"
    else:
        claim_query = "SELECT public.claim_supplementary_batch(%s::bigint)"

    batch_id = conn.execute(claim_query, (file_id,)).fetchone()[0]
    if batch_id is None:
        return None

    # The file-link trigger may already have assigned the type during the claim.
    stored_type = conn.execute(
        "SELECT source_type FROM public.batches WHERE batch_id = %s", (batch_id,),
    ).fetchone()[0]
    if stored_type is None:
        conn.execute(
            "UPDATE public.batches SET source_type = %s WHERE batch_id = %s",
            (source_type, batch_id),
        )
    elif stored_type != source_type:
        raise ValueError(f"Batch {batch_id} has source_type {stored_type!r}, expected {source_type!r}")

    return batch_id
