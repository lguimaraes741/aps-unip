-- Preferência de alertas: de "gravidade mínima" (uma escolha) para seleção múltipla de gravidades.
-- Conversão sem perda: quem tinha mínima X passa a ter {X, ..., CRITICAL} (exatamente o que recebia antes).

ALTER TABLE "notification_preferences"
  ADD COLUMN "severities" "severity"[] NOT NULL DEFAULT ARRAY['MODERATE', 'HIGH', 'CRITICAL']::"severity"[];

UPDATE "notification_preferences" p
SET "severities" = ARRAY(
  SELECT s FROM unnest(enum_range(NULL::"severity")) AS s WHERE s >= p."min_severity" ORDER BY s
);

ALTER TABLE "notification_preferences"
  ADD CONSTRAINT notification_preferences_severities CHECK (cardinality("severities") >= 1);

ALTER TABLE "notification_preferences" DROP COLUMN "min_severity";
