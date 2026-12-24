-- Route each test order to the active clinician's organisation. A shared
-- organisation may order and fulfil tests only while has_patient_access()
-- confirms that the explicit patient share remains active.

ALTER TABLE public.test_orders
  ADD COLUMN IF NOT EXISTS ordered_for_organization_id UUID
  REFERENCES public.organizations(id);

-- Preserve the original destination for any existing orders where possible.
UPDATE public.test_orders AS o
   SET ordered_for_organization_id = COALESCE(
     (SELECT up.organization_id
        FROM public.user_profiles AS up
       WHERE up.id = o.ordered_by),
     (SELECT p.hospital_id
        FROM public.patients AS p
       WHERE p.id = o.patient_id)
   )
 WHERE o.ordered_for_organization_id IS NULL;

ALTER TABLE public.test_orders
  ALTER COLUMN ordered_for_organization_id SET NOT NULL;

CREATE INDEX IF NOT EXISTS test_orders_routed_queue_idx
  ON public.test_orders (ordered_for_organization_id, order_type, status, ordered_at);

-- Always stamp new orders with the authenticated clinician's active
-- organisation. Do not trust a client-supplied route or ordered_by value.
CREATE OR REPLACE FUNCTION public.set_test_order_routing_organization()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  v_organization_id UUID;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Authentication is required to order a test.';
  END IF;

  SELECT up.organization_id
    INTO v_organization_id
    FROM public.user_profiles AS up
   WHERE up.id = auth.uid()
     AND up.is_active IS TRUE
     AND up.role IN ('clinician', 'admin');

  IF v_organization_id IS NULL
     OR v_organization_id <> public.my_organization_id() THEN
    RAISE EXCEPTION 'An active clinician or admin organisation is required to order a test.';
  END IF;

  IF NOT public.has_patient_access(NEW.patient_id) THEN
    RAISE EXCEPTION 'Your organisation does not currently have access to this patient.';
  END IF;

  NEW.ordered_for_organization_id := v_organization_id;
  NEW.ordered_by := auth.uid();
  RETURN NEW;
END;
$$;

REVOKE ALL
  ON FUNCTION public.set_test_order_routing_organization()
  FROM PUBLIC, anon;
GRANT EXECUTE
  ON FUNCTION public.set_test_order_routing_organization()
  TO authenticated, service_role;

DROP TRIGGER IF EXISTS set_test_order_routing_organization ON public.test_orders;
CREATE TRIGGER set_test_order_routing_organization
BEFORE INSERT ON public.test_orders
FOR EACH ROW
EXECUTE FUNCTION public.set_test_order_routing_organization();

-- Route lab/radiology queue reads to the destination organisation while
-- clinicians/admins retain care-team visibility for patients they can access.
DROP POLICY IF EXISTS "org members can view test orders" ON public.test_orders;
CREATE POLICY "org members can view test orders"
ON public.test_orders FOR SELECT TO authenticated
USING (
  public.has_patient_access(patient_id)
  AND (
    ordered_for_organization_id = public.my_organization_id()
    OR EXISTS (
      SELECT 1
      FROM public.user_profiles AS up
      WHERE up.id = (SELECT auth.uid())
        AND up.is_active IS TRUE
        AND up.organization_id = public.my_organization_id()
        AND up.role IN ('clinician', 'admin')
    )
  )
);

DROP POLICY IF EXISTS "clinicians and admins can create test orders" ON public.test_orders;
CREATE POLICY "clinicians and admins can create test orders"
ON public.test_orders FOR INSERT TO authenticated
WITH CHECK (
  ordered_for_organization_id = public.my_organization_id()
  AND public.has_patient_access(patient_id)
  AND (ordered_by IS NULL OR ordered_by = (SELECT auth.uid()))
  AND EXISTS (
    SELECT 1
    FROM public.user_profiles AS up
    WHERE up.id = (SELECT auth.uid())
      AND up.is_active IS TRUE
      AND up.organization_id = public.my_organization_id()
      AND up.role IN ('clinician', 'admin')
  )
);

DROP POLICY IF EXISTS "clinicians and admins can cancel or edit test orders" ON public.test_orders;
CREATE POLICY "clinicians and admins can cancel or edit test orders"
ON public.test_orders FOR UPDATE TO authenticated
USING (
  ordered_for_organization_id = public.my_organization_id()
  AND public.has_patient_access(patient_id)
  AND EXISTS (
    SELECT 1
    FROM public.user_profiles AS up
    WHERE up.id = (SELECT auth.uid())
      AND up.is_active IS TRUE
      AND up.organization_id = public.my_organization_id()
      AND up.role IN ('clinician', 'admin')
  )
)
WITH CHECK (
  ordered_for_organization_id = public.my_organization_id()
  AND public.has_patient_access(patient_id)
  AND EXISTS (
    SELECT 1
    FROM public.user_profiles AS up
    WHERE up.id = (SELECT auth.uid())
      AND up.is_active IS TRUE
      AND up.organization_id = public.my_organization_id()
      AND up.role IN ('clinician', 'admin')
  )
);

DROP POLICY IF EXISTS "lab technicians can fulfill lab orders" ON public.test_orders;
CREATE POLICY "lab technicians can fulfill lab orders"
ON public.test_orders FOR UPDATE TO authenticated
USING (
  order_type = 'lab'
  AND ordered_for_organization_id = public.my_organization_id()
  AND public.has_patient_access(patient_id)
  AND EXISTS (
    SELECT 1
    FROM public.user_profiles AS up
    WHERE up.id = (SELECT auth.uid())
      AND up.is_active IS TRUE
      AND up.organization_id = public.my_organization_id()
      AND up.role = 'lab_technician'
  )
)
WITH CHECK (
  order_type = 'lab'
  AND ordered_for_organization_id = public.my_organization_id()
  AND public.has_patient_access(patient_id)
  AND EXISTS (
    SELECT 1
    FROM public.user_profiles AS up
    WHERE up.id = (SELECT auth.uid())
      AND up.is_active IS TRUE
      AND up.organization_id = public.my_organization_id()
      AND up.role = 'lab_technician'
  )
);

DROP POLICY IF EXISTS "radiologists can fulfill imaging orders" ON public.test_orders;
CREATE POLICY "radiologists can fulfill imaging orders"
ON public.test_orders FOR UPDATE TO authenticated
USING (
  order_type = 'imaging'
  AND ordered_for_organization_id = public.my_organization_id()
  AND public.has_patient_access(patient_id)
  AND EXISTS (
    SELECT 1
    FROM public.user_profiles AS up
    WHERE up.id = (SELECT auth.uid())
      AND up.is_active IS TRUE
      AND up.organization_id = public.my_organization_id()
      AND up.role = 'radiologist'
  )
)
WITH CHECK (
  order_type = 'imaging'
  AND ordered_for_organization_id = public.my_organization_id()
  AND public.has_patient_access(patient_id)
  AND EXISTS (
    SELECT 1
    FROM public.user_profiles AS up
    WHERE up.id = (SELECT auth.uid())
      AND up.is_active IS TRUE
      AND up.organization_id = public.my_organization_id()
      AND up.role = 'radiologist'
  )
);

DROP POLICY IF EXISTS "lab technicians can insert blood test results" ON public.blood_tests;
CREATE POLICY "lab technicians can insert blood test results"
ON public.blood_tests FOR INSERT TO authenticated
WITH CHECK (
  public.has_patient_access(patient_id)
  AND EXISTS (
    SELECT 1
    FROM public.user_profiles AS up
    WHERE up.id = (SELECT auth.uid())
      AND up.is_active IS TRUE
      AND up.organization_id = public.my_organization_id()
      AND up.role = 'lab_technician'
  )
);

DROP POLICY IF EXISTS "radiologists can insert imaging documents" ON public.documents;
CREATE POLICY "radiologists can insert imaging documents"
ON public.documents FOR INSERT TO authenticated
WITH CHECK (
  category = 'Imaging'
  AND public.has_patient_access(patient_id)
  AND EXISTS (
    SELECT 1
    FROM public.user_profiles AS up
    WHERE up.id = (SELECT auth.uid())
      AND up.is_active IS TRUE
      AND up.organization_id = public.my_organization_id()
      AND up.role = 'radiologist'
  )
);

DROP POLICY IF EXISTS "radiologists can upload clinical documents storage" ON storage.objects;
CREATE POLICY "radiologists can upload clinical documents storage"
ON storage.objects FOR INSERT TO authenticated
WITH CHECK (
  bucket_id = 'clinical-documents'
  AND EXISTS (
    SELECT 1
    FROM public.patients AS p
    WHERE p.id::text = (storage.foldername(objects.name))[1]
      AND public.has_patient_access(p.id)
  )
  AND EXISTS (
    SELECT 1
    FROM public.user_profiles AS up
    WHERE up.id = (SELECT auth.uid())
      AND up.is_active IS TRUE
      AND up.organization_id = public.my_organization_id()
      AND up.role = 'radiologist'
  )
);

-- SECURITY DEFINER bypasses table RLS, so enforce both patient access and
-- destination-organisation routing inside the lab completion RPC as well.
CREATE OR REPLACE FUNCTION public.complete_lab_order_with_results(
  p_order_id UUID,
  p_results JSONB
)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  v_order public.test_orders%ROWTYPE;
  v_result JSONB;
  v_first_result_id UUID := NULL;
  v_value TEXT;
  v_unit TEXT;
  v_component_key TEXT;
  v_label TEXT;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Authentication is required.';
  END IF;

  IF jsonb_typeof(p_results) <> 'array'
     OR jsonb_array_length(p_results) = 0 THEN
    RAISE EXCEPTION 'At least one result is required.';
  END IF;

  SELECT o.*
    INTO v_order
    FROM public.test_orders AS o
    JOIN public.patients AS p ON p.id = o.patient_id
   WHERE o.id = p_order_id
     AND o.order_type = 'lab'
     AND o.status = 'in_progress'
     AND o.ordered_for_organization_id = public.my_organization_id()
     AND public.has_patient_access(p.id)
   FOR UPDATE OF o;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'This open lab order is unavailable to your organisation.';
  END IF;

  IF NOT EXISTS (
    SELECT 1
      FROM public.user_profiles AS up
     WHERE up.id = auth.uid()
       AND up.is_active IS TRUE
       AND up.organization_id = public.my_organization_id()
       AND up.role = 'lab_technician'
  ) THEN
    RAISE EXCEPTION 'Only active lab technicians in the routed organisation can submit lab results.';
  END IF;

  FOR v_result IN SELECT value FROM jsonb_array_elements(p_results)
  LOOP
    v_component_key := NULLIF(btrim(v_result->>'key'), '');
    v_label := NULLIF(btrim(v_result->>'label'), '');
    v_value := NULLIF(btrim(v_result->>'value'), '');
    v_unit := NULLIF(btrim(v_result->>'unit'), '');

    IF v_component_key IS NULL OR v_label IS NULL OR v_value IS NULL THEN
      RAISE EXCEPTION 'Every result needs a component, label, and value.';
    END IF;

    IF v_value !~ '^[+-]?([0-9]+([.][0-9]*)?|[.][0-9]+)([eE][+-]?[0-9]+)?$' THEN
      RAISE EXCEPTION 'Result for "%" must be numeric.', v_label;
    END IF;

    IF v_unit IS NULL THEN
      RAISE EXCEPTION 'A unit is required for "%".', v_label;
    END IF;

    INSERT INTO public.blood_tests (
      patient_id,
      test,
      value,
      unit,
      reference_range,
      flag,
      test_order_id,
      component_key
    )
    VALUES (
      v_order.patient_id,
      v_order.test_name || ' — ' || v_label,
      v_value,
      v_unit,
      NULLIF(btrim(v_result->>'referenceRange'), ''),
      COALESCE((v_result->>'flag')::BOOLEAN, FALSE),
      v_order.id,
      v_component_key
    )
    RETURNING id INTO v_first_result_id;
  END LOOP;

  UPDATE public.test_orders
     SET status = 'completed',
         fulfilled_at = now(),
         result_blood_test_id = v_first_result_id
   WHERE id = v_order.id;

  RETURN v_first_result_id;
END;
$$;

REVOKE ALL
  ON FUNCTION public.complete_lab_order_with_results(UUID, JSONB)
  FROM PUBLIC, anon;
GRANT EXECUTE
  ON FUNCTION public.complete_lab_order_with_results(UUID, JSONB)
  TO authenticated, service_role;
