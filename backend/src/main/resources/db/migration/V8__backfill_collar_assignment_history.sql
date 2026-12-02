-- Legacy collars only retain their current animal_id; the original assignment date is unknowable.
-- Record a clearly marked migration-time start for their current assignment. No earlier history is inferred.
ALTER TABLE collar_animal_assignments
    ADD COLUMN start_time_known BOOLEAN NOT NULL DEFAULT TRUE;

INSERT INTO collar_animal_assignments (collar_id, farm_id, animal_id, started_at, ended_at, start_time_known)
SELECT collar.id, collar.farm_id, collar.animal_id, CURRENT_TIMESTAMP(6), NULL, FALSE
FROM collars collar
WHERE collar.animal_id IS NOT NULL
  AND NOT EXISTS (
      SELECT 1 FROM collar_animal_assignments assignment
      WHERE assignment.collar_id = collar.id
        AND assignment.farm_id = collar.farm_id
        AND assignment.ended_at IS NULL
  );
