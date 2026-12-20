-- Views can inherit broad table-style grants too; remove client DDL privileges from the rider-location view.
REVOKE TRUNCATE, REFERENCES, TRIGGER ON TABLE public.customer_rider_locations FROM PUBLIC, anon, authenticated;
