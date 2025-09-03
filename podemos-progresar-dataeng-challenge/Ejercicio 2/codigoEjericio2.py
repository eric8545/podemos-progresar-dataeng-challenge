def process_incremental_load(glueContext, source_df, target_table):
    """
    Manejo incremental de datos con tolerancia a duplicados, retrasos y fallas de red.
    """
    # 1) Normalización de zona horaria a UTC
    df = normalize_timezone(source_df)

    # 2) Eliminación de duplicados
    df = deduplicate_events(df, keys=["branch_id", "txn_id"])

    # 3) Manejo de datos fuera de orden
    df = apply_watermark(df, days=7)

    # 4) Verificación de integridad referencial
    df = enforce_referential_integrity(df)

    # 5) Escritura a S3 Curated en formato Parquet
    write_to_s3_parquet(df, path="s3://bucket/curated/")

    # 6) Inserción/Merge en Redshift
    upsert_to_redshift(df, target_table)

    return df