-- Orders are private account data and all client mutations must use validated RPCs.
REVOKE ALL PRIVILEGES ON TABLE public.orders FROM anon;
REVOKE INSERT, UPDATE, DELETE, TRUNCATE, REFERENCES, TRIGGER
ON TABLE public.orders FROM authenticated;
GRANT SELECT ON TABLE public.orders TO authenticated;
